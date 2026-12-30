extends MatchTest
## Levels, stats and skills of whoever the player is in person.


func test_deeds_bring_levels() -> void:
	await _clear()
	var captain := await _lead(&"soldier", Vector3(0, 0, 0))
	var other := _unit(&"soldier", 0, Vector3(30, 0, 0))
	var foes := [_unit(&"archer", 1, Vector3(0, 0, -2)), _unit(&"archer", 1, Vector3(30, 0, -2))]
	for foe: Unit in foes:
		foe.process_mode = Node.PROCESS_MODE_DISABLED
	var me := game.characters.of(0)
	game.combat.hit(other.data.attack, other.entity_id, foes[1].health, 1000.0)
	_check(me.experience == 0.0, "nothing for what others do")
	game.combat.hit(captain.data.attack, captain.entity_id, foes[0].health, 1000.0)
	_check(me.experience > 20.0 and me.level == 1, "but for one's own squad (%.0f)" % me.experience)
	game.characters.earn(0, CharacterSystem.FIRST_LEVEL + CharacterSystem.FIRST_LEVEL + CharacterSystem.HARDER)
	_check(me.level == 3 and me.stat_points == 4 and me.skill_points == 2, "two levels at once (%d)" % me.level)
	var left := me.experience
	_check(left > 0.0, "and something left")
	game.commands.submit(FallCommand.new(0))
	await _ticks(2)
	_check(me.level == 3 and me.experience == 0.0, "falling never costs a level")
	_check(game.characters.of(1).level == 1, "the others have nothing of it")


func test_points_are_spent() -> void:
	await _clear()
	var captain := await _lead(&"soldier", Vector3(0, 0, 0))
	var me := game.characters.of(0)
	var pace := captain.mover.speed
	game.commands.submit(SpendPointCommand.new(0, false, CharacterSystem.Stat.AGILITY))
	await _ticks(2)
	_check(me.stats[CharacterSystem.Stat.AGILITY] == CharacterSystem.FIRST, "not without points")
	me.stat_points = 3
	me.skill_points = 1
	for i in 2:
		game.commands.submit(SpendPointCommand.new(0, false, CharacterSystem.Stat.AGILITY))
	game.commands.submit(SpendPointCommand.new(0, true, CharacterSystem.Skill.CLEAVE))
	game.commands.submit(SpendPointCommand.new(0, true, CharacterSystem.Skill.HEAVY_HAND))
	game.commands.submit(SpendPointCommand.new(0, true, CharacterSystem.Skill.QUICK_GUARD))
	await _ticks(2)
	_check(me.stat_points == 1 and me.stats[CharacterSystem.Stat.AGILITY] == CharacterSystem.FIRST + 2, "two points")
	_check(captain.mover.speed > pace * 1.02, "quicker at once")
	_check(me.skills.keys() == [CharacterSystem.Skill.HEAVY_HAND] and me.skill_points == 0, "one skill, and in order")
	game.commands.submit(LeadCommand.new(0, captain.entity_id, false))
	await _ticks(3)
	_check(is_equal_approx(captain.mover.speed, pace), "only while leading")


func test_stats_and_skills_do_something() -> void:
	await _clear()
	var captain := await _lead(&"soldier", Vector3(0, 0, 0))
	var me := game.characters.of(0)
	var plain := await _blow(captain)
	_check(plain[0] > 0.0 and plain[1] == 0.0, "one enemy at a time")
	me.stats[CharacterSystem.Stat.MIGHT] += 5
	me.skills[CharacterSystem.Skill.CLEAVE] = true
	var strong := await _blow(captain)
	_check(is_equal_approx(strong[0], plain[0] * 1.3), "stronger (%.1f, %.1f)" % [plain[0], strong[0]])
	_check(is_equal_approx(strong[1], strong[0] * CharacterSystem.CLEFT), "and through to the next (%.1f)" % strong[1])
	var bolt := game.archer.attack
	var before := captain.health.current
	game.combat.hit(bolt, 0, captain.health, 1.0)
	var usual := before - captain.health.current
	me.stats[CharacterSystem.Stat.VIGOUR] += 5
	before = captain.health.current
	game.combat.hit(bolt, 0, captain.health, 1.0)
	_check(is_equal_approx(before - captain.health.current, usual / 1.25), "tougher")
	me.skills[CharacterSystem.Skill.DEEP_QUIVER] = true
	_check(game.characters.quiver(0) == Unit.QUIVER + 12 and game.characters.quiver(1) == Unit.QUIVER, "more arrows")
	me.skills[CharacterSystem.Skill.SECOND_WIND] = true
	captain.last_hurt = game.time_played - CharacterSystem.CATCH_BREATH
	before = captain.health.current
	await _ticks(35)
	_check(captain.health.current > before + captain.health.maximum * 0.008, "catches their breath")
	me.stats[CharacterSystem.Stat.PRESENCE] += 5
	me.skills[CharacterSystem.Skill.SILVER_TONGUE] = true
	_check(game.charm_of(0) > 0.35 and game.charm_of(1) == 0.0, "and good with words")


func test_characters_are_saved() -> void:
	game.characters.earn(0, CharacterSystem.FIRST_LEVEL + 70.0)
	game.characters.raise(0, CharacterSystem.Stat.VIGOUR)
	game.characters.learn(0, CharacterSystem.Skill.STEADY_DRAW)
	var again := CharacterSystem.new()
	again.setup(game)
	again.load_state(game.characters.save_state().duplicate(true))
	var me := again.of(0)
	_check(me.level == 2 and is_equal_approx(me.experience, 70.0) and me.stat_points == 1 and me.skill_points == 0, "level and points")
	_check(me.stats[CharacterSystem.Stat.VIGOUR] == CharacterSystem.FIRST + 1 and again.has(0, CharacterSystem.Skill.STEADY_DRAW), "and choices")
	again.free()


## The harm that a full blow does to the one in front, and to the one beside them.
func _blow(captain: Unit) -> Array[float]:
	var ahead := -captain.global_basis.z
	var foes: Array[Unit] = []
	for at: Vector3 in [captain.global_position + ahead * 1.6, captain.global_position + ahead * 2.0 + captain.global_basis.x * 0.5]:
		var foe := _unit(&"troll", 1, at)
		foe.process_mode = Node.PROCESS_MODE_DISABLED
		foes.append(foe)
	await _ticks(2)
	captain.attacker.cooldown_left = 0.0
	captain.squad.company().mates.clear() # Nobody helps.
	var before := foes.map(func(f: Unit) -> float: return f.health.current)
	game.commands.submit(BlowCommand.new(0, captain.entity_id, captain.rotation.y, 0.0, 1.0))
	await _ticks(2)
	var harm: Array[float] = []
	for i in 2:
		harm.append(before[i] - foes[i].health.current)
		game.entities.remove(foes[i].entity_id)
	harm.sort()
	harm.reverse()
	await _ticks(2)
	return harm


func _lead(type_id: StringName, at: Vector3) -> Unit:
	var unit := _unit(type_id, 0, at)
	game.commands.submit(LeadCommand.new(0, unit.entity_id, true))
	await _ticks(3)
	return unit


func _unit(type_id: StringName, player_id: int, at: Vector3) -> Unit:
	return game.entities.spawn_unit(game.get_unit_data(type_id), player_id, at)
