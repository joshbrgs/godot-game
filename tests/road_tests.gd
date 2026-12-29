extends MatchTest
## Building roads, moving on them and finding the way over them.


func test_workers_build_a_road() -> void:
	var data := game.get_building_data(&"road")
	var account := game.economy.account(0)
	account.wood = 100.0
	account.gold = 100.0
	var workers := _ids(&"worker")
	game.commands.submit(BuildWallCommand.new(0, workers, &"road", Vector2i(-3, 5), Vector2i(4, 5)))
	await _ticks(2)
	_check(account.wood == 100.0 - 8 * data.cost.wood, "eight stretches are paid")
	await _until(func() -> bool: return _is_paved(Vector2i(-3, 5), Vector2i(4, 5)), 60.0)
	_check(_is_paved(Vector2i(-3, 5), Vector2i(4, 5)), "all are finished")
	_check(not game.entities.all_buildings().any(func(b: Building) -> bool: return b.data.is_road), "and part of the ground")
	_check(game.placement.check(data, Vector2i(0, 5), 0, 0) == PlacementSystem.Result.ROAD, "nobody paves twice")
	var saved := game.roads.save_state()
	game.roads.remove(Rect2i(-3, 5, 8, 1))
	_check(game.roads.road_in(Vector2i(0, 5)) == RoadSystem.Kind.NONE, "gone")
	game.roads.load_state(saved)
	_check(_is_paved(Vector2i(-3, 5), Vector2i(4, 5)), "and back from a save")


func test_buildings_replace_roads() -> void:
	var data := game.get_building_data(&"wall")
	game.roads.pave(Vector2i(2, 3))
	_check(game.placement.check(data, Vector2i(2, 3), 0, 0) == PlacementSystem.Result.OK, "roads can be built on")
	var wall := game.entities.spawn_building(data, 0, Vector2i(2, 3), 0)
	_check(game.roads.road_in(Vector2i(2, 3)) == RoadSystem.Kind.PAVED, "a plan changes nothing")
	wall.add_work(0.1)
	_check(game.roads.road_in(Vector2i(2, 3)) == RoadSystem.Kind.NONE, "work on it does")


func test_roads_are_quicker() -> void:
	await _clear()
	var beside := await _time_to_walk(Vector3(-20, 0, 7), Vector3(20, 0, 7))
	for x in range(-11, 11):
		game.roads.pave(Vector2i(x, 3))
	var along := await _time_to_walk(Vector3(-20, 0, 7), Vector3(20, 0, 7))
	_check(along < beside * 0.75, "%.1f s on the road, %.1f s without" % [along, beside])


func test_units_take_the_road() -> void:
	await _clear()
	var from := Vector3(-20, 0, 1)
	var to := Vector3(20, 0, 1)
	_check(game.roads.route(from, to).is_empty(), "no roads, no detour")
	for x in range(-11, 11):
		game.roads.pave(Vector2i(x, 3))
	var path := game.navigation.find_path(from, to)
	_check(path.has(Vector3(path[path.size() / 2])) and _passes(path, 7.0), "a short detour to a road pays off")
	_check(game.navigation.find_path(Vector3(0, 0, -9), Vector3(0, 0, 14)).size() < 6, "crossing one is still possible")
	_check(game.roads.route(Vector3(0, 0, -14), Vector3(0, 0, 14)).is_empty(), "but it leads the wrong way")
	game.roads.remove(Rect2i(-1, 3, 3, 1))
	_check(game.roads.route(from, to).is_empty() or not _passes(game.roads.route(from, to), 7.0, 12.0), "a gap cuts it")


## Whether a path runs at that z for a good part of the way.
func _passes(path: PackedVector3Array, z: float, length := 20.0) -> bool:
	var total := 0.0
	for i in range(1, path.size()):
		if absf(path[i].z - z) < 0.6 and absf(path[i - 1].z - z) < 0.6:
			total += _flat_distance(path[i], path[i - 1])
	return total >= length


func _is_paved(from: Vector2i, to: Vector2i) -> bool:
	return PlacementSystem.line(from, to).all(func(cell: Vector2i) -> bool:
		return game.roads.road_in(cell) == RoadSystem.Kind.PAVED)


func _time_to_walk(from: Vector3, to: Vector3) -> float:
	var unit := game.entities.spawn_unit(game.soldier, 0, from)
	await _ticks(5)
	var started := game.time_played
	game.commands.submit(MoveCommand.new(0, PackedInt32Array([unit.entity_id]), to))
	await _ticks(3)
	await _until(func() -> bool: return unit.is_idle(), 40.0)
	_check(_flat_distance(unit.global_position, to) < 1.0, "it arrives")
	var taken := game.time_played - started
	game.entities.remove(unit.entity_id)
	return taken


func test_ai_links_its_keeps() -> void:
	await _clear_for_ai()
	var ai := AiPlayer.new()
	ai.player_id = 1
	game.add_child(ai)
	ai.set_physics_process(false)
	for at: Vector3 in [Vector3(-22, 0, 0), Vector3(22, 0, 0)]:
		game._place_finished(&"keep", 1, at)
	await _ticks(10)
	var stretch := AiRoads.new(ai, AiPlacer.new(ai)).next_stretch()
	_check(stretch.size() >= 2, "it finds something to pave")
	for cell in stretch:
		_check(absi(cell.x) < 11, "between the two: %s" % cell)
	for cell in stretch:
		game.roads.pave(cell)
	var next := AiRoads.new(ai, AiPlacer.new(ai)).next_stretch()
	_check(next != stretch, "and goes on from there")
