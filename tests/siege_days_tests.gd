extends MatchTest
## Walls ordered all at once, and keeps that hold out as long as there is something in the stores.


func _keep(owner_id := 0, at := Vector3.ZERO) -> Building:
	return game._place_finished(&"keep", owner_id, at)


func _walled(centre: Building) -> TownWalls.Ring:
	game.economy.account(centre.owner_id).wood = 5000.0
	game.commands.submit(WallPlanCommand.new(centre.owner_id, centre.entity_id, &"ring"))
	await _ticks(3)
	return game.town_walls.rings_of(centre)[0]


## Builds whatever is planned at once.
func _finish(ring: TownWalls.Ring) -> void:
	for i in 60:
		for cell in ring.cells:
			var wall := game.town_walls.section(ring, cell)
			if wall and not wall.is_complete():
				wall.add_work(100.0)
		await _ticks(TownWalls.INTERVAL)
		if game.town_walls.is_done(ring):
			break
	await _navmesh_settled()


func _gets_in(player_id: int, from: Vector3, to: Vector3) -> bool:
	var path := game.navigation.find_path(game.navigation.closest_point(from), to, player_id)
	return not path.is_empty() and _flat_distance(path[-1], to) < 5.0


func test_a_ring_keeps_enemies_out() -> void:
	await _clear()
	var keep := _keep()
	game._place_finished(&"market", 0, Vector3(27, 0, 4)) # In the way.
	var ring := await _walled(keep)
	_check(ring.gates.size() >= 6, "gates: %d" % ring.gates.size())
	_check(ring.cells.size() > 60 and ring.cells.filter(func(c: Vector2i) -> bool: return game.town_walls.section(ring, c) != null).size() <= TownWalls.AT_ONCE, "a few at a time")
	await _finish(ring)
	_check(game.town_walls.is_done(ring), "it is closed: %d missing" % game.town_walls.missing(ring).size())
	_check(ring.gates.all(func(c: Vector2i) -> bool: return game.town_walls.section(ring, c).is_gate()), "with gates")
	var inside := Vector3(8, 0, 8)
	_check(_gets_in(0, Vector3(55, 0, 0), inside), "one's own walk in")
	_check(not _gets_in(1, Vector3(55, 0, 0), inside), "and enemies don't")
	# A gap is closed again.
	var cell: Vector2i = ring.cells.filter(func(c: Vector2i) -> bool: return c not in ring.gates)[0]
	game.town_walls.section(ring, cell).health.take_damage(INF, 0)
	await _ticks(TownWalls.INTERVAL * 2)
	_check(game.town_walls.section(ring, cell) != null, "gaps are closed")


func test_rings_grow_and_turn_to_stone() -> void:
	await _clear()
	var keep := _keep()
	var ring := await _walled(keep)
	_check(game.town_walls.plans(keep).map(func(p: WallPlan) -> StringName: return p.id) == [&"pause"], "first this one")
	await _finish(ring)
	controller.selection.replace([keep.selectable] as Array[Selectable])
	await _ticks(2)
	_check(WallPlan.of(&"outer") in controller.building_options() and WallPlan.of(&"stone") in controller.building_options(), "then more is on offer")
	game.economy.account(0).gold = 50000.0
	controller.choose(WallPlan.of(&"stone"))
	await _ticks(2)
	await _until(func() -> bool: return game.town_walls.is_done(ring), 400.0)
	_check(game.town_walls.section(ring, ring.cells[0]).upgrader.tier == 2, "stone")
	controller.choose(WallPlan.of(&"outer"))
	await _ticks(2)
	var rings := game.town_walls.rings_of(keep)
	_check(rings.size() == 2 and rings[1].cells.size() > ring.cells.size() and not rings[1].cells.any(func(c: Vector2i) -> bool: return c in ring.cells), "a second one around it")
	var state: Array = bytes_to_var(var_to_bytes(game.town_walls.save_state()))
	var other := TownWalls.new()
	other.load_state(state)
	_check(other.rings.size() == 2 and other.rings[0].tier == 2 and other.rings[1].cells == rings[1].cells, "saved")
	other.free()


func test_villages_can_be_walled() -> void:
	await _clear()
	var village := game._place_finished(&"village", 0, Vector3.ZERO)
	var ring := await _walled(village)
	await _finish(ring)
	_check(game.town_walls.is_done(ring) and not _gets_in(1, Vector3(50, 0, 0), Vector3(6, 0, 6)), "nobody gets in")


func test_keeps_hold_out() -> void:
	await _clear()
	game.sieges.begin(256)
	var keep := _keep()
	for i in 6:
		var enemy := game.entities.spawn_unit(game.soldier, 1, Vector3(30 + i * 2, 0, 12))
		enemy.process_mode = Node.PROCESS_MODE_DISABLED
	await _ticks(Sieges.INTERVAL * 2)
	_check(not game.sieges.is_besieged(keep), "not yet")
	await _ticks(roundi(Sieges.SETTLED) * 30 + Sieges.INTERVAL)
	_check(game.sieges.is_besieged(keep) and game.sieges.describe(keep) != "", "under siege")
	keep.health.take_damage(INF, 0)
	_check(not keep.breached and keep.health.fraction() > 0.9, "it can't fall yet")
	var before := game.sieges.stores(keep)
	await _ticks(600)
	_check(game.sieges.stores(keep) < before, "but the stores run low")
	var mill := game._place_finished(&"market", 0, Vector3(16, 0, 0))
	before = game.sieges.stores(keep)
	mill.health.take_damage(INF, 0)
	await _ticks(2)
	_check(game.sieges.stores(keep) < before - 0.03, "sooner without a market")
	game.sieges._set_stores(keep, 0.0, [])
	await _ticks(40)
	keep.health.take_damage(INF, 0)
	await _ticks(2)
	_check(keep.breached, "then it falls")


func test_stores_fill_up_again() -> void:
	await _clear()
	game.sieges.begin(256)
	var keep := _keep()
	game.sieges._set_stores(keep, 0.5, [])
	await _ticks(300)
	_check(game.sieges.stores(keep) > 0.5 and not game.sieges.is_besieged(keep), "nobody is there")
	game.sieges._taken[1] = game.time_played
	game.time_played += 2.5 * DayNight.DAY_LENGTH
	_check(game.sieges.is_time(1) and not game.sieges.is_time(1, 5.0), "computers wait for their day")


func test_an_only_keep_is_spared() -> void:
	await _clear()
	game.sieges.begin(512)
	_keep()
	game.time_played = 8.0 * DayNight.DAY_LENGTH
	_check(game.sieges.is_time(1) and game.sieges.is_spared(0), "the only one, on day 8")
	game.time_played = 15.5 * DayNight.DAY_LENGTH
	_check(not game.sieges.is_spared(0) and game.sieges.is_spared(0, 1.5), "not for ever, if they aren't easy")
	game.time_played = 8.0 * DayNight.DAY_LENGTH
	_keep(0, Vector3(70, 0, 0))
	_check(not game.sieges.is_spared(0), "nor one of two")


func test_walls_come_with_the_keep() -> void:
	await _clear()
	var keep := _keep()
	var ring := await _walled(keep)
	await _finish(ring)
	game.entities.change_owner(keep, 1)
	var now: Building = game.entities.all_buildings().filter(func(b: Building) -> bool: return b.data.is_base)[0]
	game.town_walls.hand_over(now, 0)
	await _ticks(3)
	_check(ring.owner_id == 1 and ring.paused and game.town_walls.section(ring, ring.cells[0]) != null, "they are theirs now")
	_check(game.town_walls.section(ring, ring.gates[0]).is_gate(), "gates and all")
