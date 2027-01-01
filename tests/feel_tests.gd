extends MatchTest
## What a fight feels like in person: blows that one sees coming, soldiers who flinch and fall. And the play log.


func start_match() -> void:
	await super()
	await _clear()


func test_blows_at_a_captain_are_announced() -> void:
	var unit := _unit(&"soldier", 0, Vector3(0, 0, 6))
	unit.squad.restore(1, 0.0)
	await _lead(unit)
	var warnings: Array[float] = []
	game.combat.winding_up.connect(func(_attacker: Unit, _captain: Unit, seconds: float) -> void: warnings.append(seconds))
	var enemy := _unit(&"soldier", 1, Vector3(0, 0, 4.4))
	await _until(func() -> bool: return enemy.attacker.is_raising(), 4.0)
	_check(warnings.size() == 1 and enemy.attacker.warns, "the weapon goes up")
	_check(unit.health.fraction() == 1.0, "and nothing has happened yet")
	await _ticks(6)
	_check(enemy.attacker.raised() > 0.3 and enemy.attacker.is_striking(), "higher and higher, %.2f" % enemy.attacker.raised())
	await _ticks(12)
	_check(unit.health.fraction() < 1.0 and enemy.attacker.raised() <= 0.0, "then it comes down")
	var rest := enemy.attacker.cooldown_left
	_check(rest > 0.0 and rest < enemy.attacker.attack.cooldown, "which counts towards the time between two, %.2f" % rest)


func test_stepping_back_in_time() -> void:
	var unit := _unit(&"soldier", 0, Vector3(0, 0, 6))
	unit.squad.restore(1, 0.0)
	await _lead(unit)
	var enemy := _unit(&"soldier", 1, Vector3(0, 0, 4.4))
	await _until(func() -> bool: return enemy.attacker.is_raising(), 4.0)
	unit.global_position += Vector3(0, 0, 3.5)
	await _until(func() -> bool: return not enemy.attacker.is_raising(), 2.0)
	_check(unit.health.fraction() == 1.0, "out of reach")
	_check(enemy.attacker.cooldown_left < enemy.attacker.attack.cooldown / 2.0, "but the next one comes soon")


func test_others_fight_as_before() -> void:
	var unit := _unit(&"soldier", 0, Vector3(0, 0, 3))
	var enemy := _unit(&"soldier", 1, Vector3(0, 0, 1))
	var warned := [false]
	game.combat.winding_up.connect(func(_a: Unit, _b: Unit, _s: float) -> void: warned[0] = true)
	await _until(func() -> bool: return unit.health.fraction() < 1.0 and enemy.health.fraction() < 1.0, 4.0)
	_check(unit.health.fraction() < 1.0 and not warned[0], "without any warning")


func test_backing_away_is_slow() -> void:
	var unit := _unit(&"soldier", 0, Vector3(0, 0, 0))
	await _lead(unit)
	var way := func(direction: Vector3) -> float:
		var from := unit.global_position
		for i in 20:
			game.commands.submit(SteerCommand.new(0, unit.entity_id, direction, 0.0, true, false))
			await _ticks(1)
		return unit.global_position.distance_to(from)
	var ahead: float = await way.call(Vector3.FORWARD)
	await way.call(Vector3.ZERO) # Coming to a stop takes a moment; see LedState.SLOWING.
	var back: float = await way.call(Vector3.BACK)
	_check(back < ahead * 0.85 and back > 0.5, "%.1f back and %.1f ahead" % [back, ahead])


func test_the_dead_fall_over() -> void:
	var enemy := _unit(&"soldier", 1, Vector3(0, 0, 3.4))
	var unit := _unit(&"soldier", 0, Vector3(0, 0, 6))
	unit.squad.restore(1, 0.0)
	await _lead(unit)
	await _ticks(FogSystem.INTERVAL + 2)
	var before := enemy.squad.alive
	var felled := [0]
	game.combat.captain_felled.connect(func(_a: Unit, _b: Unit) -> void: felled[0] += 1)
	enemy.health.take_damage(enemy.health.maximum / before - 1.0, 0)
	_check(game.reactions.bodies.is_empty() and enemy.squad.alive == before, "one of them is nearly dead")
	for i in 8: # Whoever stands there, hurt or not.
		if enemy.squad.alive == before:
			unit.attacker.cooldown_left = 0.0
			unit.health.heal(1000.0)
			var at := enemy.squad.stands_at(enemy.squad.closest_to(unit.global_position))
			unit.global_position = at + Vector3(0, 0, 1.3)
			await _ticks(1)
			game.commands.submit(BlowCommand.new(0, unit.entity_id, 0.0, 0.0, 1.0))
			await _ticks(10)
	_check(enemy.squad.alive < before and felled[0] == 1, "felled by hand")
	_check(game.reactions.bodies.size() == before - enemy.squad.alive, "and lies there")
	_check(enemy.squad.struck == -1, "that blow is over")
	enemy.health.take_damage(1e6, unit.entity_id)
	await _ticks(25)
	_check(game.reactions.bodies.size() == before, "all of them, %d" % game.reactions.bodies.size())
	var body := game.reactions.bodies[0]
	# Up close the soldiers are drawn with bones, and those fall down by themselves (see RiggedSquad.corpse).
	_check(body.global_basis.y.y < 0.3 or body.has_meta(&"falls_itself"), "flat on the ground")


func test_nobody_sees_what_happens_in_the_fog() -> void:
	game.fog.enabled = true
	var enemy := _unit(&"soldier", 1, Vector3(45, 0, 45))
	await _ticks(FogSystem.INTERVAL + 2)
	enemy.health.take_damage(1e6, 0)
	await _ticks(2)
	_check(game.reactions.bodies.is_empty(), "no body")


func test_the_play_log() -> void:
	var path := "user://play_logs_test/one"
	_check(not game.play_log.is_on(), "never by itself in tests")
	game.play_log.begin(path)
	var unit := _unit(&"soldier", 0, Vector3(0, 0, 6))
	unit.squad.restore(1, 0.0)
	await _lead(unit)
	var enemy := _unit(&"soldier", 1, Vector3(0, 0, 4.0))
	await _until(func() -> bool: return unit.health.fraction() < 1.0, 4.0)
	for i in 3:
		EventBus.notice.emit(0, "Not here")
	game.play_log.mark()
	enemy.health.take_damage(1e6, unit.entity_id)
	await get_tree().process_frame
	var text := "\n".join(game.play_log.lines)
	_check("Begins" in text and "Got the first" in text, "the beginning")
	_check("\"Not here\"" in text and "for the 3rd time" in text, "what the player was told, and how often")
	_check("MARK 1" in text and "in a fight" in text, "the mark, and where")
	await _until(func() -> bool: return FileAccess.get_file_as_string(path + ".csv").count("\n") > 1, 3.0)
	var table := FileAccess.get_file_as_string(path + ".csv").split("\n", false)
	_check(table.size() == 2 and table[0].count(",") == table[1].count(","), "a line for the first minute")
	game.play_log._exit_tree()
	_check("Left after" in FileAccess.get_file_as_string(path + ".txt"), "and all of it in the file")
	for ending: String in [".txt", ".csv"]:
		DirAccess.remove_absolute(path + ending)
	DirAccess.remove_absolute(path.get_base_dir())


func _unit(id: StringName, owner_id: int, at: Vector3) -> Unit:
	return game.entities.spawn_unit(game.get_unit_data(id), owner_id, game.navigation.closest_point(at))


func _lead(unit: Unit) -> void:
	await _ticks(5)
	game.commands.submit(LeadCommand.new(0, unit.entity_id, true))
	await _ticks(2)
