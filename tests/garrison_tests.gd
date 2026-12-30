extends MatchTest
## Lords of keeps, and units that man buildings.


func test_new_keep_needs_a_lord() -> void:
	await _clear()
	var data := game.get_building_data(&"keep")
	var keep := game.entities.spawn_building(data, 0, Vector2i(-2, -2), 0)
	keep.add_work(data.build_time)
	_check(keep.needs_lord() and game.placement.keeps_of(0).is_empty(), "nobody rules it yet")
	_check(game.economy.population_cap(0) == 0 and keep.trainable().is_empty(), "so it is no use")
	var recruit := game.entities.spawn_unit(game.soldier, 0, Vector3(0, 0, 9))
	var veteran := game.entities.spawn_unit(game.soldier, 0, Vector3(3, 0, 9))
	veteran.squad.learn(200.0)
	var rank := veteran.squad.rank
	_check(rank > 0, "one has experience")
	game.commands.submit(GarrisonCommand.new(0, PackedInt32Array([recruit.entity_id, veteran.entity_id]), keep.entity_id))
	await _until(func() -> bool: return not keep.needs_lord(), 10.0)
	_check(not keep.needs_lord() and keep.garrison.lord.rank == rank, "the veteran becomes its lord")
	_check(game.entities.units_of(0) == [recruit], "and is a soldier no more")
	_check(game.placement.keeps_of(0) == [keep] and game.economy.population_cap(0) == 20, "now it works")
	_check(keep.health.maximum > data.max_health and keep.train_speed() > 1.0, "better for the experience")
	var state := bytes_to_var(var_to_bytes(keep.save_state())) as Dictionary
	game.entities.remove(keep.entity_id)
	game.entities.load_building(state)
	_check(not game.entities.get_building(state.id).needs_lord(), "the lord is saved")


func test_archers_shoot_from_inside() -> void:
	await _clear()
	game._place_finished(&"village", 0, Vector3.ZERO)
	var hall := _newest_building()
	var archer := game.entities.spawn_unit(game.archer, 0, Vector3(0, 0, 6))
	var population := game.economy.population(0)
	game.commands.submit(GarrisonCommand.new(0, PackedInt32Array([archer.entity_id]), hall.entity_id))
	await _until(func() -> bool: return hall.garrison.size() == 1, 8.0)
	_check(hall.garrison.size() == 1 and game.entities.units_of(0).is_empty(), "it goes in")
	_check(population > 0 and game.economy.population(0) == 0 and game.economy.posted(0) == population, "and has left the army")
	var enemy := game.entities.spawn_unit(game.soldier, 1, Vector3(0, 0, 12))
	enemy.process_mode = PROCESS_MODE_DISABLED
	await _until(func() -> bool: return enemy.health.fraction() < 1.0, 5.0)
	_check(enemy.health.fraction() < 1.0, "it shoots out")
	game.entities.remove(enemy.entity_id)
	var saved := bytes_to_var(var_to_bytes(hall.garrison.save_state())) as Dictionary
	hall.garrison._members.clear()
	hall.garrison.load_state(saved)
	_check(hall.garrison.size() == 1, "saved with the building")
	game.commands.submit(ReleaseCommand.new(0, hall.entity_id))
	await _ticks(3)
	_check(hall.garrison.size() == 0 and game.entities.units_of(0).size() == 1, "sent out again")
	_check(game.entities.units_of(0)[0].data == game.archer, "as it was")


func test_garrison_protects_and_flees() -> void:
	await _clear()
	game._place_finished(&"watchtower", 0, Vector3(1, 0, 1))
	var tower := _newest_building()
	var before := tower.health.current
	tower.health.take_damage(100.0, 0)
	_check(is_equal_approx(before - tower.health.current, 100.0), "alone")
	for i in 2:
		tower.garrison.admit(game.entities.spawn_unit(game.soldier, 0, Vector3(4, 0, 4)))
	_check(not tower.garrison.has_room(), "full with two")
	before = tower.health.current
	tower.health.take_damage(100.0, 0)
	_check(before - tower.health.current < 95.0, "with help inside")
	tower.health.take_damage(10000.0, 0)
	await _ticks(2)
	var fled := game.entities.units_of(0)
	_check(fled.size() == 2 and fled[0].health.current < game.soldier.max_health * 0.7, "they get out, but hurt")


func test_archers_spread_along_a_wall() -> void:
	await _clear()
	for x in 4:
		var wall := game.entities.spawn_building(game.get_building_data(&"wall"), 0, Vector2i(x - 2, 0), 0)
		wall.add_work(wall.data.build_time)
	var ids := game._spawn_row(game.archer, 0, Vector3(0, 0, 6), 3)
	ids.append(game.entities.spawn_unit(game.worker, 0, Vector3(0, 0, 8)).entity_id)
	game.commands.submit(GarrisonCommand.new(0, ids, _newest_building().entity_id))
	await _until(func() -> bool: return game.entities.units_of(0).size() == 1, 12.0)
	var manned := game.entities.all_buildings().filter(func(b: Building) -> bool: return b.garrison.size() == 1)
	_check(manned.size() == 3, "one on each section: %d" % manned.size())
	_check(game.entities.units_of(0)[0].data == game.worker, "workers stay out")
