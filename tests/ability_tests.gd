extends MatchTest
## Armour against each kind of damage, and what units can be taught.


func test_armour_averts_its_own_kind() -> void:
	await _clear()
	var soldier := _unit(&"soldier", 0, Vector3.ZERO)
	var arrows := game.get_unit_data(&"archer").attack
	var before := _harm(arrows, soldier)
	game.research.complete(0, game.research.get_technology(&"padded_coats"))
	_check(is_equal_approx(_harm(arrows, soldier), before * 0.8), "coats stop some arrows")
	_check(is_equal_approx(_harm(game.soldier.attack, soldier), 12.0), "but no blades")
	game.research.complete(0, game.research.get_technology(&"riveted_rings"))
	_check(is_equal_approx(_harm(game.soldier.attack, soldier), 10.2), "rings do")
	var bones := _unit(&"wight", 1, Vector3(5, 0, 0))
	_check(bones.averted(AttackData.Kind.ARROW) > 0.0 and bones.averted(AttackData.Kind.MAGIC) < 0.0, "wights fear only magic")
	_check(Describe.armor(bones.averted) == "Takes 30% less from arrows, 30% more from magic", "and it says so")


func test_abilities_have_to_be_learned() -> void:
	await _clear()
	var soldier := _unit(&"soldier", 0, Vector3.ZERO)
	_use(soldier, &"shield_wall")
	await _ticks(3)
	_check(not soldier.is_using_ability(), "not without the drill")
	game.research.complete(0, game.research.get_technology(&"shield_drill"))
	_use(soldier, &"volley")
	await _ticks(3)
	_check(not soldier.is_using_ability(), "nor what others know")
	var speed := soldier.mover.speed
	_use(soldier, &"shield_wall")
	await _ticks(3)
	_check(soldier.is_using_ability() and is_equal_approx(soldier.mover.speed, speed * 0.5), "shields up, and slower")
	_check(soldier.averted(AttackData.Kind.ARROW) >= 0.5, "against arrows")
	await _until(func() -> bool: return not soldier.is_using_ability(), 17.0)
	_check(is_equal_approx(soldier.mover.speed, speed) and soldier.averted(AttackData.Kind.ARROW) == 0.0, "back to normal")
	_use(soldier, &"shield_wall")
	await _ticks(3)
	_check(not soldier.is_using_ability(), "needs a rest")
	var drill := soldier.known_ability(&"shield_wall")
	await _until(soldier.can_use.bind(drill), 30.0)
	_check(soldier.can_use(drill), "ready again")


func test_charge_needs_a_run_up_and_breaks_on_shields() -> void:
	game.research.complete(0, game.research.get_technology(&"couched_lances"))
	game.research.complete(1, game.research.get_technology(&"shield_drill"))
	var losses: Array[float] = []
	for braced: bool in [false, true]:
		await _clear()
		var rider := _unit(&"rider", 0, Vector3(0, 0, 10))
		var target := _unit(&"soldier", 1, Vector3(0, 0, -2))
		target.stance = Unit.Stance.HOLD
		game.commands.submit(AttackCommand.new(0, PackedInt32Array([rider.entity_id]), target.entity_id))
		_use(rider, &"charge")
		if braced:
			_use(target, &"shield_wall", 1)
		await _until(func() -> bool: return target.health.fraction() < 1.0, 10.0)
		losses.append(target.health.maximum * target.squad.size / target.squad.alive - target.health.current)
		_check(not rider.is_using_ability(), "over with the first blow")
	_check(losses[0] > 15.0, "hits hard (%.1f)" % losses[0])
	_check(losses[1] < 10.0, "not against a shield wall (%.1f)" % losses[1])
	await _clear()
	var lancer := _unit(&"rider", 0, Vector3.ZERO)
	_use(lancer, &"charge")
	await _ticks(2)
	lancer._run = 100.0
	_check(is_equal_approx(lancer.take_impact(_unit(&"archer", 1, Vector3(20, 0, 0)).health), 4.0), "hardest where there are no spears")
	await _clear()
	var standing := _unit(&"rider", 0, Vector3.ZERO)
	var victim := _unit(&"soldier", 1, Vector3(1.5, 0, 0))
	_use(standing, &"charge")
	await _ticks(2)
	_check(standing.take_impact(victim.health) < 1.5, "nor from standing")


func test_volley_hurts_those_nearby() -> void:
	await _clear()
	game.research.complete(0, game.research.get_technology(&"volley_drill"))
	var archer := _unit(&"archer", 0, Vector3.ZERO)
	var target := _unit(&"soldier", 1, Vector3(0, 0, -8))
	var neighbour := _unit(&"soldier", 1, Vector3(1.8, 0, -8))
	for unit: Unit in [target, neighbour]:
		unit.health.set_maximum(5000.0)
		unit.stance = Unit.Stance.HOLD
	game.commands.submit(AttackCommand.new(0, PackedInt32Array([archer.entity_id]), target.entity_id))
	await _until(func() -> bool: return target.health.fraction() < 1.0, 6.0)
	_check(neighbour.health.fraction() == 1.0, "one at a time")
	_use(archer, &"volley")
	await _until(func() -> bool: return neighbour.health.fraction() < 1.0, 5.0)
	_check(neighbour.health.fraction() < 1.0, "and then everyone there")


func test_abilities_survive_saving() -> void:
	await _clear()
	game.research.complete(0, game.research.get_technology(&"shield_drill"))
	var soldier := _unit(&"soldier", 0, Vector3.ZERO)
	soldier.use_ability(soldier.abilities[0])
	var state: Dictionary = bytes_to_var(var_to_bytes(soldier.save_state()))
	var other := _unit(&"soldier", 0, Vector3(5, 0, 0))
	other.load_state(state)
	_check(other.is_using_ability() and other.wait_for(other.abilities[0]) > 30.0 and other.averted(AttackData.Kind.ARROW) >= 0.5, "still behind their shields")


func test_player_uses_what_the_selection_knows() -> void:
	await _clear()
	game.research.complete(0, game.research.get_technology(&"shield_drill"))
	game.research.complete(0, game.research.get_technology(&"volley_drill"))
	var units: Array[Unit] = [_unit(&"soldier", 0, Vector3.ZERO), _unit(&"archer", 0, Vector3(4, 0, 0)), _unit(&"worker", 0, Vector3(8, 0, 0))]
	controller.selection.replace([units[0].selectable, units[1].selectable, units[2].selectable])
	_check(controller.abilities().size() == 2, "two between them")
	controller.use_abilities()
	await _ticks(3)
	_check(units[0].is_using_ability() and units[1].is_using_ability(), "one key for all")


func test_ai_uses_abilities() -> void:
	await _clear_for_ai()
	var ai := AiPlayer.new()
	ai.player_id = 1
	game.add_child(ai)
	ai.set_physics_process(false)
	for id: StringName in [&"shield_drill", &"volley_drill", &"couched_lances"]:
		game.research.complete(1, game.research.get_technology(id))
	var soldier := _unit(&"soldier", 1, Vector3(0, 0, -6))
	soldier.stance = Unit.Stance.HOLD
	var rider := _unit(&"rider", 1, Vector3(3, 0, -9))
	await _ticks(5)
	ai.army.use_abilities([soldier, rider])
	await _ticks(3)
	_check(not soldier.is_using_ability() and not rider.is_using_ability(), "keeps them for a fight")
	_unit(&"archer", 0, Vector3(0, 0, 3)).stance = Unit.Stance.HOLD
	game.commands.submit(MoveCommand.new(1, PackedInt32Array([rider.entity_id]), Vector3(0, 0, 3), false, true))
	await _ticks(5)
	ai.army.use_abilities([soldier, rider])
	await _ticks(3)
	_check(soldier.is_using_ability(), "shields up against arrows")
	_check(rider.is_using_ability(), "and a charge at the archers")


## Damage done by one blow.
func _harm(attack: AttackData, target: Unit) -> float:
	target.health.restore(target.health.maximum)
	game.combat.hit(attack, 0, target.health, 0.5)
	return (target.health.maximum - target.health.current) * 2.0


func _use(unit: Unit, ability: StringName, player := 0) -> void:
	game.commands.submit(AbilityCommand.new(player, PackedInt32Array([unit.entity_id]), ability))


func _unit(type_id: StringName, player: int, at: Vector3) -> Unit:
	return game.entities.spawn_unit(game.get_unit_data(type_id), player, at)
