class_name AiNavy
extends RefCounted
## Boats: some to fish, some to guard the coast, and on maps of isles those that take the army across.

const FISHERS_PER_SHOAL := 2
const MAX_FISHERS := 4
## How far from home it looks for a place at the water, besides half the way to the edge of the map; and for fish.
const COAST_RADIUS := 60.0
const FISHING_RADIUS := 90.0
## Seconds before trying again when there was no place for a boathouse.
const RETRY := 20.0
const MAX_FERRIES := 3
const MAX_WARSHIPS := 4
## Another warship for each so many minutes.
const MINUTES_PER_WARSHIP := 8.0
## Seconds that a boat waits for more to come aboard.
const BOARDING_TIME := 45.0
const GUARD_RADIUS := 45.0

var _ai: AiPlayer
## When each boat began to take units aboard.
var _boarding: Dictionary[int, float] = {}
## Where each boat is going to land.
var _landing: Dictionary[int, Vector3] = {}
var _place_after := 0.0


func _init(ai: AiPlayer) -> void:
	_ai = ai


func save_state() -> Dictionary:
	return {boarding = _boarding, landing = _landing}


func load_state(state: Dictionary) -> void:
	_boarding.assign(state.get("boarding", {}))
	_landing.assign(state.get("landing", {}))


func boats() -> Array[Unit]:
	return _ai.game.entities.units_of(_ai.player_id).filter(func(u: Unit) -> bool: return u.data.is_boat)


func ferries() -> Array[Unit]:
	return boats().filter(func(u: Unit) -> bool: return u.data.carries > 0)


## Ids of everyone who is on a boat now.
func aboard() -> PackedInt32Array:
	var ids := PackedInt32Array()
	for boat in ferries():
		for state in boat.passengers:
			ids.append(state.id)
	return ids


## Whether a boat could take the army somewhere.
func can_cross() -> bool:
	return not ferries().is_empty()


## What a boathouse should build next, or null.
func wanted(building: Building) -> UnitData:
	var kinds := building.trainable()
	var counts := func(suits: Callable) -> int:
		return boats().filter(func(u: Unit) -> bool: return suits.call(u.data)).size() + building.producer.queue().filter(suits).size()
	var fishers := func(u: UnitData) -> bool: return u.fish_rate > 0.0
	var carriers := func(u: UnitData) -> bool: return u.carries > 0
	var fighters := func(u: UnitData) -> bool: return u.attack != null and u.carries == 0
	var limits: Array[Array] = [
		[fishers, mini(_shoals().size() * FISHERS_PER_SHOAL, MAX_FISHERS)],
		[carriers, MAX_FERRIES if _ai.game.water.is_split() else 0],
		[fighters, mini(int(_ai.time / 60.0 / MINUTES_PER_WARSHIP), MAX_WARSHIPS) if _ai.game.water.is_split() or _saw_boats() else 0],
	]
	if _ai.game.water.is_split() and _ai.time > _ai.attack_time() * 0.7:
		limits.push_front([carriers, 1]) # Before the rest of the fish.
	for limit in limits:
		var kind := kinds.filter(limit[0])
		if kind and counts.call(limit[0]) < limit[1]:
			return kind[0]
	return null


## How much it wants a first boathouse, or zero.
func need_for_boathouse() -> float:
	if not _ai.game.water.exists() or _ai.time < _place_after or _ai.buildings().any(func(b: Building) -> bool: return b.data.is_shore):
		return 0.0
	if _ai.game.faction_of(_ai.player_id) and _ai.game.faction_of(_ai.player_id).by_the_water:
		return 0.76
	return 0.64 if _ai.game.water.is_split() else 0.54


## A cell at the water, on our own land. Null if there is none that we know of.
func find_place(data: BuildingData, avoided: Callable) -> Variant:
	var game := _ai.game
	var home := _ai.home().global_position
	for spot in game.water.coasts_near(home, COAST_RADIUS + game.terrain.size * 0.3, game.water.is_split()):
		if not game.water.is_split() and game.water.shoal_near(spot, FISHING_RADIUS) == WaterSystem.NOWHERE:
			continue
		var inland := ((home - spot) * Vector3(1, 0, 1)).normalized()
		for step: float in [4.0, 6.0, 8.0, 10.0]:
			var at := spot + inland * step
			var cell := game.placement.cells_at(data, at, 0).position
			if avoided.call(at) or _ai.economy.is_dangerous(at) or game.placement.check(data, cell, 0, _ai.player_id) != PlacementSystem.Result.OK:
				continue
			var path := game.navigation.find_path(game.navigation.closest_point(home), at, _ai.player_id)
			if path and AiPlayer.flat_distance(path[-1], at) < 4.0:
				return cell
	_place_after = _ai.time + RETRY
	return null


## Boats that have nothing better to do. [param threat] is an enemy near home, or null.
func think(threat: Variant) -> void:
	var game := _ai.game
	for id: int in _boarding.keys():
		if game.entities.get_unit(id) == null:
			_boarding.erase(id)
			_landing.erase(id)
	var shoals := _shoals()
	var harbour := game.economy.nearest_boathouse(_ai.player_id, _ai.home().global_position)
	var i := 0
	for boat in boats():
		if boat.data.fish_rate > 0.0:
			if boat.is_idle() and shoals and harbour:
				_ai.submit(FishCommand.new(_ai.player_id, PackedInt32Array([boat.entity_id]), shoals[(i / FISHERS_PER_SHOAL) % shoals.size()]))
			i += 1
		elif boat.data.attack and boat.data.carries == 0:
			_guard(boat, threat, harbour)


## Takes [param units] to [param goal] if that is on another land. Call it again and again: false once
## there is nothing left to do, and everyone can walk.
func ferry(units: Array[Unit], goal: Vector3) -> bool:
	var game := _ai.game
	if not game.water.is_split():
		return false
	var waiting := units.filter(func(u: Unit) -> bool: return not game.water.is_same_land(u.global_position, goal))
	var carriers := ferries()
	if carriers.is_empty():
		return not waiting.is_empty()
	var under_way := false
	for boat in carriers:
		var boarding := waiting.filter(func(u: Unit) -> bool: return u.order and u.order.state == &"Board" and u.order.target_id == boat.entity_id)
		for unit: Unit in boarding:
			waiting.erase(unit)
		if boat.passengers:
			under_way = true
			var late: bool = _ai.time > _boarding.get(boat.entity_id, 0.0) + BOARDING_TIME
			if boat.order and boat.order.state == &"Land":
				continue
			if boat.has_room() and boarding and not late:
				continue
			var beach := _beach(boat, goal)
			_landing[boat.entity_id] = beach
			_ai.submit(LandCommand.new(_ai.player_id, PackedInt32Array([boat.entity_id]), beach))
		elif boarding:
			under_way = true
		elif waiting:
			under_way = true
			waiting.sort_custom(func(a: Unit, b: Unit) -> bool:
				return AiPlayer.flat_distance(a.global_position, boat.global_position) < AiPlayer.flat_distance(b.global_position, boat.global_position))
			# Those who stand together, and on the same land.
			var first: Unit = waiting[0]
			var party := waiting.filter(func(u: Unit) -> bool: return game.water.is_same_land(u.global_position, first.global_position)).slice(0, boat.data.carries)
			var ids := PackedInt32Array()
			for unit: Unit in party:
				ids.append(unit.entity_id)
				waiting.erase(unit)
			_boarding[boat.entity_id] = _ai.time
			_ai.submit(BoardCommand.new(_ai.player_id, ids, boat.entity_id))
	return under_way or not waiting.is_empty()


func _guard(boat: Unit, threat: Variant, harbour: Building) -> void:
	var post := harbour.global_position if harbour else boat.global_position
	if threat != null and AiPlayer.flat_distance(threat, boat.global_position) < GUARD_RADIUS * 2.0:
		post = threat
	else:
		# Go along with those who cross.
		for ferry_boat in ferries():
			if ferry_boat.passengers and _landing.has(ferry_boat.entity_id):
				post = _landing[ferry_boat.entity_id]
	if boat.is_idle() and AiPlayer.flat_distance(boat.global_position, post) > 14.0:
		_ai.submit(MoveCommand.new(_ai.player_id, PackedInt32Array([boat.entity_id]), post, false, true))


## Where to go ashore for [param goal]: everyone at the same place, unless that is no longer near it.
func _beach(boat: Unit, goal: Vector3) -> Vector3:
	var game := _ai.game
	var water := game.water.closest(goal, game.water.body_at(boat.global_position))
	var inland := ((goal - water) * Vector3(1, 0, 1)).limit_length(8.0)
	return game.navigation.closest_point(water + inland)


func _shoals() -> Array[Vector3]:
	var game := _ai.game
	var harbour := game.economy.nearest_boathouse(_ai.player_id, _ai.home().global_position)
	var found: Array[Vector3] = []
	if harbour == null:
		return found
	var body := game.water.body_at(game.water.closest(harbour.global_position))
	for shoal in game.water.shoals:
		if (game.water.body_at(shoal) == body and AiPlayer.flat_distance(shoal, harbour.global_position) < FISHING_RADIUS
				and game.fog.is_explored(_ai.player_id, shoal) and not _ai.economy.is_dangerous(shoal)):
			found.append(shoal)
	found.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return AiPlayer.flat_distance(a, harbour.global_position) < AiPlayer.flat_distance(b, harbour.global_position))
	return found


func _saw_boats() -> bool:
	return _ai.intel.remembered_units().any(func(s: AiIntel.UnitSighting) -> bool: return s.data.is_boat)
