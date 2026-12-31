extends MatchTest


func test_counter_triangle() -> void:
	# Each type beats the one it counters with a clear margin, whoever is player 0. A close fight can go either way
	# once one side runs, so it is what is left after both that counts.
	for pair: Array in [[&"spearman", &"rider"], [&"rider", &"soldier"], [&"soldier", &"spearman"], [&"rider", &"archer"], [&"archer", &"soldier"]]:
		var strong_left := 0
		var weak_left := 0
		# Swords have only a small edge on spears, so that fight is fought twice as often.
		for round in (4 if pair[0] == &"soldier" else 2):
			var winner := round % 2
			await _clear()
			var strong := _row(pair[0], winner, Vector3(0, 0, 8))
			var weak := _row(pair[1], 1 - winner, Vector3(0, 0, -8))
			_attack_move(winner, strong, Vector3(0, 0, -8))
			_attack_move(1 - winner, weak, Vector3(0, 0, 8))
			await _until(func() -> bool: return _alive(strong) == 0 or _alive(weak) == 0, 360.0)
			print("  %s vs %s: %d vs %d left of 8" % [pair[0], pair[1], _alive(strong), _alive(weak)])
			strong_left += _alive(strong)
			weak_left += _alive(weak)
		_check(strong_left >= 4 and strong_left > 2 * weak_left, "%s beats %s, %d left against %d" % [pair[0], pair[1], strong_left, weak_left])


func test_idle_units_defend_then_return() -> void:
	await _clear()
	var guard := _unit(&"soldier", 0, Vector3(0, 0, 0))
	var intruder := _unit(&"worker", 1, Vector3(0, 0, -9))
	var intruder_id := intruder.entity_id
	await _until(func() -> bool: return game.entities.get_unit(intruder_id) == null, 20.0)
	_check(game.entities.get_unit(intruder_id) == null, "intruder killed without orders")
	await _ticks(120)
	_check(_flat_distance(guard.global_position, Vector3.ZERO) < 1.0, "guard back at its post")


func test_idle_units_do_not_chase_forever() -> void:
	await _clear()
	var guard := _unit(&"soldier", 0, Vector3(0, 0, 10))
	var bait := _unit(&"rider", 1, Vector3(0, 0, 0))
	bait.health.maximum = 100000.0
	bait.health.current = 100000.0
	game.commands.submit(MoveCommand.new(1, PackedInt32Array([bait.entity_id]), Vector3(-12, 0, -40)))
	var furthest := 0.0
	for i in 500:
		await get_tree().physics_frame
		furthest = maxf(furthest, _flat_distance(guard.global_position, Vector3(0, 0, 10)))
	_check(furthest < 17.0, "stays within its leash (went %.1f m)" % furthest)
	_check(_flat_distance(guard.global_position, Vector3(0, 0, 10)) < 1.0, "comes back")


func test_plain_move_ignores_enemies_but_attack_move_fights() -> void:
	for aggressive: bool in [false, true]:
		await _clear()
		var runner := _unit(&"rider", 0, Vector3(0, 0, 10))
		var victim := _unit(&"worker", 1, Vector3(3, 0, 0)).entity_id
		var ids := PackedInt32Array([runner.entity_id])
		game.commands.submit(MoveCommand.new(0, ids, Vector3(0, 0, -11), false, aggressive))
		await _until(func() -> bool: return runner.global_position.z < -10.0, 15.0)
		_check(runner.global_position.z < -10.0, "arrives (aggressive: %s)" % aggressive)
		_check((game.entities.get_unit(victim) == null) == aggressive, "fights only if told to (%s)" % aggressive)


func test_attack_order_follows_and_queues() -> void:
	await _clear()
	var hunter := _unit(&"rider", 0, Vector3(0, 0, 10))
	var ids := PackedInt32Array([hunter.entity_id])
	var prey := _unit(&"worker", 1, Vector3(0, 0, -6)).entity_id
	game.commands.submit(MoveCommand.new(1, PackedInt32Array([prey]), Vector3(-14, 0, 0)))
	game.commands.submit(AttackCommand.new(0, ids, prey))
	game.commands.submit(MoveCommand.new(0, ids, Vector3(8, 0, 8), true))
	await _until(func() -> bool: return game.entities.get_unit(prey) == null, 20.0)
	_check(game.entities.get_unit(prey) == null, "moving target caught")
	await _until(hunter.is_idle, 10.0)
	_check(_flat_distance(hunter.global_position, Vector3(8, 0, 8)) < 1.0, "then does the queued move")


func test_cannot_attack_own_units() -> void:
	await _clear()
	var soldier := _unit(&"soldier", 0, Vector3.ZERO)
	var friend := _unit(&"worker", 0, Vector3(2, 0, 0))
	game.commands.submit(AttackCommand.new(0, PackedInt32Array([soldier.entity_id]), friend.entity_id))
	await _ticks(90)
	_check(soldier.is_idle() and friend.health.fraction() == 1.0, "friendly fire refused")


func test_tower_shoots_only_when_finished() -> void:
	await _clear()
	var data := game.get_building_data(&"watchtower")
	var tower := game.entities.spawn_building(data, 0, Vector2i.ZERO, 0)
	var target := _unit(&"worker", 1, Vector3(8, 0, 0))
	tower.add_work(data.build_time * 0.5)
	_check(absf(tower.health.fraction() - 0.55) < 0.01, "half-built has about half health")
	await _ticks(60)
	_check(target.health.fraction() == 1.0, "unfinished tower holds fire")
	tower.add_work(data.build_time)
	_check(is_equal_approx(tower.health.fraction(), 1.0), "finished has full health")
	await _until(func() -> bool: return target.health.fraction() < 1.0, 5.0)
	_check(target.health.fraction() < 1.0, "finished tower shoots")


func test_destroyed_building_frees_its_ground() -> void:
	await _clear()
	var data := game.get_building_data(&"keep")
	var building := game.entities.spawn_building(data, 1, Vector2i(-2, -3), 0)
	building.add_work(1.0)
	await _navmesh_settled()
	_check(not _path_crosses_area(building.footprint), "blocks at first")
	var id := building.entity_id
	var ids := _row(&"soldier", 0, Vector3(0, 0, 8))
	game.commands.submit(AttackCommand.new(0, ids, id))
	await _until(func() -> bool: return game.entities.get_building(id) == null, 60.0)
	_check(game.entities.get_building(id) == null, "destroyed")
	await _ticks(2)
	await _navmesh_settled()
	_check(_path_crosses_area(Rect2(-4, -6, 8, 8)), "path open again")
	_check(game.placement.check_cell(Vector2i.ZERO, 0) == PlacementSystem.Result.OK, "cells released")


func test_walled_off_target_is_reached_by_breaking_in() -> void:
	await _clear()
	# A ring of towers around one worker; sites only, so they block but don't shoot.
	var data := game.get_building_data(&"watchtower")
	for y in range(-2, 3):
		for x in range(-2, 3):
			if maxi(absi(x), absi(y)) == 2:
				game.entities.spawn_building(data, 1, Vector2i(x, y), 0).add_work(0.1)
	var target := _unit(&"worker", 1, Vector3(1, 0, 1)).entity_id
	await _navmesh_settled()
	var soldier := _row(&"soldier", 0, Vector3(0, 0, 12))
	game.commands.submit(AttackCommand.new(0, soldier, target))
	await _until(func() -> bool: return game.entities.get_unit(target) == null, 60.0)
	_check(game.entities.get_unit(target) == null, "got to the target")
	_check(game.entities.all_buildings().size() < 16, "by destroying part of the ring")


func test_mass_order_is_spread_but_everyone_arrives() -> void:
	await _clear()
	var ids := PackedInt32Array()
	for row in 8:
		ids.append_array(_row(&"soldier", 0, Vector3(0, 0, 14 - row * 1.8)))
	game.commands.submit(MoveCommand.new(0, ids, Vector3(-12, 0, -36)))
	await _until(func() -> bool: return _all_idle(ids), 40.0)
	for id in ids:
		var unit := game.entities.get_unit(id)
		_check(_flat_distance(unit.global_position, Vector3(-12, 0, -36)) < 14.0,
				"unit %d arrived (at %s, idle %s)" % [id, unit.global_position, unit.is_idle()])


func _unit(type_id: StringName, owner_id: int, at: Vector3) -> Unit:
	return game.entities.spawn_unit(game.get_unit_data(type_id), owner_id, at)


func _row(type_id: StringName, owner_id: int, center: Vector3) -> PackedInt32Array:
	var ids := PackedInt32Array()
	for i in 8:
		ids.append(_unit(type_id, owner_id, center + Vector3(i * 1.8 - 6.3, 0, 0)).entity_id)
	return ids


func _attack_move(owner_id: int, ids: PackedInt32Array, to: Vector3) -> void:
	game.commands.submit(MoveCommand.new(owner_id, ids, to, false, true))


func _alive(ids: PackedInt32Array) -> int:
	var count := 0
	for id in ids:
		count += int(_fighting(id))
	return count

