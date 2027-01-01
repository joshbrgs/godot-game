extends MatchTest
## The others of a squad that is led in person, who have minds of their own.


func start_match() -> void:
	await super()
	await _clear()


func _unit(id: StringName, owner_id: int, at: Vector3) -> Unit:
	return game.entities.spawn_unit(game.get_unit_data(id), owner_id, at)


func _lead(unit: Unit) -> void:
	game.commands.submit(LeadCommand.new(0, unit.entity_id, true))
	await _ticks(2)


func _steer(unit: Unit, direction: Vector3, yaw := 0.0) -> void:
	game.commands.submit(SteerCommand.new(0, unit.entity_id, direction, yaw, false, false))


func _company(unit: Unit) -> Companions:
	return unit.squad.company()


func _farthest(unit: Unit) -> float:
	return _company(unit).mates.map(func(m: Companions.Mate) -> float: return m.at.distance_to(unit.global_position)).max()


func test_turning_does_not_turn_the_squad() -> void:
	var unit := _unit(&"soldier", 0, Vector3(0, 0, 6))
	await _lead(unit)
	_check(_company(unit) != null and _company(unit).mates.size() == 5, "five others")
	await _ticks(40)
	var before := _company(unit).mates.map(func(m: Companions.Mate) -> Vector3: return m.at)
	for i in 15:
		_steer(unit, Vector3.ZERO, i * 0.4)
		await _ticks(1)
	var moved := range(5).map(func(i: int) -> float: return (before[i] as Vector3).distance_to(_company(unit).mates[i].at))
	moved.sort()
	# One or two may be stretching their legs just then. Turning along would move them all.
	_check(moved[2] < 0.6 and moved[4] < 2.0, "they stay where they are, %s" % [moved])


func test_they_keep_up_but_not_in_step() -> void:
	var unit := _unit(&"soldier", 0, Vector3(0, 0, 14))
	await _lead(unit)
	for i in 240:
		_steer(unit, Vector3.FORWARD)
		await _ticks(1)
	_check(unit.global_position.z < 3.0, "the captain walked")
	_check(_farthest(unit) < 8.0, "nobody is left behind, %.1f" % _farthest(unit))
	var turns := _company(unit).mates.map(func(m: Companions.Mate) -> float: return m.turn)
	_check(turns.max() - turns.min() > 0.001, "not like one man")
	for one in _company(unit).mates:
		_check(one.at.distance_to(unit.global_position) > 0.7, "nobody stands on the captain")


func test_they_pass_the_time() -> void:
	var unit := _unit(&"soldier", 0, Vector3(0, 0, 10))
	await _lead(unit)
	var seen := {}
	for i in 60:
		await _ticks(10)
		for one in _company(unit).mates:
			seen[one.doing] = true
	_check(seen.size() >= 3, "various things: %s" % [seen.keys()])
	_check(_farthest(unit) < 10.0, "without going far, %.1f" % _farthest(unit))


func test_they_pick_their_own_enemies() -> void:
	var unit := _unit(&"soldier", 0, Vector3(0, 0, 8))
	var enemy := _unit(&"soldier", 1, Vector3(0, 0, 0))
	enemy.stance = Unit.Stance.HOLD
	enemy.process_mode = Node.PROCESS_MODE_DISABLED
	var felled := [0]
	game.combat.captain_felled.connect(func(_c: Unit, _t: Unit) -> void: felled[0] += 1)
	await _lead(unit)
	await _until(func() -> bool: return enemy.health.fraction() < 0.9, 8.0)
	_check(enemy.health.fraction() < 0.9, "they go there and fight, %.2f %s" % [enemy.health.fraction(), _company(unit).mates.map(func(m: Companions.Mate) -> Array: return [m.doing, m.at, m.foe, m.ready_in])])
	_check(unit.global_position.distance_to(Vector3(0, 0, 8)) < 0.5, "while the captain looks on")
	var aims := {}
	for one in _company(unit).mates:
		aims[one.foe_index] = true
	_check(aims.size() > 1, "not all at the same one")
	_check(felled[0] == 0, "and nobody thinks it was the captain")


func test_they_wait_where_they_are_told() -> void:
	var unit := _unit(&"soldier", 0, Vector3(0, 0, 14))
	await _lead(unit)
	game.commands.submit(CallCommand.new(0, unit.entity_id, CallCommand.Call.HOLD))
	await _ticks(2)
	for i in 100:
		_steer(unit, Vector3.FORWARD)
		await _ticks(1)
	_check(_company(unit).mates.all(func(m: Companions.Mate) -> bool: return m.at.z > 9.0), "they wait")
	game.commands.submit(CallCommand.new(0, unit.entity_id, CallCommand.Call.FOLLOW))
	_steer(unit, Vector3.ZERO)
	await _ticks(150)
	_check(_farthest(unit) < 8.0, "and come when called, %.1f" % _farthest(unit))


func test_they_fall_in_again() -> void:
	var unit := _unit(&"soldier", 0, Vector3(0, 0, 8))
	await _lead(unit)
	await _ticks(60)
	unit.squad.restore(4, 0.0)
	await _ticks(2)
	_check(_company(unit).mates.size() == 3, "as many as are left")
	game.commands.submit(LeadCommand.new(0, unit.entity_id, false))
	await _ticks(3)
	_check(unit.led() == null and unit.squad.company() == null and not unit.squad.top_level, "one squad again")
	await _ticks(90) # They walk back to their places.
	_check(unit.squad.stands_at(2).distance_to(unit.global_position) < 2.0, "side by side")


func test_people_with_bones_go_their_own_way_too() -> void:
	var unit := _unit(&"soldier", 0, Vector3(0, 0, 14))
	await _lead(unit)
	var rig := unit.squad.rig()
	rig.forced = true
	for i in 40:
		_steer(unit, Vector3.FORWARD)
		await _ticks(1)
	await get_tree().process_frame
	var one := _company(unit).mate(1)
	# Drawn between the last tick and this one, so up to a tick behind where they stand at a run.
	var drawn_along := Geometry3D.get_closest_point_to_segment(rig._bodies[1].global_position, one.was, one.at)
	_check(rig._bodies[1].global_position.distance_to(drawn_along) < 0.3, "drawn where they are")
	_check(absf(angle_difference(rig._bodies[1].rotation.y, one.turn + PI)) < 0.3, "looking where they look")
	_check(rig._players[1].current_animation in [&"Walk", &"Jog_Fwd"], "on their feet, %s" % rig._players[1].current_animation)
	_steer(unit, Vector3.ZERO)
	one.blow = 0.0
	one.landed = true
	await _ticks(2)
	_check(rig._players[1].current_animation == RiggedSquad.STRIKE and rig._players[2].current_animation != RiggedSquad.STRIKE, "one strikes alone")
