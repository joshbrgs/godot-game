extends MatchTest


func test_every_deposit_is_reachable_and_buildable() -> void:
	var mine := game.get_building_data(&"mine")
	for deposit in game.economy.deposits:
		var cells := game.placement.cells_at(mine, deposit, 0)
		_check(game.placement.check(mine, cells.position, 0, 0) in [PlacementSystem.Result.OK, PlacementSystem.Result.TOO_FAR], "%s buildable" % deposit)
		_check(game.economy.richness_at(mine, game.placement.cells_to_world(cells)) > 0.95, "%s rich" % deposit)
		var ground := deposit
		ground.y = game.terrain.height_at(ground.x, ground.z)
		var path := NavigationServer3D.map_get_path(game.navigation.map, Vector3(0, 0, 8), ground, true)
		_check(path[-1].distance_to(ground) < 1.0, "%s reachable" % deposit)


func test_mines_depend_on_the_ground() -> void:
	var data := game.get_building_data(&"mine")
	var at := func(x: float) -> float:
		return game.economy.income_at(data, game.placement.cells_to_world(game.placement.cells_at(data, Vector3(x, 0, 20), 0)), 0)
	_check(at.call(-12.0) > at.call(-20.0) and at.call(-20.0) > at.call(-30.0) and at.call(-30.0) > 0.0, "less and less away from the ore")
	var account := _account()
	_check(account.ore_income == 0.0, "no ore to begin with")
	var promised: float = at.call(-12.0)
	_staff(_finished(&"mine", Vector3(-12, 0, 20)))
	_check(is_equal_approx(account.ore_income, promised), "it earns what was shown (%s)" % account.ore_income)
	_staff(_finished(&"mine", Vector3(-16, 0, 20)))
	_check(account.ore_income < promised * 1.05, "a second one next to it shares the ore (%s)" % account.ore_income)
	_check(account.gold_income == EconomySystem.BASIC_INCOME, "and nobody mines gold")


func test_packing_mines_and_mills_together_hardly_pays() -> void:
	var data := game.get_building_data(&"mill")
	var at := func(x: float) -> Rect2:
		return game.placement.cells_to_world(game.placement.cells_at(data, Vector3(x, 0, 6), 0))
	var income := func(x: float) -> float: return game.economy.income_at(data, at.call(x), 0)
	var alone: float = income.call(-16.0)
	_staff(_finished(&"mill", Vector3(-16, 0, 6)))
	_check(is_equal_approx(_account().food_income, alone), "one gets everything")
	_check(income.call(-12.0) < alone * 0.2, "next to it, another adds almost nothing (%s)" % income.call(-12.0))
	_check(income.call(-12.0) < income.call(-4.0) and income.call(-4.0) < income.call(12.0), "more, the further away")
	_check(game.economy.neighbours_at(data, at.call(-4.0), 0) == 1 and game.economy.neighbours_at(data, at.call(12.0), 0) == 0, "which one is told")
	var promised: float = income.call(-4.0)
	_staff(_finished(&"mill", Vector3(-4, 0, 6)))
	_check(absf(_account().food_income - alone - promised) < 0.25, "the number shown is what it adds (%s, %s)" % [_account().food_income - alone, promised])


func test_mills_want_space_and_lodges_want_woods() -> void:
	var mill := game.get_building_data(&"mill")
	var lodge := game.get_building_data(&"lodge")
	var open := Rect2(-2, 6, 4, 4)
	var woods := Rect2(4, 39, 4, 4)
	_check(game.economy.richness_at(mill, open) > game.economy.richness_at(mill, woods), "wheat needs open ground")
	_check(game.economy.richness_at(lodge, open) < 0.1 and game.economy.richness_at(lodge, woods) > 0.3, "deer need trees")
	_staff(_finished(&"mill", Vector3(0, 0, 8)))
	_check(_account().food_income > 0.5, "wheat (%s)" % _account().food_income)


func test_villagers_spend_and_eat() -> void:
	var account := _account()
	_finished(&"market", Vector3(0, 0, 24))
	var alone := account.gold_income
	_check(alone > EconomySystem.BASIC_INCOME, "a market sells to travellers")
	_add_homes()
	game.economy.refresh_income()
	_check(is_equal_approx(account.gold_income, alone + 10 * 0.06), "and to villagers (%s)" % account.gold_income)
	var tavern := _finished(&"tavern", Vector3(-20, 0, 26))
	_check(is_equal_approx(account.gold_income, alone + 10 * 0.2 + tavern.data.income), "who also drink (%s)" % account.gold_income)
	_check(is_equal_approx(account.food_upkeep, 10 * SettlementSystem.FOOD + tavern.data.food_upkeep) and account.wood_upkeep > 0.0, "food and firewood are used up")
	var food := account.food
	await _ticks(60)
	_check(account.food < food, "from the stores")
	account.food = 0.0
	await _until(func() -> bool: return account.is_short, 25.0)
	_check(account.is_short and not game.economy.is_open(tavern), "without any, the tavern closes")
	_check(is_equal_approx(account.gold_income, alone + game.settlements.villagers(0) * 0.06), "and earns nothing")
	await _ticks(60 * 30)
	_check(game.settlements.villagers(0) < 9, "people leave (%d)" % game.settlements.villagers(0))
	account.food = 100.0
	await _ticks(2)
	_check(game.economy.is_open(tavern), "until there is food again")


func test_unfinished_buildings_earn_nothing() -> void:
	var market := game.get_building_data(&"market")
	var building := game.entities.spawn_building(market, 0, game.placement.cells_at(market, Vector3(8, 0, 0), 0).position, 0)
	building.add_work(market.build_time * 0.9)
	game.economy.refresh_income()
	_check(_account().gold_income == EconomySystem.BASIC_INCOME, "not yet")
	building.add_work(market.build_time)
	_check(_account().gold_income == EconomySystem.BASIC_INCOME + market.income, "now it does")
	_check(game.get_building_data(&"tavern").income > market.income, "though a tavern earns more")


func test_building_costs_and_refunds() -> void:
	var account := _account()
	var price := game.get_building_data(&"market").cost
	# Enough for one market, not two.
	account.gold = price.gold + 10
	account.wood = price.wood + 10
	var workers := _ids(&"worker")
	game.commands.submit(BuildCommand.new(0, workers, &"market", Vector2i(3, -2)))
	game.commands.submit(BuildCommand.new(0, workers, &"market", Vector2i(-6, -2)))
	await _ticks(2)
	_check(absf(account.gold - 10.0) < 0.5, "paid once, second refused (%s)" % account.gold)
	var site := _newest_building()
	_check(site.cells.position == Vector2i(3, -2), "only the affordable one is placed")
	game.commands.submit(DemolishCommand.new(0, site.entity_id))
	await _ticks(2)
	_check(absf(account.gold - price.gold - 10.0) < 0.5, "unstarted site refunds in full (%s)" % account.gold)
	var finished := _market(Vector3(8, 0, 0))
	game.commands.submit(DemolishCommand.new(0, finished.entity_id))
	account.gold = 0
	await _ticks(2)
	_check(absf(account.gold - price.gold * 0.5) < 0.5, "finished building refunds half (%s)" % account.gold)


func test_training_spawns_at_rally_point() -> void:
	_add_homes()
	var account := _account()
	var barracks := _finished(&"barracks", Vector3(8, 0, -4))
	var stable := _finished(&"stable", Vector3(-10, 0, -8))
	var butts := _finished(&"archery_range", Vector3(18, 0, -4))
	account.gold = 1000
	account.wood = 1000
	account.ore = 100
	account.food = 500
	var before := game.entities.all_units()
	game.commands.submit(RallyCommand.new(0, barracks.entity_id, Vector3(-6, 0, -4)))
	game.commands.submit(RallyCommand.new(0, stable.entity_id, Vector3(-6, 0, -4)))
	for type: StringName in [&"soldier", &"archer", &"rider"]:
		game.commands.submit(TrainCommand.new(0, barracks.entity_id, type)) # Has no horses.
	game.commands.submit(RallyCommand.new(0, butts.entity_id, Vector3(-6, 0, -4)))
	game.commands.submit(TrainCommand.new(0, stable.entity_id, &"rider"))
	game.commands.submit(TrainCommand.new(0, butts.entity_id, &"archer")) # The barracks refused.
	await _ticks(2)
	_check(absf(account.gold - 905.0) < 0.5 and absf(account.ore - 60.0) < 0.5 and absf(account.food - 395.0) < 0.5, "paid up front")
	await _until(func() -> bool: return barracks.producer.queue().is_empty() and butts.producer.queue().is_empty() and stable.producer.queue().is_empty(), 40.0)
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
	account.ore = 10000
	account.food = 10000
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
	_check(absf(account.gold - (10000 - 15 * queued)) < 0.5, "pays only for what is queued")
	_check(game.economy.account(1).gold >= game.economy.starting_gold, "enemy cannot use our barracks")
	game.commands.submit(CancelTrainingCommand.new(0, barracks.entity_id))
	await _ticks(2)
	_check(barracks.producer.queue().size() == queued - 1, "cancel removes one")
	_check(absf(account.gold - (10000 - 15 * (queued - 1))) < 0.5, "and refunds it")


func test_big_units_never_exceed_population() -> void:
	_add_homes()
	var barracks := _finished(&"barracks", Vector3(8, 0, -4))
	var stable := _finished(&"stable", Vector3(-10, 0, -8))
	_account().gold = 10000
	_account().ore = 1000
	_account().food = 1000
	while game.economy.population(0) < game.economy.population_cap(0) - 1:
		game.entities.spawn_unit(game.get("soldier"), 0, Vector3(0, 0, -10))
	game.commands.submit(TrainCommand.new(0, stable.entity_id, &"rider"))
	await _ticks(2)
	_check(stable.producer.queue().is_empty(), "a rider needs two places")
	game.commands.submit(TrainCommand.new(0, barracks.entity_id, &"soldier"))
	await _ticks(2)
	_check(barracks.producer.queue().size() == 1, "a spearman still fits")


func _account() -> Account:
	return game.economy.account(0)


## As if three workers were at it.
func _staff(building: Building) -> void:
	for i in GatherSpot.MAX_HELPERS:
		var id := game.entities.spawn_unit(game.worker, 0, building.global_position).entity_id
		game.economy.join_work(building.entity_id, id)
		game.economy.start_work(id)


func _market(at: Vector3) -> Building:
	return _finished(&"market", at)


func _finished(type: StringName, at: Vector3) -> Building:
	var data := game.get_building_data(type)
	var cells := game.placement.cells_at(data, at, 0)
	var building := game.entities.spawn_building(data, 0, cells.position, 0)
	building.add_work(data.build_time)
	return building
