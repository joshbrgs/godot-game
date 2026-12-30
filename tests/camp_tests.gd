extends MatchTest
## Building near keeps only, and neutral camps.

const CAMP := Vector3(0, 0, 0)


func test_buildings_stay_near_keeps() -> void:
	var market := game.get_building_data(&"market")
	var far := game.placement.cells_at(market, Vector3(-18, 0, -16), 0).position # 42 m from the keep.
	_check(game.placement.check(market, far, 0, 0) == PlacementSystem.Result.TOO_FAR, "too far from the keep")
	_check(game.placement.check(game.get_building_data(&"lumber_yard"), far, 0, 0) == PlacementSystem.Result.OK, "but lumber yards go anywhere")
	_check(game.placement.check(game.get_building_data(&"keep"), far, 0, 0) == PlacementSystem.Result.OK, "and so do keeps")
	var keep := game.placement.keeps_of(0)[0]
	keep.upgrader.finish_tier()
	_check(game.placement.check(market, far, 0, 0) == PlacementSystem.Result.OK, "a stronghold covers more land")
	game.entities.remove(keep.entity_id)
	_check(game.placement.check(market, far, 0, 0) == PlacementSystem.Result.TOO_FAR, "nothing without a keep")
	var site := game.entities.spawn_building(game.get_building_data(&"keep"), 0, Vector2i(-2, -2), 0)
	site.add_work(1.0)
	_check(game.placement.check(market, far, 0, 0) == PlacementSystem.Result.TOO_FAR, "nor with an unfinished one")


func test_camp_is_captured_and_retaken() -> void:
	await _clear()
	var camp := _camp(&"wayside_tavern")
	game._place_camp(camp, CAMP, 1)
	var tavern := _tavern()
	_check(tavern.owner_id == game.neutral, "starts neutral")
	var guards := game.entities.all_units()
	_check(guards.size() == 3, "guarded")
	var ours := game._spawn_row(game.soldier, 0, Vector3(0, 0, 9), 2)
	for guard in guards:
		guard.process_mode = PROCESS_MODE_DISABLED
	for id in ours:
		game.entities.get_unit(id).process_mode = PROCESS_MODE_DISABLED
	await _ticks(300)
	_check(_tavern().owner_id == game.neutral, "not while the guards live")
	for guard in guards:
		game.entities.remove(guard.entity_id)
	await _ticks(150)
	_check(game.capture.progress(_tavern().entity_id) > 0.3 and _tavern().owner_id == game.neutral, "takes a while")
	await _until(func() -> bool: return _tavern().owner_id == 0, 8.0)
	_check(_tavern().owner_id == 0 and _tavern().is_complete(), "then it is ours")
	_check(game.economy.population_cap(0) == 5, "and houses people")
	game.economy.account(0).gold = 500.0
	game.commands.submit(TrainCommand.new(0, _tavern().entity_id, &"sellsword"))
	await _ticks(3)
	_check(_tavern().producer.queue().size() == 1, "it hires sellswords")
	_tavern().producer.set_physics_process(false) # Keep it in the queue.
	game.commands.submit(DemolishCommand.new(0, _tavern().entity_id))
	for id in ours:
		game.entities.remove(id)
	var enemy := game.entities.spawn_unit(game.rider, 1, Vector3(0, 0, 8))
	_check(game.combat.find_building(1, enemy.global_position, 20.0) == null, "nobody attacks the building")
	await _until(func() -> bool: return _tavern().owner_id == 1, 12.0)
	_check(_tavern().owner_id == 1 and _tavern().producer.queue().is_empty(), "retaken, not demolished")


func test_order_on_a_camp_goes_and_takes_it() -> void:
	await _clear()
	game._place_camp(_camp(&"old_mine"), CAMP, 1)
	var ids := game._spawn_row(game.soldier, 0, Vector3(0, 0, 28), 8)
	var mine := game.entities.all_buildings()[0]
	await _navmesh_settled()
	game.commands.submit(AttackCommand.new(0, ids, mine.entity_id))
	var taken := func() -> bool: return game.entities.all_buildings()[0].owner_id == 0
	await _until(taken, 60.0)
	_check(taken.call(), "guards beaten and mine taken")
	_check(game.economy.account(0).ore_income == 0.0, "but it takes workers")
	mine = game.entities.all_buildings()[0] # It is another one now.
	for i in 3:
		game.entities.spawn_unit(game.worker, 0, mine.approach_point(Vector3(i * 10 - 10, 0, 40), 1.5))
	game.commands.submit(GatherCommand.new(0, _ids(&"worker"), Account.Kind.ORE, mine.global_position))
	await _until(func() -> bool: return game.economy.hands_at(game.entities.all_buildings()[0].entity_id) >= 3.0, 20.0)
	_check(game.economy.account(0).ore_income > 2.0, "it pays (%s)" % game.economy.account(0).ore_income)


func test_loser_remembers_what_was_taken() -> void:
	game.fog.enabled = true
	game._place_finished(&"wayside_tavern", 0, Vector3(0, 0, -20))
	var tavern := _tavern()
	game.fog.update_all()
	game.entities.change_owner(tavern, 1)
	await _ticks(12)
	var known := game.fog.recall_building(0, _tavern().entity_id)
	_check(known != null and known.owner_id == 1 and _tavern().visible, "still on our map, as theirs")


func test_ai_takes_a_camp() -> void:
	await super.end_match()
	map = SKIRMISH
	await start_match()
	map = SANDBOX
	var ai: AiPlayer = game.get_node("AiPlayer")
	game._place_camp(_camp(&"old_mine"), Vector3(-30, 0, -14), 1)
	game._spawn_row(game.soldier, 1, Vector3(-20, 0, -34), 6)
	await _until(func() -> bool: return _mine().owner_id == 1, 120.0)
	_check(_mine().owner_id == 1, "the AI beats the guards and takes the mine")
	await _ticks(90)
	_check(not ai.army._raid_until > 0.0, "and then goes home")


func _camp(building_id: StringName) -> CampData:
	return game.camps.filter(func(c: CampData) -> bool: return c.building.id == building_id)[0]


func _tavern() -> Building:
	return _find(&"wayside_tavern")


func _mine() -> Building:
	return _find(&"old_mine")


func _find(id: StringName) -> Building:
	return game.entities.all_buildings().filter(func(b: Building) -> bool: return b.data.id == id)[0]
