class_name Stalkers
extends Node
## Two things that are only out at night, and not every night. The gaunt follows somebody through the woods, out of reach,
## stands still when it is looked at, and comes from behind once they have looked away for long enough. Banshees weep at the
## water's edge; whoever comes near hears them scream, and that takes the heart out of soldiers, and the breath out of captains.

enum Doing { FOLLOWING, STRIKING, LEAVING }

const INTERVAL := 10
## How likely each is to be out on any one night, for each player, and from which night on.
const GAUNT_CHANCE := 0.3
const GAUNT_FROM := 2
const BANSHEE_CHANCE := 0.35
const BANSHEE_FROM := 2
const GAUNT_HOURS := 1.5
## Woods are where so many trees stand so close by.
const TREES := 7
const AMONG := 11.0
## Where it starts, how far it stays behind, and how close it lets anybody come before it gives up hiding.
const STARTS := 34.0
const BEHIND := 17.0
const TOO_CLOSE := 7.0
## Seconds of not being looked at after which it comes, and how much of that being looked at undoes.
const PATIENCE := Vector2(16.0, 34.0)
const SHAME := 1.5
## It is seen if it is within this much of where they look, and this close.
const SEEN := 0.72
const SIGHT := 30.0
## Below this share of its health it leaves, and it isn't hunted down.
const HURT := 0.4
## How far from anybody's buildings, and from the water, she weeps.
const SHORE := Vector2(24.0, 70.0)
const SCREAM_REACH := 13.0
const SCREAM_EVERY := 9.0
## What a scream takes: of nerve, of health, and of a captain's stamina.
const DREAD := 0.34
const SCREAM_HARM := 9.0
const BREATH := 55.0

## Loaded here, as units know of everything that knows of this.
var gaunt: UnitData = load("res://data/units/gaunt.tres")
var banshee: UnitData = load("res://data/units/banshee.tres")

## The gaunt of this night: its unit, whom it follows, and how long it has gone unseen.
var unit_id := 0
var prey_id := 0
var doing := Doing.FOLLOWING
var unseen := 0.0
var patience := 24.0

var _game: Match
## The night for which it was last decided who is out.
var _decided := 0
var _wants_gaunt := false
## When each banshee can scream again, by unit id.
var _screams: Dictionary[int, float] = {}
var _random := RandomNumberGenerator.new()


func setup(game: Match) -> void:
	_game = game
	_random.randomize()


func get_unit_data(id: StringName) -> UnitData:
	return gaunt if id == gaunt.id else banshee if id == banshee.id else null


## Lets the gaunt follow that one from now on. Returns it, or null if there is no room.
func follow(prey: Unit) -> Unit:
	var at: Variant = _place_near(prey.global_position, STARTS, 0.0)
	if at == null:
		return null
	var unit := _game.entities.spawn_unit(gaunt, _game.neutral, at)
	unit.stance = Unit.Stance.HOLD
	unit_id = unit.entity_id
	prey_id = prey.entity_id
	doing = Doing.FOLLOWING
	unseen = 0.0
	patience = _random.randf_range(PATIENCE.x, PATIENCE.y)
	_game.night_raids.add(unit, at)
	return unit


## A banshee at the water nearest to that player's people, out of their sight. Returns her, or null.
func weep(player_id: int) -> Unit:
	var homes := _game.entities.all_buildings().filter(func(b: Building) -> bool: return b.owner_id == player_id and not b.data.is_line())
	if homes.is_empty() or not _game.terrain.has_water():
		return null
	for attempt in 10:
		var home := homes[_random.randi() % homes.size()] as Building
		for shore in _game.water.coasts_near(home.global_position, SHORE.y):
			if home.distance_to(shore) < SHORE.x:
				continue
			var at := _game.navigation.closest_point(shore)
			if _is_seen_by_anyone(at) or not _game.water.is_same_land(home.global_position, at):
				continue
			var unit := _game.entities.spawn_unit(banshee, _game.neutral, at)
			unit.stance = Unit.Stance.DEFENSIVE
			_game.night_raids.add(unit, at)
			return unit
	return null


func is_in_woods(at: Vector3) -> bool:
	return _game.forest.trees_near(at, AMONG) >= TREES


func save_state() -> Dictionary:
	return {unit = unit_id, prey = prey_id, doing = doing, unseen = unseen, patience = patience, decided = _decided, wants = _wants_gaunt}


func load_state(state: Dictionary) -> void:
	unit_id = state.get("unit", 0)
	prey_id = state.get("prey", 0)
	doing = state.get("doing", Doing.FOLLOWING)
	unseen = state.get("unseen", 0.0)
	patience = state.get("patience", 24.0)
	_decided = state.get("decided", 0)
	_wants_gaunt = state.get("wants", false)


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0:
		return
	_scream()
	if not _game.day_night.is_night():
		return # NightRaids sees to it that they leave.
	if _game.night_raids.danger != NightRaids.Danger.NONE:
		_decide()
	_hunt(INTERVAL / float(Engine.physics_ticks_per_second))


func _decide() -> void:
	var night := _game.day_night.night()
	if night != _decided:
		_decided = night
		_wants_gaunt = night >= GAUNT_FROM and _random.randf() < GAUNT_CHANCE
		if night >= BANSHEE_FROM:
			for player_id in _game.player_count:
				if _random.randf() < BANSHEE_CHANCE:
					weep(player_id)
	if not _wants_gaunt or fposmod(_game.day_night.hour() - DayNight.DUSK, 24.0) < GAUNT_HOURS or Engine.get_physics_frames() % (INTERVAL * 9) != 0:
		return
	var prey := _pick_prey()
	if prey and follow(prey):
		_wants_gaunt = false


## Somebody who is out in the woods: whoever is played in person before all others.
func _pick_prey() -> Unit:
	var out: Array[Unit] = []
	for unit in _game.entities.all_units():
		if unit.owner_id == _game.neutral or unit.data.is_machine() or unit.data.is_boat or _game.terrain.is_indoors(unit.global_position.x):
			continue
		if unit.led() and is_in_woods(unit.global_position):
			return unit
		if out.size() < 12 and _random.randf() < 0.25 and is_in_woods(unit.global_position):
			out.append(unit)
	return out[_random.randi() % out.size()] if out else null


func _hunt(seconds: float) -> void:
	var unit := _game.entities.get_unit(unit_id)
	if unit == null or unit.health.is_dead():
		unit_id = 0
		return
	var prey := _game.entities.get_unit(prey_id)
	if unit.health.fraction() < HURT and doing != Doing.LEAVING:
		_leave(unit)
	if doing == Doing.LEAVING:
		if not _is_seen_by_anyone(unit.global_position) or unit.is_idle():
			_game.entities.remove(unit_id)
			unit_id = 0
		return
	if prey == null or prey.health.is_dead() or _game.terrain.is_indoors(prey.global_position.x):
		prey = _pick_prey()
		if prey == null:
			_leave(unit)
			return
		prey_id = prey.entity_id
		doing = Doing.FOLLOWING
		unseen = 0.0
	if doing == Doing.STRIKING:
		if unit.is_idle():
			unit.issue_order(UnitOrder.attack(prey_id))
		return
	var distance := unit.global_position.distance_to(prey.global_position)
	if distance < TOO_CLOSE or unit.health.fraction() < 1.0:
		_strike(unit)
		return
	if is_looked_at(unit, prey):
		unseen = maxf(unseen - seconds * SHAME, 0.0)
		unit.clear_orders() # It stands quite still, and hopes to be a tree.
		return
	unseen += seconds
	if unseen > patience:
		_strike(unit)
		return
	if distance > BEHIND + 4.0 or unit.is_idle():
		var back := _ahead(prey) * -BEHIND
		unit.issue_order(UnitOrder.move(_game.navigation.closest_point(prey.global_position + back)))


## Whether the one it follows has it before their eyes.
func is_looked_at(unit: Unit, prey: Unit) -> bool:
	var to := (unit.global_position - prey.global_position) * Vector3(1, 0, 1)
	return to.length() < SIGHT and _ahead(prey).dot(to.normalized()) > SEEN


func _ahead(prey: Unit) -> Vector3:
	return (-prey.global_basis.z * Vector3(1, 0, 1)).normalized()


func _strike(unit: Unit) -> void:
	doing = Doing.STRIKING
	unit.stance = Unit.Stance.AGGRESSIVE
	unit.issue_order(UnitOrder.attack(prey_id))
	Audio.play_at(&"shriek", unit.global_position, 2.0)


func _leave(unit: Unit) -> void:
	doing = Doing.LEAVING
	unit.stance = Unit.Stance.HOLD
	var prey := _game.entities.get_unit(prey_id)
	var away := ((unit.global_position - prey.global_position) * Vector3(1, 0, 1)).normalized() if prey else Vector3.FORWARD
	unit.issue_order(UnitOrder.move(_game.navigation.closest_point(unit.global_position + away * STARTS)))


func _scream() -> void:
	for unit in _game.night_raids.creatures_out():
		if unit.data != banshee or unit.health.is_dead() or _screams.get(unit.entity_id, 0.0) > _game.time_played:
			continue
		var heard := _game.combat.units_near(unit.global_position, SCREAM_REACH).filter(func(u: Unit) -> bool:
			return u.owner_id != _game.neutral and not u.data.is_machine() and not u.health.is_dead())
		if heard.is_empty():
			continue
		_screams[unit.entity_id] = _game.time_played + SCREAM_EVERY
		Audio.play_at(&"shriek", unit.global_position, 4.0)
		for other: Unit in heard:
			other.nerve.shake(DREAD)
			other.health.take_damage(minf(SCREAM_HARM, other.health.current * 0.5), unit.entity_id)
			if other.led():
				_game.characters.tire(other.owner_id, BREATH)


func _is_seen_by_anyone(at: Vector3) -> bool:
	return range(_game.player_count).any(func(id: int) -> bool: return _game.fog.enabled and _game.fog.can_see(id, at))


## On firm ground about so far away, in the woods if there are any, and where nobody sees it.
func _place_near(from: Vector3, far: float, turn: float) -> Variant:
	var fallback: Variant = null
	for attempt in 24:
		var at := from + Vector3.BACK.rotated(Vector3.UP, turn + _random.randf() * TAU) * _random.randf_range(far * 0.8, far * 1.2)
		if not _game.terrain.bounds().grow(-6.0).has_point(Vector2(at.x, at.z)):
			continue
		at = _game.navigation.closest_point(at)
		if at.distance_to(from) < far * 0.6 or not _game.water.is_same_land(from, at) or _is_seen_by_anyone(at):
			continue
		fallback = at
		if is_in_woods(at):
			return at
	return fallback
