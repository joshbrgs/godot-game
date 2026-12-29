class_name Fiend
extends Node
## The ancient vampire, once somebody has let it out. When it is losing at night it turns into mist and is gone. From
## then on it sleeps in a lair by day and hunts in villages by night. Every night leaves tracks, which narrow down
## where the lair is. Silver or the sun keep it from slipping away, and so does its own lair.

const INTERVAL := 15
## Below this share of its health it leaves, if it can.
const SLIPS_AT := 0.4
## How far away it hides, in metres.
const NEAREST := 55.0
const FURTHEST := 120.0
## Hours after dusk at which it goes out.
const SETS_OUT := 1.0
## How exact the tracks are after each night, in metres.
const TRACKS: PackedFloat32Array = [60.0, 36.0, 20.0, 10.0]
## How strong it is when surprised in its sleep.
const ASLEEP := 0.6
## It takes a villager this often when it is next to a home, in seconds.
const THIRST := 6.0
const HEARTH := 5.0
const REWARD := 700.0

## The unit, or 0 if there is none.
var unit_id := 0
## Whom it hunts first: those who woke it.
var prey := -1
var lair := Vector3.INF
## Whether it has got away, rather than still being at the dig.
var is_loose := false
## Silvered: it can't slip away.
var is_held := false
var nights := 0
## The middle of the circle that the tracks point to.
var tracks := Vector3.ZERO

var _is_out := false
var _thirst := 0.0
var _game: Match
var _digs: DigSystem


func setup(game: Match, digs: DigSystem) -> void:
	_game = game
	_digs = digs
	game.entities.unit_lost.connect(_on_lost)


## Whether it is that one, and has left the dig.
func is_away(id: int) -> bool:
	return is_loose and id == unit_id


## How wide the circle on the map is. Zero if nobody knows anything yet.
func tracked_within() -> float:
	return TRACKS[mini(nights, TRACKS.size()) - 1] if is_loose and nights > 0 and _unit() else 0.0


## Call when it comes out of its coffin.
func rise(unit: Unit, woken_by: int, held: bool) -> void:
	if _unit(): # One at a time is plenty: the older one leaves the country.
		_game.entities.remove(unit_id)
	unit_id = unit.entity_id
	prey = woken_by
	is_loose = false
	is_held = held
	nights = 0
	_is_out = false


## Off into the dark, with so much of its health.
func escape(from: Vector3, woken_by: int, health: float) -> void:
	var at: Variant = _find_lair(from)
	var old := _unit()
	if at == null:
		return
	if old:
		unit_id = 0
		_game.entities.remove(old.entity_id)
	var unit := _game.entities.spawn_unit(_digs.vampire, _game.neutral, at)
	unit.health.restore(unit.health.maximum * health)
	unit.stance = Unit.Stance.HOLD
	unit_id = unit.entity_id
	prey = woken_by
	lair = at
	is_loose = true
	is_held = false
	nights = 0
	_is_out = false
	var off := Vector3.BACK.rotated(Vector3.UP, randf() * TAU) * randf_range(0.2, 0.7)
	tracks = off
	for player_id in _game.player_count:
		EventBus.notice.emit(player_id, "An ancient vampire is loose. Lock your doors at night")


func save_state() -> Dictionary:
	return {unit_id = unit_id, prey = prey, lair = lair, is_loose = is_loose, is_held = is_held, nights = nights, tracks = tracks, out = _is_out}


func load_state(state: Dictionary) -> void:
	unit_id = state.unit_id
	prey = state.prey
	lair = state.lair
	is_loose = state.is_loose
	is_held = state.is_held
	nights = state.nights
	tracks = state.tracks
	_is_out = state.out


## The middle of what [method tracked_within] is around.
func tracked_to() -> Vector3:
	return lair + tracks * tracked_within()


func _unit() -> Unit:
	return _game.entities.get_unit(unit_id) if unit_id else null


func _physics_process(delta: float) -> void:
	if unit_id == 0 or Engine.get_physics_frames() % INTERVAL != 0:
		return
	var unit := _unit()
	if unit == null:
		return
	var night := _game.day_night.is_night()
	var at_home := is_loose and not _is_out
	if night and not is_held and not at_home and unit.health.fraction() < SLIPS_AT:
		EventBus.notice.emit(prey, "It turns into mist, and is gone")
		if is_loose:
			_go_home(unit)
		else:
			escape(unit.global_position, prey, 1.0)
		return
	if not is_loose:
		return
	if _is_out:
		if not night:
			_go_home(unit)
			_leave_tracks()
		else:
			_hunt(unit, delta * INTERVAL)
	elif night and fposmod(_game.day_night.hour() - DayNight.DUSK, 24.0) >= SETS_OUT and unit.health.fraction() >= ASLEEP - 0.01:
		_is_out = true
		unit.health.restore(unit.health.maximum)
		unit.stance = Unit.Stance.AGGRESSIVE
		_game.entities.set_asleep(unit, false)
		_hunt(unit, 0.0)


func _hunt(unit: Unit, seconds: float) -> void:
	var home: Building = null
	var best := INF
	for building in _game.entities.all_buildings():
		if building.owner_id == _game.neutral or building.data.villagers == 0 or not building.is_complete():
			continue
		# Those who woke it first, and wherever there is somebody left.
		var worth := building.distance_to(unit.global_position) + (0.0 if building.owner_id == prey else 400.0) + (0.0 if building.villagers() > 0 else 200.0)
		if worth < best:
			best = worth
			home = building
	if home == null:
		return
	if home.distance_to(unit.global_position) < HEARTH and home.villagers() > 0:
		_thirst += seconds
		if _thirst >= THIRST:
			_thirst = 0.0
			home.residents = maxf(home.residents - 1.0, 0.0)
			home.last_hurt = _game.time_played
			unit.health.heal(unit.health.maximum * 0.1)
	if unit.is_idle():
		unit.issue_order(UnitOrder.attack_move(home.approach_point(unit.global_position, unit.data.radius + 0.5)))


## Nobody sees how it gets there.
func _go_home(unit: Unit) -> void:
	_is_out = false
	unit.clear_orders()
	unit.stance = Unit.Stance.HOLD
	unit.global_position = lair
	unit.reset_physics_interpolation()
	unit.health.restore(unit.health.maximum * ASLEEP)


func _leave_tracks() -> void:
	nights += 1
	for player_id in _game.player_count:
		EventBus.notice.emit(player_id, "The vampire hunted last night. Tracks lead to somewhere within the red circle on your map" if nights == 1
				else "More tracks: the circle around the vampire's lair is smaller now")


func _on_lost(unit: Unit) -> void:
	if unit.entity_id != unit_id:
		return
	unit_id = 0
	is_loose = false
	var killer := _game.entities.get_unit(unit.last_attacker)
	if killer and killer.owner_id != _game.neutral:
		_game.economy.account(killer.owner_id).gold += REWARD
		EventBus.notice.emit(killer.owner_id, "The ancient vampire is dust. It had %d gold, from people who no longer need it" % REWARD)
	for player_id in _game.player_count:
		if killer == null or player_id != killer.owner_id:
			EventBus.notice.emit(player_id, "The ancient vampire is dead")


## False for ledges high up on a mountain, where it could neither come down nor be found.
func _can_hunt(at: Vector3) -> bool:
	var homes := _game.entities.all_buildings().filter(func(b: Building) -> bool:
		return b.owner_id == prey and b.is_complete() and (b.data.is_base or b.data.villagers > 0))
	for home: Building in homes.slice(0, 3):
		var door := home.approach_point(at, 1.0)
		var path := _game.navigation.find_path(at, door, _game.neutral)
		if not path.is_empty() and path[-1].distance_to(door) < 3.0:
			return true
	return homes.is_empty()


## Out of everyone's sight, and within reach. Rather in the woods.
func _find_lair(from: Vector3) -> Variant:
	var fallback: Variant = null
	for attempt in 60:
		var at := from + Vector3.BACK.rotated(Vector3.UP, randf() * TAU) * randf_range(NEAREST, FURTHEST)
		if not _game.terrain.bounds().grow(-6.0).has_point(Vector2(at.x, at.z)):
			at = at.clamp(Vector3(-1, 0, -1) * (_game.terrain.size / 2.0 - 8.0), Vector3(1, 0, 1) * (_game.terrain.size / 2.0 - 8.0))
		at = _game.navigation.closest_point(at)
		if at.distance_to(from) < NEAREST / 2.0 or not _game.water.is_same_land(from, at):
			continue
		fallback = at
		var seen := range(_game.player_count).any(func(id: int) -> bool: return _game.fog.enabled and _game.fog.can_see(id, at))
		if not seen and _game.placement.buildings_around(at, 24.0).is_empty() and _can_hunt(at):
			return at
	return fallback
