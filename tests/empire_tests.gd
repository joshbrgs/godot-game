extends MatchTest
## What is different about the Empire: taxes, knights, and cheap horses.


func start_match() -> void:
	map = SKIRMISH
	MatchSettings.current = MatchSettings.new()
	MatchSettings.current.faction = &"empire"
	await super()


func end_match() -> void:
	MatchSettings.current = MatchSettings.new()
	await super()


func test_a_full_treasury() -> void:
	_check(game.economy.account(0).gold > game.economy.starting_gold + 149.0, "more to start with")
	_check(game.economy.account(1).gold < game.economy.starting_gold + 50.0, "than others")


func test_villagers_pay_taxes() -> void:
	await _prepare()
	var gold: Array[float] = []
	for player_id in 2:
		var home := game._place_finished(&"house", player_id, Vector3(-20 + 40 * player_id, 0, 0))
		home.residents = 3.0
		_check(home.villagers() == 3, "three live there")
	game.economy.refresh_income()
	for player_id in 2:
		gold.append(game.economy.account(player_id).gold_income)
	_check(is_equal_approx(gold[0] - gold[1], 3 * 0.05), "without any market, %.2f and %.2f" % gold)


func test_knights() -> void:
	await _prepare()
	var stable := game._place_finished(&"stable", 0, Vector3(-20, 0, 0))
	_check(stable.trainable().any(func(u: UnitData) -> bool: return u.id == &"knight") and not stable.trainable().any(func(u: UnitData) -> bool: return u.id == &"rider"), "trained instead of Riders")
	var knight := _unit(&"knight", 0, Vector3.ZERO)
	var rider := _unit(&"rider", 1, Vector3(20, 0, 0))
	_check(knight.health.maximum > rider.health.maximum * 1.2 and knight.averted(AttackData.Kind.ARROW) > rider.averted(AttackData.Kind.ARROW), "tougher")
	_check(knight.mover.speed < rider.mover.speed, "but slower")
	game.research.complete(0, game.research.get_technology(&"couched_lances"))
	_check(knight.known_ability(&"charge") != null, "charge like any others")
	game.research.complete(0, game.research.get_technology(&"knightly_orders"))
	_check(knight.known_ability(&"trample") != null and knight.known_ability(&"charge") == null, "until they know better")


func test_a_trampling_charge_hits_all_around() -> void:
	await _prepare()
	game.research.complete(0, game.research.get_technology(&"knightly_orders"))
	var knight := _unit(&"knight", 0, Vector3(0, 0, 0))
	var foes: Array[Unit] = [_unit(&"archer", 1, Vector3(0, 0, -14)), _unit(&"archer", 1, Vector3(2, 0, -14)), _unit(&"archer", 1, Vector3(9, 0, -14))]
	var friend := _unit(&"soldier", 0, Vector3(-2, 0, -14))
	for unit: Unit in foes + [friend]:
		unit.process_mode = Node.PROCESS_MODE_DISABLED
	await _ticks(20)
	knight.use_ability(knight.known_ability(&"trample"))
	knight._run = 100.0
	var full := knight.take_impact(foes[0].health)
	_check(full > 3.5 and not knight.is_using_ability(), "a hard blow, once")
	_check(foes[1].health.current < foes[1].health.maximum, "and for the one next to it")
	_check(foes[2].health.fraction() == 1.0 and friend.health.fraction() == 1.0, "but nobody else")


func test_shields_stop_a_trampling_charge() -> void:
	await _prepare()
	game.research.complete(0, game.research.get_technology(&"knightly_orders"))
	game.research.complete(1, game.research.get_technology(&"shield_drill"))
	var knight := _unit(&"knight", 0, Vector3(0, 0, 0))
	var foes: Array[Unit] = [_unit(&"soldier", 1, Vector3(0, 0, -14)), _unit(&"soldier", 1, Vector3(2, 0, -14))]
	for foe in foes:
		foe.process_mode = Node.PROCESS_MODE_DISABLED
	await _ticks(20)
	foes[0].use_ability(foes[0].known_ability(&"shield_wall"))
	knight.use_ability(knight.known_ability(&"trample"))
	knight._run = 100.0
	_check(knight.take_impact(foes[0].health) == 1.0, "it breaks on them")
	_check(foes[1].health.fraction() == 1.0, "for all of them")


func test_horses_are_cheaper() -> void:
	await _prepare()
	var ours := _unit(&"soldier", 0, Vector3.ZERO).horse_price()
	var theirs := _unit(&"soldier", 1, Vector3(9, 0, 0)).horse_price()
	_check(ours.gold == roundi(theirs.gold * 0.6) and ours.food == roundi(theirs.food * 0.6), "%d rather than %d gold" % [ours.gold, theirs.gold])


func _prepare() -> void:
	await _clear()
	for faction in game.factions:
		if faction.id == &"dwarves":
			game._faction_of[1] = faction
	game.fog.enabled = false


func _unit(id: StringName, owner_id: int, at: Vector3) -> Unit:
	return game.entities.spawn_unit(game.get_unit_data(id), owner_id, at)
