extends MatchTest
## Those of rank who fall: brought home and buried, or made into an effigy.


func test_who_is_left_on_the_field() -> void:
	await _clear()
	var foe := _unit(&"soldier", 1, Vector3(40, 0, 40))
	var green := _unit(&"soldier", 0, Vector3(0, 0, 0))
	var veteran := _veteran(&"soldier", 0, Vector3(10, 0, 0))
	green.squad.introduce(null)
	veteran.squad.introduce(null)
	var called := veteran.squad.names[0]
	for unit: Unit in [green, veteran]:
		unit.health.take_damage(INF, foe.entity_id)
	await _ticks(2)
	_check(game.burials.lying.size() == 1, "only the one of rank")
	var fallen := game.burials.lying[0]
	_check(fallen.name == called and fallen.rank == 3 and fallen.title() == "Lieutenant " + called, "with name and rank")
	fallen.since = game.time_played - BurialSystem.LIES - 1.0
	await _ticks(20)
	_check(game.burials.lying.is_empty(), "but not for ever")


func test_a_wagon_brings_them_home() -> void:
	await _clear()
	var keep := game._place_finished(&"keep", 0, Vector3(-20, 0, -20))
	await _navmesh_settled()
	var one := _fallen(0, Vector3(20, 0, 20))
	_fallen(0, Vector3(20, 0, 8))
	var foe := _unit(&"soldier", 1, Vector3(26, 0, 22))
	foe.process_mode = Node.PROCESS_MODE_DISABLED
	var wagon := _unit(&"caravan", 0, Vector3(16, 0, 18))
	await _ticks(20)
	_check(wagon.haul.is_empty(), "not while the enemy holds the field")
	game.entities.remove(foe.entity_id)
	await _until(func() -> bool: return wagon.haul.get("fallen", []).size() == 2, 20.0)
	_check(wagon.haul.get("fallen", []).size() == 2 and game.burials.lying.is_empty(), "it takes both")
	_check(one.title() in CargoSystem.describe(wagon.haul), "and says so")
	var mourner := _unit(&"soldier", 0, Vector3(-20, 0, -8))
	await _until(func() -> bool: return wagon.haul.is_empty(), 60.0)
	_check(_cemetery() == null and game.burials.waiting(0).size() == 2, "they wait in the chapel")
	var cemetery := game._place_finished(&"cemetery", 0, Vector3(-20, 0, 4))
	await _ticks(20)
	_check(game.burials.waiting(0).is_empty() and game.burials.graves(cemetery).size() == 2, "until there is a cemetery")
	_check(cemetery.distance_to(keep.global_position) < BurialSystem.HONOUR, "by the keep")
	await _ticks(20)
	_check(mourner.mood == Unit.Mood.HEARTENED, "those who are there take heart")
	game.burials.bury(0, [_dead(0)], keep.global_position)
	_check(game.burials.graves(cemetery).size() == 3 and _built(&"cemetery").size() == 1, "the next one goes there too")


func test_soldiers_grow_up_on_their_deeds() -> void:
	await _clear()
	var keep := game._place_finished(&"keep", 0, Vector3(-20, 0, -20))
	var plain := _unit(&"soldier", 0, Vector3(0, 0, 0))
	game.burials.inspire(plain, keep)
	_check(plain.squad.experience == 0.0, "nothing without graves")
	game._place_finished(&"cemetery", 0, Vector3(-20, 0, 0))
	for i in 3:
		game.burials.bury(0, [_dead(0)], keep.global_position)
	game.burials.inspire(plain, keep)
	_check(is_equal_approx(plain.squad.experience, 0.27 * Squad.THRESHOLDS[1] * plain.data.cost.total()) and plain.squad.rank == 0, "a little for each, %.0f" % plain.squad.experience)
	for i in 30:
		game.burials.bury(0, [_dead(0)], keep.global_position)
	_check(game.burials.honour_at(keep) == BurialSystem.MOST_HONOUR, "never a whole rank")
	_cemetery().health.take_damage(INF, 0)
	await _ticks(20)
	_check(game.burials.honour_at(keep) == 0.0, "gone with the cemetery")


func test_an_effigy_takes_heart() -> void:
	await _clear()
	var raiser := _unit(&"soldier", 1, Vector3(0, 0, 6))
	var data := game.get_building_data(&"effigy")
	var far := game.placement.cells_at(data, Vector3(30, 0, 30), 0).position
	var near := game.placement.cells_at(data, Vector3(2, 0, 0), 0).position
	game.economy.account(1).wood = 500.0
	_fallen(0, Vector3.ZERO)
	_check(game.placement.check(data, far, 0, 1) == PlacementSystem.Result.NOBODY_FELL, "only next to a body")
	_check(game.placement.check(data, near, 0, 0) == PlacementSystem.Result.NOBODY_FELL, "and not of one's own")
	game.commands.submit(BuildCommand.new(1, PackedInt32Array([raiser.entity_id]), &"effigy", near))
	await _until(func() -> bool: return _built(&"effigy").size() == 1 and _built(&"effigy")[0].is_complete(), 30.0)
	var effigy := _built(&"effigy")[0]
	_check(effigy.is_complete() and game.burials.lying.is_empty(), "soldiers raise it")
	game.entities.remove(raiser.entity_id)
	var close := _unit(&"soldier", 0, Vector3(8, 0, 0))
	var away := _unit(&"soldier", 0, Vector3(50, 0, 50))
	var other := _unit(&"soldier", 1, Vector3(-50, 0, -50))
	await _ticks(20)
	_check(close.mood == Unit.Mood.SHAKEN and away.mood == Unit.Mood.STEADY and other.mood == Unit.Mood.STEADY, "it shakes their comrades")
	_check(close.mover.speed < away.mover.speed and close.attacker.damage_multiplier < away.attacker.damage_multiplier, "slower and weaker")
	effigy.health.take_damage(INF, close.entity_id)
	await _ticks(35)
	_check(close.mood == Unit.Mood.HEARTENED and game.burials.lying.size() == 1, "until it is down, and the body can be fetched")


func test_a_beaten_wagon_leaves_them_there() -> void:
	await _clear()
	var wagon := _unit(&"caravan", 0, Vector3(10, 0, 10))
	wagon.set_haul({fallen = [_dead(0)]})
	var foe := _unit(&"soldier", 1, Vector3(12, 0, 10))
	wagon.health.take_damage(INF, foe.entity_id)
	await _ticks(3)
	_check(game.burials.lying.size() == 1 and game.cargo.laden(1).is_empty(), "nobody drives off with them")


func test_the_dead_are_saved() -> void:
	await _clear()
	var keep := game._place_finished(&"keep", 0, Vector3(-20, 0, -20))
	game._place_finished(&"cemetery", 0, Vector3(-20, 0, 0))
	game.burials.bury(0, [_dead(0), _dead(0)], keep.global_position)
	_fallen(0, Vector3.ZERO)
	var effigy := game._place_finished(&"effigy", 1, Vector3(2, 0, 0))
	_fallen(1, Vector3(20, 0, 20))
	await _ticks(2)
	var state := bytes_to_var(var_to_bytes(game.burials.save_state())) as Dictionary
	var again := BurialSystem.new()
	again._game = game
	add_child(again)
	again.load_state(state)
	_check(again.lying.size() == 1 and again.lying[0].owner_id == 1, "who lies there")
	_check(again.likeness(effigy).owner_id == 0 and again.graves(_cemetery()).size() == 2, "effigies and graves")
	again.queue_free()


func test_ai_looks_after_the_dead() -> void:
	await _clear_for_ai()
	game._place_finished(&"keep", 1, Vector3(-20, 0, -20))
	var ai := AiPlayer.new()
	ai.player_id = 1
	game.add_child(ai)
	await _navmesh_settled()
	game.economy.account(1).wood = 1000.0
	game.economy.account(1).ore = 1000.0
	_unit(&"worker", 1, Vector3(-12, 0, -12))
	_unit(&"caravan", 1, Vector3(-20, 0, -4))
	for i in 4: # One of them goes scouting.
		_unit(&"soldier", 1, Vector3(-8 - i * 3, 0, -8))
	_fallen(1, Vector3(12, 0, 12))
	_fallen(0, Vector3(-4, 0, -4))
	await _until(func() -> bool: return _cemetery() != null and _built(&"effigy").size() > 0, 90.0)
	_check(_cemetery() != null, "it buries its own")
	_check(_built(&"effigy").size() > 0, "and makes an effigy of others")


func _dead(owner_id: int) -> Dictionary:
	return {name = "Brynhild", rank = 3, type = &"soldier", owner = owner_id, position = Vector3.ZERO, since = 0.0}


func _fallen(owner_id: int, at: Vector3) -> Fallen:
	return game.burials.lay_down(_dead(owner_id), at)


func _cemetery() -> Building:
	var all := _built(&"cemetery")
	return all[0] if all else null


func _built(id: StringName) -> Array[Building]:
	return game.entities.all_buildings().filter(func(b: Building) -> bool: return b.data.id == id)


func _veteran(id: StringName, owner_id: int, at: Vector3) -> Unit:
	var unit := _unit(id, owner_id, at)
	unit.squad.restore(unit.squad.alive, unit.data.cost.total() * Squad.THRESHOLDS[3])
	return unit


func _unit(id: StringName, owner_id: int, at: Vector3) -> Unit:
	return game.entities.spawn_unit(game.get_unit_data(id), owner_id, at)
