extends MatchTest
## Shields and engines that break, traps on roads, and who counts as part of the army.


func start_match() -> void:
	await super()
	await _clear()
	await _navmesh_settled()


func _unit(id: StringName, owner_id: int, at: Vector3) -> Unit:
	var unit := game.entities.spawn_unit(game.get_unit_data(id), owner_id, at)
	unit.stance = Unit.Stance.HOLD
	return unit


func _pave() -> void:
	for x in range(-6, 7):
		game.roads.pave(Vector2i(x, 0))


func test_shields_break_and_are_mended() -> void:
	var squad := _unit(&"soldier", 0, Vector3.ZERO)
	var foe := _unit(&"soldier", 1, Vector3(0, 0, 40))
	await _ticks(3)
	var before := squad.averted(AttackData.Kind.ARROW)
	var blows := 0
	while squad.has_shield() and blows < 200:
		squad.health.restore(squad.health.maximum)
		game.combat.hit(foe.attacker.attack, foe.entity_id, squad.health, 1.0)
		blows += 1
	_check(squad.shields_broken and blows > 4 and blows < 60, "after %d blows" % blows)
	_check(squad.averted(AttackData.Kind.ARROW) < before, "arrows hurt more")
	var state := squad.save_state()
	game.entities.remove(squad.entity_id)
	squad = game.entities.restore_unit(state)
	_check(squad.shields_broken, "saved")
	_finished(&"keep", Vector2i(4, 4), 0)
	squad.last_hurt = -INF
	await _until(func() -> bool: return squad.has_shield(), 50.0)
	_check(squad.has_shield() and is_equal_approx(squad.averted(AttackData.Kind.ARROW), before), "a keep has new ones")


func test_bought_shields_are_gone_for_good() -> void:
	var squad := _unit(&"soldier", 0, Vector3.ZERO)
	squad.wear(GearData.Slot.SHIELD, CargoSystem.get_gear(&"kite_shield"))
	squad.batter_shields(130.0, false)
	_check(squad.has_shield() and squad.worn(GearData.Slot.SHIELD) != null, "they hold out longer")
	squad.batter_shields(100.0, false)
	_check(squad.worn(GearData.Slot.SHIELD) == null and not squad.has_shield(), "but not forever")
	squad.wear(GearData.Slot.SHIELD, CargoSystem.get_gear(&"oathwall"))
	squad.batter_shields(10000.0, false)
	_check(squad.has_shield(), "the Oathwall does")


func test_a_captains_own_shield() -> void:
	var squad := _unit(&"soldier", 0, Vector3.ZERO)
	game.commands.submit(LeadCommand.new(0, squad.entity_id, true))
	await _ticks(3)
	var led := squad.led()
	led._guards = true
	led._guarding = 1.0
	var foe := _unit(&"soldier", 1, Vector3.FORWARD.rotated(Vector3.UP, led._yaw) * 3.0)
	var blows := 0
	while squad.has_shield() and blows < 100:
		squad.health.restore(squad.health.maximum)
		game.combat.hit(foe.attacker.attack, foe.entity_id, squad.health, 1.0)
		blows += 1
	_check(squad.own_shield_broken and not squad.shields_broken and blows > 2, "only that of the captain, after %d blows" % blows)


func test_engines_fall_apart() -> void:
	_unit(&"soldier", 0, Vector3(0, 0, 14))
	var tower := _unit(&"siege_tower", 0, Vector3.ZERO)
	var below := _unit(&"soldier", 0, Vector3(0, 0, 3))
	var foe := _unit(&"soldier", 1, Vector3(0, 0, -6))
	foe.process_mode = PROCESS_MODE_DISABLED
	await _ticks(25)
	var speed := tower.mover.speed
	tower.health.take_damage(tower.health.maximum * 0.6, foe.entity_id)
	_check(tower.is_battered() and tower.mover.speed < speed * 0.8, "half broken, it creeps")
	tower.health.take_damage(INF, foe.entity_id)
	await _ticks(2)
	_check(not game.debris.trunks.is_empty() and not game.debris.pieces.is_empty(), "it topples in pieces")
	_check(game.spoils.heaps.any(func(h: Spoils) -> bool: return h.haul.get("wood", 0.0) > 0.0), "and leaves wood")
	await _ticks(90)
	_check(below.squad.alive < below.squad.size, "on those behind it (%d left)" % below.squad.alive)
	var ram := _unit(&"ram", 0, Vector3(-12, 0, 6))
	ram.health.take_damage(INF, 0)
	await _ticks(2)
	_check(game.debris.pieces.size() > 10, "a ram falls apart, too")


func test_traps_wait_for_enemies() -> void:
	_pave()
	var digger := _unit(&"soldier", 0, Vector3(1, 0, 6))
	game.economy.account(0).wood = 20.0
	game.commands.submit(LayTrapCommand.new(0, PackedInt32Array([digger.entity_id])))
	await _until(func() -> bool: return not game.traps.traps.is_empty(), 12.0)
	_check(game.traps.count(0) == 1 and is_equal_approx(game.economy.account(0).wood, 5.0), "one is laid")
	if game.traps.traps.is_empty():
		return
	var at := game.traps.traps[0].at
	_check(game.roads.road_in(Vector2i((Vector2(at.x, at.z) / RoadSystem.CELL).floor())) != RoadSystem.Kind.NONE, "in the road")
	digger.global_position = at
	await _ticks(8)
	_check(game.traps.count(0) == 1 and digger.squad.alive == digger.squad.size, "one's own people know")
	game.entities.remove(digger.entity_id)
	var foe := _unit(&"soldier", 1, at + Vector3(0, 0, 0.5))
	await _ticks(8)
	_check(game.traps.count(0) == 0 and foe.squad.alive == foe.squad.size - TrapSystem.VICTIMS, "others fall in (%d left)" % foe.squad.alive)
	_check(foe._snared > 0.0, "and are held up")
	var wagon := _unit(&"caravan", 1, Vector3(8, 0, 1))
	game.traps._add(Vector3(8, 0, 1), 0)
	await _ticks(8)
	_check(absf(wagon.health.fraction() - 1.0 + TrapSystem.BREAKS) < 0.05, "it breaks wheels (%.2f)" % wagon.health.fraction())


func test_logs_hang_over_paths_in_the_woods() -> void:
	var at: Variant = null
	for cell: Vector2i in game.forest._wood:
		at = game.traps._spot_in_woods(game.forest.position_of(cell), 6.0)
		if at != null:
			break
	_check(at != null, "there is a gap between trees")
	if at == null:
		return
	var digger := _unit(&"soldier", 0, at)
	game.economy.account(0).wood = 20.0
	game.commands.submit(LayTrapCommand.new(0, PackedInt32Array([digger.entity_id]), at))
	await _until(func() -> bool: return not game.traps.traps.is_empty(), 12.0)
	_check(game.traps.count(0) == 1 and game.traps.traps[0].log != null, "a log, not a pit")
	if game.traps.traps.is_empty():
		return
	var trap := game.traps.traps[0]
	game.entities.remove(digger.entity_id)
	var foe := _unit(&"soldier", 1, trap.at)
	await _ticks(8)
	_check(game.traps.count(0) == 0 and foe.squad.alive == foe.squad.size - TrapSystem.SWEPT, "it sweeps them away (%d left)" % foe.squad.alive)


func test_whoever_sneaks_finds_traps() -> void:
	_pave()
	game.traps._add(Vector3(1, 0, 1), 1)
	_check(not game.traps.traps[0].model.visible, "hidden")
	var state := game.traps.save_state()
	var scout := _unit(&"soldier", 0, Vector3(1, 0, 7))
	scout.set_sneaking(true)
	await _ticks(8)
	_check(game.traps.traps[0].model.visible, "until somebody looks")
	game.economy.account(0).wood = 0.0
	scout.global_position = Vector3(1, 0, 1)
	await _ticks(8)
	_check(game.traps.traps.is_empty() and scout.squad.alive == scout.squad.size and game.economy.account(0).wood == TrapSystem.SCRAP, "and takes it apart")
	game.traps.load_state(state)
	_check(game.traps.count(1) == 1, "saved")


func test_nobody_lives_on_with_nothing_left() -> void:
	var squad := _unit(&"soldier", 1, Vector3.ZERO)
	var id := squad.entity_id
	squad.health.take_damage(squad.health.current - 0.004, 0)
	await _ticks(2)
	_check(game.entities.get_unit(id) == null, "they are gone")


func test_guards_have_a_limit_of_their_own() -> void:
	var barracks := _finished(&"barracks", Vector2i(8, 8), 0)
	var inside := _unit(&"soldier", 0, Vector3(20, 0, 14))
	var outside := _unit(&"soldier", 0, Vector3(-10, 0, -10))
	var each := inside.data.population
	_check(game.economy.population(0) == each * 2, "both are in the army")
	barracks.garrison.admit(inside)
	_check(game.economy.population(0) == each and game.economy.posted(0) == each, "one stands guard")
	var rampart := _finished(&"rampart", Vector2i(-8, 0), 0)
	await _navmesh_settled()
	for i in 2:
		var guard := _unit(&"soldier", 0, Vector3.ZERO)
		var top := rampart.global_position
		guard.global_position = Vector3(top.x, game.terrain.height_at(top.x, top.z), top.z)
	await _ticks(3)
	_check(game.economy.posted(0) == each * 2, "a section of rampart has room for one (%d)" % game.economy.posted(0))
	_check(game.economy.population(0) == each * 2, "the other one counts")
	_check(outside.is_idle(), "nobody else is touched")


func _finished(id: StringName, cell: Vector2i, owner_id: int) -> Building:
	var data := game.get_building_data(id)
	var building := game.entities.spawn_building(data, owner_id, cell, 0)
	if data.is_base:
		building.garrison.appoint(0)
	building.add_work(data.build_time)
	return building
