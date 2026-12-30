extends MatchTest
## What is different about Dwarves: gold with the ore, and gunpowder.


func start_match() -> void:
	map = SKIRMISH
	MatchSettings.current = MatchSettings.new()
	MatchSettings.current.faction = &"dwarves"
	await super()
	await _clear()
	for faction in game.factions:
		if faction.id == &"empire":
			game._faction_of[1] = faction
	game.fog.enabled = false
	_stock()


func end_match() -> void:
	MatchSettings.current = MatchSettings.new()
	await super()


func test_gold_comes_with_the_ore() -> void:
	var gold: Array[float] = []
	var ore: Array[float] = []
	for player_id in 2:
		game._place_finished(&"mine", player_id, Vector3(-20 + 40 * player_id, 0, 0))
	game.economy.refresh_income()
	for player_id in 2:
		var mine := _built(&"mine", player_id)
		game.economy._earn(mine, 10.0)
		gold.append(game.economy.account(player_id).gold_income)
		ore.append(game.economy.account(player_id).ore_income)
	_check(ore[0] > ore[1] * 1.2, "more ore, %.1f and %.1f" % ore)
	_check(is_equal_approx(gold[0] - gold[1], ore[0] * 0.35), "and gold, %.1f and %.1f" % gold)


func test_a_charge_brings_down_a_house() -> void:
	var house := game._place_finished(&"house", 1, Vector3(0, 0, 0))
	var id := house.entity_id
	await _navmesh_settled()
	var crew := _unit(&"soldier", 0, Vector3(0, 0, 9))
	await _ticks(3)
	_check(game.powder.spot_for(0, crew.global_position) != null and game.powder.spot_for(1, crew.global_position) == null, "only they can")
	var ore := game.economy.account(0).ore
	game.commands.submit(LayTrapCommand.new(0, PackedInt32Array([crew.entity_id])))
	await _until(func() -> bool: return not game.powder.charges.is_empty(), 15.0)
	_check(game.powder.charges.size() == 1 and game.traps.count(0) == 0, "a charge stands at its wall, and isn't buried")
	_check(game.economy.account(0).ore == ore - TrapSystem.CHARGE_ORE, "and is paid for")
	await _ticks(90)
	_check(game.entities.get_building(id) != null, "the fuse takes a while")
	await _ticks(110)
	_check(game.entities.get_building(id) == null, "then there is no house")
	_check(crew.health.fraction() == 1.0 and crew.squad.alive == crew.squad.size, "none of theirs is hurt")


func test_a_charge_can_be_put_out() -> void:
	var house := game._place_finished(&"house", 1, Vector3(0, 0, 0))
	var at := house.approach_point(Vector3(0, 0, 9), 0.7)
	game.powder.light(at, 0)
	var crew := _unit(&"soldier", 0, at + Vector3(0, 0, 2))
	var foe := _unit(&"soldier", 1, at + Vector3(1.0, 0, 0.5))
	for unit: Unit in [crew, foe]:
		unit.process_mode = Node.PROCESS_MODE_DISABLED
	await _ticks(15)
	_check(game.powder.charges.size() == 1, "not while it is guarded")
	crew.global_position = at + Vector3(0, 0, 20)
	await _ticks(15)
	_check(game.powder.charges.is_empty() and house.health.fraction() == 1.0, "but afterwards")


func test_buried_kegs_blow_up() -> void:
	var crew := _unit(&"soldier", 0, Vector3(0, 0, 0))
	await _ticks(3)
	game.commands.submit(LayTrapCommand.new(0, PackedInt32Array([crew.entity_id])))
	await _until(func() -> bool: return game.traps.count(0) == 1, 10.0)
	_check(game.traps.count(0) == 1 and game.traps.traps[0].is_keg, "in open ground, too")
	if game.traps.count(0) == 0:
		return
	var at: Vector3 = game.traps.traps[0].at
	crew.global_position = at + Vector3(30, 0, 0)
	var victims: Array[Unit] = [_unit(&"soldier", 1, at + Vector3(0.3, 0, 0)), _unit(&"soldier", 1, at + Vector3(2.5, 0, 0))]
	for unit in victims:
		unit.process_mode = Node.PROCESS_MODE_DISABLED
	await _ticks(10)
	_check(game.traps.count(0) == 0, "it went off")
	for unit in victims:
		_check(unit.squad.alive < unit.squad.size and not unit.health.is_dead(), "%d of %d left" % [unit.squad.alive, unit.squad.size])


func test_burning_charges_are_saved() -> void:
	game.powder.light(Vector3(5, 0, 5), 0, 7, 3.0)
	var saved: Array = bytes_to_var(var_to_bytes(game.powder.save_state()))
	game.powder._remove(game.powder.charges[0])
	game.powder.load_state(saved)
	_check(game.powder.charges.size() == 1 and game.powder.charges[0].unit_id == 7 and game.powder.charges[0].left == 3.0, "with what is left of the fuse")


func _stock() -> void:
	game.economy.account(0).wood = 500.0
	game.economy.account(0).ore = 500.0


func _built(id: StringName, owner_id: int) -> Building:
	return game.entities.all_buildings().filter(func(b: Building) -> bool: return b.data.id == id and b.owner_id == owner_id)[0]


func _unit(id: StringName, owner_id: int, at: Vector3) -> Unit:
	return game.entities.spawn_unit(game.get_unit_data(id), owner_id, at)
