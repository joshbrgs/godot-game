extends MatchTest
## The edge of the sea, on a generated map with a coast.


func start_match() -> void:
	MatchSettings.current = MatchSettings.new()
	MatchSettings.current.size = 512
	MatchSettings.current.opponents = 1
	MatchSettings.current.map_seed = 5
	map = preload("res://maps/realm.tscn")
	await super()
	for ai in game.ai_players():
		ai.queue_free()


func end_match() -> void:
	await super()
	MatchSettings.current = MatchSettings.new()


func test_ships_that_sail_off_are_taken() -> void:
	var deep := _open_sea()
	_check(deep != Vector3.INF, "there is open sea")
	var safe := game.water.closest(Vector3.ZERO, game.water.main_body())
	var ferry := game.entities.spawn_unit(game.get_unit_data(&"ferry"), 0, safe)
	await _ticks(15)
	_check(not game.kraken.is_open_sea(ferry.global_position) and game.kraken._dared.is_empty(), "safe here")
	ferry.global_position = deep
	var told := [false]
	EventBus.notice.connect(func(_id: int, text: String) -> void: told[0] = told[0] or "Turn back" in text)
	await _ticks(100)
	_check(told[0] and game.kraken.grips.is_empty(), "first a warning")
	ferry.global_position = safe
	await _ticks(200)
	_check(game.kraken._dared.is_empty(), "who turns back is left alone")
	ferry.global_position = deep
	var id := ferry.entity_id
	await _until(func() -> bool: return game.kraken.is_held(id), 20.0)
	_check(game.kraken.is_held(id), "then it comes")
	await _until(func() -> bool: return game.entities.get_unit(id) == null, 12.0)
	_check(game.entities.get_unit(id) == null, "and that is that")
	await _until(func() -> bool: return game.kraken.grips.is_empty(), 6.0)
	_check(game.kraken.grips.is_empty(), "it goes back down")


func test_boats_keep_out_of_it_by_themselves() -> void:
	for shoal in game.water.shoals:
		_check(not game.kraken.is_open_sea(shoal), "no fishing out there")
	var inside := PackedVector3Array()
	for cell: Vector2i in game.water._bodies:
		var at := game.water._middle_of(cell)
		if game.water.is_main_water(at) and not game.kraken.is_open_sea(at):
			inside.append(at)
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var through := 0
	for i in 20:
		var path := game.water.find_path(inside[dice.randi() % inside.size()], inside[dice.randi() % inside.size()])
		through += int(Array(path).any(func(p: Vector3) -> bool: return game.kraken.is_open_sea(p)))
	_check(through <= 2, "ways lead around it (%d of 20 don't)" % through)


func test_lairs_are_far_from_everybody() -> void:
	_check(game.beasts.all.size() >= 1, "there are some: %d" % game.beasts.all.size())
	for beast in game.beasts.all:
		for start in game.plan.starts:
			_check(start.distance_to(beast.lair) > 80.0, "far away: %.0f" % start.distance_to(beast.lair))


func _open_sea() -> Vector3:
	for cell: Vector2i in game.water._bodies:
		var at := game.water._middle_of(cell)
		if game.kraken.is_open_sea(at) and game.water.is_main_water(at):
			return at
	return Vector3.INF
