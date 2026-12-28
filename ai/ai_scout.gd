class_name AiScout
extends RefCounted
## Sends one unit around the map, nearest unexplored ground first, then wherever
## hasn't been looked at for the longest time.

const STEP := 16.0
const ROUTES_COMPARED := 6
## Wait this long before replacing a lost scout.
const REPLACE_TIME := 45.0

var _ai: AiPlayer
var _unit_id := 0
var _replace_at := 0.0
var _goal := Vector3.INF
## When each patrol point was last in view; -1 for never.
var _last_seen: Dictionary[Vector3, float] = {}


func _init(ai: AiPlayer) -> void:
	_ai = ai
	var edge := (Terrain.SIZE - int(STEP)) / 2
	for z in range(-edge, edge + 1, int(STEP)):
		for x in range(-edge, edge + 1, int(STEP)):
			_last_seen[Vector3(x, 0, z)] = -1.0


func is_scout(unit: Unit) -> bool:
	return unit.entity_id == _unit_id


func think(soldiers: Array[Unit]) -> void:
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


## Where to look next from [param from].
func next_point(from: Vector3) -> Vector3:
	var points := _last_seen.keys()
	points.sort_custom(func(a: Vector3, b: Vector3) -> bool: return _score(a, from) < _score(b, from))
	# The ranking ignores cliffs, so measure the way to the most promising ones.
	var best := Vector3.ZERO
	var best_length := INF
	var compared := 0
	for point: Vector3 in points:
		var length := _walking_distance(from, point)
		if length == INF:
			_last_seen.erase(point) # On a cliff; never consider it again.
			continue
		if compared > 0 and _last_seen[point] >= 0.0 and _last_seen[best] < 0.0:
			break # Unexplored ground first.
		if length < best_length:
			best = point
			best_length = length
		compared += 1
		if compared == ROUTES_COMPARED:
			break
	return best


## Lower is better: close to the scout, but working outwards from home. Then whatever
## hasn't been seen for longest.
func _score(point: Vector3, from: Vector3) -> float:
	var score := AiPlayer.flat_distance(point, from) + AiPlayer.flat_distance(point, _ai.home().global_position) * 0.5
	if _last_seen[point] >= 0.0:
		score += 1000.0 + _last_seen[point] * 10.0
	return score


## INF if one can't get close enough to see it.
func _walking_distance(from: Vector3, point: Vector3) -> float:
	var navigation := _ai.game.navigation
	var path := NavigationServer3D.map_get_path(navigation.map, navigation.closest_point(from), point, true)
	if path.is_empty() or AiPlayer.flat_distance(path[-1], point) > STEP * 0.5:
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
