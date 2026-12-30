extends MatchTest


func test_soldiers_fall_for_good() -> void:
	await _clear()
	var unit := game.entities.spawn_unit(game.soldier, 0, Vector3.ZERO)
	var each := unit.health.maximum / 6
	_check(unit.squad.alive == 6, "starts with six")
	unit.health.take_damage(each * 0.5, 0)
	_check(unit.squad.alive == 6, "a wound kills nobody")
	unit.health.take_damage(each * 2.0, 0)
	_check(unit.squad.alive == 4 and unit.squad.multimesh.visible_instance_count == 4, "two fall")
	_check(is_equal_approx(unit.attacker.damage_multiplier, 4.0 / 6.0), "the rest hit less hard")
	unit.health.heal(1000.0)
	_check(unit.squad.alive == 4 and is_equal_approx(unit.health.current, each * 4), "healing brings nobody back")
	game.research.complete(0, game.research.get_technology(&"hardened_mail"))
	_check(unit.squad.alive == 4 and is_equal_approx(unit.health.maximum, each * 4 * 1.15), "nor does research")
	unit.health.take_damage(1000.0, 0)
	_check(unit.health.is_dead(), "and the last ones can die")


func test_kills_earn_ranks() -> void:
	await _clear()
	var unit := game.entities.spawn_unit(game.soldier, 0, Vector3.ZERO)
	var health := unit.health.maximum
	for i in 5:
		var victim := game.entities.spawn_unit(game.soldier, 1, Vector3(3, 0, i))
		game.combat.hit(unit.data.attack, unit.entity_id, victim.health, 1000.0)
	_check(unit.squad.rank == 2 and unit.squad.rank_name() == "Sergeant", "five squads make a sergeant (%d)" % unit.squad.rank)
	_check(is_equal_approx(unit.health.maximum, health * 1.24), "tougher")
	_check(absf(unit.attacker.damage_multiplier - 1.16) < 0.01, "and stronger (%s)" % unit.attacker.damage_multiplier)
	_check((unit.get_node("RankBadge") as Node3D).visible, "wears a badge")
	unit.squad.learn(100000.0)
	_check(unit.squad.rank_name() == "Captain", "nothing above captain")


func test_partial_kills_count() -> void:
	await _clear()
	var unit := game.entities.spawn_unit(game.soldier, 0, Vector3.ZERO)
	var victim := game.entities.spawn_unit(game.soldier, 1, Vector3(3, 0, 0))
	game.combat.hit(unit.data.attack, unit.entity_id, victim.health, victim.health.maximum / 2 / 10.0)
	_check(victim.squad.alive == 3 and is_equal_approx(unit.squad.experience, 30.0), "half a squad, half its worth (%s)" % unit.squad.experience)


func test_veterans_beat_recruits() -> void:
	await _clear()
	var veteran := game.entities.spawn_unit(game.soldier, 0, Vector3(0, 0, 3))
	veteran.squad.learn(300.0)
	var recruit := game.entities.spawn_unit(game.soldier, 1, Vector3(0, 0, -3))
	var id := recruit.entity_id
	veteran.issue_order(UnitOrder.attack(id))
	await _until(func() -> bool: return game.entities.get_unit(id) == null, 40.0)
	_check(game.entities.get_unit(id) == null and is_instance_valid(veteran), "experience decides an even fight")
