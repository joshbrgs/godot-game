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
	_place(&"stairs", Vector2i(-2, 2))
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
	_check(game.placement.check(stairs, Vector2i(-2, 2), 0, 0) == PlacementSystem.Result.NO_RAMPART, "nothing to lead up to")
	_place(&"rampart", Vector2i(-2, 0))
	_check(game.placement.check(stairs, Vector2i(-2, 2), 0, 0) == PlacementSystem.Result.OK, "against its south side")
	_check(game.placement.check(stairs, Vector2i(-1, 2), 0, 0) == PlacementSystem.Result.NO_RAMPART, "not half beside it")
	_check(game.placement.check(stairs, Vector2i(0, 0), 1, 0) == PlacementSystem.Result.OK, "or, turned, its east side")
	_check(game.placement.check(stairs, Vector2i(-2, 2), 0, 1) == PlacementSystem.Result.NO_RAMPART, "not someone else's")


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
	for id in ids:
		_check(_is_up(game.entities.get_unit(id)), "%s is up" % game.entities.get_unit(id).global_position)
	game.commands.submit(MoveCommand.new(0, ids, Vector3(0, 0, -12)))
	await _ticks(3)
	await _until(func() -> bool: return _all_idle(ids), 40.0)
	for id in ids:
		var at := game.entities.get_unit(id).global_position
		_check(at.z < -8.0 and absf(at.y - game.terrain.ground_height_at(at.x, at.z)) < 0.1, "and down again, around the wall")


func test_wall_keeps_blades_away() -> void:
	var parts := await _build()
	var above := parts[1].global_position
	above.y += 2.4
	var archer := game.entities.spawn_unit(game.archer, 0, above)
	_check(_is_up(archer), "on top")
	_check(archer.attacker.full_reach() == archer.attacker.reach + Attacker.HIGH_GROUND, "further reach")
	var enemy := game.entities.spawn_unit(game.soldier, 1, Vector3(above.x, 0, -3.2))
	enemy.stance = Unit.Stance.HOLD
	_check(not enemy.attacker.in_range(archer.health), "out of reach for a spear")
	var bolt := game.archer.attack
	var before := archer.health.current
	game.combat.hit(bolt, enemy.entity_id, archer.health, 1.0)
	_check(is_equal_approx(before - archer.health.current, bolt.damage_against(archer.health.armor) * (1.0 - CombatSystem.COVER)), "cover from arrows")
	var wounded := archer.health.current
	await _ticks(30 * 8)
	_check(_is_up(archer) and archer.health.current >= wounded, "unhurt")
	_check(not is_instance_valid(enemy) or enemy.health.fraction() < 0.9, "while it shoots them")


func test_attackers_break_what_they_cannot_climb() -> void:
	var parts := await _build()
	var above := parts[1].global_position
	above.y += 2.4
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
	game.commands.submit(MoveCommand.new(1, ids, parts[2].global_position + Vector3.UP * 2.4))
	await _ticks(3)
	await _until(func() -> bool: return _all_idle(ids), 40.0)
	for id in ids:
		_check(_is_up(game.entities.get_unit(id)), "%s climbed it" % game.entities.get_unit(id).global_position)


func test_falls_with_the_wall() -> void:
	var parts := await _build()
	var above := parts[2].global_position
	above.y += 2.4
	var unit := game.entities.spawn_unit(game.soldier, 0, above)
	parts[2].health.take_damage(100000.0, 0)
	await _navmesh_settled()
	_check(unit.global_position.y < 1.0 and is_equal_approx(unit.health.fraction(), 1.0 - Entities.FALL_DAMAGE)
			or unit.squad.alive < unit.squad.size, "hurt, on the ground")
	_check(parts[3]._joints() & 2 == 0, "the neighbour's side is open")
	var path := game.navigation.find_path(Vector3(above.x, 0, -8), Vector3(above.x, 0, 8), 1)
	_check(_flat_distance(path[-1], Vector3(above.x, 0, 8)) < 1.0 and NavigationSystem._length(path) < 20.0, "a breach to walk through")
