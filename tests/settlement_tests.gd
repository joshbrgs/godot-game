extends MatchTest
## Villages, and the people who move into them.


func test_houses_fill_and_pay() -> void:
	var house := _finished_house(Vector3(10, 0, 4))
	var cap := game.economy.population_cap(0)
	var income := game.economy.account(0).gold_income
	_check(house.villagers() == 0 and house.housing() == 0, "empty at first")
	await _until(func() -> bool: return house.villagers() == house.data.villagers, 100.0)
	_check(house.villagers() == house.data.villagers, "people move in")
	_check(game.economy.population_cap(0) == cap + house.data.villagers, "making room for troops")
	_check(is_equal_approx(game.economy.account(0).gold_income, income + house.data.villagers * SettlementSystem.TAX), "and paying taxes")
	house.health.take_damage(house.health.maximum * 0.6, 0)
	await _ticks(20)
	_check(house.villagers() == 2, "most flee when it burns: %d" % house.villagers())
	house.health.heal(1000.0)
	await _ticks(150)
	_check(house.villagers() == 2, "and nobody returns at once")
	var state := house.save_state()
	house.residents = 0.0
	house.load_state(state)
	_check(house.villagers() == 2, "saved with the match")


func test_work_attracts_people() -> void:
	var house := _finished_house(Vector3(10, 0, 4))
	var before := game.settlements.attraction(house)
	game._place_finished(&"market", 0, Vector3(16, 0, 4))
	_check(game.settlements.attraction(house) > before, "a market draws them")
	var now := game.settlements.attraction(house)
	game._place_finished(&"market", 0, Vector3(10, 0, 10))
	_check(game.settlements.attraction(house) == now, "a second one doesn't")


func test_villages_stand_alone() -> void:
	await _clear()
	var hall := game.get_building_data(&"village")
	var house := game.get_building_data(&"house")
	var barracks := game.get_building_data(&"barracks")
	_check(game.placement.check(house, Vector2i(3, 0), 0, 0) == PlacementSystem.Result.TOO_FAR, "no houses in the wild")
	_check(game.placement.check(hall, Vector2i(-2, -2), 0, 0) == PlacementSystem.Result.OK, "but a village hall")
	game._place_finished(&"village", 0, Vector3.ZERO)
	_check(game.placement.check(house, Vector2i(3, 0), 0, 0) == PlacementSystem.Result.OK, "then houses beside it")
	_check(game.placement.check(barracks, Vector2i(3, 0), 0, 0) == PlacementSystem.Result.TOO_FAR, "though no barracks")
	_check(game.placement.keeps_of(0).is_empty(), "it is no keep")


func test_villagers_walk_about_by_day() -> void:
	var life: VillageLife = game.get_node("VillageLife")
	var house := _finished_house(Vector3(10, 0, 4))
	house.residents = 5.0
	await _until(func() -> bool: return life.walkers() > 0, 10.0)
	_check(life.walkers() > 0, "someone goes out")
	game.time_played = 15.0 / 24.0 * DayNight.DAY_LENGTH
	await _until(func() -> bool: return life.walkers() == 0, 40.0)
	_check(life.walkers() == 0, "all are in at night")


func _finished_house(at: Vector3) -> Building:
	game._place_finished(&"house", 0, at)
	return _newest_building()
