class_name NightRaids
extends Node
## Every night, packs of creatures come out of the dark for what players have built, and for
## outlying buildings most of all. They belong to the neutral player. More and worse ones come as nights
## go by. In daylight they turn back; vampires and ghosts burn. Vampires leave those alone who are feared.

enum Danger { NONE, NORMAL, DEADLY }

const INTERVAL := 30
## Hours after dusk at which they set out, one pack at a time.
const PACK_HOURS: PackedFloat32Array = [0.5, 2.0, 3.5, 5.0]
## Strength of a night's packs against one player, in gold: for each night, and for each building.
const PER_NIGHT := 90.0
const PER_BUILDING := 7.0
const MAX_STRENGTH := 3000.0
const MAX_PACK := 900.0
## How far from their target they appear, in metres.
const NEAREST := 45.0
const FURTHEST := 75.0
## Share of its health a creature that can't stand the sun loses per second.
const BURN := 0.12
## Seconds after dawn by which the last are gone, seen or not.
const GONE_AFTER := 90.0


## Which come, [member first_nights] from which night on, and [member often] how likely each is, next to the others.
@export var creatures: Array[UnitData] = []
@export var first_nights: PackedInt32Array = []
@export var often: PackedFloat32Array = []
@export var danger := Danger.NONE

var _game: Match
## Where each creature that is out came from, by unit id.
var _out: Dictionary[int, Vector3] = {}
## Packs already sent this night.
var _sent := 0
var _random := RandomNumberGenerator.new()


func setup(game: Match) -> void:
	_game = game
	_random.randomize()
	game.day_night.night_fell.connect(func() -> void:
		_sent = 0
		if danger != Danger.NONE:
			for player_id in game.player_count:
				EventBus.tell(player_id, "Night falls. Something stirs in the dark.", EventBus.Weight.SMALL, &"night"))
	game.day_night.day_broke.connect(_turn_back)


func creatures_out() -> Array[Unit]:
	var units: Array[Unit] = []
	for id: int in _out.keys():
		var unit := _game.entities.get_unit(id)
		if unit:
			units.append(unit)
		else:
			_out.erase(id)
	return units


## What a whole night's packs against a player amount to, in gold.
func strength_against(player_id: int) -> float:
	if _game.outlaw.is_active_for(player_id):
		return 0.0 # There are enough others after one.
	var built := 0
	for building in _game.entities.all_buildings():
		if building.owner_id == player_id and _is_prey(building):
			built += 1
	if built == 0:
		return 0.0
	var total := PER_NIGHT * _game.day_night.night() + PER_BUILDING * built
	return minf(total * (1.8 if danger == Danger.DEADLY else 1.0), MAX_STRENGTH)


## Sends a pack after one of the player's buildings. Returns its units.
func send_pack(player_id: int, strength: float) -> Array[Unit]:
	var pack: Array[Unit] = []
	var target := _pick_target(player_id)
	var lair: Variant = _find_lair(target) if target else null
	if lair == null:
		return pack
	var choices: Array[UnitData] = []
	var odds := PackedFloat32Array()
	for i in creatures.size():
		if first_nights[i] <= _game.day_night.night() and not _spares(creatures[i], player_id):
			choices.append(creatures[i])
			odds.append(often[i] if i < often.size() else 1.0)
	var left := minf(strength, MAX_PACK)
	while choices and pack.size() < 12:
		var pick := _random.rand_weighted(odds)
		var data := choices[pick]
		if data.cost.total() > left:
			if data.cost.total() > left + 40.0 or pack:
				choices.remove_at(pick)
				odds.remove_at(pick)
				continue
		left -= data.cost.total()
		var beside := Vector3.BACK.rotated(Vector3.UP, 2.4 * pack.size()) * sqrt(pack.size()) * 1.8
		var unit := _game.entities.spawn_unit(data, _game.neutral, _game.navigation.closest_point(lair + beside))
		unit.stance = Unit.Stance.AGGRESSIVE
		_out[unit.entity_id] = lair
		pack.append(unit)
		_hunt(unit, target)
	return pack


## An army of those, from there, after one of the player's buildings. They go back where they came from in the morning. Returns
## them, or nobody if there is no way.
func send_host(host: Array[UnitData], from: Vector3, player_id: int) -> Array[Unit]:
	var sent: Array[Unit] = []
	var target := _pick_target(player_id)
	if target == null:
		return sent
	var goal := target.approach_point(from, 1.0)
	var path := _game.navigation.find_path(from, goal)
	if path.is_empty() or Vector2(path[-1].x - goal.x, path[-1].z - goal.z).length() > 6.0:
		return sent
	for i in host.size():
		var beside := Vector3((i % 4 - 1.5) * 2.4, 0, (i / 4) * 2.6)
		var unit := _game.entities.spawn_unit(host[i], _game.neutral, _game.navigation.closest_point(from + beside))
		unit.stance = Unit.Stance.AGGRESSIVE
		_out[unit.entity_id] = from
		sent.append(unit)
		_hunt(unit, target)
	return sent


func save_state() -> Dictionary:
	return {out = _out, sent = _sent}


func load_state(state: Dictionary) -> void:
	_out.assign(state.out)
	_sent = state.sent


func _physics_process(delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0:
		return
	if not _game.day_night.is_night():
		_send_home(delta * INTERVAL)
		return
	if danger != Danger.NONE and _sent < PACK_HOURS.size():
		var hours := fposmod(_game.day_night.hour() - DayNight.DUSK, 24.0)
		if hours >= PACK_HOURS[_sent]:
			_sent += 1
			for player_id in _game.player_count:
				if player_id == _game.free_folk or _game.wanderer.is_active_for(player_id):
					continue
				var share := strength_against(player_id) / PACK_HOURS.size()
				if share > 0.0:
					send_pack(player_id, maxf(share, 70.0))
	for unit in creatures_out():
		if unit.is_idle():
			var target := _nearest_prey(unit)
			if target:
				_hunt(unit, target)


func _hunt(unit: Unit, target: Building) -> void:
	unit.issue_order(UnitOrder.attack_move(target.approach_point(unit.global_position, unit.data.radius + 0.5)))


## From now on it is one of those who are gone by morning.
func add(unit: Unit, lair: Vector3) -> void:
	_out[unit.entity_id] = lair


## Dawn.
func _turn_back() -> void:
	for unit in creatures_out():
		unit.stance = Unit.Stance.DEFENSIVE
		unit.issue_order(UnitOrder.move(_out[unit.entity_id]))


func _send_home(seconds: float) -> void:
	if _out.is_empty():
		return
	var since_dawn := fposmod(_game.day_night.hour() - DayNight.DAWN, 24.0) / 24.0 * DayNight.DAY_LENGTH
	for unit in creatures_out():
		if unit.data.burns_in_daylight:
			unit.health.take_damage(unit.health.maximum * BURN * seconds, 0)
			if unit.health.is_dead():
				continue
		var seen := range(_game.player_count).any(func(player_id: int) -> bool:
			return _game.fog.can_see(player_id, unit.global_position))
		if not seen or since_dawn > GONE_AFTER:
			_out.erase(unit.entity_id)
			_game.entities.remove(unit.entity_id)


func _is_prey(building: Building) -> bool:
	return building.owner_id != _game.neutral and not building.data.is_line() and not building.data.capturable


## Any of them, but rather one far from the player's keeps.
func _pick_target(player_id: int) -> Building:
	var keeps := _game.placement.keeps_of(player_id)
	var prey := _game.entities.all_buildings().filter(func(b: Building) -> bool:
		return b.owner_id == player_id and _is_prey(b))
	if prey.is_empty():
		return null
	var weights := PackedFloat32Array()
	for building: Building in prey:
		var distance := INF
		for keep in keeps:
			distance = minf(distance, keep.distance_to(building.global_position))
		weights.append(1.0 + minf(distance, 60.0) / 15.0)
	return prey[_random.rand_weighted(weights)]


## One of their own kind.
func _spares(creature: UnitData, player_id: int) -> bool:
	return creature.carries_curse == Curse.Kind.VAMPIRISM and _game.renown.is_feared(player_id)


func _nearest_prey(unit: Unit) -> Building:
	var from := unit.global_position
	var best: Building = null
	for building in _game.entities.all_buildings():
		if _is_prey(building) and not _spares(unit.data, building.owner_id) and (best == null or building.distance_to(from) < best.distance_to(from)):
			best = building
	return best


## A place out of everyone's sight from which the target can be reached, or null.
func _find_lair(target: Building) -> Variant:
	for attempt in 24:
		var away := Vector3.BACK.rotated(Vector3.UP, _random.randf() * TAU) * _random.randf_range(NEAREST, FURTHEST)
		var at := target.global_position + away
		if not _game.terrain.bounds().grow(-6.0).has_point(Vector2(at.x, at.z)):
			continue
		at = _game.navigation.closest_point(at)
		if range(_game.player_count).any(func(player_id: int) -> bool: return _game.fog.enabled and _game.fog.can_see(player_id, at)):
			continue
		var goal := target.approach_point(at, 1.0)
		var path := _game.navigation.find_path(at, goal)
		if path and Vector2(path[-1].x - goal.x, path[-1].z - goal.z).length() < 6.0:
			return at
	return null
