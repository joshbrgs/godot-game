extends MatchTest
## Villages, and the people who move into them.


func start_match() -> void:
	await super()
	game.economy.account(0).food = 5000.0


func test_houses_fill_and_pay() -> void:
	var house := _finished_house(Vector3(10, 0, 4))
	var cap := game.economy.population_cap(0)
	_check(house.villagers() == 0 and house.housing() == 0, "empty at first")
	await _until(func() -> bool: return house.villagers() == house.data.villagers, 100.0)
	_check(house.villagers() == house.data.villagers, "people move in")
	_check(game.economy.population_cap(0) == cap + house.data.villagers, "making room for troops")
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


func test_towns_fill_up_as_they_grow() -> void:
	var dressing := game.town_dressing
	var keep: Building = game.placement.keeps_of(0)[0]
	var middle := keep.global_position
	dressing.refresh()
	var bare := dressing.count()
	_check(bare > 0, "a keep has something about it already (%d)" % bare)
	var spots: Array[Vector3] = [Vector3(12, 0, 0), Vector3(-12, 0, 0), Vector3(0, 0, 12), Vector3(0, 0, -12),
			Vector3(12, 0, 12), Vector3(-12, 0, -12), Vector3(12, 0, -12), Vector3(-12, 0, 12)]
	var kinds: Array[StringName] = [&"market", &"tavern", &"house", &"house", &"barracks", &"house", &"stable", &"house"]
	for i in spots.size():
		game._place_finished(kinds[i], 0, middle + spots[i])
	dressing.refresh()
	var grown := dressing.count()
	_check(grown > bare + spots.size(), "more of everything in a bigger town (%d, then %d)" % [bare, grown])
	_check(dressing.count(&"stall") > 0, "stalls by the market")
	_check(dressing.count(&"well") == 1, "and one well")
	var props := dressing._props.duplicate()
	dressing._shown = ""
	dressing.refresh()
	_check(dressing._props == props, "the same town looks the same each time")
	var taken: Vector2i = props.keys()[0]
	game.entities.spawn_building(game.get_building_data(&"house"), 0, taken, 0)
	dressing.refresh()
	_check(not dressing._props.has(taken), "props give way to what is built")


func _finished_house(at: Vector3) -> Building:
	game._place_finished(&"house", 0, at)
	return _newest_building()
