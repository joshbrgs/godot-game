extends MatchTest
## Commanding an army from above: picking kinds of troops, formations, shield walls and shapes of one's own.


func start_match() -> void:
	await super()
	await _clear()


func test_a_line_puts_foot_in_front_and_horse_on_the_wings() -> void:
	var foot := [_unit(&"soldier", Vector3(-2, 0, 0)), _unit(&"spearman", Vector3(2, 0, 0))]
	var archers := [_unit(&"archer", Vector3(-2, 0, -3)), _unit(&"archer", Vector3(2, 0, -3))]
	var horse := [_unit(&"rider", Vector3(0, 0, 3)), _unit(&"rider", Vector3(0, 0, 5))]
	var all: Array[Unit] = []
	all.assign(foot + archers + horse)
	var spots := ArmyFormation.place(ArmyFormation.Shape.LINE, all, Vector3(0, 0, -20), Vector3.FORWARD, 3.0)
	for a: Unit in foot:
		for b: Unit in archers:
			_check(spots[a.entity_id].z < spots[b.entity_id].z, "foot in front of archers, %v and %v" % [spots[a.entity_id], spots[b.entity_id]])
	for rider: Unit in horse:
		for other: Unit in foot + archers:
			_check(absf(spots[rider.entity_id].x) > absf(spots[other.entity_id].x), "horse on the wings")
	_check(spots[horse[0].entity_id].x * spots[horse[1].entity_id].x < 0.0, "one wing each")
	var ids := PackedInt32Array(all.map(func(u: Unit) -> int: return u.entity_id))
	var move := MoveCommand.new(0, ids, Vector3(0, 0, -20))
	move.shape = ArmyFormation.Shape.LINE
	game.commands.submit(move)
	await _until(func() -> bool: return _all_idle(ids), 25.0)
	await _ticks(180) # Whoever was pushed out of place on the way goes back.
	_check(foot.all(func(u: Unit) -> bool: return archers.all(func(a: Unit) -> bool: return u.global_position.z < a.global_position.z)),
			"and they stand so when they get there")


func test_forming_a_line_where_they_stand_sends_archers_behind() -> void:
	var foot: Array[Unit] = [_unit(&"soldier", Vector3(-3, 0, 0)), _unit(&"soldier", Vector3(0, 0, 0)), _unit(&"spearman", Vector3(3, 0, 0))]
	var archers: Array[Unit] = [_unit(&"archer", Vector3(-2, 0, -4)), _unit(&"archer", Vector3(2, 0, -4))]
	var all: Array[Unit] = foot + archers
	var ids := PackedInt32Array(all.map(func(u: Unit) -> int: return u.entity_id))
	var move := MoveCommand.new(0, ids, Vector3(0, 0, -1))
	move.facing = Vector3.FORWARD
	move.shape = ArmyFormation.Shape.LINE
	game.commands.submit(move)
	await _until(func() -> bool: return _all_idle(ids), 15.0)
	await _ticks(360)
	_check(foot.all(func(u: Unit) -> bool: return archers.all(func(a: Unit) -> bool: return u.global_position.z < a.global_position.z - 0.5)),
			"archers who stood in front get behind the line: %s" % [all.map(func(u: Unit) -> String: return "%.1f" % u.global_position.z)])


func test_a_shield_wall_holds_until_the_next_order() -> void:
	var wall := _unit(&"soldier", Vector3(0, 0, 0))
	var archer := _unit(&"archer", Vector3(3, 0, 0))
	await _ticks(2)
	var arrows := wall.averted(AttackData.Kind.ARROW)
	var pace := wall.mover.speed
	var move := MoveCommand.new(0, PackedInt32Array([wall.entity_id, archer.entity_id]), Vector3(0, 0, -6))
	move.shape = ArmyFormation.Shape.SHIELD_WALL
	game.commands.submit(move)
	await _ticks(2)
	_check(wall.walled and not archer.walled, "those with shields lock them")
	_check(wall.averted(AttackData.Kind.ARROW) > arrows and wall.mover.speed < pace, "safer from arrows, and slower")
	_check(wall.braces(), "and a charge breaks on them")
	game.commands.submit(MoveCommand.new(0, PackedInt32Array([wall.entity_id]), Vector3(6, 0, 0)))
	await _ticks(2)
	_check(not wall.walled and is_equal_approx(wall.mover.speed, pace), "a new order breaks it")


func test_picking_all_of_a_kind() -> void:
	var rider := _unit(&"rider", Vector3(0, 0, 0))
	var soldier := _unit(&"soldier", Vector3(4, 0, 0))
	var archer := _unit(&"archer", Vector3(8, 0, 0))
	await _ticks(2)
	controller.select_kind(ArmyFormation.Kind.HORSE)
	_check(Array(controller.selection.unit_ids()) == [rider.entity_id], "only the horse")
	controller.select_kind(ArmyFormation.Kind.FOOT)
	_check(Array(controller.selection.unit_ids()) == [soldier.entity_id], "foot, shields or not, but not archers")
	controller.select_kind(-1)
	_check(controller.selection.unit_ids().size() == 3 and archer.entity_id in controller.selection.unit_ids(), "or the whole army")


func test_a_shape_of_ones_own() -> void:
	var placed: Array[Unit] = [_unit(&"soldier", Vector3(0, 0, 0)), _unit(&"archer", Vector3(-6, 0, 5)), _unit(&"archer", Vector3(6, 0, 5))]
	var shape := ArmyFormation.capture(placed, Vector3.FORWARD, 3.0)
	var others: Array[Unit] = [_unit(&"archer", Vector3(20, 0, 0)), _unit(&"soldier", Vector3(22, 0, 0)), _unit(&"archer", Vector3(24, 0, 0))]
	var spots := ArmyFormation.place(ArmyFormation.Shape.CUSTOM, others, Vector3(20, 0, -10), Vector3.FORWARD, 3.0, shape[0], shape[1])
	var front := spots[others[1].entity_id]
	_check(spots[others[0].entity_id].z > front.z + 3.0 and spots[others[2].entity_id].z > front.z + 3.0, "archers behind, as saved")
	_check(spots[others[0].entity_id].x < front.x - 3.0 and spots[others[2].entity_id].x > front.x + 3.0, "one on each side, as saved")
	_check(spots.size() == 3, "everyone has a place")


func _unit(id: StringName, at: Vector3) -> Unit:
	return game.entities.spawn_unit(game.get_unit_data(id), 0, at)
