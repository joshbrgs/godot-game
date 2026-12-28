extends MatchTest


func start_match() -> void:
	await super()
	var account := game.economy.account(0)
	account.gold = 10000.0
	account.wood = 10000.0
	account.essence = 10000.0


func test_upgrade_unlocks_units() -> void:
	var barracks := _finished(&"barracks", Vector3(8, 0, -4))
	for id in _ids(&"archer"): # Make room.
		game.entities.remove(id)
	game.commands.submit(TrainCommand.new(0, barracks.entity_id, &"ironguard"))
	await _ticks(2)
	_check(barracks.producer.queue().is_empty(), "locked before the upgrade")
	var gold := game.economy.account(0).gold
	var health := barracks.health.maximum
	game.commands.submit(UpgradeCommand.new(0, barracks.entity_id))
	game.commands.submit(UpgradeCommand.new(0, barracks.entity_id))
	await _ticks(2)
	_check(absf(gold - 200.0 - game.economy.account(0).gold) < 1.0, "paid once, in gold")
	await _until(func() -> bool: return barracks.upgrader.tier == 2, 25.0)
	_check(barracks.title() == "War Hall" and barracks.health.maximum > health, "bigger and stronger")
	game.commands.submit(TrainCommand.new(0, barracks.entity_id, &"ironguard"))
	await _ticks(2)
	_check(barracks.producer.queue().size() == 1, "now it can")


func test_keep_tier_gates_and_rewards() -> void:
	var barracks := _finished(&"barracks", Vector3(8, 0, -4))
	barracks.upgrader.finish()
	game.commands.submit(UpgradeCommand.new(0, barracks.entity_id))
	await _ticks(2)
	_check(not barracks.upgrader.is_upgrading(), "Siege Works needs a Stronghold")
	var keep := game.economy.nearest_drop_off(0, Vector3.ZERO)
	var workers := game.economy.worker_limit(0)
	var housing := game.economy.population_cap(0)
	keep.upgrader.finish()
	_check(game.economy.worker_limit(0) == workers + 2, "room for more workers")
	_check(game.economy.population_cap(0) == housing + 10, "and more population")
	game.commands.submit(UpgradeCommand.new(0, barracks.entity_id))
	await _ticks(2)
	_check(barracks.upgrader.is_upgrading(), "Siege Works can start")


func test_upgrade_pauses_training_and_can_be_cancelled() -> void:
	var keep := game.economy.nearest_drop_off(0, Vector3.ZERO)
	for id in _ids(&"archer"):
		game.entities.remove(id)
	game.commands.submit(TrainCommand.new(0, keep.entity_id, &"worker"))
	game.commands.submit(UpgradeCommand.new(0, keep.entity_id))
	await _ticks(2)
	var gold := game.economy.account(0).gold
	var before := keep.producer.progress()
	await _ticks(60)
	_check(keep.producer.progress() == before, "training waits")
	game.commands.submit(CancelTrainingCommand.new(0, keep.entity_id))
	await _ticks(2)
	_check(not keep.upgrader.is_upgrading() and keep.producer.queue().size() == 1, "cancels the upgrade first")
	_check(game.economy.account(0).gold >= gold + 300.0, "for a full refund")


func test_research_order_and_effect() -> void:
	var soldier := game.entities.get_unit(_ids(&"soldier")[0])
	soldier.health.take_damage(40.0, 0) # Leaves 60 of 100, so four soldiers of six.
	_research(&"hardened_mail")
	await _ticks(2)
	_check(_status(&"hardened_mail") == ResearchSystem.Status.LOCKED, "needs Sharpened Steel")
	_research(&"sharpened_steel")
	_research(&"fletching")
	_research(&"masonry")
	await _ticks(2)
	_check(_status(&"sharpened_steel") == ResearchSystem.Status.ACTIVE, "started")
	_check(_status(&"fletching") == ResearchSystem.Status.BUSY, "one at a time per tree")
	_check(_status(&"masonry") == ResearchSystem.Status.ACTIVE, "but trees run side by side")
	await _until(func() -> bool: return _status(&"sharpened_steel") == ResearchSystem.Status.DONE, 30.0)
	_check(is_equal_approx(soldier.attacker.damage_multiplier, 1.15 * 4 / 6), "spears hit harder")
	_research(&"hardened_mail")
	await _until(func() -> bool: return _status(&"hardened_mail") == ResearchSystem.Status.DONE, 35.0)
	_check(is_equal_approx(soldier.health.maximum, 115.0 * 4 / 6), "more health")
	_check(is_equal_approx(soldier.health.current, 60.0 * 1.15), "but wounds stay (%s)" % soldier.health.current)
	var recruit := game.entities.spawn_unit(game.get("soldier"), 0, Vector3.ZERO)
	_check(is_equal_approx(recruit.health.maximum, 115.0), "new units get it too")
	var enemy := game.entities.spawn_unit(game.get("soldier"), 1, Vector3(0, 0, -20))
	_check(is_equal_approx(enemy.health.maximum, 100.0), "enemies don't")


func test_technologies_are_sound() -> void:
	var ids: Array[StringName] = [&"worker", &"soldier", &"archer", &"rider", &"ironguard", &"ram", &"stormcaller"]
	for building in game.buildings:
		ids.append(building.id)
	var research := game.research
	for i in research.technologies.size(): # Each round unlocks at least one more.
		for technology in research.technologies:
			if _status(technology.id) == ResearchSystem.Status.AVAILABLE:
				research.complete(0, technology)
		if i == 2:
			game.economy.nearest_drop_off(0, Vector3.ZERO).upgrader.finish()
			game.economy.nearest_drop_off(0, Vector3.ZERO).upgrader.finish()
	for technology in research.technologies:
		_check(_status(technology.id) == ResearchSystem.Status.DONE, "%s is reachable" % technology.id)
		_check(not technology.effects.is_empty(), "%s does something" % technology.id)
		for effect in technology.effects:
			for id in effect.applies_to:
				_check(id in ids, "%s affects something real (%s)" % [technology.id, id])


func test_rams_break_buildings_and_ignore_units() -> void:
	_clear()
	var ram := _spawn(&"ram", 0, Vector3(0, 0, 0))
	var bystander := game.entities.spawn_unit(game.get("worker"), 1, Vector3(3, 0, 0))
	var data := game.get_building_data(&"barracks")
	var wall := game.entities.spawn_building(data, 1, Vector2i(-1, -6), 0)
	wall.add_work(data.build_time)
	var id := wall.entity_id
	await _navmesh_settled()
	game.commands.submit(MoveCommand.new(0, PackedInt32Array([ram.entity_id]), Vector3(0, 0, -7), false, true))
	await _until(func() -> bool: return game.entities.get_building(id) == null, 50.0)
	_check(game.entities.get_building(id) == null, "barracks destroyed")
	_check(bystander.health.fraction() == 1.0, "bystander unharmed")


func test_new_units_have_a_role() -> void:
	# Equal spending: Ironguards hold against archers, Stormcallers melt Ironguards.
	for fight: Array in [[&"ironguard", 4, &"archer", 7], [&"stormcaller", 5, &"ironguard", 5]]:
		_clear()
		var strong := _line(fight[0], fight[1], 0, 6.0)
		var weak := _line(fight[2], fight[3], 1, -6.0)
		game.commands.submit(MoveCommand.new(0, strong, Vector3(0, 0, -6), false, true))
		game.commands.submit(MoveCommand.new(1, weak, Vector3(0, 0, 6), false, true))
		await _until(func() -> bool: return _living(strong) == 0 or _living(weak) == 0, 60.0)
		print("  %s vs %s: %d vs %d left" % [fight[0], fight[2], _living(strong), _living(weak)])
		_check(_living(weak) == 0 and _living(strong) > 0, "%s beats %s" % [fight[0], fight[2]])


func _research(id: StringName) -> void:
	game.commands.submit(ResearchCommand.new(0, id))


func _status(id: StringName) -> ResearchSystem.Status:
	return game.research.status(0, game.research.get_technology(id))


func _living(ids: PackedInt32Array) -> int:
	var count := 0
	for id in ids:
		count += int(game.entities.get_unit(id) != null)
	return count


func _line(type: StringName, count: int, owner_id: int, z: float) -> PackedInt32Array:
	var ids := PackedInt32Array()
	for i in count:
		ids.append(_spawn(type, owner_id, Vector3((i - count / 2.0) * 1.5, 0, z)).entity_id)
	return ids


func _spawn(type: StringName, owner_id: int, at: Vector3) -> Unit:
	return game.entities.spawn_unit(load("res://data/units/%s.tres" % type), owner_id, at)


func _finished(type: StringName, at: Vector3) -> Building:
	var data := game.get_building_data(type)
	var building := game.entities.spawn_building(data, 0, game.placement.cells_at(data, at, 0).position, 0)
	building.add_work(data.build_time)
	return building
