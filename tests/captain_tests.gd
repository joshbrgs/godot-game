extends MatchTest
## Leading a squad in person, and sneaking.


func start_match() -> void:
	await super()
	await _clear()


func test_the_captain_walks_where_told() -> void:
	var unit := _unit(&"soldier", 0, Vector3(0, 0, 6))
	await _lead(unit)
	_check(unit.led() != null, "taken over")
	for i in 30:
		_steer(unit, Vector3.LEFT, 0.0, true)
		await _ticks(1)
	_check(unit.global_position.x < -3.5 and absf(unit.global_position.z - 6.0) < 0.5, "walks sideways, %v" % unit.global_position)
	_check(absf(unit.rotation.y) < 0.01, "and still looks ahead")
	var before := unit.global_position
	_steer(unit, Vector3.ZERO, 0.0)
	await _ticks(3)
	before = unit.global_position
	await _ticks(15)
	_check(unit.global_position.distance_to(before) < 0.05, "stands when told to")
	game.commands.submit(LeadCommand.new(0, unit.entity_id, false))
	await _ticks(2)
	_check(unit.is_idle(), "on its own again")


func test_only_our_own_soldiers_on_foot() -> void:
	var rider := _unit(&"rider", 0, Vector3.ZERO)
	var ram := _unit(&"ram", 0, Vector3(5, 0, 0))
	var enemy := _unit(&"soldier", 1, Vector3(40, 0, 0))
	for unit: Unit in [rider, ram, enemy]:
		await _lead(unit)
		_check(unit.led() == null, "not %s" % unit.data.display_name)


func test_blows_land_on_who_is_ahead() -> void:
	var unit := _unit(&"soldier", 0, Vector3(0, 0, 6))
	unit.squad.restore(1, 0.0) # Nobody to help.
	await _lead(unit)
	var enemy := _unit(&"ram", 1, Vector3(0, 0, 3.6))
	await _ticks(4)
	_blow(unit, PI)
	await _ticks(2)
	_check(enemy.health.fraction() == 1.0, "not behind one's back")
	await _until(func() -> bool: return unit.attacker.cooldown_left <= 0.0, 3.0)
	_blow(unit, 0.0, 0.0)
	await _ticks(2)
	var light := enemy.health.maximum - enemy.health.current
	await _until(func() -> bool: return unit.attacker.cooldown_left <= 0.0, 3.0)
	_blow(unit, 0.0)
	await _ticks(2)
	var full := enemy.health.maximum - enemy.health.current - light
	_check(light > 0.0 and is_equal_approx(full, light * 3.0), "a full swing hits harder, %.1f and %.1f" % [light, full])


func test_arrows_fly_where_aimed_and_run_out() -> void:
	var unit := _unit(&"archer", 0, Vector3(0, 0, 14))
	unit.squad.restore(1, 0.0)
	var enemy := _unit(&"troll", 1, Vector3(0, 0, -6))
	enemy.stance = Unit.Stance.HOLD
	await _lead(unit)
	_blow(unit, 0.6)
	await _ticks(40)
	_check(enemy.health.fraction() == 1.0, "wide of the mark")
	var chest := enemy.global_position + Vector3.UP * 1.0
	var eyes := unit.global_position + Vector3.UP * unit.eye_height()
	var away := Vector2(chest.x - eyes.x, chest.z - eyes.z).length()
	# A little higher, since it falls on the way.
	var time := away / (unit.data.attack.projectile_speed * LedState.SHOT_SPEED)
	var pitch := atan2(chest.y - eyes.y + CombatSystem.GRAVITY * time * time / 2.0, away)
	_blow(unit, 0.0, 1.0, pitch)
	await _ticks(40)
	_check(enemy.health.fraction() < 1.0, "a hit from twice as far as they shoot by themselves")
	_check(unit.arrows == Unit.QUIVER - 2, "two arrows fewer")
	unit.arrows = 0
	var before := enemy.health.current
	_blow(unit, 0.0, 1.0, pitch)
	await _ticks(40)
	_check(enemy.health.current == before, "none left")
	game._place_finished(&"keep", 0, unit.global_position + Vector3(9, 0, 4))
	await _ticks(60)
	_check(unit.arrows > 0, "refilled at a keep")


func test_shields_stop_blows_from_the_front() -> void:
	var unit := _unit(&"soldier", 0, Vector3(0, 0, 6))
	var enemy := _unit(&"soldier", 1, Vector3(0, 0, 0))
	enemy.stance = Unit.Stance.HOLD
	unit.stance = Unit.Stance.HOLD
	await _lead(unit)
	var harm := func() -> float:
		var before := unit.health.current
		game.combat.hit(enemy.data.attack, enemy.entity_id, unit.health, 1.0)
		var done := before - unit.health.current
		unit.health.heal(100.0)
		return done
	var plain: float = harm.call()
	_steer(unit, Vector3.ZERO, 0.0, false, true)
	await _ticks(2)
	_check(harm.call() == 0.0, "parried, just in time")
	await _ticks(15)
	var warded: float = harm.call()
	_check(warded > 0.0 and warded < plain * 0.3, "most of it stopped, %.1f of %.1f" % [warded, plain])
	_steer(unit, Vector3.ZERO, PI, false, true)
	await _ticks(2)
	_check(is_equal_approx(harm.call(), plain), "but nothing from behind")


func test_the_others_help() -> void:
	var unit := _unit(&"soldier", 0, Vector3(0, 0, 6))
	var enemy := _unit(&"ram", 1, Vector3(0, 0, 3.8))
	await _lead(unit)
	await _ticks(60)
	_check(enemy.health.fraction() < 1.0, "without a word")


func test_calls_reach_those_nearby() -> void:
	var unit := _unit(&"soldier", 0, Vector3(0, 0, 10))
	var near := _unit(&"archer", 0, Vector3(6, 0, 12))
	var worker := _unit(&"worker", 0, Vector3(-4, 0, 12))
	await _lead(unit)
	_call(unit, CallCommand.Call.FOLLOW)
	await _ticks(2)
	_check(near.order != null and near.order.state == &"Follow" and worker.order == null, "soldiers follow, workers don't")
	for i in 120:
		_steer(unit, Vector3.LEFT, 0.0, true)
		await _ticks(1)
	_steer(unit, Vector3.ZERO, 0.0)
	await _ticks(60)
	_check(near.global_position.distance_to(unit.global_position) < 8.0, "it came along, %.1f" % near.global_position.distance_to(unit.global_position))
	_call(unit, CallCommand.Call.CHARGE)
	await _ticks(2)
	_check(near.order != null and near.order.state == &"AttackMove" and near.order.position.z < 0.0, "ahead")
	_call(unit, CallCommand.Call.HOLD)
	await _ticks(2)
	_check(near.is_idle(), "and stops")


func test_sneaking_past_a_guard() -> void:
	var unit := _unit(&"soldier", 0, Vector3(0, 0, 13))
	var guard := _unit(&"soldier", 1, Vector3(0, 0, 0))
	guard.stance = Unit.Stance.HOLD
	unit.stance = Unit.Stance.HOLD
	await _ticks(20)
	var sees := func() -> bool: return game.fog.can_see_unit(1, unit)
	_check(sees.call(), "in plain sight")
	var speed := unit.mover.speed
	game.commands.submit(SneakCommand.new(0, PackedInt32Array([unit.entity_id]), true))
	await _ticks(10)
	_check(unit.sneaking and not sees.call() and unit.mover.speed < speed, "gone, and slower")
	_check(game.combat.find_target(1, guard.global_position, 20.0) == null, "nobody to shoot at")
	_check(is_equal_approx(unit.take_surprise(guard.health), Unit.AMBUSH) and not unit.sneaking, "the first blow is a surprise, and the last")
	unit.set_sneaking(true)
	unit.global_position = guard.global_position + Vector3(0, 0, 5)
	await _ticks(10)
	_check(sees.call(), "too close")
	_check(is_equal_approx(unit.take_surprise(guard.health), 1.0), "no surprise then")


func test_sneaking_ends_with_a_wound_and_is_saved() -> void:
	var unit := _unit(&"archer", 0, Vector3(0, 0, 10))
	unit.arrows = 7
	unit.set_sneaking(true)
	var state := unit.save_state()
	game.entities.remove(unit.entity_id)
	await _ticks(2)
	unit = game.entities.restore_unit(state)
	_check(unit.sneaking and unit.arrows == 7, "as before")
	unit.health.take_damage(1.0, 0)
	_check(not unit.sneaking, "not any more")


func test_captains_are_let_go_when_saved() -> void:
	var unit := _unit(&"soldier", 0, Vector3(0, 0, 6))
	await _lead(unit)
	var state := unit.save_state()
	game.entities.remove(unit.entity_id)
	await _ticks(2)
	unit = game.entities.restore_unit(state)
	unit.resume_orders(state)
	_check(unit.is_idle(), "nobody is in there")


func test_who_falls_chooses_the_next() -> void:
	var first := _unit(&"soldier", 0, Vector3(0, 0, 6))
	var second := _unit(&"archer", 0, Vector3(8, 0, 6))
	_unit(&"worker", 0, Vector3(2, 0, 6))
	controller.captain.take_over(first)
	await _ticks(5)
	_check(first.led() != null and controller.captain.unit() == first, "in the first one's boots")
	first.health.take_damage(9999.0, 0)
	await _ticks(5)
	_check(controller.captain.mode == Captain.Mode.FALLEN and controller.captain.heirs == ([second] as Array[Unit]), "the other soldier is next")
	controller.captain.take_over(second)
	await _ticks(5)
	_check(second.led() != null, "on we go")
	controller.captain.let_go()
	await _ticks(3)
	_check(second.is_idle() and not controller.captain.is_active(), "back above the map")
	_check(controller.selection.items() == ([second.selectable] as Array[Selectable]), "with them selected")


func _unit(id: StringName, owner_id: int, at: Vector3) -> Unit:
	return game.entities.spawn_unit(game.get_unit_data(id), owner_id, game.navigation.closest_point(at))


func _lead(unit: Unit) -> void:
	await _ticks(5)
	game.commands.submit(LeadCommand.new(0, unit.entity_id, true))
	await _ticks(2)


func _steer(unit: Unit, direction: Vector3, yaw: float, runs := false, guards := false) -> void:
	game.commands.submit(SteerCommand.new(0, unit.entity_id, direction, yaw, runs, guards))


func _blow(unit: Unit, yaw: float, power := 1.0, pitch := 0.0) -> void:
	game.commands.submit(BlowCommand.new(0, unit.entity_id, yaw, pitch, power))


func _call(unit: Unit, what: CallCommand.Call) -> void:
	game.commands.submit(CallCommand.new(0, unit.entity_id, what))
