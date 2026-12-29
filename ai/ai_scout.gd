class_name AiScout
extends RefCounted
## Sends one unit around the map, nearest unexplored ground first, then wherever
## hasn't been looked at for the longest time.

const ROUTES_COMPARED := 3
## Wait this long before replacing a lost scout.
const REPLACE_TIME := 45.0

var _ai: AiPlayer
var _unit_id := 0
var _replace_at := 0.0
var _goal := Vector3.INF
## When each patrol point was last in view; -1 for never.
var _last_seen: Dictionary[Vector3, float] = {}
## Distance between patrol points. Wider on large maps, or it would never get around.
var _step := 16


func _init(ai: AiPlayer) -> void:
	_ai = ai


## Not when created, because the map may not exist yet.
func _lay_out_points() -> void:
	var size := _ai.game.terrain.size
	_step = clampi(size / 20, 16, 40)
	var edge := (size - _step) / 2
	for z in range(-edge, edge + 1, _step):
		for x in range(-edge, edge + 1, _step):
			if _ai.game.terrain.height_at(x, z) > Terrain.WADING_LEVEL:
				_last_seen[Vector3(x, 0, z)] = -1.0


func is_scout(unit: Unit) -> bool:
	return unit.entity_id == _unit_id


func think(soldiers: Array[Unit]) -> void:
	if _last_seen.is_empty():
		_lay_out_points()
	for point in _last_seen:
		if _ai.game.fog.can_see(_ai.player_id, point):
			_last_seen[point] = _ai.time
	var unit := _ai.game.entities.get_unit(_unit_id)
	if unit == null:
		if _unit_id != 0:
			_unit_id = 0
			_replace_at = _ai.time + REPLACE_TIME
		if _ai.time < _replace_at or soldiers.is_empty():
			return
		unit = _choose(soldiers)
		_unit_id = unit.entity_id
		_goal = Vector3.INF
	if _last_seen.has(_goal) and unit.is_idle():
		_last_seen[_goal] = _ai.time # As close as it can be reached.
	if _last_seen.get(_goal, _ai.time) == _ai.time:
		_goal = next_point(unit.global_position)
		_ai.submit(MoveCommand.new(_ai.player_id, PackedInt32Array([_unit_id]), _goal))


func save_state() -> Dictionary:
	return {unit = _unit_id, replace_at = _replace_at, goal = _goal, last_seen = _last_seen}


func load_state(state: Dictionary) -> void:
	_unit_id = state.unit
	_replace_at = state.replace_at
	_goal = state.goal
	if state.last_seen:
		_lay_out_points() # For the step between them.
		_last_seen.assign(state.last_seen)


## Where to look next from [param from]. If it can go [param overseas], that is another
## land, unless it is on one already that isn't all known.
func next_point(from: Vector3, overseas := false) -> Vector3:
	var home := _ai.home().global_position
	var scores: Dictionary[Vector3, float] = {}
	var water := _ai.game.water
	var abroad := Vector3.INF
	var known := true
	for point in _last_seen:
		if water.is_same_land(point, from):
			scores[point] = _score(point, from, home)
			known = known and _last_seen[point] >= 0.0
		elif overseas and (abroad == Vector3.INF or _score(point, from, home) < _score(abroad, from, home)):
			abroad = point
	if abroad != Vector3.INF and _last_seen[abroad] < 0.0 and (known or water.is_same_land(from, home)):
		return abroad
	# The ranking ignores cliffs and rivers, so measure the way to the most promising ones.
	var best := Vector3.ZERO
	var best_length := INF
	var compared := 0
	while compared < ROUTES_COMPARED and not scores.is_empty():
		var point: Vector3 = scores.find_key(scores.values().min())
		scores.erase(point)
		if compared > 0 and _last_seen[point] >= 0.0 and _last_seen[best] < 0.0:
			break # Unexplored ground first.
		if AiPlayer.flat_distance(from, point) >= best_length:
			break # Even a straight line is no shorter.
		var length := _walking_distance(from, point)
		if length == INF:
			_last_seen.erase(point) # On a cliff; never consider it again.
			continue
		if length < best_length:
			best = point
			best_length = length
		compared += 1
	return best


## Lower is better: close to the scout, but working outwards from home. Then whatever
## hasn't been seen for longest.
func _score(point: Vector3, from: Vector3, home: Vector3) -> float:
	var score := AiPlayer.flat_distance(point, from) + AiPlayer.flat_distance(point, home) * 0.5
	if _last_seen[point] >= 0.0:
		score += 1000.0 + _last_seen[point] * 10.0
	return score


## INF if one can't get close enough to see it.
func _walking_distance(from: Vector3, point: Vector3) -> float:
	var navigation := _ai.game.navigation
	var path := navigation.find_path(navigation.closest_point(from), point, _ai.player_id)
	if path.is_empty() or AiPlayer.flat_distance(path[-1], point) > _step * 0.5:
		return INF
	var length := 0.0
	for i in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	return length


## The fastest one.
func _choose(soldiers: Array[Unit]) -> Unit:
	var best := soldiers[0]
	for unit in soldiers:
		if unit.data.speed > best.data.speed:
			best = unit
	return best
