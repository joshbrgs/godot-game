extends MatchTest
## Daggers in the back, crossbows, the night watch, and barracks that turn out.


func test_a_dagger_in_the_back() -> void:
	await _clear()
	var captain := await _assassin(Vector3(0, 0, 3.4))
	var guard := _sentry(Vector3.ZERO)
	await _ticks(12)
	captain.global_position = guard.squad.stands_at(_rearmost(guard)) * Vector3(1, 0, 1) + Vector3(0, 0, 1.3)
	captain.set_sneaking(true)
	await _ticks(2)
	_check(not game.combat.is_noticed(captain, 1), "nobody looks behind them")
	_look_ahead(captain)
	await _ticks(2)
	_check(not captain.led().mark().is_empty(), "within reach of a dagger")
	var seen: Array[bool] = []
	game.combat.assassinated.connect(func(_who: Unit, _whom: Unit, killed: bool) -> void: seen.append(killed))
	var alive := guard.squad.alive
	game.commands.submit(BlowCommand.new(0, captain.entity_id, 0.0, 0.0, 0.3))
	await _ticks(2)
	_check(seen.size() == 1 and seen[0] and guard.squad.alive == alive - 1, "one thrust, one of them dead")
	_check(captain.sneaking, "without getting up")
	_check(game.combat.is_noticed(captain, 1) and captain.led().mark().is_empty(), "but now his comrades look around")


func test_from_the_front_it_is_a_dagger_like_any_other() -> void:
	await _clear()
	var captain := await _assassin(Vector3(0, 0, -3))
	var guard := _sentry(Vector3.ZERO)
	await _ticks(12)
	captain.global_position = Vector3(0, 0, -2.2)
	captain.set_sneaking(true)
	await _ticks(2)
	captain.led().steer(Vector3.ZERO, PI, false, false)
	await _ticks(1)
	_check(game.combat.is_noticed(captain, 1) and captain.led().mark().is_empty(), "seen from the front")
	captain.global_position = guard.squad.stands_at(_rearmost(guard)) * Vector3(1, 0, 1) + Vector3(0, 0, 1.3)
	captain.set_sneaking(false)
	_look_ahead(captain)
	await _ticks(2)
	_check(captain.led().mark().is_empty(), "and only for those who sneak")
	captain.set_sneaking(true)
	game.characters.hold(0, 0, false, Arms.OWN)
	await _ticks(2)
	_check(captain.led().mark().is_empty(), "with a dagger")


func test_great_beasts_survive_it() -> void:
	await _clear()
	var captain := await _assassin(Vector3(0, 0, 4))
	var troll := game.entities.spawn_unit(game.get_unit_data(&"troll"), 1, Vector3.ZERO)
	troll.process_mode = PROCESS_MODE_DISABLED
	await _ticks(12)
	captain.global_position = Vector3(0, 0, troll.data.radius + 1.0)
	captain.set_sneaking(true)
	_look_ahead(captain)
	await _ticks(2)
	_check(not captain.led().mark().is_empty(), "in reach")
	game.commands.submit(BlowCommand.new(0, captain.entity_id, 0.0, 0.0, 0.3))
	await _ticks(2)
	_check(absf(troll.health.fraction() - (1.0 - CombatSystem.MORTAL_WOUND)) < 0.03, "badly hurt, but alive (%.2f)" % troll.health.fraction())


func test_crossbows() -> void:
	await _clear()
	var captain := await _assassin(Vector3(0, 0, 8))
	game.characters.of(0).pack.append(&"crossbow")
	game.characters.hold(0, 0, false, &"crossbow")
	var guard := _sentry(Vector3.ZERO)
	await _ticks(12)
	_check(captain.led().attack_in_hand().is_crossbow and captain.led().off_hand() == Arms.NOTHING, "takes both hands")
	var arrows := captain.arrows
	game.commands.submit(BlowCommand.new(0, captain.entity_id, 0.0, -0.06, 0.1))
	await _ticks(2)
	_check(captain.bolts == Unit.BOLTS - 1 and captain.arrows == arrows, "it takes a bolt, not an arrow")
	_check(captain.led().ready_in() > 1.5, "slow to load")
	await _until(func() -> bool: return guard.health.fraction() < 1.0, 2.0)
	_check(guard.health.fraction() < 1.0, "flat and hard, however short one pressed")
	captain.bolts = 0
	captain.attacker.cooldown_left = 0.0
	game.commands.submit(BlowCommand.new(0, captain.entity_id, 0.0, 0.0, 1.0))
	await _ticks(2)
	_check(captain.bolts == 0 and captain.attacker.cooldown_left == 0.0, "none left, no shot")
	_check(captain.save_state().bolts == 0, "saved")


func test_crossbowmen_need_a_bowyer() -> void:
	await _clear()
	game._place_finished(&"archery_range", 0, Vector3.ZERO)
	var yard := _newest_building()
	var has := func() -> bool: return yard.trainable().any(func(u: UnitData) -> bool: return u.id == &"crossbowman")
	_check(not has.call(), "not yet")
	yard.upgrader.tier = 2
	_check(has.call(), "with one")
	var unit := game.entities.spawn_unit(game.get_unit_data(&"crossbowman"), 0, Vector3(0, 0, 20))
	var enemy := game.entities.spawn_unit(game.get_unit_data(&"legionary"), 1, Vector3(0, 0, 29))
	enemy.process_mode = PROCESS_MODE_DISABLED
	await _until(func() -> bool: return enemy.health.fraction() < 1.0, 6.0)
	_check(enemy.health.fraction() < 1.0 and unit.data.attack.damage_against(AttackData.Armor.HEAVY) > game.archer.attack.damage_against(AttackData.Armor.HEAVY) * 2.0, "they shoot, and through armour")


func test_the_night_watch() -> void:
	await _clear()
	_set_hour(13.0)
	game._place_finished(&"keep", 0, Vector3.ZERO)
	var keep := _newest_building()
	await _navmesh_settled()
	var ids := PackedInt32Array()
	for i in 5:
		ids.append(game.entities.spawn_unit(game.soldier, 0, Vector3(i * 3 - 6, 0, 14)).entity_id)
	var all := game.economy.population(0)
	var each := game.entities.get_unit(ids[0]).population()
	game.commands.submit(WatchCommand.new(0, ids, true))
	await _ticks(2)
	_check(game.watch.watchers_of(keep).size() == Watch.posts(keep) and Watch.posts(keep) == 3, "three squads at most")
	_check(game.economy.population(0) == all - each * 3 and game.economy.posted(0) == each * 3, "they leave room in the army")
	var guard := game.watch.watchers_of(keep)[0]
	await _until(func() -> bool: return game.watch.duty_of(guard).resting and guard.order == null, 15.0)
	_check(guard.order == null and keep.distance_to(guard.global_position) < 10.0, "by day they rest at the gate")
	_set_hour(23.0)
	var from := guard.global_position
	await _until(func() -> bool: return guard.global_position.distance_to(from) > 8.0, 20.0)
	_check(guard.global_position.distance_to(from) > 8.0 and guard.order.state == &"AttackMove", "by night they walk")
	_check(not game.rest.tires(guard), "without tiring of it")
	var saved := bytes_to_var(var_to_bytes(game.watch.save_state())) as Dictionary
	game.watch._duties.clear()
	game.watch.load_state(saved)
	await _ticks(Watch.INTERVAL * 2)
	_check(game.watch.has(guard) and game.watch.watchers_of(keep).size() == 3, "saved")
	game.commands.submit(MoveCommand.new(0, PackedInt32Array([guard.entity_id]), Vector3(20, 0, 20)))
	await _ticks(Watch.INTERVAL * 2)
	_check(not game.watch.has(guard), "any other order relieves them")
	game.commands.submit(WatchCommand.new(0, ids, false))
	await _ticks(2)
	_check(game.watch.watchers_of(keep).is_empty() and game.economy.population(0) == all, "and so does the button")


func test_the_watch_comes_running() -> void:
	await _clear()
	_set_hour(13.0)
	game._place_finished(&"keep", 0, Vector3.ZERO)
	var keep := _newest_building()
	await _navmesh_settled()
	var guard := game.entities.spawn_unit(game.soldier, 0, Vector3(0, 0, 10))
	game.commands.submit(WatchCommand.new(0, PackedInt32Array([guard.entity_id]), true))
	await _ticks(Watch.INTERVAL * 2)
	var raider := game.entities.spawn_unit(game.soldier, 1, Vector3(0, 0, -30))
	raider.process_mode = PROCESS_MODE_DISABLED
	game.combat.hit(raider.data.attack, raider.entity_id, keep.health, 1.0)
	await _until(func() -> bool: return raider.health.fraction() < 1.0, 25.0)
	_check(raider.health.fraction() < 1.0, "whatever the hour")


func test_barracks_turn_out() -> void:
	await _clear()
	game._place_finished(&"keep", 0, Vector3(-14, 0, 0))
	var keep := _newest_building()
	game._place_finished(&"barracks", 0, Vector3(6, 0, 0))
	var barracks := _newest_building()
	await _navmesh_settled()
	for i in 2:
		barracks.garrison.admit(game.entities.spawn_unit(game.soldier, 0, Vector3(6, 0, 8 + i * 3)))
	var posted := game.economy.posted(0)
	_check(posted > 0 and game.economy.population(0) == 0, "on guard")
	await _ticks(Watch.INTERVAL * 2)
	_check(barracks.garrison.size() == 2, "in peace they stay in")
	var raider := game.entities.spawn_unit(game.soldier, 1, Vector3(-14, 0, 14))
	raider.process_mode = PROCESS_MODE_DISABLED
	game.combat.hit(raider.data.attack, raider.entity_id, keep.health, 1.0)
	await _ticks(Watch.INTERVAL + 1)
	_check(barracks.garrison.size() == 0 and game.watch.out_of(barracks).size() == 2, "out they come")
	_check(game.economy.posted(0) == posted and game.economy.population(0) == 0, "and still don't count towards the army")
	_check(barracks.garrison.room() == barracks.garrison.capacity() - 2, "their beds are kept")
	await _until(func() -> bool: return raider.health.fraction() < 1.0, 20.0)
	_check(raider.health.fraction() < 1.0, "at the enemy")
	game.entities.remove(raider.entity_id)
	await _until(func() -> bool: return barracks.garrison.size() == 2, 40.0)
	await _ticks(Watch.INTERVAL + 1)
	_check(barracks.garrison.size() == 2 and game.watch._duties.is_empty(), "and home again")


func _assassin(at: Vector3) -> Unit:
	var unit := game.entities.spawn_unit(game.soldier, 0, at)
	await _ticks(1)
	(game.get_node(^"PlayerController") as PlayerController).captain.take_over(unit)
	await _ticks(6)
	game.characters.hold(0, 0, false, &"dagger")
	await _ticks(2)
	(game.get_node(^"PlayerController") as PlayerController).captain.process_mode = PROCESS_MODE_DISABLED
	return game.entities.get_unit((game.get_node(^"PlayerController") as PlayerController).captain.unit_id)


## Somebody who stands there and looks north.
func _sentry(at: Vector3) -> Unit:
	var unit := game.entities.spawn_unit(game.soldier, 1, at)
	unit.rotation.y = 0.0
	unit.process_mode = PROCESS_MODE_DISABLED
	return unit


func _rearmost(unit: Unit) -> int:
	var last := 0
	for i in unit.squad.alive:
		if unit.squad.stands_at(i).z > unit.squad.stands_at(last).z:
			last = i
	return last


func _look_ahead(captain: Unit) -> void:
	captain.led().steer(Vector3.ZERO, 0.0, false, false)


func _set_hour(hour: float) -> void:
	game.time_played = (hour - DayNight.FIRST_HOUR) / 24.0 * DayNight.DAY_LENGTH
