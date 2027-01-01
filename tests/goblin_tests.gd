extends MatchTest
## What is different about Goblins: meat, sleep, dead land, crowded homes, and walls that don't stop them. And what
## cruelty does for those who respect it.


func start_match() -> void:
	map = SKIRMISH
	MatchSettings.current = MatchSettings.new()
	MatchSettings.current.faction = &"goblins"
	await super()
	await _clear()
	game._faction_of[1] = _faction(&"empire")
	game.blight.patches.clear() # Some begin with a keep.


func end_match() -> void:
	MatchSettings.current = MatchSettings.new()
	await super()


func test_goblins_eat_no_bread() -> void:
	game._place_finished(&"keep", 0, Vector3(0, 0, 0))
	await _navmesh_settled()
	game.economy.account(0).wood = 1000.0
	game.economy.account(0).gold = 1000.0
	var worker := _unit(&"worker", 0, Vector3(0, 0, 10))
	var mill := game.get_building_data(&"mill")
	var cell := game.placement.cells_at(mill, Vector3(0, 0, 18), 0).position
	_check(game.placement.check(mill, cell, 0, 0) == PlacementSystem.Result.OK, "there would be room")
	game.commands.submit(BuildCommand.new(0, PackedInt32Array([worker.entity_id]), &"mill", cell))
	await _ticks(3)
	_check(_built(&"mill").is_empty(), "but they build no mills")
	var stolen := game._place_finished(&"mill", 0, Vector3(0, 0, 18))
	_unit(&"worker", 0, Vector3(3, 0, 18)).issue_order(UnitOrder.build(stolen.entity_id))
	await _ticks(60)
	_check(game.economy.account(0).food_income == 0.0, "and have no use for one")
	EventBus.notice.connect(func(_p: int, text: String) -> void: set_meta(&"told", text))
	game.economy.account(0).food = 0.0
	var price := Cost.new()
	price.food = 50
	game.economy.try_spend(0, price)
	_check("mill" not in str(get_meta(&"told", "")) and "lodge" in str(get_meta(&"told", "")), "they are told what helps: %s" % get_meta(&"told", ""))


func test_the_fallen_fill_their_stores() -> void:
	var runt := _unit(&"runt", 0, Vector3(0, 0, 0))
	runt.process_mode = Node.PROCESS_MODE_DISABLED
	var food := game.economy.account(0).food
	var foe := _unit(&"soldier", 1, Vector3(6, 0, 0))
	await _ticks(3)
	foe.health.take_damage(INF, runt.entity_id)
	var heads := foe.data.population
	await _ticks(2)
	var meal := game.economy.account(0).food - food
	_check(is_equal_approx(meal, AppetiteSystem.MEAL * heads), "an enemy is a meal, %.1f" % meal)
	_unit(&"ram", 1, Vector3(6, 0, 0)).health.take_damage(INF, runt.entity_id)
	_unit(&"soldier", 1, Vector3(60, 0, 0)).health.take_damage(INF, runt.entity_id)
	_unit(&"runt", 0, Vector3(6, 0, 0)).health.take_damage(INF, 0)
	await _ticks(2)
	_check(is_equal_approx(game.economy.account(0).food - food, meal), "but no ram, nobody far away and none of their own")
	var fallen := game.burials.lay_down({name = "Brynhild", rank = 3, type = &"soldier", owner = 1, position = Vector3.ZERO, since = game.time_played}, Vector3(4, 0, 4))
	await _until(func() -> bool: return game.burials.lying.is_empty(), 20.0)
	_check(fallen in game.burials.lying, "a body lies there for a while")
	await _until(func() -> bool: return game.burials.lying.is_empty(), 30.0)
	_check(game.burials.lying.is_empty() and game.economy.account(0).food >= food + meal + AppetiteSystem.BODY - 0.1, "and then it is gone")
	_check(game.renown.of(0) > RenownSystem.CRUEL_BY_NAME, "people hear of it")


func test_goblins_never_tire() -> void:
	_check(not game.rest.tires(_unit(&"runt", 0, Vector3.ZERO)), "never")
	_check(game.rest.tires(_unit(&"soldier", 1, Vector3(40, 0, 0))), "unlike others")


func test_many_live_in_a_mound() -> void:
	var house := game._place_finished(&"house", 0, Vector3(0, 0, 0))
	house.residents = 5.0
	var other := game._place_finished(&"house", 1, Vector3(20, 0, 0))
	other.residents = 5.0
	_check(house.housing() == roundi(other.housing() * 1.6), "%d instead of %d" % [house.housing(), other.housing()])
	_check(house.health.maximum < other.health.maximum * 0.6, "but it falls apart, %d of %d" % [house.health.maximum, other.health.maximum])
	_check(game.economy.limit_of(0) > game.economy.limit_of(1), "and their armies may be larger")


func test_the_land_around_their_keep_dies() -> void:
	var keep := game._place_finished(&"keep", 0, Vector3(0, 0, 0))
	game._place_finished(&"keep", 1, Vector3(-24, 0, -44))
	await _ticks(Blight.INTERVAL + 1)
	_check(game.blight.patches.size() == 1, "only around theirs")
	var near := Vector2(0, 12)
	_check(not game.blight.is_barren(near), "not at once")
	game.blight.patches[0].radius = 30.0
	await _ticks(Blight.INTERVAL + 1)
	_check(game.blight.is_barren(near) and not game.blight.is_barren(Vector2(0, 40)), "but in time")
	var cell := Vector2i(0, 6)
	_check(not game.placement.is_open_field(cell), "and nothing can be sown there")
	var state := game.blight.save_state()
	game.blight.patches.clear()
	game.blight.load_state(state)
	_check(game.blight.is_barren(near), "which is kept")
	game.entities.remove(keep.entity_id)
	game.blight.patches[0].radius = 0.02
	await _ticks(Blight.INTERVAL * 2)
	_check(game.blight.patches.is_empty() and not game.blight.is_barren(near), "it recovers")


func test_goblins_climb_a_palisade() -> void:
	await _around(&"wall", 1)
	var goblins := game._spawn_row(game.get_unit_data(&"runt"), 0, Vector3(0, 0, 12), 3)
	var others := game._spawn_row(game.soldier, 1, Vector3(30, 0, 30), 1)
	game.commands.submit(MoveCommand.new(0, goblins, Vector3(0, 0, -14), false, false))
	await _ticks(3)
	await _until(func() -> bool: return _all_idle(goblins), 60.0)
	for id in goblins:
		_check(game.entities.get_unit(id).global_position.z < -6.0, "over it, z %.1f" % game.entities.get_unit(id).global_position.z)
	_check(_built(&"wall").all(func(b: Building) -> bool: return b.health.current == b.health.maximum), "without breaking it")
	_check(not game.climbs.can_climb(game.entities.get_unit(others[0])), "not everybody can")
	await _until(func() -> bool: return game.climbs.ways.is_empty(), 12.0)
	_check(game.climbs.ways.is_empty(), "nothing is left open behind them")


func test_goblins_climb_ramparts_and_fight_on() -> void:
	await _around(&"rampart", 1)
	var foe := _unit(&"soldier", 1, Vector3(0, 0, -14))
	foe.stance = Unit.Stance.HOLD
	var foe_id := foe.entity_id
	var goblins := game._spawn_row(game.get_unit_data(&"runt"), 0, Vector3(0, 0, 14), 4)
	game.fog.enabled = false
	var seen_up := [false]
	# Killed or put to flight.
	var beaten := func() -> bool:
		var left := game.entities.get_unit(foe_id)
		return left == null or left.nerve.routing
	game.commands.submit(MoveCommand.new(0, goblins, Vector3(0, 0, -14), false, true))
	await _until(func() -> bool:
		for id in goblins:
			var unit := game.entities.get_unit(id)
			seen_up[0] = seen_up[0] or unit and game.combat.is_on_wall(unit.global_position)
		return beaten.call(), 90.0)
	_check(seen_up[0], "up onto it")
	_check(beaten.call(), "and down on the other side, to whoever waits there")


func test_a_goblin_captain_climbs_in_person() -> void:
	await _around(&"rampart", 1)
	var runt := _unit(&"runt", 0, Vector3(0, 0, 8))
	runt.squad.restore(1, 0.0)
	await _ticks(3)
	game.commands.submit(LeadCommand.new(0, runt.entity_id, true))
	await _ticks(3)
	_check(runt.led() != null, "led in person")
	var highest := 0.0
	for i in 600:
		game.commands.submit(SteerCommand.new(0, runt.entity_id, Vector3.FORWARD, 0.0))
		await _ticks(1)
		highest = maxf(highest, runt.global_position.y)
		if runt.global_position.z < -6.0:
			break
	_check(highest > 2.0 and runt.global_position.z < -4.0, "up and over, %.1f high, z %.1f" % [highest, runt.global_position.z])


func test_effigies_impress_the_cruel() -> void:
	var data := game.get_building_data(&"effigy")
	var runt := _unit(&"runt", 0, Vector3(5, 0, 0))
	var soldier := _unit(&"soldier", 1, Vector3(34, 0, 0))
	for each: Array in [[1, Vector3.ZERO, 0], [0, Vector3(34, 0, 4), 1]]:
		game.burials.lay_down({name = "X", rank = 3, type = &"soldier", owner = each[2], position = Vector3.ZERO, since = game.time_played}, each[1])
		game.entities.spawn_building(data, each[0], game.placement.cells_at(data, each[1], 0).position, 0).add_work(99.0)
	runt.stance = Unit.Stance.HOLD
	soldier.stance = Unit.Stance.HOLD
	await _ticks(BurialSystem.INTERVAL + 2)
	_check(runt.mood == Unit.Mood.STEADY, "Goblins don't mind one of their own")
	_check(soldier.mood == Unit.Mood.SHAKEN, "the Empire's do")
	runt.global_position = Vector3(36, 0, 8)
	soldier.set_curse(Curse.new())
	soldier.curse.kind = Curse.Kind.VAMPIRISM
	await _ticks(BurialSystem.INTERVAL + 2)
	_check(runt.mood == Unit.Mood.HEARTENED, "and take heart at those they raised")
	_check(soldier.mood != Unit.Mood.SHAKEN or not soldier.curse.is_vampire(), "vampires aren't shaken either")
	_check(game.renown.of(0) > game.renown.of(1), "both are known for it, Goblins more")


func test_a_name_opens_and_closes_doors() -> void:
	var renown := game.renown
	_check(renown.describe(0) == "Harsh" and renown.describe(1) == "Unknown", "how they start")
	for i in 4:
		renown.add(1, RenownSystem.Deed.EFFIGY)
	renown.add(1, RenownSystem.Deed.BURNT_HOME)
	_check(renown.is_feared(1), "effigies make one feared")
	_check(renown.regard(1, 0) > 0.4 and renown.regard(1, 1) < -0.4, "which Goblins like, and the Empire doesn't")
	_check(game.night_raids._spares(game.get_unit_data(&"vampire"), 1) and not game.night_raids._spares(game.get_unit_data(&"troll"), 1), "vampires stay away, trolls don't")
	var state := renown.save_state()
	renown.load_state({})
	_check(renown.of(1) == 0.0, "forgotten")
	renown.load_state(state)
	_check(renown.is_feared(1), "and remembered")
	renown.add(1, RenownSystem.Deed.BURIED, 4)
	_check(not renown.is_feared(1), "burials wash it off")


func test_cruel_lords_see_it_their_own_way() -> void:
	var keeps: Array[Building] = []
	for player_id in 2:
		var keep := game._place_finished(&"keep", player_id, Vector3(-30 + 60 * player_id, 0, 0))
		keep.garrison.appoint(1)
		keep.garrison.lord.nature = CourtSystem.Nature.HONOURABLE
		keep.garrison.lord.mood = 50.0
		keeps.append(keep)
	for player_id in 2:
		game.court.judge(player_id, -8.0, "You raised an effigy", 5.0, true)
	_check(game.court.mood_of(keeps[0]) > 50.0, "a Goblin lord is pleased")
	_check(game.court.mood_of(keeps[1]) < 50.0, "one of honour isn't")
	_check(game.court.describe_nature(keeps[0]) != game.court.describe_nature(keeps[1]), "and says so")


## A ring of it around (0, 0, -14), without a gate.
func _around(id: StringName, owner_id: int) -> void:
	var data := game.get_building_data(id)
	for y in range(-14, 0, data.size.y):
		for x in range(-8, 8, data.size.x):
			if x == -8 or x + data.size.x == 8 or y == -14 or y + data.size.y == 0:
				game.entities.spawn_building(data, owner_id, Vector2i(x, y), 0).add_work(data.build_time)
	await _navmesh_settled()


func _faction(id: StringName) -> Faction:
	for faction in game.factions:
		if faction.id == id:
			return faction
	return null


func _built(id: StringName) -> Array[Building]:
	return game.entities.all_buildings().filter(func(b: Building) -> bool: return b.data.id == id)


func _unit(id: StringName, owner_id: int, at: Vector3) -> Unit:
	return game.entities.spawn_unit(game.get_unit_data(id), owner_id, at)
