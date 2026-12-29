extends MatchTest
## Nights, and getting through them.

const FAR := Vector3(42, 0, -14)


func start_match() -> void:
	await super()
	_set_hour(21.0)


func end_match() -> void:
	game.rest.wake(false)
	await super()


func test_nights_in_the_open_wear_out() -> void:
	var awake := _soldier(FAR)
	var home := _soldier(Vector3(0, 0, 14))
	var speed := awake.mover.speed
	var harm := awake.attacker.damage_multiplier
	awake.set_weariness(0.28)
	home.set_weariness(0.28)
	await _ticks(30 * 20)
	_check(awake.weariness > 0.3 and home.weariness < 0.28, "only those outside tire (%.2f, %.2f)" % [awake.weariness, home.weariness])
	_check(awake.mover.speed < speed and awake.attacker.damage_multiplier < harm, "and it shows")


func test_soldiers_make_camp() -> void:
	var soldier := _soldier(FAR)
	soldier.set_weariness(0.5)
	var wood := game.economy.account(0).wood
	var camp := await _camp(soldier)
	_check(camp != null and game.economy.account(0).wood < wood, "it is begun")
	if camp == null:
		return
	await _until(camp.is_complete, 20.0)
	_check(camp.is_complete(), "and burns")
	await _ticks(30)
	var food := game.economy.account(0).food
	var before := soldier.weariness
	await _ticks(30 * 10)
	_check(soldier.weariness < before and game.economy.account(0).food < food, "they eat and sleep")
	game.economy.account(0).food = 0.0
	before = soldier.weariness
	await _ticks(30 * 5)
	_check(soldier.weariness > before, "hungry, nobody sleeps")
	var id := camp.entity_id
	_set_hour(9.0)
	await _ticks(30)
	_check(game.entities.get_building(id) == null, "it is gone in the morning")


func test_no_camps_by_day() -> void:
	_set_hour(12.0)
	_check(await _camp(_soldier(FAR)) == null, "too early")


func test_villages_need_a_tavern() -> void:
	var village := game._place_finished(&"village", 0, FAR)
	_check(not game.rest.has_roof(0, FAR), "there is nowhere to stay")
	game._place_finished(&"tavern", 0, FAR + Vector3(9, 0, 0))
	_check(village.is_complete() and game.rest.has_roof(0, FAR), "now there is")


func test_sleeping_until_morning() -> void:
	_leave_alone()
	_set_hour(3.5)
	game.rest.sleep()
	_check(game.rest.sleeping, "it is dark enough to sleep")
	_check(Engine.physics_ticks_per_second == 30 * RestSystem.SLEEP_PACE, "time flies")
	await _until(func() -> bool: return not game.rest.sleeping, 60.0)
	_check(not game.rest.sleeping and not game.day_night.is_night(), "until dawn")
	_check(is_equal_approx(Engine.time_scale, 1.0) and Engine.physics_ticks_per_second == 30, "and then goes on as before")
	game.rest.sleep()
	_check(not game.rest.sleeping, "not by day")


func test_ambushes_wake_everyone() -> void:
	_leave_alone()
	game.rest.sleep()
	await _ticks(20)
	_check(game.rest.sleeping, "sound asleep")
	var thief := game.entities.spawn_unit(game.soldier, 1, Vector3(0, 0, -7))
	await _ticks(40)
	_check(not game.rest.sleeping and thief != null, "but not for long")


func test_weariness_is_saved() -> void:
	var soldier := _soldier(FAR)
	soldier.set_weariness(0.6)
	_check(is_equal_approx(soldier.save_state().weariness, 0.6), "it is remembered")


## Without any enemies.
func _leave_alone() -> void:
	for unit in game.entities.all_units():
		if unit.owner_id != 0:
			game.entities.remove(unit.entity_id)


func _set_hour(hour: float) -> void:
	game.time_played = fposmod(hour - DayNight.FIRST_HOUR, 24.0) / 24.0 * DayNight.DAY_LENGTH


func _soldier(at: Vector3) -> Unit:
	return game.entities.spawn_unit(game.soldier, 0, at)


func _camp(soldier: Unit) -> Building:
	var data := game.get_building_data(&"camp")
	var cell := game.placement.cells_at(data, soldier.global_position, 0).position
	for step in 12: # Past whatever grows there.
		if game.placement.check(data, cell, 0, 0) in [PlacementSystem.Result.OK, PlacementSystem.Result.DAYLIGHT]:
			break
		cell += Vector2i(1, step % 3 - 1)
	var before := _newest_building()
	game.commands.submit(BuildCommand.new(0, PackedInt32Array([soldier.entity_id]), &"camp", cell))
	await _ticks(3)
	var newest := _newest_building()
	return newest if newest != before else null
