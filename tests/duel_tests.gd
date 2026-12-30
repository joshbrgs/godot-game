extends FightTest
## Blows and guards from each side, and spells in both hands.


func _blow_from(unit: Unit, side: int, power := 1.0) -> void:
	unit.attacker.cooldown_left = 0.0
	game.commands.submit(BlowCommand.new(0, unit.entity_id, 0.0, 0.0, power, false, side))
	await _ticks(14)


## An enemy who strikes at the captain from that side, right now.
func _hurt_by(unit: Unit, enemy: Unit, side: int, guard: int, age := 1.0) -> float:
	var before := unit.health.current
	unit.led().steer(Vector3.ZERO, unit.rotation.y, false, false)
	unit.led().steer(Vector3.ZERO, unit.rotation.y, false, true, guard)
	unit.led()._guarding = age
	enemy.attacker.warns = true
	enemy.attacker.side = side
	game.combat.hit(enemy.data.attack, enemy.entity_id, unit.health, 1.0)
	var lost := before - unit.health.current
	unit.health.heal(1000.0)
	return lost


func test_blows_come_from_where_one_wants() -> void:
	var unit := await _captain()
	var right := _dummy(unit, Vector3(0.75, 0, -1.2))
	var left := _dummy(unit, Vector3(-0.75, 0, -1.2))
	await _ticks(4)
	await _blow_from(unit, Swing.Side.RIGHT)
	_check(_harmed == ([right] as Array[Unit]), "from the right it meets that one first")
	_harmed.clear()
	await _blow_from(unit, Swing.Side.LEFT)
	_check(_harmed == ([left] as Array[Unit]), "and from the left the other one")
	_harmed.clear()
	await _blow_from(unit, Swing.Side.ABOVE)
	_check(_harmed.is_empty(), "from above it goes between them")
	var far := _dummy(unit, Vector3(0, 0, -1.72))
	await _ticks(4)
	await _blow_from(unit, Swing.Side.ABOVE)
	var short := _harmed.size()
	await _blow_from(unit, Swing.Side.THRUST)
	_check(far in _harmed and _harmed.size() > short, "a thrust gets further")
	var axe := Arms.find(&"axe")
	_check(axe.pick(Swing.Side.THRUST, false) == Swing.Side.RIGHT and Arms.find(&"spear").pick(Swing.Side.LEFT, false) == Swing.Side.THRUST, "not everything can do everything")


func test_guards_have_a_side() -> void:
	var unit := await _captain()
	await _take(Arms.NOTHING, true)
	var enemy := _dummy(unit, Vector3(0, 0, -1.2), &"soldier")
	await _ticks(4)
	var open := _hurt_by(unit, enemy, Swing.Side.LEFT, Swing.Side.RIGHT)
	var met := _hurt_by(unit, enemy, Swing.Side.LEFT, Swing.Side.LEFT)
	var easy := _hurt_by(unit, enemy, Swing.Side.LEFT, Swing.ANY)
	print("  %.1f %.1f %.1f" % [open, met, easy])
	_check(met < easy and easy < open * 0.7 and met < open * 0.25, "the right side counts")
	_check(_hurt_by(unit, enemy, Swing.Side.ABOVE, Swing.Side.ABOVE, 0.05) == 0.0 and enemy.attacker.cooldown_left > 0.0, "just in time it does nothing")
	_check(_hurt_by(unit, enemy, Swing.Side.ABOVE, Swing.Side.LEFT, 0.05) > 0.0, "but not on the wrong side")
	await _take(Arms.SHIELD, true)
	_check(is_equal_approx(_hurt_by(unit, enemy, Swing.Side.LEFT, Swing.Side.RIGHT), _hurt_by(unit, enemy, Swing.Side.LEFT, Swing.Side.LEFT)), "a shield covers all of them")


func test_they_hold_up_theirs() -> void:
	var unit := await _captain()
	var enemy := _dummy(unit, Vector3(0, 0, -1.2), &"soldier")
	await _ticks(4)
	var lost: Array[float] = []
	for side: int in [Swing.Side.RIGHT, Swing.Side.LEFT]:
		enemy.attacker.ward = Swing.Side.RIGHT
		enemy.health.heal(1000.0)
		var before := enemy.health.current
		await _blow_from(unit, side, 0.0)
		lost.append(before - enemy.health.current)
	_check(lost[0] > 0.0 and lost[0] < lost[1] * 0.5, "%s" % [lost])
	await _take(&"maul")
	enemy.attacker.ward = Swing.Side.ABOVE
	enemy.health.heal(1000.0)
	await _blow_from(unit, Swing.Side.ABOVE)
	_check(enemy.health.fraction() < 0.5 or enemy.health.is_dead(), "a maul comes through")


func test_they_choose_sides_in_a_fight() -> void:
	var unit := await _captain()
	var enemy := _unit(&"soldier", 1, unit.global_position + Vector3(0, 0, -2.0), 1)
	var blows := {}
	var wards := {}
	for i in 600:
		unit.health.heal(1000.0)
		if enemy.attacker.is_raising():
			blows[enemy.attacker.side] = true
			_check(enemy.attacker.ward == Swing.ANY, "nobody strikes and guards at once") if enemy.attacker.ward != Swing.ANY else null
		elif enemy.attacker.ward != Swing.ANY:
			wards[enemy.attacker.ward] = true
		await _ticks(1)
	_check(blows.size() >= 3 and wards.size() >= 2, "from %s, guards at %s" % [blows.keys(), wards.keys()])
	var spear := _unit(&"spearman", 1, Vector3(20, 0, 0), 1)
	for i in 20:
		_check(spear.attacker._pick_side() in [Swing.Side.THRUST, Swing.Side.ABOVE], "spears thrust") if i == 0 else null


func test_spells_in_both_hands() -> void:
	var unit := await _captain()
	game.commands.submit(HoldCommand.new(0, 0, false, &"fireball"))
	await _ticks(2)
	_check(unit.led().weapon() == &"sword", "nobody taught them that")
	await _take(&"firebolt", true)
	_check(unit.led().weapon() == &"sword" and unit.led().off_hand() == &"firebolt" and unit.led().strikes_left(), "sword and spell")
	var enemy := _dummy(unit, Vector3(0, 0, -9), &"troll")
	await _ticks(4)
	await _blow(unit, 0.0, 0.5, true)
	_check(game.characters.magicka(0) == 100.0 and enemy.health.fraction() == 1.0, "half gathered is nothing")
	await _blow(unit, 0.0, 1.0, true)
	await _ticks(10)
	_check(enemy.health.fraction() < 1.0, "a bolt from the left")
	_check(game.characters.magicka(0) < 95.0, "for some magicka, %.0f" % game.characters.magicka(0))
	game.tomes.learn(0, game.tomes.spell(&"fireball"))
	game.tomes.learn(0, game.tomes.spell(&"thunderbolt"))
	await _take(&"fireball")
	await _take(&"thunderbolt", true)
	_check(unit.led().weapon() == &"fireball" and unit.led().off_hand() == &"thunderbolt", "a spell in each hand")
	game.characters.of(0).magicka = 100.0
	enemy.health.heal(1000.0)
	await _blow(unit, 0.0, 1.0, false)
	await _ticks(12)
	var burnt := enemy.health.current
	_check(burnt < enemy.health.maximum, "fire from the right")
	unit.led()._left_cooldown = 0.0
	if not enemy.health.is_dead():
		await _blow(unit, 0.0, 1.0, true)
		_check(enemy.health.current < burnt, "and lightning from the left")
	var before := game.characters.magicka(0)
	_check(before < 20.0, "that was nearly all")
	unit.attacker.cooldown_left = 0.0
	await _blow(unit, 0.0, 1.0)
	_check(game.characters.magicka(0) >= before, "too little for another")
	await _ticks(60)
	_check(game.characters.magicka(0) > before + 5.0, "it comes back")
	var state: Dictionary = bytes_to_var(var_to_bytes(game.characters.save_state()))
	var saved := game.characters.magicka(0)
	game.characters.of(0).magicka = 0.0
	game.characters.load_state(state)
	_check(is_equal_approx(game.characters.magicka(0), saved) and game.characters.held(0, 0, true) == &"thunderbolt", "saved")


func test_other_spells_by_hand() -> void:
	var unit := await _captain()
	for id: StringName in [&"blink", &"vanish", &"spirit_wolves"]:
		game.tomes.learn(0, game.tomes.spell(id))
	await _take(&"healing_hands")
	unit.health.take_damage(unit.health.maximum * 0.5, 0)
	await _blow(unit)
	_check(unit.health.fraction() > 0.6, "healed")
	game.characters.of(0).magicka = 100.0
	await _take(&"blink")
	var from := unit.global_position
	await _blow(unit, -0.12)
	_check(unit.led() != null and unit.global_position.distance_to(from) > 5.0, "over there at once, and still oneself")
	game.characters.of(0).magicka = 100.0
	await _take(&"vanish")
	await _blow(unit)
	_check(unit.is_hidden(), "unseen")
	game.characters.of(0).magicka = 100.0
	await _take(&"spirit_wolves")
	var count := game.entities.units_of(0).size()
	await _blow(unit)
	_check(game.entities.units_of(0).size() == count + 2, "wolves")
	_check(unit.can_use(game.tomes.spell(&"blink")), "casters don't have to rest for it")
	for spell in Arms.SPELLS:
		_check(spell.effort > 0.0 and spell.effort <= CharacterSystem.MAGICKA, "%s can be paid for" % spell.id)


func test_choosing_by_hand() -> void:
	var unit := _unit(&"soldier", 0, Vector3.ZERO)
	await _ticks(4)
	controller.captain.take_over(unit)
	await _ticks(6)
	var captain := controller.captain
	var sword := Arms.find(&"sword")
	captain._flick = Vector2(0.2, 0.02)
	_check(captain._choose_side(sword, false, Swing.ANY, true, 0.0) == Swing.Side.LEFT, "a flick to the left")
	captain._flick = Vector2(0.0, 0.2)
	_check(captain._choose_side(sword, false, Swing.ANY, true, 0.0) == Swing.Side.ABOVE, "up")
	_check(captain._choose_side(sword, false, Swing.Side.LEFT, false, 0.9) == Swing.Side.LEFT, "looking around later changes nothing")
	captain._flick = Vector2.ZERO
	_check(captain._choose_side(sword, false, Swing.Side.RIGHT, true, 0.0) == Swing.Side.LEFT, "otherwise back and forth")
	captain.let_go()
