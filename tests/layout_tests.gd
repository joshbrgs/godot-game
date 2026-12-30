extends MatchTest
## What the player shapes: rows of houses and gates, turned and moved buildings, and the ground itself. Also what a
## captain does with their own hands, and what happens to them.


func start_match() -> void:
	await super()
	await _clear()
	var account := game.economy.account(0)
	for kind in 4:
		account.add(kind, 3000.0)
	game._place_finished(&"keep", 0, Vector3(0, 0, 22))
	await _navmesh_settled()


func test_homes_next_to_each_other_share_a_roof() -> void:
	var data := game.get_building_data(&"house")
	var homes: Array[Building] = []
	for i in 4:
		homes.append(_finished(&"house", Vector2i(-8 + i * data.size.x, 0)))
	_check(homes.map(func(b: Building) -> int: return b.row_length) == [3, 3, 3, 1], "three at most (%s)" % [homes.map(func(b: Building) -> int: return b.row_length)])
	_check("Longhouse" in homes[0].title(), "and it has a name (%s)" % homes[0].title())
	_check(homes[0].room() > homes[3].room(), "with more room")
	game.entities.remove(homes[1].entity_id)
	await _ticks(2)
	_check(homes[0].row_length == 1 and homes[2].row_length == 2 and "Duplex" in homes[2].title(), "without the middle one, two are left")


func test_buildings_turn_and_move() -> void:
	var worker := _unit(&"worker", 0, Vector3(-16, 0, 6))
	var barracks := _finished(&"barracks", Vector2i(-8, 0))
	barracks.upgrader.finish_tier()
	barracks.health.take_damage(200.0, 0)
	var hurt := barracks.health.fraction()
	var account := game.economy.account(0)
	var wood := account.wood
	game.commands.submit(MoveBuildingCommand.new(0, barracks.entity_id, Vector2i(-8, 0), 2))
	await _ticks(2)
	_check(barracks.turns == 2 and barracks.is_complete() and account.wood >= wood, "turned on the spot for nothing")
	game.commands.submit(MoveBuildingCommand.new(0, barracks.entity_id, Vector2i(-8, 5), 1))
	await _ticks(3)
	var moved := _newest_building()
	_check(moved.cells == Rect2i(-8, 5, 2, 3) and moved.turns == 1 and not moved.is_complete(), "taken down and begun elsewhere (%s)" % moved.cells)
	_check(account.wood < wood - 20.0 and moved.upgrader.tier == 2, "which costs some wood but no upgrade")
	_check(game.placement.building_id_at(Vector3(-15, 0, 1)) == 0, "the old place is free")
	_check(worker.order != null and worker.order.target_id == moved.entity_id, "a worker is called")
	await _until(moved.is_complete, 60.0)
	_check(moved.is_complete() and moved.health.fraction() <= hurt + 0.35, "and puts it up again")
	var keep: Building = game.placement.keeps_of(0)[0]
	var there := keep.cells
	game.commands.submit(MoveBuildingCommand.new(0, moved.entity_id, there.position, 0))
	game.commands.submit(MoveBuildingCommand.new(1, moved.entity_id, Vector2i(-12, 0), 0))
	await _ticks(2)
	_check(game.entities.get_building(moved.entity_id) == moved, "not onto others, and not by others")


func test_a_building_is_lifted_and_put_down() -> void:
	var mill := _finished(&"mill", Vector2i(-8, 0))
	var chosen: Array[Selectable] = [mill.get_node("Selectable")]
	controller.selection.replace(chosen)
	controller.move_building()
	await _until(func() -> bool: return false, 0.2)
	_check(controller.ghost.is_active() and controller.ghost.moves == mill.entity_id, "stays in hand without a worker")
	game.entities.remove(mill.entity_id)
	await _until(func() -> bool: return false, 0.2)
	_check(not controller.ghost.is_active(), "until it is gone")


func test_earth_is_moved_and_saved() -> void:
	var worker := _unit(&"worker", 0, Vector3(-12, 0, 4))
	var cell := Vector2i(-8, 2)
	var before := game.terrain.corner_height(cell + Vector2i.ONE)
	game.commands.submit(BuildWallCommand.new(0, PackedInt32Array([worker.entity_id]), &"earthwork", cell, cell + Vector2i(2, 0), false, 1.5))
	await _ticks(3)
	_check(_newest_building().data.is_earthwork, "a site")
	await _until(func() -> bool: return game.entities.all_buildings().all(func(b: Building) -> bool: return not b.data.is_earthwork), 90.0)
	var after := game.terrain.corner_height(cell + Vector2i.ONE)
	_check(after > before + 1.0, "higher than before (%s, %s)" % [before, after])
	_check(game.placement.building_id_at(Vector3(-15, 0, 5)) == 0, "and nothing stays there")
	await _navmesh_settled()
	var top := Vector3(-14, after, 6)
	var path := game.navigation.find_path(Vector3(-24, game.terrain.height_at(-24, 6), 6), top, 0)
	_check(path and path[-1].distance_to(top) < 1.2, "one can walk up there")
	var saved: Dictionary = bytes_to_var(var_to_bytes(game.save_state()))
	await end_match()
	MatchSave.pending = saved
	game = map.instantiate()
	add_child(game)
	controller = game.get_node("PlayerController")
	await _navmesh_settled()
	_check(is_equal_approx(game.terrain.corner_height(cell + Vector2i.ONE), after), "a saved match keeps it (%s)" % game.terrain.corner_height(cell + Vector2i.ONE))
	MatchSave.pending = {}


func test_walls_level_the_ground_they_stand_on() -> void:
	var data := game.get_building_data(&"wall")
	var steepest := Vector2i.MAX
	var most := 0.8
	for z in range(-24, 24):
		for x in range(-24, 24):
			var at := Vector2i(x, z)
			var uneven := game.terrain.height_range(game.placement.cells_to_world(Rect2i(at, data.size)))
			if uneven.y - uneven.x > most and game.placement.check(data, at, 0, 0) == PlacementSystem.Result.OK:
				most = uneven.y - uneven.x
				steepest = at
	if steepest == Vector2i.MAX:
		_check(false, "no slope to try it on")
		return
	var wall := game.entities.spawn_building(data, 0, steepest, 0)
	wall.add_work(data.build_time)
	await _ticks(2)
	var after := game.terrain.height_range(wall.footprint)
	_check(after.y - after.x < most * 0.75, "flatter below it (%s to %s)" % [most, after.y - after.x])


func test_as_close_as_one_can_get() -> void:
	# A court with walls all around it.
	var data := game.get_building_data(&"wall")
	for i in range(-4, 5):
		for at: Vector2i in [Vector2i(i, -8), Vector2i(i, 0), Vector2i(-4, i - 4), Vector2i(4, i - 4)]:
			if game.placement.building_id_in(at) == 0:
				game.entities.spawn_building(data, 0, at, 0).add_work(data.build_time)
	await _navmesh_settled()
	var unit := _unit(&"soldier", 0, Vector3(-30, 0, -7))
	game.commands.submit(MoveCommand.new(0, PackedInt32Array([unit.entity_id]), Vector3(1, 0, -7)))
	await _ticks(3)
	_check(not unit.is_idle(), "sets off")
	await _until(unit.is_idle, 40.0)
	_check(unit.global_position.distance_to(Vector3(1, unit.global_position.y, -7)) < 13.0, "and stops outside, %v" % unit.global_position)


func test_captains_work_with_their_hands() -> void:
	var unit := _unit(&"soldier", 0, Vector3(-12, 0, 6))
	var mine := _finished(&"mine", Vector2i(-7, 0))
	unit.global_position = mine.approach_point(Vector3(-12, 0, 20), 0.8)
	game.commands.submit(LeadCommand.new(0, unit.entity_id, true))
	await _ticks(2)
	var account := game.economy.account(0)
	var ore := account.ore
	_check(game.outlaw.at_leisure(unit)[0] == "dig for ore", "a mine is at hand (%s)" % [game.outlaw.at_leisure(unit)])
	for i in 60:
		game.commands.submit(OutlawCommand.new(0, unit.entity_id, OutlawSystem.DIG))
		await _ticks(1)
	_check(account.ore > ore + 1.0 and account.ore < ore + 8.0, "two seconds, a few strokes (%s)" % (account.ore - ore))
	game.commands.submit(OutlawCommand.new(0, unit.entity_id, OutlawSystem.CAMP))
	await _ticks(2)
	_check(_newest_building() == mine, "camps are for those on the run")
	var tree: Vector2i = game.forest.nearest(0, unit.global_position, 80.0)
	unit.global_position = game.forest.position_of(tree) + Vector3(0, 0, 1.6)
	unit.rotation.y = 0.0
	await _ticks(2)
	var wood := account.wood
	for i in 60:
		game.commands.submit(OutlawCommand.new(0, unit.entity_id, OutlawSystem.CHOP))
		await _ticks(1)
	_check(account.wood > wood + 1.0, "and trees (%s)" % (account.wood - wood))


func test_captains_can_fall() -> void:
	var unit := _unit(&"soldier", 0, Vector3(-12, 0, 6))
	game.commands.submit(LeadCommand.new(0, unit.entity_id, true))
	await _ticks(2)
	var fallen: Array[Unit] = []
	game.combat.captain_fell.connect(func(u: Unit) -> void: fallen.append(u))
	var six := unit.squad.alive
	var foe := _unit(&"soldier", 1, Vector3(-12, 0, 4))
	foe.squad.learn(500.0)
	await _until(func() -> bool: return unit.vigour < 0.9, 20.0)
	_check(unit.vigour < 0.9, "is hurt (%s)" % unit.vigour)
	await _until(func() -> bool: return not fallen.is_empty() or foe.health.is_dead(), 60.0)
	_check(not fallen.is_empty() and unit.squad.alive < six, "and dies if they only stand there")


func test_choices_go_both_ways() -> void:
	var stepper := Stepper.create("Opponents", PackedStringArray(["1", "2", "3"]), 1, func(_i: int) -> void: pass)
	add_child(stepper)
	await _ticks(2)
	_check(stepper.way_at(stepper.size.x * 0.5) == -1 and stepper.way_at(stepper.size.x - 20.0) == 1, "less on the left, more on the right")
	stepper.step(-1)
	_check(stepper.index == 0, "one less")
	stepper.queue_free()


func _finished(id: StringName, cell: Vector2i) -> Building:
	var data := game.get_building_data(id)
	var building := game.entities.spawn_building(data, 0, cell, 0)
	building.add_work(data.build_time)
	return building


func _unit(id: StringName, owner_id: int, at: Vector3) -> Unit:
	return game.entities.spawn_unit(game.get_unit_data(id), owner_id, at)
