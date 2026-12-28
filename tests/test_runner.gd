extends Node
## Headless tests that run the real sandbox map:
##   godot --headless --fixed-fps 30 --path . res://tests/test_runner.tscn [-- test_name ...]
## --fixed-fps runs the simulation as fast as the CPU allows. Every method starting
## with "test_" gets a fresh match. Exit code is the failure count.

const SANDBOX := preload("res://maps/sandbox.tscn")

var game: Match
var controller: PlayerController
var _failures := 0


func _ready() -> void:
	var only := OS.get_cmdline_user_args()
	for method in get_method_list():
		var test_name: String = method.name
		if not test_name.begins_with("test_") or (only and test_name not in only):
			continue
		game = SANDBOX.instantiate()
		add_child(game)
		controller = game.get_node("PlayerController")
		await _navmesh_settled()
		var before := _failures
		await call(test_name)
		print("%s %s" % ["PASS" if _failures == before else "FAIL", test_name])
		game.queue_free()
		await get_tree().process_frame
	print("%d failure(s)" % _failures)
	get_tree().quit(_failures)


func test_group_move_reaches_formation() -> void:
	var ids := _ids(&"soldier")
	var target := Vector3(12, 0, 4)
	game.commands.submit(MoveCommand.new(0, ids, target))
	await _until(func() -> bool: return _all_idle(ids), 15.0)
	for id in ids:
		_check(_flat_distance(game.entities.get_unit(id).global_position, target) < 6.0, "unit %d near target" % id)
	for a in ids:
		for b in ids:
			if a < b:
				_check(_flat_distance(game.entities.get_unit(a).global_position,
						game.entities.get_unit(b).global_position) > 0.7, "units %d/%d not stacked" % [a, b])


## The chunked navmesh must connect exactly what one big navmesh would connect.
func test_chunk_seams_connect() -> void:
	var chunked := game.navigation.map
	var area := game.terrain.bounds().grow(NavigationSystem.BORDER)
	var mesh := game.navigation.create_mesh(area)
	NavigationServer3D.bake_from_source_geometry_data(mesh, game.navigation.create_source(area))
	var whole := NavigationServer3D.map_create()
	var region := NavigationServer3D.region_create()
	NavigationServer3D.region_set_map(region, whole)
	NavigationServer3D.region_set_navigation_mesh(region, mesh)
	NavigationServer3D.map_set_active(whole, true)
	while NavigationServer3D.map_get_iteration_id(whole) == 0:
		await get_tree().physics_frame
	await _navmesh_settled()

	var reachable := 0
	var total := 0
	for z in range(-60, 61, 6):
		for x in range(-60, 61, 6):
			var goal := Vector3(x, game.terrain.height_at(x, z), z)
			# Skip spots on or beside steep ground, where the two may round differently.
			if NavigationServer3D.map_get_closest_point(whole, goal).distance_to(goal) > 0.4:
				continue
			total += 1
			var expected := _can_reach(whole, goal)
			reachable += int(expected)
			_check(_can_reach(chunked, goal) == expected, "%s reachable: expected %s" % [goal, expected])
	print("  %d of %d sampled spots reachable" % [reachable, total])
	_check(reachable > total / 2, "most of the map is reachable")
	NavigationServer3D.free_rid(region)
	NavigationServer3D.free_rid(whole)


func _can_reach(map: RID, goal: Vector3) -> bool:
	var path := NavigationServer3D.map_get_path(map, Vector3(1, 0, 1), goal, true)
	return path.size() > 0 and path[-1].distance_to(goal) < 1.0


func test_builder_constructs_and_paths_reroute() -> void:
	var worker := _ids(&"worker").slice(0, 1)
	var data := game.get_building_data(&"keep")
	var cell := Vector2i(-2, -3)
	game.commands.submit(BuildCommand.new(0, worker, data.id, cell))
	await _ticks(2)
	var building := _first_building()
	_check(building != null, "site placed")
	_check(not building.is_started(), "site waits for the builder")
	_check(_path_crosses(building), "unstarted site does not block movement")
	await _until(building.is_started, 10.0)
	await _navmesh_settled()
	_check(not _path_crosses(building), "path avoids started building")
	await _until(building.is_complete, 30.0)
	_check(building.is_complete(), "building completes")
	await _ticks(2)
	_check(_all_idle(worker), "builder idles afterwards")
	game.commands.submit(DemolishCommand.new(0, building.entity_id))
	await _ticks(2)
	await _navmesh_settled()
	_check(_path_crosses_area(Rect2(-4, -6, 8, 8)), "path is open again after demolition")
	_check(game.placement.check(data, cell, 0, 0) == PlacementSystem.Result.OK, "cells are free again")


func test_units_under_new_building_walk_out() -> void:
	var soldiers := _ids(&"soldier")
	var spot := game.entities.get_unit(soldiers[3]).global_position
	var data := game.get_building_data(&"keep")
	var cells := game.placement.cells_at(data, spot, 0)
	game.commands.submit(BuildCommand.new(0, _ids(&"worker"), data.id, cells.position))
	await _ticks(2)
	var building := _first_building()
	_check(building != null, "can build over own units")
	await _until(building.is_complete, 40.0)
	_check(building.is_complete(), "completed")
	# Unthrottled, construction can finish before the background bake does.
	await _navmesh_settled()
	await _ticks(90)
	for unit in game.entities.all_units():
		_check(building.distance_to(unit.global_position) > 0.0, "unit %d is outside" % unit.entity_id)


func test_moving_unit_reroutes_when_blocked() -> void:
	var id := _ids(&"soldier").slice(0, 1)
	var unit := game.entities.get_unit(id[0])
	game.commands.submit(MoveCommand.new(0, id, Vector3(0, 0, -10)))
	await _ticks(10)
	var building := game.entities.spawn_building(game.get_building_data(&"keep"), 0, Vector2i(-2, -2), 0)
	building.add_work(1.0)
	# Real-time pace, so that the background navmesh update keeps up with game time.
	for i in 12:
		OS.delay_msec(33)
		await get_tree().physics_frame
	await _until(unit.is_idle, 15.0)
	_check(_flat_distance(unit.global_position, Vector3(0, 0, -10)) < 1.5, "arrived around the building")


## Every test before this one leaves a finished match behind; this makes it explicit.
func test_navigation_updates_after_restart() -> void:
	for restart in 3:
		remove_child(game)
		game.free()
		game = SANDBOX.instantiate()
		add_child(game)
		controller = game.get_node("PlayerController")
		await _ticks(restart) # Vary the overlap with the old match's teardown.
		var building := game.entities.spawn_building(game.get_building_data(&"keep"), 0, Vector2i(-2, -2), 0)
		building.add_work(1.0)
		await _navmesh_settled()
		_check(not _path_crosses(building), "restart %d: path avoids the building" % restart)


func test_placement_rules() -> void:
	var tower := game.get_building_data(&"watchtower")
	var keep := game.get_building_data(&"keep")
	_check(game.placement.check(tower, Vector2i(0, 0), 0, 0) == PlacementSystem.Result.OK, "open ground")
	_check(game.placement.check(tower, Vector2i(32, 0), 0, 0) == PlacementSystem.Result.OUT_OF_BOUNDS, "past the edge")
	_check(game.placement.check(tower, Vector2i(31, 0), 0, 0) != PlacementSystem.Result.OUT_OF_BOUNDS, "last cell")
	game.entities.spawn_building(tower, 0, Vector2i(0, 0), 0)
	_check(game.placement.check(keep, Vector2i(-3, -3), 0, 0) == PlacementSystem.Result.OCCUPIED, "overlap")
	_check(game.placement.check(keep, Vector2i(-4, -4), 0, 0) == PlacementSystem.Result.OK, "touching is fine")
	var enemy := game.placement.cells_at(keep, Vector3(0, 0, -14), 0).position
	_check(game.placement.check(keep, enemy, 0, 0) == PlacementSystem.Result.ENEMY_UNITS, "enemy in the way")
	_check(game.placement.check(keep, enemy, 0, 1) == PlacementSystem.Result.OK, "own units are not in the way")
	var steep := 0
	for y in range(-32, 28, 2):
		for x in range(-32, 28, 2):
			if game.placement.check(keep, Vector2i(x, y), 0, 0) == PlacementSystem.Result.TOO_STEEP:
				steep += 1
	_check(steep > 5 and steep < 700, "some but not all ground is too steep (%d)" % steep)


func test_commands_cannot_touch_other_players() -> void:
	var enemy := -1
	for unit in game.entities.all_units():
		if unit.owner_id == 1:
			enemy = unit.entity_id
	game.commands.submit(MoveCommand.new(0, PackedInt32Array([enemy]), Vector3.ZERO))
	await _ticks(3)
	_check(game.entities.get_unit(enemy).is_idle(), "enemy unit ignores our order")
	var building := game.entities.spawn_building(game.get_building_data(&"watchtower"), 1, Vector2i.ZERO, 0)
	game.commands.submit(DemolishCommand.new(0, building.entity_id))
	await _ticks(3)
	_check(game.entities.get_building(building.entity_id) != null, "enemy building stands")


func test_queued_orders_run_in_sequence() -> void:
	var id := _ids(&"soldier").slice(0, 1)
	var unit := game.entities.get_unit(id[0])
	game.commands.submit(MoveCommand.new(0, id, Vector3(-10, 0, 5)))
	game.commands.submit(MoveCommand.new(0, id, Vector3(-10, 0, -5), true))
	await _until(func() -> bool: return _flat_distance(unit.global_position, Vector3(-10, 0, 5)) < 1.0, 10.0)
	_check(not unit.is_idle(), "continues after the first order")
	await _until(unit.is_idle, 10.0)
	_check(_flat_distance(unit.global_position, Vector3(-10, 0, -5)) < 1.0, "ends at the second")


func test_selection_forgets_removed_entities() -> void:
	var id := _ids(&"soldier")[0]
	var item := game.entities.get_unit(id).selectable
	controller.selection.replace([item])
	controller.selection.store_group(1)
	game.entities.remove(id)
	await _ticks(2)
	_check(controller.selection.items().is_empty(), "selection cleared")
	controller.selection.recall_group(1)
	_check(controller.selection.items().is_empty(), "control group cleared")


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures += 1
		printerr("  failed: ", what)


func _ids(type_id: StringName) -> PackedInt32Array:
	var ids := PackedInt32Array()
	for unit in game.entities.all_units():
		if unit.owner_id == 0 and unit.data.id == type_id:
			ids.append(unit.entity_id)
	return ids


func _first_building() -> Building:
	for child in game.entities.get_children():
		if child is Building:
			return child
	return null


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
	# The server applies region changes asynchronously: wait until it goes quiet.
	var map := game.navigation.map
	var iteration := -1
	var quiet_since := Time.get_ticks_msec()
	while Time.get_ticks_msec() - quiet_since < 60:
		if NavigationServer3D.map_get_iteration_id(map) != iteration:
			iteration = NavigationServer3D.map_get_iteration_id(map)
			quiet_since = Time.get_ticks_msec()
		await get_tree().physics_frame
