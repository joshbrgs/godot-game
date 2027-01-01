extends MatchTest


func start_match() -> void:
	await super()
	var account := game.economy.account(0)
	account.gold = 10000.0
	account.wood = 10000.0
	account.ore = 10000.0
	account.food = 10000.0


func test_upgrade_unlocks_units() -> void:
	var barracks := _finished(&"barracks", Vector3(8, 0, -4))
	for id in _ids(&"archer"): # Make room.
		game.entities.remove(id)
	game.commands.submit(TrainCommand.new(0, barracks.entity_id, &"ironguard"))
	await _ticks(2)
	_check(barracks.producer.queue().is_empty(), "locked before the upgrade")
	game.economy.account(0).gold += 1000
	var gold := game.economy.account(0).gold
	var health := barracks.health.maximum
	game.commands.submit(UpgradeCommand.new(0, barracks.entity_id))
	game.commands.submit(UpgradeCommand.new(0, barracks.entity_id))
	await _ticks(2)
	_check(absf(gold - 300.0 - game.economy.account(0).gold) < 1.0, "paid once, in gold")
	await _until(func() -> bool: return barracks.upgrader.tier == 2, 90.0)
	_check(barracks.title() == "War Hall" and barracks.health.maximum > health, "bigger and stronger")
	game.commands.submit(TrainCommand.new(0, barracks.entity_id, &"ironguard"))
	await _ticks(2)
	_check(barracks.producer.queue().size() == 1, "now it can")


func test_keep_tier_gates_and_rewards() -> void:
	var data := game.get_building_data(&"siege_works")
	var cell := game.placement.cells_at(data, Vector3(10, 0, -6), 0).position
	game.commands.submit(BuildCommand.new(0, _ids(&"worker"), data.id, cell))
	await _ticks(2)
	_check(not _any(&"siege_works"), "a Siege Works needs a Stronghold")
	var keep := game.economy.nearest_drop_off(0, Vector3.ZERO)
	var workers := game.economy.worker_limit(0)
	var housing := game.economy.population_cap(0)
	keep.upgrader.finish_tier()
	_check(game.economy.worker_limit(0) == workers + 2, "room for more workers")
	_check(game.economy.population_cap(0) == housing + 10, "and more population")
	_check("Smithy" in game.feats.missing(data, 0), "it takes a smithy, too")
	_finished(&"smithy", Vector3(-16, 0, -8))
	game.commands.submit(BuildCommand.new(0, _ids(&"worker"), data.id, cell))
	await _ticks(2)
	_check(_any(&"siege_works"), "now one can be put up")
	var works := _finished(&"siege_works", Vector3(-10, 0, 8))
	_check(works.producer != null and works.data.trains.any(func(u: UnitData) -> bool: return u.id == &"ram"), "it trains rams")
	game.commands.submit(TrainCommand.new(0, works.entity_id, &"trebuchet"))
	await _ticks(2)
	_check(works.producer.queue().is_empty(), "but no trebuchets yet")
	works.upgrader.finish_tier()
	game.commands.submit(UpgradeCommand.new(0, works.entity_id))
	await _ticks(2)
	_check(not works.upgrader.is_upgrading(), "the Trebuchet Yard needs a Citadel")
	keep.upgrader.finish_tier()
	game.commands.submit(UpgradeCommand.new(0, works.entity_id))
	await _ticks(2)
	_check(works.upgrader.is_upgrading(), "and can start once there is one")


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
	_check(game.economy.account(0).gold >= gold + 250.0, "for a full refund")


func test_training_counts_for_the_whole_army() -> void:
	var soldier := game.entities.get_unit(_ids(&"soldier")[0])
	game.recovery.set_physics_process(false) # The keep is close.
	soldier.health.take_damage(40.0, 0) # Leaves 60 of 100, so four soldiers of six.
	var first := _finished(&"smithy", Vector3(8, 0, -4))
	var second := _finished(&"smithy", Vector3(-8, 0, -4))
	_research(first, &"hardened_mail")
	await _ticks(2)
	_check(_status(first, &"hardened_mail") == ResearchSystem.Status.LOCKED, "needs an Armoury")
	first.upgrader.finish_tier()
	_check(_status(first, &"hardened_mail") == ResearchSystem.Status.LOCKED, "and Sharpened Steel")
	_research(first, &"sharpened_steel")
	_research(first, &"padded_coats")
	await _ticks(2)
	_check(_status(first, &"sharpened_steel") == ResearchSystem.Status.ACTIVE, "started")
	_check(_status(first, &"padded_coats") == ResearchSystem.Status.BUSY, "one at a time in a building")
	var gold := game.economy.account(0).gold
	_research(second, &"sharpened_steel")
	await _ticks(2)
	_check(not second.upgrader.is_working() and game.economy.account(0).gold >= gold, "nobody pays twice")
	_research(second, &"padded_coats")
	await _ticks(2)
	_check(second.upgrader.is_working(), "but buildings work side by side")
	await _until(func() -> bool: return _status(first, &"sharpened_steel") == ResearchSystem.Status.DONE, 80.0)
	_check(_status(second, &"sharpened_steel") == ResearchSystem.Status.DONE, "done everywhere")
	_check(is_equal_approx(soldier.attacker.damage_multiplier, 1.15 * 4 / 6), "spears hit harder")
	_research(first, &"hardened_mail")
	await _until(func() -> bool: return _status(first, &"hardened_mail") == ResearchSystem.Status.DONE, 100.0)
	_check(is_equal_approx(soldier.health.maximum, 115.0 * 4 / 6), "more health")
	_check(is_equal_approx(soldier.health.current, 60.0 * 1.15), "but wounds stay (%s)" % soldier.health.current)
	var recruit := game.entities.spawn_unit(game.get("soldier"), 0, Vector3.ZERO)
	_check(is_equal_approx(recruit.health.maximum, 115.0), "new units get it too")
	var enemy := game.entities.spawn_unit(game.get("soldier"), 1, Vector3(0, 0, -20))
	_check(is_equal_approx(enemy.health.maximum, 100.0), "enemies don't")


func test_work_on_a_building_stays_there() -> void:
	var first := _finished(&"barracks", Vector3(8, 0, -4))
	var second := _finished(&"barracks", Vector3(-8, 0, -4))
	first.producer.enqueue(game.get("soldier"))
	second.producer.enqueue(game.get("soldier"))
	_research(first, &"drill_yard")
	await _ticks(30)
	_check(first.producer.progress() > 0.0, "training goes on meanwhile")
	await _until(func() -> bool: return not first.upgrader.is_working(), 80.0)
	_check(is_equal_approx(first.train_speed(), 1.3) and is_equal_approx(second.train_speed(), 1.0), "only one is faster")
	_check(_status(second, &"drill_yard") == ResearchSystem.Status.AVAILABLE, "the other can still do it")
	var tower := _finished(&"watchtower", Vector3(0, 0, -8))
	_research(first, &"arrow_slits")
	await _ticks(2)
	_check(not first.upgrader.is_working(), "not in a building it doesn't belong to")
	_finish(tower, &"high_platforms")
	_check(is_equal_approx(tower.attacker.reach, tower.data.attack.reach * 1.15), "towers see further")
	_research(tower, &"arrow_slits")
	await _ticks(2)
	var gold := game.economy.account(0).gold
	game.commands.submit(CancelTrainingCommand.new(0, tower.entity_id))
	await _ticks(2)
	_check(not tower.upgrader.is_working() and game.economy.account(0).gold >= gold + 30.0, "cancelled for a refund")


func test_a_keep_can_learn_to_shoot() -> void:
	await _clear()
	var keep := _finished(&"keep", Vector3(0, 0, 0))
	var land := keep.build_radius()
	var enemy := game.entities.spawn_unit(game.get("worker"), 1, Vector3(0, 0, 9))
	await _ticks(90)
	_check(enemy.health.fraction() == 1.0, "harmless as built (%s)" % enemy.health.fraction())
	_finish(keep, &"arrow_galleries")
	_finish(keep, &"surveyors")
	_check(is_equal_approx(keep.build_radius(), land * 1.2), "more land")
	var id := enemy.entity_id
	await _until(func() -> bool: return game.entities.get_unit(id) == null, 15.0)
	_check(game.entities.get_unit(id) == null, "deadly afterwards")


func test_technologies_are_sound() -> void:
	var ids: Array[StringName] = [&"worker", &"soldier", &"archer", &"rider", &"ironguard", &"ram", &"stormcaller", &"sellsword", &"catapult", &"siege_tower", &"mender", &"militia", &"mantlet", &"trebuchet"]
	var kinds: Dictionary[StringName, BuildingData] = {}
	for data in game.get("_all_building_data").call():
		kinds[data.id] = data
		ids.append(data.id)
	var research := game.research
	var seen: Dictionary[StringName, bool] = {}
	for technology in research.technologies:
		_check(not seen.has(technology.id), "%s is there once" % technology.id)
		seen[technology.id] = true
		if Beasts.IDS.any(func(id: StringName) -> bool: return technology.id == StringName("%s_trophy" % id)):
			_check(technology.building == &"" and not technology.effects.is_empty(), "%s is taught nowhere" % technology.id)
			continue
		_check(kinds.has(technology.building), "%s has a building" % technology.id)
		_check(technology.tier <= kinds[technology.building].upgrades.size() + 1, "%s has a tier" % technology.id)
		_check(technology.cover > 0.0 or technology.is_gate or technology.attack != null or technology.trains != null or technology.ability != null or not technology.effects.is_empty(), "%s does something" % technology.id)
		for id in technology.requires:
			var needed := research.get_technology(id)
			_check(needed != null and needed.building == technology.building and needed.tier <= technology.tier,
					"%s needs something from its own tree" % technology.id)
		for effect in technology.effects:
			_check(effect.applies_to.is_empty() != technology.shared, "%s says who benefits, if shared" % technology.id)
			for id in effect.applies_to:
				_check(id in ids, "%s affects something real (%s)" % [technology.id, id])


func test_rams_break_buildings_and_ignore_units() -> void:
	await _clear()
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
		await _clear()
		var strong := _line(fight[0], fight[1], 0, 6.0)
		var weak := _line(fight[2], fight[3], 1, -6.0)
		game.commands.submit(MoveCommand.new(0, strong, Vector3(0, 0, -6), false, true))
		game.commands.submit(MoveCommand.new(1, weak, Vector3(0, 0, 6), false, true))
		await _until(func() -> bool: return _living(strong) == 0 or _living(weak) == 0, 240.0)
		print("  %s vs %s: %d vs %d left" % [fight[0], fight[2], _living(strong), _living(weak)])
		_check(_living(weak) == 0 and _living(strong) > 0, "%s beats %s" % [fight[0], fight[2]])


func _research(building: Building, id: StringName) -> void:
	game.commands.submit(ResearchCommand.new(0, building.entity_id, id))


func _status(building: Building, id: StringName) -> ResearchSystem.Status:
	return game.research.status(building, game.research.get_technology(id))


## At once, whatever it needs.
func _finish(building: Building, id: StringName) -> void:
	building.upgrader.gain(game.research.get_technology(id))
	building.refresh_stats()


func _living(ids: PackedInt32Array) -> int:
	var count := 0
	for id in ids:
		count += int(_fighting(id))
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


func test_spears_have_to_be_learned() -> void:
	await _clear()
	var barracks := _finished(&"barracks", Vector3(8, 0, -4))
	var other := _finished(&"barracks", Vector3(-8, 0, -4))
	var spearman := game.get_unit_data(&"spearman")
	_check(game.soldier.weapon == &"sword" and spearman not in barracks.trainable(), "swords at first")
	game.research.complete(0, game.research.get_technology(&"spears"))
	_check(spearman in barracks.trainable() and spearman in other.trainable(), "then spears too, everywhere")
	_check(other.producer.can_train(spearman), "ready to train")


func _any(id: StringName) -> bool:
	return game.entities.all_buildings().any(func(b: Building) -> bool: return b.data.id == id and b.owner_id == 0)
