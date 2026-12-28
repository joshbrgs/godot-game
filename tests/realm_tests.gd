extends MatchTest
## Generated maps, water, and pathfinding across long distances.


func start_match() -> void:
	pass # Every test makes its own.


func end_match() -> void:
	if is_instance_valid(game):
		await super()


func test_maps_are_fair_and_connected() -> void:
	# Size, opponents, seed.
	for setup: Vector3i in [Vector3i(256, 1, 1), Vector3i(256, 2, 2), Vector3i(512, 3, 3), Vector3i(768, 3, 3), Vector3i(512, 5, 4)]:
		await _start_realm(setup.x, setup.y, setup.z)
		var plan := game.plan
		_check(plan.starts.size() == setup.y + 1, "a start for everyone")
		var from := _beside(plan.starts[0])
		var goals: Array[Vector3] = []
		goals.assign(Array(plan.starts).map(_beside) + Array(plan.gold) + Array(plan.ley) + Array(plan.fords))
		for goal in goals:
			var path := game.navigation.find_path(from, goal)
			_check(path.size() > 0 and _flat_distance(path[-1], goal) < 2.0, "%s: %s can be reached" % [setup, goal])
		for start in plan.starts:
			var veins := Array(plan.gold).filter(func(v: Vector3) -> bool: return _flat_distance(v, start) < Match.HOME_RADIUS)
			var lines := Array(plan.ley).filter(func(v: Vector3) -> bool: return _flat_distance(v, start) < Match.HOME_RADIUS)
			_check(veins.size() == 2 and lines.size() == 1, "%s: equal resources at home" % setup)
		var market := game.get_building_data(&"market")
		for site in game.economy.sites():
			game.fog.explore(0, site.position, 10.0)
		game.fog.update_all()
		for site in game.economy.sites():
			var cell := game.placement.cells_at(market, site.position, 0).position
			_check(game.placement.check(market, cell, 0, 0) in [PlacementSystem.Result.OK, PlacementSystem.Result.TOO_FAR], "%s: room on %s" % [setup, site.position])
		await super.end_match()


func test_same_seed_same_map() -> void:
	var first := MapPlan.new(256, 2, 9)
	var second := MapPlan.new(256, 2, 9)
	_check(first.heights == second.heights and first.gold == second.gold, "identical")
	_check(MapPlan.new(256, 2, 10).heights != first.heights, "another seed differs")


func test_rivers_are_crossed_at_fords() -> void:
	await _start_realm(256, 1, 1)
	var path := game.navigation.find_path(_beside(game.plan.starts[0]), _beside(game.plan.starts[1]))
	var wet := 0
	for i in range(1, path.size()):
		for step in 20:
			var at := path[i - 1].lerp(path[i], step / 20.0)
			_check(game.terrain.height_at(at.x, at.z) > Terrain.WADING_LEVEL - 0.1, "never through deep water")
			wet += int(game.terrain.is_water(at.x, at.z))
	_check(wet > 0, "but through a ford")
	var lake := Vector3.ZERO
	game.fog.explore(0, lake, 10.0)
	game.fog.update_all()
	var market := game.get_building_data(&"market")
	_check(game.placement.check(market, Vector2i(-1, -1), 0, 0) == PlacementSystem.Result.WATER, "no building on water")


func test_army_crosses_the_map() -> void:
	await _start_realm(256, 1, 1)
	var goal := game.navigation.closest_point(game.plan.fords[0] * 1.15)
	var ids := PackedInt32Array()
	for i in 12:
		ids.append(game.entities.spawn_unit(game.rider, 0, _beside(game.plan.starts[0]) + Vector3(i % 4, 0, i / 4) * 1.5).entity_id)
	game.commands.submit(MoveCommand.new(0, ids, goal))
	var arrived := func(id: int) -> bool: return _flat_distance(game.entities.get_unit(id).global_position, goal) < 9.0
	await _until(func() -> bool: return Array(ids).all(arrived), 60.0)
	_check(Array(ids).all(arrived), "all arrive")


func test_route_changes_only_where_the_map_does() -> void:
	await _start_realm(256, 1, 1)
	var from := _beside(game.plan.starts[0])
	var to := _beside(game.plan.starts[1])
	await _ticks(30) # Until the starting keeps are old news.
	var before := game.navigation.find_path(from, to)
	var middle := before[before.size() / 2]
	var keep := game.get_building_data(&"keep")
	var cells := game.placement.cells_at(keep, middle, 0)
	var building := game.entities.spawn_building(keep, 0, cells.position, 0)
	building.add_work(1.0)
	while game.navigation.is_busy():
		await _ticks(1)
	_check(game.navigation.has_changed_along(before, 0), "noticed along the route")
	_check(not game.navigation.has_changed_along(PackedVector3Array([from, from + Vector3.RIGHT]), 0), "but not at home")
	await _navmesh_settled()
	var after := game.navigation.find_path(from, to)
	for i in range(1, after.size()):
		var hit := false
		for step in 21:
			var at := after[i - 1].lerp(after[i], step / 20.0)
			hit = hit or building.footprint.grow(-0.2).has_point(Vector2(at.x, at.z))
		_check(not hit, "goes around")


func _start_realm(size: int, opponents: int, map_seed: int) -> void:
	var settings := MatchSettings.new()
	settings.size = size
	settings.opponents = opponents
	settings.map_seed = map_seed
	MatchSettings.current = settings
	game = preload("res://maps/realm.tscn").instantiate()
	add_child(game)
	for child in game.get_children():
		if child is AiPlayer:
			child.queue_free()
	await _navmesh_settled()


func _beside(keep: Vector3) -> Vector3:
	return keep + Vector3(0, 0, 8)
