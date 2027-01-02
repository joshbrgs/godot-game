class_name MatchTest
extends Node
## Base for test suites. Every method starting with "test_" gets a fresh sandbox match.

const SANDBOX := preload("res://maps/sandbox.tscn")
const SKIRMISH := preload("res://maps/skirmish.tscn")

var game: Match
var controller: PlayerController
var failures := 0
## Which map each test starts on.
var map: PackedScene = SANDBOX


## Whether everyone has a keep from the start.
var settled := true


func start_match() -> void:
	MatchSettings.current.peace = MatchSettings.Peace.NONE # Most of them are about what happens after it.
	MatchSettings.current.sieges = MatchSettings.Sieging.SHORT
	game = map.instantiate()
	add_child(game)
	controller = game.get_node("PlayerController")
	await _navmesh_settled()


func end_match() -> void:
	game.queue_free()
	await get_tree().process_frame


func _check(condition: bool, what: String) -> void:
	if not condition:
		failures += 1
		printerr("  failed: ", what)


## Whether that unit is still in the fight: alive, and not running away; see [Nerve].
func _fighting(id: int) -> bool:
	var unit := game.entities.get_unit(id)
	return unit != null and not unit.nerve.routing and not unit.nerve.fled


func _ids(type_id: StringName) -> PackedInt32Array:
	var ids := PackedInt32Array()
	for unit in game.entities.all_units():
		if unit.owner_id == 0 and unit.data.id == type_id:
			ids.append(unit.entity_id)
	return ids


## Player 0's most recently placed building.
func _newest_building() -> Building:
	var newest: Building = null
	for building in game.entities.all_buildings():
		if building.owner_id == 0 and (newest == null or building.entity_id > newest.entity_id):
			newest = building
	return newest


func _path_crosses(building: Building) -> bool:
	return _path_crosses_area(building.footprint)


## Whether the route from north to south of the origin runs through [param area].
func _path_crosses_area(area: Rect2) -> bool:
	var path := NavigationServer3D.map_get_path(
			game.navigation.map, Vector3(0, 0, -9), Vector3(0, 0, 9), true)
	for i in path.size() - 1:
		for step in 21:
			var at := path[i].lerp(path[i + 1], step / 20.0)
			if area.has_point(Vector2(at.x, at.z)):
				return true
	return false


func _all_idle(ids: PackedInt32Array) -> bool:
	for id in ids:
		if not game.entities.get_unit(id).is_idle():
			return false
	return true


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _until(condition: Callable, game_seconds: float) -> void:
	await _ticks(1)
	for i in int(game_seconds * 30):
		if condition.call():
			return
		await get_tree().physics_frame


func _navmesh_settled() -> void:
	await _ticks(2)
	while game.navigation.is_busy():
		await get_tree().physics_frame
	# The server applies region changes asynchronously: wait until it goes quiet. That takes
	# real time, during which a fast simulation would run far ahead, so the match is paused.
	get_tree().paused = true
	var map := game.navigation.map
	var iteration := -1
	var quiet_since := Time.get_ticks_msec()
	while Time.get_ticks_msec() - quiet_since < 250:
		if NavigationServer3D.map_get_iteration_id(map) != iteration:
			iteration = NavigationServer3D.map_get_iteration_id(map)
			quiet_since = Time.get_ticks_msec()
		await get_tree().physics_frame
	get_tree().paused = false


## Removes everything, for tests that set up their own fight.
func _clear() -> void:
	for unit in game.entities.all_units():
		game.entities.remove(unit.entity_id)
	for building in game.entities.all_buildings():
		game.entities.remove(building.entity_id)
	# They are gone at the end of the tick; until then they could still shoot at newcomers.
	await _ticks(2)


## An empty map looks like the end of the match, at which an AI stops. So here it has none.
func _clear_for_ai() -> void:
	game.victory.set_physics_process(false)
	await _clear()


## Room for ten more units, without waiting for people to move in.
func _add_homes() -> void:
	for at: Vector3 in [Vector3(-12, 0, 22), Vector3(-12, 0, 28)]:
		game._place_finished(&"house", 0, at)
		_newest_building().residents = 5.0
