extends FightTest
## What formations are worth in a fight, and that those who march in one stay in it.


func _shape(units: Array[Unit], shape: ArmyFormation.Shape) -> void:
	for unit in units:
		unit.set_shape(shape)


func test_every_formation_has_its_use() -> void:
	var struck := _unit(&"soldier", 1, Vector3(0, 0, -8))
	var soldier := _unit(&"soldier", 0, Vector3(0, 0, 8))
	var archer := _unit(&"archer", 0, Vector3(3, 0, 8))
	struck.global_rotation.y = PI
	var blade := soldier.attacker.attack
	var arrow := archer.attacker.attack
	var combat := game.combat
	var shot := combat.battle_share(archer, struck, arrow)
	var blow := combat.battle_share(soldier, struck, blade)
	struck.set_shape(ArmyFormation.Shape.LOOSE)
	_check(combat.battle_share(archer, struck, arrow) < shot * 0.7 and combat.battle_share(soldier, struck, blade) > blow * 1.1, "loose: against archers")
	struck.set_shape(ArmyFormation.Shape.BLOCK)
	_check(struck.braces() and combat.battle_share(archer, struck, arrow) > shot * 1.1, "square: against horse")
	struck.global_rotation.y = 0.0
	_check(is_equal_approx(combat.battle_share(soldier, struck, blade), blow), "with nothing open behind")
	struck.set_shape(-1)
	_check(combat.battle_share(soldier, struck, blade) > blow * 1.3, "as others have")
	struck.set_shape(ArmyFormation.Shape.COLUMN)
	_check(struck.mover.speed > soldier.mover.speed * 1.15, "column: fast")
	struck.issue_order(UnitOrder.move(Vector3.ZERO))
	_check(struck.shape == -1 and is_equal_approx(struck.mover.speed, soldier.mover.speed), "until the next order")


func test_a_wedge_breaks_in_after_a_run() -> void:
	var ours := _unit(&"soldier", 0, Vector3(0, 0, 8))
	var theirs := _unit(&"soldier", 1, Vector3(0, 0, -14))
	ours.set_shape(ArmyFormation.Shape.WEDGE)
	_check(not ours.can_charge(), "not from where they stand")
	var order := UnitOrder.move(Vector3(0, 0, -4))
	ours.issue_order(order)
	ours.set_shape(ArmyFormation.Shape.WEDGE)
	await _ticks(75)
	_check(ours.can_charge(), "after a run")
	var nerve := theirs.nerve.value
	_check(ours.take_impact(theirs.health) > 1.5 and theirs.nerve.value < nerve, "hard, and it scares them")
	_check(not ours.can_charge(), "once")
	ours._run = Unit.RUN_UP
	theirs.set_shape(ArmyFormation.Shape.BLOCK)
	_check(ours.take_impact(theirs.health) == 1.0, "not into a square")


func test_a_section_arrives_as_the_line_it_is() -> void:
	# One of them has further to go, and one is slow.
	var units: Array[Unit] = [_unit(&"soldier", 0, Vector3(-4, 0, 12)), _unit(&"soldier", 0, Vector3(0, 0, 17)), _unit(&"ironguard", 0, Vector3(4, 0, 12))]
	await _ticks(2)
	var go := SectionCommand.new(0, PackedInt32Array(units.map(func(u: Unit) -> int: return u.entity_id)), SectionCommand.What.GO)
	go.target = Vector3(0, 0, -14)
	game.commands.submit(go)
	await _until(func() -> bool: return units.any(func(u: Unit) -> bool: return u.global_position.z < -6.0), 20.0)
	var zs := units.map(func(u: Unit) -> float: return u.global_position.z)
	_check(zs.max() - zs.min() < 2.2, "abreast before they are there, %.1f m apart" % (zs.max() - zs.min()))
	await _until(func() -> bool: return units.all(func(u: Unit) -> bool: return u.is_idle()), 15.0)
	_check(units.all(func(u: Unit) -> bool: return u.is_idle() and u.mover.in_step == 1.0) and game.marches.all.is_empty(), "and all get there")


func test_formations_survive_a_save() -> void:
	var unit := _unit(&"soldier", 0, Vector3.ZERO)
	unit.set_shape(ArmyFormation.Shape.SHIELD_WALL)
	unit.spot = Vector3(1, 0, 2)
	var other := _unit(&"soldier", 0, Vector3(6, 0, 0))
	other.load_state(unit.save_state())
	_check(other.walled and other.shape == ArmyFormation.Shape.SHIELD_WALL and other.spot == Vector3(1, 0, 2), "still a wall, where it was")


func test_computer_players_form_up_against_what_they_see() -> void:
	game.fog.enabled = false
	var ai := AiPlayer.new()
	ai.player_id = 1
	game.add_child(ai)
	ai.set_physics_process(false)
	await _ticks(2)
	var army := ai.army
	_check(army.shape_against(Vector3.ZERO) == ArmyFormation.Shape.LINE, "nobody there")
	var foes: Array[Unit] = [_unit(&"rider", 0, Vector3(0, 0, -12)), _unit(&"rider", 0, Vector3(4, 0, -12))]
	await _ticks(12)
	_check(army.shape_against(Vector3.ZERO) == ArmyFormation.Shape.BLOCK, "a square against horse")
	for foe in foes:
		game.entities.remove(foe.entity_id)
	for i in 3:
		_unit(&"archer", 0, Vector3(i * 4, 0, -12))
	await _ticks(12)
	_check(army.shape_against(Vector3.ZERO) == ArmyFormation.Shape.LOOSE, "loose against archers")
