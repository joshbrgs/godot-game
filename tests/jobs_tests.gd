extends MatchTest
## Workers do the job they are given, and only that; those without one build what is planned, the first first.


func _finished(type: StringName, at: Vector3) -> Building:
	var data := game.get_building_data(type)
	var cells := game.placement.cells_at(data, at, 0)
	var building := game.entities.spawn_building(data, 0, cells.position, 0)
	building.add_work(data.build_time)
	return building


func _free_all() -> PackedInt32Array:
	var workers := _ids(&"worker")
	game.commands.submit(StopCommand.new(0, workers))
	return workers


func test_a_free_worker_goes_to_the_job_given() -> void:
	_free_all()
	await _ticks(2)
	var free := Jobs.free_workers(game, 0).size()
	game.commands.submit(JobCommand.new(0, Jobs.Job.WOOD, true))
	await _ticks(2)
	_check(Jobs.count(game, 0, Jobs.Job.WOOD) == 1, "one chops wood, %d" % Jobs.count(game, 0, Jobs.Job.WOOD))
	_check(Jobs.free_workers(game, 0).size() == free - 1, "one fewer is free")
	game.commands.submit(JobCommand.new(0, Jobs.Job.WOOD, false))
	await _ticks(2)
	_check(Jobs.count(game, 0, Jobs.Job.WOOD) == 0, "taken off again")
	_check(Jobs.free_workers(game, 0).size() == free, "and free")


func test_fields_and_hunting_are_jobs_of_their_own() -> void:
	_free_all()
	_finished(&"mill", Vector3(14, 0, 10))
	_finished(&"lodge", Vector3(-14, 0, 10))
	await _ticks(2)
	game.commands.submit(JobCommand.new(0, Jobs.Job.FIELDS, true))
	game.commands.submit(JobCommand.new(0, Jobs.Job.HUNTING, true))
	await _ticks(2)
	_check(Jobs.count(game, 0, Jobs.Job.FIELDS) == 1, "one works the fields, %d" % Jobs.count(game, 0, Jobs.Job.FIELDS))
	_check(Jobs.count(game, 0, Jobs.Job.HUNTING) == 1, "one hunts, %d" % Jobs.count(game, 0, Jobs.Job.HUNTING))


func test_no_worker_takes_up_a_job_on_their_own() -> void:
	var workers := _free_all()
	await _ticks(2)
	var data := game.get_building_data(&"mill")
	game.commands.submit(BuildCommand.new(0, PackedInt32Array(), data.id, game.placement.cells_at(data, Vector3(14, 0, 10), 0).position))
	await _ticks(2)
	var site := _newest_building()
	await _until(site.is_complete, 120.0)
	await _ticks(30)
	_check(site.is_complete(), "the mill went up")
	_check(Jobs.count(game, 0, Jobs.Job.FIELDS) == 0, "but nobody went to work there unasked")
	_check(Jobs.free_workers(game, 0).size() == workers.size(), "they are all free again")


func test_plans_are_built_first_come_first_served() -> void:
	var workers := _free_all()
	await _ticks(2)
	game.economy.account(0).gold += 2000
	game.economy.account(0).wood += 2000
	var house := game.get_building_data(&"house")
	var sites: Array[Building] = []
	for i in 4:
		var at := Vector3(-12 + 8 * i, 0, 14)
		game.commands.submit(BuildCommand.new(0, PackedInt32Array(), house.id, game.placement.cells_at(house, at, 0).position))
		await _ticks(1)
		sites.append(_newest_building())
	await _ticks(2)
	var on_first := game.entities.units_of(0).filter(func(u: Unit) -> bool: return u.order and u.order.state == &"Build" and u.order.target_id == sites[0].entity_id).size()
	_check(on_first == mini(FreeHands.HANDS, workers.size()), "the first plan gets its hands first, %d" % on_first)
	_check(FreeHands.plans(game, 0)[0] == sites[0], "and comes first in the queue")
	var on_last := game.entities.units_of(0).filter(func(u: Unit) -> bool: return u.order and u.order.state == &"Build" and u.order.target_id == sites[3].entity_id).size()
	if workers.size() <= FreeHands.HANDS * 3:
		_check(on_last == 0, "the last one waits, %d" % on_last)


func test_a_worker_with_a_job_goes_back_to_it_after_building() -> void:
	_free_all()
	await _ticks(2)
	game.commands.submit(JobCommand.new(0, Jobs.Job.WOOD, true))
	await _ticks(2)
	var chopper: Unit = Jobs.workers_at(game, 0, Jobs.Job.WOOD)[0]
	var house := game.get_building_data(&"house")
	game.commands.submit(BuildCommand.new(0, PackedInt32Array([chopper.entity_id]), house.id, game.placement.cells_at(house, chopper.global_position + Vector3(6, 0, 0), 0).position))
	await _ticks(2)
	var site := _newest_building()
	await _until(site.is_complete, 120.0)
	await _ticks(10)
	_check(Jobs.job_of(game, chopper) == Jobs.Job.WOOD, "back to chopping")


func test_a_building_dragged_off_the_bar_is_planned_where_let_go() -> void:
	controller.selection.replace([])
	await _ticks(1)
	var house := game.get_building_data(&"house")
	_check(controller.drag_building(house) == house, "a house can be dragged")
	_check(controller.ghost.is_active(), "and shows where it would go")
	await _ticks(2)
	_check(controller.ghost.is_active(), "even with nobody chosen")
	_check(controller.drag_building(game.get_building_data(&"wall")) == null if game.get_building_data(&"wall") else true, "walls are drawn instead")
