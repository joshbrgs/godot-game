extends MatchTest
## What is different about the Vikingr: witches, landings, loot and axes.


func start_match() -> void:
	map = SKIRMISH
	MatchSettings.current = MatchSettings.new()
	MatchSettings.current.faction = &"vikingr"
	await super()
	await _clear()
	for faction in game.factions:
		if faction.id == &"empire":
			game._faction_of[1] = faction
	game.fog.enabled = false


func end_match() -> void:
	MatchSettings.current = MatchSettings.new()
	await super()


func test_witches_heal_and_curse() -> void:
	var witch := _unit(&"witch", 0, Vector3(0, 0, 8))
	var friend := _unit(&"berserker", 0, Vector3(3, 0, 8))
	var foe := _unit(&"soldier", 1, Vector3(0, 0, -1))
	_freeze([foe])
	friend.health.restore(friend.health.maximum * 0.9)
	await _ticks(20)
	_check(friend.health.fraction() > 0.9, "they heal")
	_check(witch.known_ability(&"winters_grip") != null and witch.known_ability(&"ravens_doom") == null, "and know one curse from the start")
	var speed := foe.mover.speed
	var rate := foe.attacker.rate
	game.commands.submit(AbilityCommand.new(0, PackedInt32Array([witch.entity_id]), &"winters_grip", foe.global_position))
	await _ticks(3)
	_check(foe.hex != null and foe.mover.speed < speed * 0.6 and foe.attacker.rate < rate * 0.75, "it slows them")
	_check(friend.hex == null, "but no friends")
	foe.process_mode = Node.PROCESS_MODE_INHERIT
	foe.lay_hex(foe.hex, 0, 0.1)
	await _ticks(6)
	_check(foe.hex == null and is_equal_approx(foe.mover.speed, speed), "and passes")


func test_ravens_doom() -> void:
	game.research.complete(0, game.research.get_technology(&"ravens_doom"))
	var witch := _unit(&"witch", 0, Vector3(0, 0, 8))
	_check(witch.known_ability(&"ravens_doom") != null and witch.known_ability(&"winters_grip") != null, "learned at the shrine")
	var foes: Array[Unit] = [_unit(&"soldier", 1, Vector3(0, 0, 0)), _unit(&"soldier", 1, Vector3(20, 0, 0))]
	foes[0].lay_hex(Hex.find(&"ravens_doom"), witch.entity_id)
	for foe in foes:
		game.combat.hit(witch.data.attack if witch.data.attack else game.get_unit_data(&"soldier").attack, 0, foe.health, 1.0)
	var harm := foes.map(func(u: Unit) -> float: return u.health.maximum - u.health.current)
	_check(is_equal_approx(harm[0], harm[1] * 1.25), "blows hurt more")
	_check(not foes[0].can_heal() and foes[1].can_heal(), "wounds stay open")
	foes[0].health.restore(2.0)
	await _ticks(60)
	_check(not foes[0].health.is_dead() and foes[0].health.current < 2.0, "it wastes them, but doesn't kill")
	var ram := _unit(&"ram", 1, Vector3(-20, 0, 0))
	ram.lay_hex(Hex.find(&"ravens_doom"), witch.entity_id)
	_check(ram.hex == null, "engines don't mind")


func test_ai_curses_a_crowd() -> void:
	var ai := AiPlayer.new()
	ai.player_id = 1
	game.add_child(ai)
	ai.set_physics_process(false)
	game._faction_of[1] = game.faction_of(0)
	var witch := _unit(&"witch", 1, Vector3.ZERO)
	var foes: Array[Unit] = [_unit(&"soldier", 0, Vector3(9, 0, 0)), _unit(&"soldier", 0, Vector3(9, 0, 2))]
	_freeze([witch])
	_freeze(foes)
	await _ticks(20)
	ai.army.use_abilities([witch])
	await _ticks(3)
	_check(foes.all(func(u: Unit) -> bool: return u.hex != null), "both of them")
	witch._waits.clear()
	ai.army.use_abilities([witch])
	await _ticks(3)
	_check(witch._waits.is_empty(), "and doesn't waste another on them")


func test_curses_are_saved() -> void:
	var foe := _unit(&"soldier", 1, Vector3.ZERO)
	foe.lay_hex(Hex.find(&"winters_grip"), 5, 4.0)
	foe.landfall_left = 3.0
	var state: Dictionary = bytes_to_var(var_to_bytes(foe.save_state()))
	game.entities.remove(foe.entity_id)
	await _ticks(2)
	game.entities.restore_unit(state)
	var again := game.entities.get_unit(state.id)
	_check(again.hex != null and again.hex.id == &"winters_grip" and again.hex_left > 3.5 and again.landfall_left > 2.5, "with the time left")


func test_loot_from_the_fallen() -> void:
	var purses: Array[float] = []
	for player_id in 2:
		var victim := _unit(&"soldier", 1 - player_id, Vector3(-30 + 60 * player_id, 0, 0))
		var killer := _unit(&"soldier" if player_id else &"berserker", player_id, victim.global_position + Vector3(0, 0, 40))
		var at := victim.global_position
		var worth := victim.data.cost.total()
		game.combat.hit(killer.data.attack, killer.entity_id, victim.health, 10000.0)
		await _ticks(1)
		var heap := game.spoils.heap_near(at, 4.0)
		_check(heap != null, "something is left")
		purses.append(heap.haul.gold / worth if heap else 0.0)
	_check(purses[0] > purses[1] * 1.35, "more for raiders, %.2f and %.2f" % purses)


func test_axes_split_shields() -> void:
	var wear: Array[float] = []
	for player_id in 2:
		var victim := _unit(&"soldier", 1, Vector3(-30 + 60 * player_id, 0, 0))
		var maiden := _unit(&"shieldmaiden", 0, victim.global_position + Vector3(3, 0, 0))
		_check(maiden.data.weapon == &"axe", "Shieldmaidens carry axes")
		if player_id:
			game.faction_of(0).splits_shields = false
		game.combat.hit(maiden.data.attack, maiden.entity_id, victim.health, 0.5)
		game.faction_of(0).splits_shields = true
		wear.append(victim.shield_wear)
	_check(wear[1] > 0.0 and is_equal_approx(wear[0], wear[1] * CombatSystem.SPLITS_SHIELDS), "twice as fast, %.3f and %.3f" % wear)


func test_landings() -> void:
	var raider := _unit(&"berserker", 0, Vector3.ZERO)
	var usual := [raider.mover.speed, raider.attacker.damage_multiplier]
	raider.storm_ashore()
	_check(is_equal_approx(raider.mover.speed, usual[0] * 1.2) and is_equal_approx(raider.attacker.damage_multiplier, usual[1] * 1.2), "stronger")
	raider.landfall_left = 0.05
	await _ticks(4)
	_check(is_equal_approx(raider.mover.speed, usual[0]) and is_equal_approx(raider.attacker.damage_multiplier, usual[1]), "for a while")
	var other := _unit(&"soldier", 1, Vector3(9, 0, 0))
	other.storm_ashore()
	_check(other.landfall_left == 0.0, "nobody else")


func test_boats() -> void:
	var boats: Array[Unit] = [_unit(&"fishing_boat", 0, Vector3.ZERO), _unit(&"fishing_boat", 1, Vector3(20, 0, 0))]
	_check(is_equal_approx(boats[0].mover.speed, boats[1].mover.speed * 1.2), "quicker")
	_check(is_equal_approx(boats[0].health.maximum, boats[1].health.maximum * 1.25), "and sturdier")


func _freeze(units: Array[Unit]) -> void:
	for unit in units:
		unit.process_mode = Node.PROCESS_MODE_DISABLED


func _unit(id: StringName, owner_id: int, at: Vector3) -> Unit:
	return game.entities.spawn_unit(game.get_unit_data(id), owner_id, at)
