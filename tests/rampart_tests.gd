extends MatchTest
## Thick walls with a walkway: getting up there, shooting down, and falling with them.

const WALL_Z := 0.0


func start_match() -> void:
	await super()
	await _clear()


## A straight rampart across the middle of the valley, with stairs on the south side.
func _build(sections := 4) -> Array[Building]:
	var parts: Array[Building] = []
	for i in sections:
		parts.append(_place(&"rampart", Vector2i(-sections + i * 2, 0)))
	_place(&"stairs", Vector2i(-4, 2), 1)
	await _navmesh_settled()
	return parts


func _place(id: StringName, cell: Vector2i, turns := 0, owner_id := 0) -> Building:
	var data := game.get_building_data(id)
	_check(game.placement.check(data, cell, turns, owner_id) == PlacementSystem.Result.OK, "%s fits at %s" % [id, cell])
	var building := game.entities.spawn_building(data, owner_id, cell, turns)
	building.add_work(data.build_time)
	return building


func _is_up(unit: Unit) -> bool:
	return game.combat.is_on_wall(unit.global_position) and unit.global_position.y > game.terrain.ground_height_at(
			unit.global_position.x, unit.global_position.z) + 2.0


func test_stairs_need_a_rampart() -> void:
	var stairs := game.get_building_data(&"stairs")
	_check(game.placement.check(stairs, Vector2i(-4, 2), 1, 0) == PlacementSystem.Result.NO_RAMPART, "nothing to lead up to")
	_place(&"rampart", Vector2i(-2, 0))
	_check(game.placement.check(stairs, Vector2i(-4, 2), 1, 0) == PlacementSystem.Result.OK, "along its south side")
	_check(game.placement.check(stairs, Vector2i(-5, 2), 1, 0) == PlacementSystem.Result.NO_RAMPART, "not only half of the top")
	_check(game.placement.check(stairs, Vector2i(-2, 2), 0, 0) == PlacementSystem.Result.NO_RAMPART, "nor straight at it")
	_check(game.placement.check(stairs, Vector2i(0, 0), 0, 0) == PlacementSystem.Result.OK, "or along its east side")
	_check(game.placement.check(stairs, Vector2i(-4, 2), 1, 1) == PlacementSystem.Result.NO_RAMPART, "not someone else's")
	_place(&"rampart", Vector2i(-4, 0))
	var cells := Rect2i(-4, 2, 4, 1)
	_check(game.placement.stairs_facing(cells, 0) == Vector2i.RIGHT and game.placement.stairs_facing(cells, 0, true) == Vector2i.LEFT, "either way")


func test_line_of_ramparts_is_joined() -> void:
	var data := game.get_building_data(&"rampart")
	var cells := PlacementSystem.sections(data, Vector2i(-5, 3), Vector2i(2, 7))
	_check(cells[0] == Vector2i(-5, 3) and cells == PlacementSystem.sections(data, cells[0], cells[-1]), "the same when drawn again")
	for i in range(1, cells.size()):
		var step := (cells[i] - cells[i - 1]).abs()
		_check(step.x + step.y == 2, "each next to the last")
	var parts := await _build(3)
	_check(parts[0]._joints() & 3 == 1 and parts[1]._joints() & 3 == 3 and parts[2]._joints() & 3 == 2, "parapets only at the ends")


func test_units_man_the_wall() -> void:
	var parts := await _build()
	var ids := game._spawn_row(game.archer, 0, Vector3(0, 0, 14), 6)
	game.commands.submit(MoveCommand.new(0, ids, parts[1].global_position))
	await _ticks(3)
	await _until(func() -> bool: return _all_idle(ids), 30.0)
	# When the top is crowded, the last one waits on the stairs.
	var below := Array(ids).map(func(id: int) -> Unit: return game.entities.get_unit(id)).filter(func(u: Unit) -> bool: return not _is_up(u))
	_check(below.size() <= 1, "they are up, but for %d" % below.size())
	for unit: Unit in below:
		var ground := game.terrain.height_at(unit.global_position.x, unit.global_position.z)
		_check(unit.global_position.y > ground - 2.0 and game.placement.building_id_at(unit.global_position) != 0, "%s is on the stairs" % unit.global_position)
	game.commands.submit(MoveCommand.new(0, ids, Vector3(0, 0, -12)))
	await _ticks(3)
	await _until(func() -> bool: return _all_idle(ids), 40.0)
	for id in ids:
		var at := game.entities.get_unit(id).global_position
		_check(at.z < -8.0 and absf(at.y - game.terrain.ground_height_at(at.x, at.z)) < 0.1, "and down again, around the wall")


func test_wall_keeps_blades_away() -> void:
	var parts := await _build()
	var above := parts[1].global_position
	above.y += 3.6
	var archer := game.entities.spawn_unit(game.archer, 0, above)
	_check(_is_up(archer), "on top")
	_check(archer.attacker.full_reach() == archer.attacker.reach + Attacker.HIGH_GROUND, "further reach")
	var enemy := game.entities.spawn_unit(game.soldier, 1, Vector3(above.x, 0, -3.2))
	enemy.stance = Unit.Stance.HOLD
	_check(not enemy.attacker.in_range(archer.health), "out of reach for a spear")
	var bolt := game.archer.attack
	var before := archer.health.current
	game.combat.hit(bolt, enemy.entity_id, archer.health, 1.0)
	_check(is_equal_approx(before - archer.health.current, bolt.damage_against(archer.health.armor) * (1.0 - CombatSystem.COVER) * game.combat.battle_share(enemy, archer, bolt)), "cover from arrows")
	var wounded := archer.health.current
	await _ticks(30 * 8)
	_check(_is_up(archer) and archer.health.current >= wounded, "unhurt")
	_check(not is_instance_valid(enemy) or enemy.health.fraction() < 0.9, "while it shoots them")


func test_attackers_break_what_they_cannot_climb() -> void:
	var parts := await _build()
	var above := parts[1].global_position
	above.y += 3.6
	var guard := game.entities.spawn_unit(game.soldier, 0, above)
	# Without stairs there is no other way up.
	for building in game.entities.all_buildings():
		if building.data.is_stairs:
			game.entities.remove(building.entity_id)
	await _navmesh_settled()
	var ids := game._spawn_row(game.soldier, 1, Vector3(-4, 0, -9), 3)
	game.commands.submit(AttackCommand.new(1, ids, guard.entity_id))
	await _until(func() -> bool: return parts.any(func(b: Building) -> bool: return b.health.fraction() < 1.0), 20.0)
	_check(parts.any(func(b: Building) -> bool: return b.health.fraction() < 1.0), "they turn on the wall")
	_check(_is_up(guard) and guard.health.fraction() == 1.0, "the guard stays up there, unhurt")


func test_siege_tower_leads_onto_the_wall() -> void:
	var parts := await _build()
	var tower := game.entities.spawn_unit(game.get_unit_data(&"siege_tower"), 1, Vector3(parts[1].global_position.x, 0, -12))
	game.commands.submit(AttackCommand.new(1, PackedInt32Array([tower.entity_id]), parts[1].entity_id))
	await _until(func() -> bool: return game.navigation.has_passage(tower.entity_id), 40.0)
	_check(game.navigation.has_passage(tower.entity_id), "docked")
	await _navmesh_settled()
	var ids := game._spawn_row(game.soldier, 1, Vector3(-3, 0, -14), 3)
	game.commands.submit(MoveCommand.new(1, ids, parts[2].global_position + Vector3.UP * 3.6))
	await _ticks(3)
	await _until(func() -> bool: return _all_idle(ids), 40.0)
	for id in ids:
		_check(_is_up(game.entities.get_unit(id)), "%s climbed it" % game.entities.get_unit(id).global_position)


func test_falls_with_the_wall() -> void:
	var parts := await _build()
	var above := parts[2].global_position
	above.y += 3.6
	var unit := game.entities.spawn_unit(game.soldier, 0, above)
	parts[2].health.take_damage(100000.0, 0)
	await _navmesh_settled()
	_check(unit.global_position.y < 1.0 and is_equal_approx(unit.health.fraction(), 1.0 - Entities.FALL_DAMAGE)
			or unit.squad.alive < unit.squad.size, "hurt, on the ground")
	_check(parts[3]._joints() & 2 == 0, "the neighbour's side is open")
	var path := game.navigation.find_path(Vector3(above.x, 0, -8), Vector3(above.x, 0, 8), 1)
	_check(_flat_distance(path[-1], Vector3(above.x, 0, 8)) < 1.0 and NavigationSystem._length(path) < 20.0, "a breach to walk through")


func _fit(rampart: Building, id: StringName) -> void:
	rampart.upgrader.gain(game.research.get_technology(id))
	rampart.refresh_stats()


func test_gate_leads_below_the_walkway() -> void:
	var parts := await _build(6)
	var gate := parts[4]
	var above := gate.global_position + Vector3.UP * 3.6
	var guard := game.entities.spawn_unit(game.archer, 0, above)
	guard.stance = Unit.Stance.HOLD
	_fit(gate, &"rampart_gate")
	await _navmesh_settled()
	_check(game.navigation._passages[gate.entity_id].lanes.size() == 1, "one way through, not along the wall")
	var north := Vector3(above.x, 0, -9)
	var south := Vector3(above.x, 0, 9)
	_check(NavigationSystem._length(game.navigation.find_path(south, north, 0)) < 19.5, "straight through for its owner")
	_check(NavigationSystem._length(game.navigation.find_path(south, north, 1)) > 20.5, "the long way for others")
	var ids := game._spawn_row(game.soldier, 0, south, 3)
	game.commands.submit(MoveCommand.new(0, ids, north))
	await _ticks(3)
	var lowest := [INF]
	var turned := [false]
	await _until(func() -> bool:
		for id in ids:
			var unit := game.entities.get_unit(id)
			if gate.distance_to(unit.global_position) == 0.0:
				lowest[0] = minf(lowest[0], absf(unit.global_position.y - game.terrain.ground_height_at(unit.global_position.x, unit.global_position.z)))
				_check(unit.global_position.y < 1.0 and not game.combat.is_on_wall(unit.global_position), "below, not on top")
				if not turned[0]:
					# A new order half way through must not get anyone lost.
					turned[0] = true
					game.commands.submit(MoveCommand.new(0, ids, north))
		return _all_idle(ids), 25.0)
	_check(lowest[0] < 0.1, "through the gate")
	for id in ids:
		_check(game.entities.get_unit(id).global_position.z < -6.0, "on the other side")
	_check(_is_up(guard) and _flat_distance(guard.global_position, above) < 0.6, "the guard above is not disturbed")
	game.commands.submit(MoveCommand.new(0, PackedInt32Array([guard.entity_id]), parts[1].global_position + Vector3.UP * 3.6))
	await _ticks(3)
	await _until(guard.is_idle, 15.0)
	_check(_is_up(guard) and guard.global_position.x < parts[2].global_position.x, "and can walk along the wall")


func test_archer_post_reaches_further_and_covers() -> void:
	var parts := await _build()
	var archer := game.entities.spawn_unit(game.archer, 0, parts[1].global_position + Vector3.UP * 3.6)
	_fit(parts[1], &"archer_post")
	_check(is_equal_approx(archer.attacker.full_reach(), archer.attacker.reach + Attacker.HIGH_GROUND + 2.0), "further than from a bare wall")
	var before := archer.health.current
	var bolt := game.archer.attack
	game.combat.hit(bolt, 0, archer.health, 1.0)
	_check(is_equal_approx(before - archer.health.current, bolt.damage_against(archer.health.armor) * 0.3), "more cover")
	_check(_is_up(archer), "and one can still stand there")


func test_cauldron_pours_on_those_below() -> void:
	var parts := await _build()
	_fit(parts[1], &"cauldron")
	var at := parts[1].global_position
	var climber := game.entities.spawn_unit(game.soldier, 1, at + Vector3.UP * 3.6)
	var far := game.entities.spawn_unit(game.soldier, 1, at + Vector3(0, 0, -11))
	for unit in [climber, far]:
		unit.stance = Unit.Stance.HOLD
	var wood := game.economy.account(0).wood
	await _ticks(60)
	_check(climber.health.fraction() == 1.0 and far.health.fraction() == 1.0, "not on the wall, nor far away")
	_check(game.economy.account(0).wood == wood, "nothing used")
	var victims: Array[Unit] = []
	for i in 2:
		victims.append(game.entities.spawn_unit(game.soldier, 1, at + Vector3(i * 1.2, 0, -3.2)))
		victims[i].stance = Unit.Stance.HOLD
	await _ticks(60)
	_check(victims.all(func(u: Unit) -> bool: return not is_instance_valid(u) or u.health.fraction() < 1.0), "those at its foot are scalded")
	_check(climber.health.fraction() == 1.0, "but not who stands above")
	_check(is_equal_approx(game.economy.account(0).wood, wood - 5.0), "for 5 wood")
	var fitting: MeshInstance3D = parts[1].get_node(^"Fitting")
	var effects := fitting.get_children().filter(func(n: Node) -> bool: return n is FittingEffects)
	_check(effects.size() == 1 and effects[0].get_children().any(func(n: Node) -> bool: return n is GPUParticles3D), "its fire smokes")
	game.economy.account(0).wood = 0.0
	var left: Array = victims.filter(func(u: Unit) -> bool: return is_instance_valid(u)).map(func(u: Unit) -> float: return u.health.current)
	await _ticks(30 * 9)
	_check(left == victims.filter(func(u: Unit) -> bool: return is_instance_valid(u)).map(func(u: Unit) -> float: return u.health.current), "nothing left to heat it with")


func test_fittings_swing_when_they_strike() -> void:
	var parts := await _build()
	_fit(parts[1], &"cauldron")
	var fitting: MeshInstance3D = parts[1].get_node(^"Fitting")
	_check(is_zero_approx(fitting.get_instance_shader_parameter(&"thrown")), "the pot waits upright")
	var effects: FittingEffects = fitting.get_children().filter(func(n: Node) -> bool: return n is FittingEffects)[0]
	effects.strike()
	await _ticks(12)
	_check(fitting.get_instance_shader_parameter(&"thrown") > 0.5, "and tips when it pours")
	await _ticks(30 * 3)
	_check(is_zero_approx(fitting.get_instance_shader_parameter(&"thrown")), "then rights itself")


func test_wall_catapult_needs_a_crew() -> void:
	var parts := await _build()
	parts[1].upgrader.finish_tier()
	_fit(parts[1], &"wall_catapult")
	var target := game.entities.spawn_unit(game.soldier, 1, parts[1].global_position + Vector3(0, 0, -20))
	target.stance = Unit.Stance.HOLD
	await _ticks(90)
	_check(not parts[1].is_manned() and target.health.fraction() == 1.0, "silent without a crew")
	var crew := game.entities.spawn_unit(game.soldier, 0, parts[1].global_position + Vector3.UP * 3.6)
	crew.stance = Unit.Stance.HOLD
	await _ticks(120)
	_check(parts[1].is_manned() and (not is_instance_valid(target) or target.health.fraction() < 1.0), "with one, it fires")


func test_captains_use_what_stands_there() -> void:
	var parts := await _build()
	_fit(parts[1], &"cauldron")
	var crew := game.entities.spawn_unit(game.soldier, 0, parts[1].global_position + Vector3.UP * 3.6)
	await _ticks(5)
	game.commands.submit(LeadCommand.new(0, crew.entity_id, true))
	await _ticks(2)
	var man := func(part: Building) -> void:
		game.commands.submit(ManCommand.new(0, crew.entity_id, part.entity_id))
	man.call(parts[1])
	await _ticks(2)
	_check(crew.led().post() == parts[1], "at the cauldron")
	var victim := game.entities.spawn_unit(game.soldier, 1, parts[1].global_position + Vector3(0, 0, -3.2))
	victim.stance = Unit.Stance.HOLD
	victim.process_mode = Node.PROCESS_MODE_DISABLED
	await _ticks(20)
	_check(victim.health.fraction() == 1.0, "it waits")
	game.commands.submit(BlowCommand.new(0, crew.entity_id, 0.0, -1.2, 1.0))
	await _ticks(40)
	_check(not is_instance_valid(victim) or victim.health.fraction() < 1.0, "poured on who stands below")
	# Not before: whoever stands at the cauldron is its crew as well.
	_fit(parts[2], &"wall_catapult")
	man.call(parts[2])
	await _ticks(2)
	_check(crew.led().post() == parts[2], "over to the catapult")
	var from := crew.led().muzzle()
	# Not far: the valley isn't flat for long, and the stone comes from high up.
	var speed := crew.led().velocity_of(0.0, 0.0, 0.2)
	var time := (speed.y + sqrt(speed.y * speed.y + 2.0 * CombatSystem.GRAVITY * from.y)) / CombatSystem.GRAVITY
	var target := game.entities.spawn_unit(game.soldier, 1, game.navigation.closest_point(from + speed * time))
	target.stance = Unit.Stance.HOLD
	target.process_mode = Node.PROCESS_MODE_DISABLED
	await _ticks(20)
	game.commands.submit(BlowCommand.new(0, crew.entity_id, 0.0, 0.0, 0.2))
	await _ticks(90)
	_check(not is_instance_valid(target) or target.health.fraction() < 1.0, "and a stone right where it was aimed")
	_check(crew.global_position.distance_to(parts[2].global_position) < 6.0 and _is_up(crew), "nobody left the wall")


func test_gates_open_and_shut() -> void:
	var parts := await _build(6)
	var gate := parts[4]
	_fit(gate, &"rampart_gate")
	await _navmesh_settled()
	var north := Vector3(gate.global_position.x, 0, -9)
	var south := Vector3(gate.global_position.x, 0, 9)
	var leads := func(player_id: int) -> bool:
		return NavigationSystem._length(game.navigation.find_path(south, north, player_id)) < 19.5
	_check(leads.call(0) and not leads.call(1), "guarded: only for its owner")
	game.commands.submit(GateCommand.new(1, PackedInt32Array([gate.entity_id]), Building.Gate.OPEN))
	await _navmesh_settled()
	_check(gate.gate == Building.Gate.GUARDED, "others can't give orders to it")
	game.commands.submit(GateCommand.new(0, PackedInt32Array([gate.entity_id]), Building.Gate.OPEN))
	await _navmesh_settled()
	_check(leads.call(0) and leads.call(1), "open: for everybody")
	var ids := game._spawn_row(game.soldier, 1, south, 1)
	game.commands.submit(MoveCommand.new(1, ids, north))
	await _ticks(3)
	await _until(func() -> bool: return _all_idle(ids), 20.0)
	_check(game.entities.get_unit(ids[0]).global_position.z < -7.0, "an enemy walks in, %v" % game.entities.get_unit(ids[0]).global_position)
	game.commands.submit(GateCommand.new(0, PackedInt32Array([gate.entity_id]), Building.Gate.BARRED))
	await _navmesh_settled()
	_check(not leads.call(0) and not leads.call(1), "barred: for nobody")
	_check(gate.save_state().gate == Building.Gate.BARRED, "which is remembered")
	controller.selection.replace([gate.selectable])
	controller.cycle_stance()
	await _navmesh_settled()
	_check(gate.gate == Building.Gate.GUARDED and leads.call(0) and not leads.call(1), "and back to the start with a key")
