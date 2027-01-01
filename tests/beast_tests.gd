extends MatchTest
## The monsters of the deep woods, workers who run from danger, and what lives at the edge of the sea.


func start_match() -> void:
	await super()
	await _clear()


func test_a_beast_sleeps_wakes_and_goes_home() -> void:
	_set_hour(22.0)
	var beast := game.beasts.place(Beasts.Kind.MOSSBACK, Vector3(10, 0, 10), 0.0)
	var unit := game.entities.get_unit(beast.unit_id)
	await _ticks(25)
	_check(beast.resting and game.beasts.is_resting(unit.entity_id), "it sleeps at night")
	var soldier := game.entities.spawn_unit(game.soldier, 0, beast.bed() + Vector3(0, 0, 6))
	await _ticks(40)
	_check(not beast.resting and unit.stance == Unit.Stance.AGGRESSIVE, "until somebody comes close")
	if is_instance_valid(soldier):
		game.entities.remove(soldier.entity_id)
	unit.clear_orders()
	unit.global_position = game.navigation.closest_point(beast.bed() + Vector3(14, 0, 6))
	await _until(func() -> bool: return beast.resting, 40.0)
	_check(beast.resting and unit.global_position.distance_to(beast.bed()) < 4.0, "then it goes back to bed")


func test_the_mossback_is_weak_in_the_open() -> void:
	_set_hour(22.0)
	var beast := game.beasts.place(Beasts.Kind.MOSSBACK, Vector3(10, 0, 10), 0.0)
	var unit := game.entities.get_unit(beast.unit_id)
	await _ticks(15)
	_grow_woods(unit.global_position)
	await _ticks(12)
	_check(unit.health.protection == Beasts.BARK, "bark among trees")
	unit.health.restore(unit.health.maximum * 0.5)
	await _ticks(60)
	_check(unit.health.fraction() > 0.52, "and it mends there: %.2f" % unit.health.fraction())
	for cell in game.forest._wood.keys():
		game.forest._wood.erase(cell)
	await _ticks(12)
	_check(unit.health.protection == 0.0, "but not in the open")


func test_the_hart_calls_wolves_and_fades() -> void:
	_set_hour(23.0)
	var beast := game.beasts.place(Beasts.Kind.HOLLOW_HART, Vector3(10, 0, 10), 0.0)
	var unit := game.entities.get_unit(beast.unit_id)
	var soldier := game.entities.spawn_unit(game.soldier, 0, beast.bed() + Vector3(0, 0, 12))
	soldier.stance = Unit.Stance.HOLD
	await _ticks(15)
	unit.health.take_damage(50.0, soldier.entity_id)
	unit.global_position = beast.bed() + Vector3(9, 0, 9)
	await _ticks(20)
	_check(_ids_of(&"wolf") == Beasts.PACK, "wolves come (%d)" % _ids_of(&"wolf"))
	unit.health.restore(unit.health.maximum * 0.3)
	await _ticks(12)
	_check(unit.global_position.distance_to(beast.bed()) < 2.5, "losing, it is back home at once")
	unit.global_position = beast.bed() + Vector3(9, 0, 9)
	unit.health.restore(unit.health.maximum * 0.3)
	beast.up_until = game.time_played + 20.0
	beast.resting = false
	await _ticks(11)
	_check(unit.global_position.distance_to(beast.bed()) > 4.0, "but only once a night")


func test_killing_one_leaves_a_trophy() -> void:
	game._place_finished(&"keep", 0, Vector3(-30, 0, 0))
	game._place_finished(&"tavern", 0, Vector3(-14, 0, 0))
	var beast := game.beasts.place(Beasts.Kind.FENWYRM, Vector3(14, 0, 10), 0.0)
	var archer := _spawn_at(&"archer", Vector3(0, 0, 20))
	await _ticks(3)
	var before := archer.attacker.damage_multiplier
	var quest := Quest.new()
	quest.kind = Quest.Kind.SLAY
	quest.id = 900
	quest.what = &"fenwyrm"
	quest.target = 0
	quest.position = beast.lair
	quest.gold = 450
	game.quests._pin(0, quest)
	game.quests.take(0, 900)
	_check("Fenwyrm" in game.quests.title_of(quest) and game.quests.text_of(quest) != "", "the board knows about it")
	var gold := game.economy.account(0).gold
	game.entities.get_unit(beast.unit_id).health.take_damage(1e6, archer.entity_id)
	await _ticks(40)
	_check(beast.unit_id == 0 and beast.slain_by == 0, "dead")
	_check(game.economy.account(0).gold >= gold + 450.0, "paid for")
	_check(archer.attacker.damage_multiplier > before + 0.1, "its venom is on our arrows: %.2f, %.2f" % [before, archer.attacker.damage_multiplier])
	_check(game.spoils.heaps.size() > 0, "and there is a hoard")
	var other := Beasts.new()
	game.add_child(other)
	other._game = game
	other.load_state(game.beasts.save_state())
	_check(other.all.size() == 1 and other.all[0].slain_by == 0 and other.all[0].lair == beast.lair, "saved")
	other.queue_free()


func test_workers_run_inside_and_come_back() -> void:
	var tavern := game._place_finished(&"tavern", 0, Vector3(0, 0, 0))
	game._place_finished(&"keep", 0, Vector3(-30, 0, 0))
	var mine: Array = [Vector3(24, 0, 0)]
	var worker := _spawn_at(&"worker", mine[0])
	await _ticks(12)
	worker.issue_order(UnitOrder.gather(Account.Kind.WOOD, mine[0]))
	var wolf := _spawn_at(&"wolf", worker.global_position + Vector3(9, 0, 0), game.neutral)
	wolf.stance = Unit.Stance.HOLD
	await _ticks(20)
	_check(worker.order != null and worker.order.state == &"Shelter", "it runs")
	_check(worker.queued_orders().size() == 1 and Jobs.job_of(game, worker) == Jobs.Job.WOOD, "and keeps its job")
	await _until(func() -> bool: return worker.sheltered, 20.0)
	_check(worker.sheltered and worker.order.target_id == tavern.entity_id, "into the tavern")
	_check(worker.is_hidden() and worker.health.sealed and not worker.visible, "where nobody finds it")
	game.entities.remove(wolf.entity_id)
	await _ticks(40)
	_check(not worker.sheltered and not worker.health.sealed and worker.order != null and worker.order.state == &"Gather", "then back to work")


func test_workers_who_are_told_to_walk_walk() -> void:
	game._place_finished(&"tavern", 0, Vector3(0, 0, 0))
	var worker := _spawn_at(&"worker", Vector3(24, 0, 0))
	var wolf := _spawn_at(&"wolf", Vector3(30, 0, 6), game.neutral)
	wolf.stance = Unit.Stance.HOLD
	worker.issue_order(UnitOrder.move(Vector3(20, 0, 24)))
	await _ticks(30)
	_check(worker.order != null and worker.order.state == &"Move", "as told")


func _spawn_at(id: StringName, at: Vector3, owner_id := 0) -> Unit:
	return game.entities.spawn_unit(game.get_unit_data(id), owner_id, game.navigation.closest_point(at))


func _ids_of(id: StringName) -> int:
	return game.entities.all_units().filter(func(u: Unit) -> bool: return u.data.id == id).size()


func _grow_woods(at: Vector3) -> void:
	var middle := Vector2i((Vector2(at.x, at.z) / PlacementSystem.CELL).floor())
	for y in range(-4, 5):
		for x in range(-4, 5):
			game.forest.grow(middle + Vector2i(x, y), Forest.WOOD_PER_TREE)


func _set_hour(hour: float) -> void:
	game.time_played = (hour - DayNight.FIRST_HOUR) / 24.0 * DayNight.DAY_LENGTH
