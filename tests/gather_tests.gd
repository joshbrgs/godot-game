extends MatchTest

const GROVE := Vector3(6, 0, 41)
const HOME_ORE := Vector3(-12, 0, 20)


func test_workers_chop_and_deliver() -> void:
	var account := game.economy.account(0)
	var wood := account.wood
	var trees := game.forest.count()
	_gather(Account.Kind.WOOD, GROVE)
	await _until(func() -> bool: return account.wood >= wood + 60.0, 60.0)
	_check(account.wood >= wood + 60.0, "wood arrives (%d)" % (account.wood - wood))
	var hewers := game.entities.units_of(0).filter(func(u: Unit) -> bool: return u.order != null and u.order.state == &"Gather" and u.visible)
	_check(hewers and hewers.all(func(u: Unit) -> bool: return u.squad._tool.multimesh.mesh == HandTools.in_hand(HandTools.AXE)), "with axes in their hands")
	await _until(func() -> bool: return game.forest.count() < trees, 180.0)
	_check(game.forest.count() < trees, "trees run out")
	await _ticks(60)
	_check(not _any_idle(), "and they move on to the next tree")


func test_workers_help_at_a_mine() -> void:
	var account := game.economy.account(0)
	_check(game.economy.gatherable_at(0, HOME_ORE) == null, "nothing to dig without a mine")
	var mine := _finished(&"mine", 0, HOME_ORE)
	_check(game.economy.gatherable_at(0, HOME_ORE) == Account.Kind.ORE, "but at one")
	var ore := account.ore
	await _ticks(30)
	_check(account.ore_income == 0.0 and account.ore == ore, "nobody there, nothing dug")
	_gather(Account.Kind.ORE, HOME_ORE)
	await _ticks(20 * 30)
	_check(account.ore > ore + 15.0, "they dig (%d)" % (account.ore - ore))
	_check(is_equal_approx(account.ore_income, game.economy.income_at(mine.data, mine.footprint, 0, mine.entity_id)) and game.economy.crew_of(mine) == 3, "as much as was promised with three (%s)" % account.ore_income)
	_check(not _any_idle(), "and carry on")
	var all := account.ore_income
	game.entities.remove(_ids(&"worker")[0])
	await _ticks(3)
	_check(is_equal_approx(account.ore_income, all * 2.0 / 3.0), "one less, a third less (%s of %s)" % [account.ore_income, all])
	game.commands.submit(MoveCommand.new(0, _ids(&"worker").slice(0, 1), Vector3(0, 0, 8)))
	await _ticks(5)
	_check(is_equal_approx(account.ore_income, all / 3.0), "also when somebody is sent away")
	game.entities.remove(mine.entity_id)
	_finished(&"mine", 1, HOME_ORE)
	await _until(_any_idle, 20.0)
	_check(_any_idle(), "but not at an enemy's")


func test_mine_has_limited_room() -> void:
	_finished(&"mine", 0, HOME_ORE)
	for i in 3:
		game.entities.spawn_unit(game.get("worker"), 0, Vector3(i * 2, 0, 8))
	_gather(Account.Kind.ORE, HOME_ORE)
	await _ticks(10)
	var mining := _workers().filter(func(u: Unit) -> bool: return not u.is_idle())
	_check(mining.size() == GatherSpot.MAX_HELPERS, "three at a time (%d)" % mining.size())


func test_lumber_yard_shortens_the_trip() -> void:
	var worker := game.entities.get_unit(_ids(&"worker")[0])
	var far := Vector3(-40, 0, 8)
	var keep := game.economy.nearest_drop_off(0, far)
	_finished(&"lumber_yard", 0, Vector3(-32, 0, 10))
	var near := game.economy.nearest_drop_off(0, far)
	_check(near != keep and near.data.id == &"lumber_yard", "the lumber yard is nearer")
	_check(game.economy.chopping_pace(0, far) > 1.0 and game.economy.chopping_pace(1, far) == 1.0, "and trees fall faster")
	var wood := game.economy.account(0).wood
	game.commands.submit(GatherCommand.new(0, PackedInt32Array([worker.entity_id]), Account.Kind.WOOD, far))
	await _until(func() -> bool: return game.economy.account(0).wood > wood, 40.0)
	_check(near.distance_to(worker.global_position) < 4.0, "delivered there")


func test_gathering_resumes_after_building() -> void:
	var ids := PackedInt32Array([_ids(&"worker")[0]])
	game.commands.submit(GatherCommand.new(0, ids, Account.Kind.WOOD, GROVE))
	await _ticks(30)
	game.commands.submit(BuildCommand.new(0, ids, &"lumber_yard", Vector2i(-6, 4)))
	await _ticks(3)
	var worker := game.entities.get_unit(ids[0])
	_check(worker.order.state == &"Build", "goes to build")
	var site := _newest_building()
	await _until(site.is_complete, 40.0)
	await _ticks(5)
	_check(site.is_complete() and worker.order != null and worker.order.state == &"Gather", "then back to the trees")


func test_one_site_after_another() -> void:
	var ids := _ids(&"worker").slice(0, 1)
	var worker := game.entities.get_unit(ids[0])
	for other in _ids(&"worker").slice(1):
		game.entities.remove(other) # Free workers would help, and this is about one.
	game.economy.account(0).wood = 1000.0
	game.economy.account(0).gold = 1000.0
	game.commands.submit(BuildCommand.new(0, ids, &"lumber_yard", Vector2i(-6, 4)))
	await _ticks(20)
	var first := _newest_building()
	game.commands.submit(BuildCommand.new(0, ids, &"house", Vector2i(-10, 4)))
	await _ticks(3)
	var second := _newest_building()
	_check(second != first and worker.order.target_id == first.entity_id, "finishes what it has begun")
	await _until(first.is_complete, 60.0)
	await _ticks(3)
	_check(worker.order != null and worker.order.target_id == second.entity_id, "then the next")
	await _until(second.is_complete, 60.0)
	await _ticks(3)
	_check(worker.is_idle(), "and then is free, taking up no job unasked")
	game.commands.submit(BuildCommand.new(0, ids, &"house", Vector2i(-10, 8)))
	await _ticks(3)
	_check(worker.order.state == &"Build", "which can wait when there is something to build")


func test_who_builds_a_mill_is_free_afterwards() -> void:
	var ids := _ids(&"worker")
	game.economy.account(0).wood = 1000.0
	game.economy.account(0).gold = 1000.0
	game.commands.submit(BuildCommand.new(0, ids, &"mill", game.placement.cells_at(game.get_building_data(&"mill"), Vector3(-16, 0, 6), 0).position))
	await _ticks(3)
	var mill := _newest_building()
	await _until(mill.is_complete, 120.0)
	await _ticks(10)
	_check(game.economy.crew_of(mill) == 0, "nobody works there unasked (%d)" % game.economy.crew_of(mill))
	for i in 3:
		game.commands.submit(JobCommand.new(0, Jobs.Job.FIELDS, true))
	await _until(func() -> bool: return game.economy.hands_at(mill.entity_id) >= 3.0, 30.0)
	_check(game.economy.crew_of(mill) == 3 and game.economy.account(0).food_income > 2.0, "until three are given the job (%s)" % game.economy.account(0).food_income)


func test_a_lumber_yard_takes_workers() -> void:
	var yard := _finished(&"lumber_yard", 0, Vector3(-32, 0, 10))
	_check(game.economy.gatherable_at(0, yard.global_position) == Account.Kind.WOOD, "they can be sent to it")
	_gather(Account.Kind.WOOD, yard.global_position)
	await _ticks(10)
	_check(game.economy.crew_of(yard) == 3, "and chop around it (%d)" % game.economy.crew_of(yard))


func test_trees_and_stones_make_way_for_buildings() -> void:
	var tower := game.get_building_data(&"watchtower")
	var cell: Vector2i = game.forest.nearest(0, GROVE, 10.0)
	var there := game.forest.position_of(cell)
	var trees := game.forest.count_near(Vector2(there.x, there.z), 30.0)
	_check(game.placement.check(tower, cell, 0, 0) != PlacementSystem.Result.OCCUPIED, "a tree isn't in the way")
	game.entities.spawn_building(tower, 0, cell, 0)
	_check(not game.forest.has_tree(cell), "it goes")
	var left := game.forest.count_near(Vector2(there.x, there.z), 30.0)
	_check(left < trees and left > trees - 9, "with those that would stick out of the walls, but no others (%d of %d)" % [left, trees])
	_check(not game.scenery._places.has(cell), "and so do stones and flowers")
	var saved := game.forest.save_state()
	_check(saved.cut.has(cell), "for good")


func test_every_grove_is_usable() -> void:
	var start := Vector3(0, 0, 8)
	for grove in game.forest.groves:
		var middle := Vector3(grove.x, 0, grove.z)
		var usable := 0
		for cell: Vector2i in game.forest._wood:
			var at := game.forest.position_of(cell)
			if _flat_distance(at, middle) <= grove.y:
				var path := NavigationServer3D.map_get_path(game.navigation.map, start, at, true)
				usable += int(not path.is_empty() and _flat_distance(path[-1], at) < 1.5)
		_check(usable >= 6, "grove at %s has %d reachable trees" % [middle, usable])


func test_worker_limit() -> void:
	var account := game.economy.account(0)
	account.gold = 5000.0
	var keep := game.economy.nearest_drop_off(0, Vector3.ZERO)
	for id in _ids(&"soldier") + _ids(&"archer") + _ids(&"rider"): # Make room.
		game.entities.remove(id)
	for i in 6:
		game.entities.spawn_unit(game.worker, 0, Vector3(i * 2, 0, 12))
	for i in 8:
		game.commands.submit(TrainCommand.new(0, keep.entity_id, &"worker"))
	await _ticks(2)
	var limit := game.economy.worker_limit(0)
	_check(game.economy.worker_count(0) == limit, "stops at the limit (%d of %d)" % [game.economy.worker_count(0), limit])
	_check(absf(account.gold - (5000.0 - 50.0 * (limit - 9))) < 0.5, "and doesn't charge for the rest")


## Used to hold units back on slopes: see NavigationSystem._closest_on_plane().
func test_units_can_climb_slopes() -> void:
	var unit := game.entities.spawn_unit(game.get("soldier"), 0, Vector3(-4, 0, -41))
	unit.issue_order(UnitOrder.move(Vector3(8, 0, -45)))
	await _until(unit.is_idle, 5.0)
	_check(_flat_distance(unit.global_position, Vector3(8, 0, -45)) < 1.0, "over the ridge in time")


func _gather(kind: Account.Kind, near: Vector3) -> void:
	game.commands.submit(GatherCommand.new(0, _ids(&"worker"), kind, near))


func _workers() -> Array[Unit]:
	return game.entities.all_units().filter(
			func(u: Unit) -> bool: return u.owner_id == 0 and u.data.can_gather())


func _any_idle() -> bool:
	return _workers().any(func(u: Unit) -> bool: return u.is_idle())


func _finished(type: StringName, owner_id: int, at: Vector3) -> Building:
	var data := game.get_building_data(type)
	var building := game.entities.spawn_building(data, owner_id, game.placement.cells_at(data, at, 0).position, 0)
	building.add_work(data.build_time)
	return building
