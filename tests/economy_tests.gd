extends MatchTest


func test_every_site_is_reachable_and_buildable() -> void:
	for site in game.economy.sites():
		var data := game.get_building_data(
				&"market" if site.kind == ResourceSite.Kind.GOLD else &"shrine")
		var cells := game.placement.cells_at(data, site.position, 0)
		_check(game.placement.check(data, cells.position, 0, 0) in [PlacementSystem.Result.OK, PlacementSystem.Result.TOO_FAR], "%s buildable" % site.name)
		_check(game.economy.site_in(data, game.placement.cells_to_world(cells)) == site, "%s covered" % site.name)
		var ground := site.position
		ground.y = game.terrain.height_at(ground.x, ground.z)
		var path := NavigationServer3D.map_get_path(game.navigation.map, Vector3(0, 0, 8), ground, true)
		_check(path[-1].distance_to(ground) < 1.0, "%s reachable" % site.name)


func test_income_on_site_open_ground_and_crowded() -> void:
	var account := _account()
	_check(account.gold_income == EconomySystem.BASIC_INCOME, "only basic income to begin with")
	_market(Vector3(-12, 0, 20))
	_check(is_equal_approx(account.gold_income, 4.0), "gold vein adds 3 (%s)" % account.gold_income)
	var first := _market(Vector3(8, 0, 0))
	_check(is_equal_approx(account.gold_income, 5.0), "open ground adds 1 (%s)" % account.gold_income)
	_market(Vector3(14, 0, 2))
	_market(Vector3(2, 0, 2))
	_check(is_equal_approx(account.gold_income, 5.0), "crowding adds nothing (%s)" % account.gold_income)
	game.entities.remove(first.entity_id)
	_check(is_equal_approx(account.gold_income, 5.0), "neighbours take over the land (%s)" % account.gold_income)
	var before := account.gold
	await _ticks(60)
	_check(absf(account.gold - before - 10.0) < 0.5, "two seconds earn 10 (%s)" % (account.gold - before))
	_check(game.economy.account(1).gold_income == EconomySystem.BASIC_INCOME, "the enemy earns nothing from ours")


func test_unfinished_market_and_wrong_site_pay_nothing_extra() -> void:
	var market := game.get_building_data(&"market")
	var cells := game.placement.cells_at(market, Vector3(-12, 0, 20), 0)
	var building := game.entities.spawn_building(market, 0, cells.position, 0)
	building.add_work(market.build_time * 0.9)
	_check(_account().gold_income == EconomySystem.BASIC_INCOME, "unfinished earns nothing")
	var shrine := game.get_building_data(&"shrine")
	_check(is_equal_approx(game.economy.income_at(shrine, building.footprint, 0), shrine.income),
			"a shrine on a gold vein counts as open ground")


func test_building_costs_and_refunds() -> void:
	var account := _account()
	account.gold = 85
	account.wood = 85
	var workers := _ids(&"worker")
	game.commands.submit(BuildCommand.new(0, workers, &"market", Vector2i(3, -2)))
	game.commands.submit(BuildCommand.new(0, workers, &"market", Vector2i(-6, -2)))
	await _ticks(2)
	_check(absf(account.gold - 10.0) < 0.5, "paid once, second refused (%s)" % account.gold)
	var site := _newest_building()
	_check(site.cells.position == Vector2i(3, -2), "only the affordable one is placed")
	game.commands.submit(DemolishCommand.new(0, site.entity_id))
	await _ticks(2)
	_check(absf(account.gold - 85.0) < 0.5, "unstarted site refunds in full (%s)" % account.gold)
	var finished := _market(Vector3(8, 0, 0))
	game.commands.submit(DemolishCommand.new(0, finished.entity_id))
	account.gold = 0
	await _ticks(2)
	_check(absf(account.gold - 37.5) < 0.5, "finished building refunds half (%s)" % account.gold)


func test_training_spawns_at_rally_point() -> void:
	_add_homes()
	var account := _account()
	var barracks := _finished(&"barracks", Vector3(8, 0, -4))
	barracks.upgrader.finish_tier() # Riders need a War Hall.
	account.gold = 1000
	account.wood = 1000
	account.essence = 100
	var before := game.entities.all_units()
	game.commands.submit(RallyCommand.new(0, barracks.entity_id, Vector3(-6, 0, -4)))
	for type: StringName in [&"soldier", &"archer", &"rider"]:
		game.commands.submit(TrainCommand.new(0, barracks.entity_id, type))
	await _ticks(2)
	_check(absf(account.gold - 770.0) < 0.5 and absf(account.essence - 85.0) < 0.5, "paid up front")
	await _until(func() -> bool: return barracks.producer.queue().is_empty(), 40.0)
	await _ticks(150)
	var trained := game.entities.all_units().filter(func(u: Unit) -> bool: return u not in before)
	_check(trained.size() == 3, "three units trained (%d)" % trained.size())
	for unit: Unit in trained:
		_check(unit.owner_id == 0 and _flat_distance(unit.global_position, Vector3(-6, 0, -4)) < 4.0, "at the rally point")


func test_training_limits() -> void:
	_add_homes()
	var account := _account()
	var barracks := _finished(&"barracks", Vector3(8, 0, -4))
	account.gold = 10000
	account.essence = 1000
	var cap := game.economy.population_cap(0)
	_check(cap == 30, "a keep and two houses make room for 30 (%d)" % cap)
	var before := game.economy.population(0)
	for i in 20:
		game.commands.submit(TrainCommand.new(0, barracks.entity_id, &"soldier"))
	game.commands.submit(TrainCommand.new(0, barracks.entity_id, &"worker"))
	game.commands.submit(TrainCommand.new(1, barracks.entity_id, &"soldier"))
	await _ticks(2)
	var queued := barracks.producer.queue().size()
	_check(before + queued == mini(cap, before + Producer.MAX_QUEUE), "stops at cap or full queue (%d + %d)" % [before, queued])
	_check(absf(account.gold - (10000 - 60 * queued)) < 0.5, "pays only for what is queued")
	_check(game.economy.account(1).gold >= game.economy.starting_gold, "enemy cannot use our barracks")
	game.commands.submit(CancelTrainingCommand.new(0, barracks.entity_id))
	await _ticks(2)
	_check(barracks.producer.queue().size() == queued - 1, "cancel removes one")
	_check(absf(account.gold - (10000 - 60 * (queued - 1))) < 0.5, "and refunds it")


func test_big_units_never_exceed_population() -> void:
	_add_homes()
	var barracks := _finished(&"barracks", Vector3(8, 0, -4))
	barracks.upgrader.finish_tier()
	_account().gold = 10000
	_account().essence = 1000
	while game.economy.population(0) < game.economy.population_cap(0) - 1:
		game.entities.spawn_unit(game.get("soldier"), 0, Vector3(0, 0, -10))
	game.commands.submit(TrainCommand.new(0, barracks.entity_id, &"rider"))
	await _ticks(2)
	_check(barracks.producer.queue().is_empty(), "a rider needs two places")
	game.commands.submit(TrainCommand.new(0, barracks.entity_id, &"soldier"))
	await _ticks(2)
	_check(barracks.producer.queue().size() == 1, "a spearman still fits")


func _account() -> Account:
	return game.economy.account(0)


func _market(at: Vector3) -> Building:
	return _finished(&"market", at)


func _finished(type: StringName, at: Vector3) -> Building:
	var data := game.get_building_data(type)
	var cells := game.placement.cells_at(data, at, 0)
	var building := game.entities.spawn_building(data, 0, cells.position, 0)
	building.add_work(data.build_time)
	return building
