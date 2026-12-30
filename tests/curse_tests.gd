extends MatchTest
## Vampirism and lycanthropy.


func test_a_bite_becomes_a_curse() -> void:
	await _clear()
	_set_hour(12.0)
	var unit := game.entities.spawn_unit(game.soldier, 0, Vector3.ZERO)
	var health := unit.health.maximum
	game.curses.infect(unit, Curse.Kind.VAMPIRISM)
	_check(unit.curse != null and not unit.curse.is_turned(), "a fever first")
	_check(unit.attacker.damage_multiplier < 1.0, "which weakens them")
	unit.curse.fever = 0.9999
	await _ticks(CurseSystem.INTERVAL + 2)
	_check(not unit.curse.is_turned(), "nobody turns by day")
	_set_hour(22.0)
	await _ticks(CurseSystem.INTERVAL * 2)
	_check(unit.curse.is_vampire(), "they turn at night")
	_check(unit.health.maximum > health, "and are tougher")
	_check(unit.squad.get_children().any(func(n: Node) -> bool: return n is MultiMeshInstance3D and n.multimesh.mesh == Curse.LOOKS[Curse.Kind.VAMPIRISM]), "with a cape, eyes and teeth")


func test_who_can_catch_it() -> void:
	await _clear()
	var worker := game.entities.spawn_unit(game.get_unit_data(&"worker"), 0, Vector3(4, 0, 0))
	var ram := game.entities.spawn_unit(game.get_unit_data(&"ram"), 0, Vector3(8, 0, 0))
	var unit := game.entities.spawn_unit(game.soldier, 0, Vector3.ZERO)
	_check(not game.curses.can_catch(ram), "machines don't")
	_check(not game.curses.can_catch(worker), "nor workers")
	_check(game.curses.can_catch(unit), "soldiers do")
	for id: StringName in MatchSettings.FACTIONS:
		var faction: Faction = load("res://data/factions/%s.tres" % id)
		_check(faction.is_human == (id in [&"empire", &"vikingr"]), "blood of %s" % id)
	game.curses.spread = CurseSystem.Spread.NEVER
	var vampire := game.entities.spawn_unit(game.get_unit_data(&"vampire"), game.neutral, Vector3(2, 0, 0))
	for i in 2000:
		game.curses.on_blow(vampire, unit, 0.0, 0)
	_check(unit.curse == null, "never means never")
	game.curses.spread = CurseSystem.Spread.COMMON
	for i in 2000:
		game.curses.on_blow(vampire, unit, 0.0, 0)
	_check(unit.curse != null and unit.curse.kind == Curse.Kind.VAMPIRISM, "otherwise it comes sooner or later")


func test_vampires_by_night_and_day() -> void:
	await _clear()
	_set_hour(23.0)
	var unit := game.entities.spawn_unit(game.soldier, 0, Vector3.ZERO)
	game.curses.turn(unit, Curse.Kind.VAMPIRISM)
	var strong := unit.attacker.damage_multiplier
	var fast: float = unit.mover.speed
	var foe := game.entities.spawn_unit(game.soldier, 1, Vector3(3, 0, 0))
	unit.health.take_damage(40.0, 0)
	unit.set_weariness(0.5)
	var before := unit.health.current
	game.combat.hit(unit.data.attack, unit.entity_id, foe.health, 1.0)
	_check(unit.health.current > before, "they drink from whom they hit")
	game.curses.on_blow(unit, foe, 0.0, 1)
	_check(unit.weariness < 0.5, "a kill quenches their thirst")
	_check(Curse.MIST in unit.abilities, "they can become mist")
	unit.use_ability(Curse.MIST)
	_check(unit.active == Curse.MIST and unit.mover.speed > fast, "and are faster as mist")
	game.entities.remove(foe.entity_id)
	_set_hour(24.0 + 12.0)
	await _ticks(CurseSystem.INTERVAL + 2)
	_check(unit.curse.in_sun and unit.curse.damage() == 1.0 and unit.attacker.damage_multiplier < strong, "in the sun they hit like anybody")
	foe = game.entities.spawn_unit(game.soldier, 1, Vector3(3, 0, 0))
	game._place_finished(&"keep", 0, Vector3(0, 0, 14))
	unit.health.take_damage(20.0, 0)
	unit.last_hurt = -100.0
	before = unit.health.current
	game.combat.hit(unit.data.attack, unit.entity_id, foe.health, 1.0)
	game.entities.remove(foe.entity_id)
	await _ticks(RecoverySystem.INTERVAL * 2)
	_check(unit.health.current == before, "but neither blood nor rest heals them")


func test_thirst_makes_them_bite_friends() -> void:
	await _clear()
	_set_hour(23.0)
	var unit := game.entities.spawn_unit(game.soldier, 0, Vector3.ZERO)
	var friend := game.entities.spawn_unit(game.soldier, 0, Vector3(3, 0, 0))
	game.curses.turn(unit, Curse.Kind.VAMPIRISM)
	unit.set_weariness(1.0)
	await _ticks(CurseSystem.INTERVAL + 5)
	_check(friend.health.fraction() < 1.0, "it bites the squad next to it")
	_check(friend.curse != null and unit.weariness < 0.6, "which is then ill, too")


func test_werewolves_change() -> void:
	await _clear()
	_set_hour(12.0)
	var unit := game.entities.spawn_unit(game.get_unit_data(&"archer"), 0, Vector3.ZERO)
	game.curses.turn(unit, Curse.Kind.LYCANTHROPY)
	_check(not unit.is_changed(), "people by day")
	var speed: float = unit.mover.speed
	var health := unit.health.maximum
	_set_hour(22.0)
	await _ticks(CurseSystem.INTERVAL + 2)
	_check(unit.is_changed() and unit.squad.multimesh.mesh == Curse.BEAST, "beasts at night")
	_check(unit.mover.speed > speed * 1.2 and unit.health.maximum > health * 1.3, "fast and tough")
	_check(unit.attacker.attack.projectile_speed == 0.0, "with claws in place of bows")
	unit.use_ability(Curse.CHANGE)
	_check(unit.is_changed(), "recruits have no say in it")
	var state := bytes_to_var(var_to_bytes(unit.save_state())) as Dictionary
	game.entities.remove(unit.entity_id)
	await _ticks(2)
	unit = game.entities.restore_unit(state)
	_check(unit.is_changed() and unit.squad.multimesh.mesh == Curse.BEAST and unit.attacker.attack.projectile_speed == 0.0, "survives a save")
	_set_hour(24.0 + 5.2)
	await _ticks(CurseSystem.INTERVAL + 2)
	_check(not unit.is_changed() and unit.squad.multimesh.mesh == unit.data.body_mesh and unit.attacker.attack == unit.data.attack, "people again in the morning")


func test_sergeants_change_at_will() -> void:
	await _clear()
	_set_hour(12.0)
	var unit := game.entities.spawn_unit(game.soldier, 0, Vector3.ZERO)
	unit.squad.rank = Curse.TAMED
	game.curses.turn(unit, Curse.Kind.LYCANTHROPY)
	game.commands.submit(AbilityCommand.new(0, PackedInt32Array([unit.entity_id]), &"change"))
	await _ticks(3)
	_check(unit.is_changed() and Curse.HOWL in unit.abilities, "by day as well")
	unit.set_weariness(1.0)
	await _ticks(CurseSystem.INTERVAL + 2)
	_check(not unit.is_changed(), "until it has worn them out")
	_set_hour(22.0)
	await _ticks(CurseSystem.INTERVAL + 2)
	_check(not unit.is_changed(), "and not at night unless they want to")
	_set_hour(24.0 * 3 + 22.0)
	_check(game.day_night.is_full_moon(), "but at full moon")
	await _ticks(CurseSystem.INTERVAL + 2)
	_check(unit.is_changed(), "everyone does")


func test_cures() -> void:
	await _clear()
	_set_hour(12.0)
	game._place_finished(&"shrine", 0, Vector3(0, 0, 10))
	var unit := game.entities.spawn_unit(game.soldier, 0, Vector3(0, 0, 2))
	game.curses.infect(unit, Curse.Kind.LYCANTHROPY)
	var hour := DayNight.DAY_LENGTH / 24.0
	await _until(func() -> bool: return unit.curse == null, hour * (CurseSystem.FEVER_HOURS + 1.0))
	_check(unit.curse == null, "a shrine breaks a fever")
	game.curses.turn(unit, Curse.Kind.LYCANTHROPY)
	await _ticks(CurseSystem.INTERVAL * 3)
	_check(unit.curse.treatment == 0.0, "but doesn't treat the turned without being asked")
	game.economy.account(0).gold = 1000.0
	game.commands.submit(CurseCommand.new(0, PackedInt32Array([unit.entity_id]), Curse.Choice.CURE))
	await _ticks(CurseSystem.INTERVAL * 3)
	_check(unit.curse.is_paid and game.economy.account(0).gold < 1000.0 - CurseSystem.CURE_GOLD, "that costs gold")
	unit.curse.treatment = 0.999
	await _ticks(CurseSystem.INTERVAL * 3)
	_check(unit.curse == null, "and takes a while")


func test_death_of_an_elder() -> void:
	await _clear()
	_set_hour(12.0)
	var free := game.entities.spawn_unit(game.soldier, 0, Vector3.ZERO)
	var proud := game.entities.spawn_unit(game.soldier, 0, Vector3(0, 0, 20))
	var beast := game.entities.spawn_unit(game.soldier, 0, Vector3(0, 0, -20))
	game.curses.turn(free, Curse.Kind.VAMPIRISM)
	game.curses.turn(proud, Curse.Kind.VAMPIRISM)
	game.curses.choose(proud, Curse.Choice.EMBRACE)
	game.curses.turn(beast, Curse.Kind.LYCANTHROPY)
	var elder := game.entities.spawn_unit(game.get_unit_data(&"ancient_vampire"), game.neutral, Vector3(3, 0, 0))
	elder.health.take_damage(99999.0, free.entity_id)
	await _ticks(3)
	_check(free.curse == null, "sets its kind free")
	_check(proud.curse != null and beast.curse != null, "but not who wants it so, nor another kind")


func test_what_others_think() -> void:
	await _clear()
	_set_hour(12.0)
	var unit := game.entities.spawn_unit(game.soldier, 0, Vector3.ZERO)
	var charm := game.charm_of(0)
	game.curses.turn(unit, Curse.Kind.VAMPIRISM)
	await _ticks(CurseSystem.INTERVAL + 2)
	_check(game.curses.is_dreaded(0, Vector3(5, 0, 0)) and not game.curses.is_dreaded(0, Vector3(60, 0, 0)), "nobody moves in next to them")
	_check(game.charm_of(0) == charm, "no shame in an illness")
	game.curses.choose(unit, Curse.Choice.EMBRACE)
	_check(game.charm_of(0) < charm, "but in embracing it")
	unit.health.take_damage(30.0, 0)
	unit.last_hurt = -100.0
	var mender := game.entities.spawn_unit(game.get_unit_data(&"mender"), 0, Vector3(3, 0, 0))
	await _ticks(4)
	_check(game.recovery.find_patient(mender, 10.0) != unit, "menders won't tend them")


func test_leading_a_beast() -> void:
	await _clear()
	_set_hour(22.0)
	var unit := game.entities.spawn_unit(game.soldier, 0, Vector3.ZERO)
	unit.squad.restore(6, Squad.THRESHOLDS[Curse.TAMED] * unit.data.cost.total() + 1.0)
	game.curses.turn(unit, Curse.Kind.LYCANTHROPY)
	controller.selection.replace([unit.selectable])
	controller.captain.take_over(unit)
	await _ticks(3)
	_check(unit.led() != null, "in person")
	var before: StringName = unit.led().weapon()
	unit.use_ability(Curse.CHANGE)
	_check(unit.is_changed() and unit.led().weapon() == &"claws", "with claws")
	unit.led().swap()
	_check(not unit.is_changed() and unit.led().weapon() == before, "the other weapon is being human")


func test_the_computer_copes() -> void:
	await _clear_for_ai()
	_set_hour(12.0)
	game._place_finished(&"keep", 1, Vector3(0, 0, -30))
	game._place_finished(&"shrine", 1, Vector3(20, 0, -30))
	var ill := game.entities.spawn_unit(game.soldier, 1, Vector3(-14, 0, -20))
	var turned := game.entities.spawn_unit(game.soldier, 1, Vector3(-20, 0, -14))
	game.curses.infect(ill, Curse.Kind.VAMPIRISM)
	game.curses.turn(turned, Curse.Kind.LYCANTHROPY)
	var ai := AiPlayer.new()
	ai.player_id = 1
	game.add_child(ai)
	await _until(func() -> bool: return turned.curse.is_embraced(), 20.0)
	_check(turned.curse.is_embraced(), "it embraces what can't be helped")
	await _until(func() -> bool: return ill.curse == null, 120.0)
	_check(ill.curse == null, "and has a fever seen to")


## Counted from the first midnight, so more than 24 is a later day.
func _set_hour(hour: float) -> void:
	game.time_played = (hour - DayNight.FIRST_HOUR) / 24.0 * DayNight.DAY_LENGTH
