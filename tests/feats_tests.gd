extends MatchTest
## Buildings that have to be earned, and the ravens of an aviary.


func start_match() -> void:
	await super()
	await _clear()


func test_some_buildings_have_to_be_earned() -> void:
	game._place_finished(&"keep", 0, Vector3(0, 0, 0))
	await _ticks(2)
	var range_data := game.get_building_data(&"archery_range")
	_check("Barracks" in game.feats.missing(range_data, 0), "no archers without a barracks: %s" % game.feats.missing(range_data, 0))
	_check(game.feats.missing(game.get_building_data(&"barracks"), 0) == "", "which anybody can have")
	game.economy.account(0).gold = 5000.0
	game.economy.account(0).wood = 5000.0
	var cell := game.placement.cells_at(range_data, Vector3(14, 0, 0), 0).position
	game.commands.submit(BuildCommand.new(0, PackedInt32Array(), &"archery_range", cell))
	await _ticks(2)
	_check(_find(&"archery_range") == null, "nothing is built")
	game._place_finished(&"barracks", 0, Vector3(-14, 0, 0))
	await _ticks(2)
	_check(game.feats.missing(range_data, 0) == "" and game.feats.missing(range_data, 1) != "", "ours counts for us only")
	game.commands.submit(BuildCommand.new(0, PackedInt32Array(), &"archery_range", cell))
	await _ticks(2)
	_check(_find(&"archery_range") != null, "and now it is")


func test_deeds_open_the_aviary_and_the_cemetery() -> void:
	var aviary := game.get_building_data(&"aviary")
	game._place_finished(&"shrine", 0, Vector3(-14, 0, 0))
	await _ticks(2)
	_check(game.feats.missing(aviary, 0) == "Win 2 battles first", "it says: %s" % game.feats.missing(aviary, 0))
	for i in 2:
		game.battles.decided.emit(0, {won = true, undecided = false, position = Vector3.ZERO, ours = {}, theirs = {}, loot = {}, fallen = 0})
	_check(game.feats.missing(aviary, 0) == "", "two victories")
	var cemetery := game.get_building_data(&"cemetery")
	_check(game.feats.missing(cemetery, 0) != "", "nobody to bury")
	var unit := _unit(&"soldier", Vector3(5, 0, 5))
	await _ticks(2)
	game.burials.captain_fell(unit)
	_check(game.feats.missing(cemetery, 0) == "", "until somebody is")
	var other := Feats.new()
	other.load_state(game.feats.save_state())
	_check(other.victories(0) == 2, "and it is saved")
	other.free()


func test_a_raven_shows_what_is_there() -> void:
	game.fog.enabled = true
	var aviary := game._place_finished(&"aviary", 0, Vector3(0, 0, 0))
	await _ticks(10)
	var far := game.navigation.closest_point(Vector3(70, 0, 40))
	_check(not game.fog.can_see(0, far), "dark over there")
	game.commands.submit(RallyCommand.new(0, aviary.entity_id, far))
	await _ticks(2)
	_check(game.ravens.birds_of(aviary).size() == 1 and game.ravens.lookouts(0).size() == 1, "one sets out")
	await _ticks(300)
	_check(game.fog.can_see(0, far), "and looks down")
	_check(game.ravens.birds[0].at.y > game.terrain.height_at(far.x, far.z) + 8.0, "from high up")
	game.ravens.load_state(game.ravens.save_state())
	_check(game.ravens.birds.size() == 1, "a save keeps it")
	game.ravens.birds[0].left = 0.0
	await _ticks(330)
	_check(game.ravens.birds[0].doing == Ravens.Doing.RESTING and not game.fog.can_see(0, far), "then it goes home, %s" % game.ravens.birds[0].at)
	_check(game.ravens.send(aviary, far) != "", "to rest")
	_check(game.ravens.carry_messages(0) and not game.ravens.carry_messages(1), "messages, too")


func _unit(id: StringName, at: Vector3) -> Unit:
	return game.entities.spawn_unit(game.get_unit_data(id), 0, game.navigation.closest_point(at))


func _find(id: StringName) -> Building:
	for building in game.entities.all_buildings():
		if building.data.id == id:
			return building
	return null
