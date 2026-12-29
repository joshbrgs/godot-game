extends MatchTest
## Ancient tomes, the spells in them, and what soldiers learn by doing.


func test_spells_are_sound() -> void:
	for spell in game.tomes.spells:
		_check(spell.is_spell() or spell.hides, "%s does something" % spell.id)
		_check(spell.icon != null and spell.description != "" and not spell.units.is_empty(), "%s is known" % spell.id)
		_check(ResourceLoader.exists("res://art/sounds/%s_1.wav" % spell.sound), "%s is heard" % spell.id)
		_check(spell.summons == null or game.get_unit_data(spell.summons.id) == spell.summons, "%s brings someone" % spell.id)


func test_whoever_gets_there_learns() -> void:
	await _clear()
	game.fog.enabled = true
	var at := Vector3(24, 0, 24)
	game.fog.explore(0, at, 12.0)
	game.fog.update_all()
	var caster := _unit(&"stormcaller", 0, at + Vector3(20, 0, 0))
	var fireball := game.tomes.spell(&"fireball")
	game.tomes.place(at, fireball, 1)
	var guards := game.entities.units_of(game.neutral)
	_check(guards.size() == 2, "the dead keep watch")
	_check(game.tomes.wanted_by(0).size() == 1 and game.tomes.wanted_by(1).is_empty(), "one has to know where")
	for guard: Unit in guards:
		guard.stance = Unit.Stance.HOLD
		guard.health.set_maximum(5000.0)
	var scout := _unit(&"rider", 0, at + Vector3(1, 0, 0))
	await _ticks(25)
	_check(not game.tomes.knows(0, fireball), "not while they are there")
	for guard: Unit in guards:
		game.entities.remove(guard.entity_id)
	scout.health.restore(scout.health.maximum)
	await _ticks(25)
	_check(game.tomes.knows(0, fireball) and not game.tomes.knows(1, fireball), "then it is read")
	_check(caster.known_ability(&"fireball") == fireball and scout.known_ability(&"fireball") == null, "all casters know it")
	_check(_unit(&"stormcaller", 0, Vector3(24, 0, 0)).known_ability(&"fireball") != null, "later ones too")
	_check(game.tomes.all().is_empty(), "and it is gone")


func test_spells_hurt_enemies_where_aimed() -> void:
	await _clear()
	var caster := _caster([&"thunderbolt", &"northern_wrath", &"fireball"])
	var other := _unit(&"stormcaller", 0, Vector3(3, 0, 3))
	other.stance = Unit.Stance.HOLD
	var near := _target(1, Vector3(0, 0, -11))
	var beside := _target(1, Vector3(2, 0, -11))
	var far := _target(1, Vector3(10, 0, -11))
	var friend := _target(0, Vector3(0, 0, -12))
	await _ticks(4)
	game.commands.submit(AbilityCommand.new(0, PackedInt32Array([other.entity_id, caster.entity_id]), &"thunderbolt", near.global_position))
	await _ticks(2)
	_check(near.health.fraction() < 1.0 and beside.health.fraction() < 1.0, "a group at once")
	_check(far.health.fraction() == 1.0 and friend.health.fraction() == 1.0, "nobody else")
	var thunder := caster.known_ability(&"thunderbolt")
	_check(not caster.can_use(thunder) and other.can_use(thunder), "one casts, the other keeps it for later")
	_check(is_equal_approx(_flat_distance(caster.aim(thunder, Vector3(0, 0, -100)), caster.global_position), 13.0), "as far as it reaches")
	var before := near.health.current
	_cast(caster, &"northern_wrath", near.global_position)
	await _until(func() -> bool: return near.health.current < before - 20.0, 4.0)
	_check(near.health.current < before - 20.0, "ice falls from the sky")
	before = near.health.current
	_cast(caster, &"fireball", near.global_position)
	await _until(func() -> bool: return near.health.current < before - 40.0, 4.0)
	_check(near.health.current < before - 40.0, "fire flies")
	_check(friend.health.fraction() == 1.0, "and both spare friends")


func test_summoned_help_for_a_while() -> void:
	await _clear()
	var caster := _caster([&"spirit_wolves"])
	var population := game.economy.population(0)
	_cast(caster, &"spirit_wolves")
	await _ticks(2)
	var wolves := game.entities.units_of(0).filter(func(u: Unit) -> bool: return u.data.id == &"spirit_wolf")
	_check(wolves.size() == 2 and game.economy.population(0) == population, "two packs, who need no home")
	_check(not Garrison.may_enter(wolves[0].data), "nor a post")
	await _until(func() -> bool: return _ids(&"spirit_wolf").is_empty(), 42.0)
	_check(_ids(&"spirit_wolf").is_empty(), "gone again")


func test_healing_blinking_and_hiding() -> void:
	await _clear()
	var caster := _caster([&"healing_spring", &"blink", &"vanish"])
	var friend := _unit(&"rider", 0, Vector3(4, 0, 0))
	friend.health.restore(friend.health.maximum * 0.6)
	await _ticks(4)
	_cast(caster, &"healing_spring")
	await _ticks(2)
	_check(friend.health.fraction() > 0.85, "friends feel better")
	_cast(caster, &"blink", Vector3(60, 0, 0))
	await _ticks(2)
	_check(absf(_flat_distance(caster.global_position, Vector3.ZERO) - 16.0) < 1.5, "as far as it reaches")
	var guard := _unit(&"soldier", 1, caster.global_position + Vector3(0, 0, -11))
	guard.stance = Unit.Stance.HOLD
	guard.health.set_maximum(5000.0)
	caster.leap(caster.global_position) # Drops whatever it was about to do.
	game.fog.update_all()
	await _ticks(4)
	_cast(caster, &"vanish")
	await _ticks(2)
	_check(caster.is_hidden() and game.combat.find_target(1, guard.global_position, 12.0) == null, "nobody there")
	_check(not game.fog.is_known(1, caster.health) and game.fog.is_known(0, caster.health), "except for friends")
	caster.health.take_damage(1.0, guard.entity_id)
	_check(not caster.is_hidden(), "a scratch gives them away")


func test_the_same_key_goes_through_spells() -> void:
	await _clear()
	var caster := _caster([&"thunderbolt", &"northern_wrath", &"spirit_wolves"])
	controller.selection.replace([caster.selectable])
	controller.use_abilities()
	_check(controller.aiming == PlayerController.Aim.ABILITY and controller.aimed_ability.id == &"thunderbolt", "aims first")
	controller.use_abilities()
	_check(controller.aimed_ability.id == &"northern_wrath", "then the next")
	controller.use_abilities()
	await _ticks(2)
	_check(controller.aiming == PlayerController.Aim.NONE and not _ids(&"spirit_wolf").is_empty(), "and what needs no aim happens at once")
	_check(caster.can_use(caster.known_ability(&"thunderbolt")), "nothing is wasted")


func test_practice_makes_better() -> void:
	await _clear()
	var archer := _unit(&"archer", 0, Vector3.ZERO)
	archer.stance = Unit.Stance.HOLD
	var victim := _target(1, Vector3(0, 0, -30))
	var damage := archer.attacker.damage_multiplier
	for i in 200:
		game.combat.hit(archer.data.attack, archer.entity_id, victim.health, 0.01)
	var archery := archer.squad.skill(AttackData.Kind.ARROW)
	_check(archery > 35 and archery < 45, "every hit teaches a little (%d)" % archery)
	_check(archer.squad.skill(AttackData.Kind.BLADE) == 0, "but only that craft")
	_check(archer.attacker.damage_multiplier > damage + 0.1, "and they hit harder")
	for i in 5000:
		archer.squad.practise(AttackData.Kind.ARROW)
	_check(archer.attacker.damage_multiplier < damage + Squad.MASTERY + 0.001, "up to a point")
	var state: Dictionary = bytes_to_var(var_to_bytes(archer.save_state()))
	var copy := _unit(&"archer", 0, Vector3(5, 0, 0))
	copy.load_state(state)
	_check(is_equal_approx(copy.attacker.damage_multiplier, archer.attacker.damage_multiplier), "it survives saving")


func test_tomes_survive_saving() -> void:
	await _clear()
	game.tomes.learn(0, game.tomes.spell(&"blink"))
	game.tomes.place(Vector3(5, 0, 5), game.tomes.spell(&"vanish"), 1)
	var state: Dictionary = bytes_to_var(var_to_bytes(game.save_state()))
	await end_match()
	MatchSave.pending = state
	await start_match()
	_check(game.tomes.knows(0, game.tomes.spell(&"blink")) and not game.tomes.knows(1, game.tomes.spell(&"blink")), "what was read")
	_check(game.tomes.all().size() == 1 and game.tomes.all()[0].spell.id == &"vanish", "and what wasn't")


func test_ai_fetches_tomes_and_casts() -> void:
	await end_match()
	map = SKIRMISH
	await start_match()
	var ai := game.ai_players()[0]
	ai.set_physics_process(false)
	for camp in game.entities.all_buildings():
		if camp.owner_id == game.neutral:
			game.entities.remove(camp.entity_id)
	var at := game.navigation.closest_point(ai.home().global_position + Vector3(18, 0, 24))
	game.fog.explore(1, at, 12.0)
	game.tomes.place(at, game.tomes.spell(&"fireball"), 1)
	for i in 8:
		_unit(&"stormcaller" if i < 2 else &"rider", 1, ai.home().approach_point(at, 3.0 + i))
	ai.set_physics_process(true)
	await _until(func() -> bool: return game.tomes.knows(1, game.tomes.spell(&"fireball")), 100.0)
	_check(game.tomes.knows(1, game.tomes.spell(&"fireball")), "it knows the worth of a book")
	ai.set_physics_process(false)
	var caster: Unit = game.entities.units_of(1).filter(func(u: Unit) -> bool: return u.data.id == &"stormcaller")[0]
	for i in 4:
		var enemy := _unit(&"soldier", 0, caster.global_position + Vector3(i - 1.5, 0, 8))
		enemy.stance = Unit.Stance.HOLD
	game.fog.update_all()
	await _ticks(4)
	ai.army.use_abilities([caster])
	await _ticks(2)
	_check(not caster.can_use(caster.known_ability(&"fireball")), "and what it says")


## Knows those spells, and does nothing by itself.
func _caster(spells: Array[StringName]) -> Unit:
	for id in spells:
		game.tomes.learn(0, game.tomes.spell(id))
	var unit := _unit(&"stormcaller", 0, Vector3.ZERO)
	unit.stance = Unit.Stance.HOLD
	unit.health.set_maximum(5000.0)
	unit.health.restore(5000.0)
	return unit


## Someone who can take a lot, and does nothing.
func _target(player: int, at: Vector3) -> Unit:
	var unit := _unit(&"worker", player, at)
	unit.health.set_maximum(5000.0)
	unit.health.restore(5000.0)
	return unit


func _cast(unit: Unit, ability: StringName, at := Vector3.INF) -> void:
	game.commands.submit(AbilityCommand.new(0, PackedInt32Array([unit.entity_id]), ability, at))


func _unit(type_id: StringName, player: int, at: Vector3) -> Unit:
	return game.entities.spawn_unit(game.get_unit_data(type_id), player, at)
