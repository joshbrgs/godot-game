extends MatchTest
## Walls, gates and towers, and the ways to get past them.

const HALF := 5


func start_match() -> void:
	await super()
	await _clear()
	for player_id in 2:
		var account := game.economy.account(player_id)
		account.gold = 10000.0
		account.wood = 10000.0
		account.ore = 10000.0
		account.food = 10000.0


func test_lines_have_no_diagonal_gaps() -> void:
	for to: Vector2i in [Vector2i(7, 0), Vector2i(-4, 9), Vector2i(12, -5), Vector2i(-6, -6), Vector2i.ZERO]:
		var cells := PlacementSystem.line(Vector2i.ZERO, to)
		_check(cells[0] == Vector2i.ZERO and cells[-1] == to, "goes all the way to %s" % to)
		_check(cells.size() == absi(to.x) + absi(to.y) + 1, "without detours")
		for i in range(1, cells.size()):
			_check((cells[i] - cells[i - 1]).length_squared() == 1, "edge to edge")
	_check(PlacementSystem.line(Vector2i.ZERO, Vector2i(500, 0)).size() == PlacementSystem.MAX_LINE, "not endless")


func test_workers_build_a_line() -> void:
	var workers := PackedInt32Array([_spawn(&"worker", 0, Vector3(-4, 0, 4)).entity_id, _spawn(&"worker", 0, Vector3(6, 0, 4)).entity_id])
	# Something in the way leaves a gap instead of spoiling the whole line.
	var tower := game.get_building_data(&"watchtower")
	game.entities.spawn_building(tower, 0, Vector2i(1, 0), 0).add_work(tower.build_time)
	var wood := game.economy.account(0).wood
	game.commands.submit(BuildWallCommand.new(0, workers, &"wall", Vector2i(-3, 0), Vector2i(4, 0)))
	await _ticks(2)
	_check(_walls().size() == 7, "seven of eight (%d)" % _walls().size())
	_check(is_equal_approx(wood - game.economy.account(0).wood, 7 * 6.0), "paid for seven")
	await _until(func() -> bool: return _walls().all(func(b: Building) -> bool: return b.is_complete()), 40.0)
	_check(_walls().all(func(b: Building) -> bool: return b.is_complete()), "all finished")


func test_only_the_owner_passes_a_gate() -> void:
	var ring := _ring(0)
	var gate: Building = ring[Vector2i(0, HALF)]
	var inside := _spawn(&"soldier", 0, Vector3(1, 0, 1))
	var enemy := _spawn(&"worker", 1, Vector3(1, 0, 24))
	await _navmesh_settled()
	game.commands.submit(MoveCommand.new(0, PackedInt32Array([inside.entity_id]), Vector3(1, 0, 20), false, false))
	await _until(func() -> bool: return inside.is_idle(), 15.0)
	_check(inside.global_position.z < HALF * 2, "shut in by the wall")
	_fit(gate, &"gate")
	_check(gate.title() == "Palisade, Gate", "says so")
	await _ticks(10)
	game.commands.submit(MoveCommand.new(0, PackedInt32Array([inside.entity_id]), Vector3(1, 0, 20), false, false))
	await _until(func() -> bool: return inside.is_idle(), 20.0)
	_check(_flat_distance(inside.global_position, Vector3(1, 0, 20)) < 2.0, "out through the gate (%s)" % inside.global_position)
	game.commands.submit(MoveCommand.new(1, PackedInt32Array([enemy.entity_id]), Vector3(1, 0, 1), false, false))
	await _until(func() -> bool: return enemy.is_idle(), 20.0)
	_check(enemy.global_position.z > HALF * 2 + 1, "but no enemy gets in")
	# An army squeezes through as well, and the gate closes when it is turned into a tower.
	var ids := PackedInt32Array()
	for i in 10:
		ids.append(_spawn(&"soldier", 0, Vector3(-9 + i * 2, 0, 18)).entity_id)
	game.entities.remove(enemy.entity_id)
	game.commands.submit(MoveCommand.new(0, ids, Vector3(1, 0, 0), false, false))
	await _until(func() -> bool: return _all_idle(ids), 40.0)
	var through := 0
	for id in ids:
		through += int(absf(game.entities.get_unit(id).global_position.z) < HALF * 2)
	_check(through == 10, "ten squads got in (%d)" % through)
	_fit(gate, &"arrow_tower")
	_check(gate.attacker.attack != null and not game.navigation.has_passage(gate.entity_id), "a tower is no gate")


func test_armies_break_through() -> void:
	_ring(1)
	var target := _finished(&"barracks", Vector3(0, 0, 0), 1)
	var id := target.entity_id
	var soldiers := PackedInt32Array()
	for i in 8:
		soldiers.append(_spawn(&"soldier", 0, Vector3(-7 + i * 2, 0, 18)).entity_id)
	await _navmesh_settled()
	game.commands.submit(MoveCommand.new(0, soldiers, Vector3(1, 0, 6), false, true))
	await _until(func() -> bool: return game.entities.get_building(id) == null, 90.0)
	_check(_walls().size() < HALF * 8, "a hole in the wall")
	_check(_walls().size() > HALF * 8 - 12, "but most of it was left alone (%d)" % _walls().size())
	_check(game.entities.get_building(id) == null, "and on to what is behind it")


func test_stone_needs_siege_weapons() -> void:
	var wall := _finished(&"wall", Vector3(0, 0, 0), 1)
	var soldier: AttackData = game.soldier.attack
	var ram: AttackData = load("res://data/units/ram.tres").attack
	var before := soldier.damage_against(wall.health.armor)
	var health := wall.health.maximum
	wall.upgrader.finish_tier()
	_check(wall.title() == "Stone Wall" and wall.health.maximum > health * 2.5, "much tougher")
	_check(soldier.damage_against(wall.health.armor) < before * 0.5, "spears hardly scratch it")
	_check(is_equal_approx(ram.damage_against(wall.health.armor), ram.damage), "rams do")


func test_catapults_outrange_towers_and_splash() -> void:
	var tower := _finished(&"wall", Vector3(0, 0, -20), 1)
	_fit(tower, &"ballista_tower")
	var bystander := _spawn(&"worker", 1, tower.global_position + Vector3(2.5, 0, 0))
	var friend := _spawn(&"worker", 0, tower.global_position + Vector3(-2.5, 0, 0))
	friend.set_physics_process(false)
	tower.set_physics_process(false) # Not to shoot our spotter.
	var catapult := _spawn(&"catapult", 0, Vector3(0, 0, 10))
	var id := tower.entity_id
	await _navmesh_settled()
	game.commands.submit(AttackCommand.new(0, PackedInt32Array([catapult.entity_id]), id))
	await _until(func() -> bool: return game.entities.get_building(id) == null, 60.0)
	_check(game.entities.get_building(id) == null, "tower destroyed")
	_check(_flat_distance(catapult.global_position, Vector3(1, 0, -19)) > 19.0, "from far away")
	_check(not is_instance_valid(bystander) or bystander.health.fraction() < 1.0, "splash hurts enemies")
	_check(friend.health.fraction() == 1.0, "but no friends")
	var reach: float = load("res://data/units/catapult.tres").attack.reach
	for technology in game.research.tree(&"wall"):
		_check(technology.attack == null or technology.attack.reach < reach, "outranges the %s" % technology.display_name)



func test_mantlets_shelter_but_cannot_fight() -> void:
	var mantlet := _spawn(&"mantlet", 0, Vector3(0, 0, 10))
	var behind := _spawn(&"archer", 0, Vector3(0, 0, 12))
	var apart := _spawn(&"archer", 0, Vector3(20, 0, 20))
	for unit: Unit in [behind, apart]:
		unit.stance = Unit.Stance.HOLD
	await _ticks(4)
	_check(game.combat._is_behind_tower(behind) and not game.combat._is_behind_tower(apart), "shelters those close to it")
	_check(mantlet.data.attack == null and mantlet.data.is_machine(), "a machine that does not fight")
	_check(mantlet.averted(AttackData.Kind.ARROW) > 0.5, "and arrows hardly hurt it")


func test_trebuchets_outrange_catapults() -> void:
	var trebuchet: UnitData = load("res://data/units/trebuchet.tres")
	var catapult: UnitData = load("res://data/units/catapult.tres")
	_check(trebuchet.attack.reach > catapult.attack.reach + 8.0, "throws much further")
	_check(trebuchet.attack.damage > catapult.attack.damage and trebuchet.speed < catapult.speed, "harder, and slower")
	var mesh := trebuchet.body_mesh as ArrayMesh
	var arm := false
	for surface in mesh.get_surface_count():
		var uvs: PackedVector2Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_TEX_UV]
		for uv in uvs:
			arm = arm or (int(uv.x) & 3) == 3
	_check(arm, "its arm swings")

func test_siege_tower_carries_an_army_over() -> void:
	var ring := _ring(1)
	var wall: Building = ring[Vector2i(0, HALF)]
	var tower := _spawn(&"siege_tower", 0, Vector3(1, 0, 20))
	var ids := PackedInt32Array()
	for i in 6:
		ids.append(_spawn(&"soldier", 0, Vector3(-5 + i * 2, 0, 24)).entity_id)
	await _navmesh_settled()
	game.commands.submit(AttackCommand.new(0, PackedInt32Array([tower.entity_id]), wall.entity_id))
	await _until(func() -> bool: return game.navigation.has_passage(tower.entity_id), 20.0)
	_check(game.navigation.has_passage(tower.entity_id), "docked")
	game.commands.submit(MoveCommand.new(0, ids, Vector3(1, 0, 0), false, false))
	var highest := [0.0]
	await _until(func() -> bool:
		for id in ids:
			var at := game.entities.get_unit(id).global_position
			highest[0] = maxf(highest[0], at.y - game.terrain.height_at(at.x, at.z))
		return _all_idle(ids), 40.0)
	var over := 0
	for id in ids:
		over += int(absf(game.entities.get_unit(id).global_position.z) < HALF * 2)
	_check(over == 6, "everyone is over the wall (%d)" % over)
	_check(highest[0] > 2.0, "and climbed it (%.1f)" % highest[0])
	_check(_walls().size() == HALF * 8, "which still stands")
	game.commands.submit(MoveCommand.new(0, PackedInt32Array([tower.entity_id]), Vector3(1, 0, 24), false, false))
	await _ticks(5)
	_check(not game.navigation.has_passage(tower.entity_id), "the way closes when it leaves")


func test_walls_survive_saving() -> void:
	var ring := _ring(0)
	_fit(ring[Vector2i(0, HALF)], &"gate")
	var enemy_wall := _finished(&"wall", Vector3(0, 0, -30), 1)
	var tower := _spawn(&"siege_tower", 0, Vector3(1, 0, -25))
	await _navmesh_settled()
	game.commands.submit(AttackCommand.new(0, PackedInt32Array([tower.entity_id]), enemy_wall.entity_id))
	await _until(func() -> bool: return game.navigation.has_passage(tower.entity_id), 15.0)
	var gate_id: int = ring[Vector2i(0, HALF)].entity_id
	var tower_id := tower.entity_id
	var state := game.save_state()
	await end_match()
	MatchSave.pending = state
	await super.start_match()
	_check(_walls().size() == HALF * 8 + 1, "every section")
	_check(game.navigation.has_passage(gate_id), "the gate opens")
	await _until(func() -> bool: return game.navigation.has_passage(tower_id), 10.0)
	_check(game.navigation.has_passage(tower_id), "and the siege tower is back at the wall")


## A square of finished walls around the middle of the map, by cell.
func _ring(owner_id: int) -> Dictionary[Vector2i, Building]:
	var ring: Dictionary[Vector2i, Building] = {}
	var data := game.get_building_data(&"wall")
	for i in range(-HALF, HALF):
		for cell: Vector2i in [Vector2i(i, -HALF), Vector2i(HALF, i), Vector2i(-i, HALF), Vector2i(-HALF, -i)]:
			var building := game.entities.spawn_building(data, owner_id, cell, 0)
			building.add_work(data.build_time)
			ring[cell] = building
	return ring


func _walls() -> Array[Building]:
	return game.entities.all_buildings().filter(func(b: Building) -> bool: return b.data.is_wall)


func _fit(wall: Building, id: StringName) -> void:
	wall.upgrader.gain(game.research.get_technology(id))
	wall.refresh_stats()


func _spawn(type: StringName, owner_id: int, at: Vector3) -> Unit:
	return game.entities.spawn_unit(load("res://data/units/%s.tres" % type), owner_id, at)


func _finished(type: StringName, at: Vector3, owner_id: int) -> Building:
	var data := game.get_building_data(type)
	var building := game.entities.spawn_building(data, owner_id, game.placement.cells_at(data, at, 0).position, 0)
	building.add_work(data.build_time)
	return building
