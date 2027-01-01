extends MatchTest
## Day and night, and what comes in the dark.


func test_clock_and_light() -> void:
	_check(game.day_night.day() == 1 and not game.day_night.is_night(), "starts on the first morning")
	var sun: DirectionalLight3D = game.get_node("Sun")
	var by_day := sun.light_energy * sun.light_color.srgb_to_linear().get_luminance()
	var soldier := game.entities.spawn_unit(game.soldier, 0, Vector3(0, 0, -6))
	game.fog.enabled = true
	game.fog.update_all()
	var spot := soldier.global_position + Vector3(0, 0, -13.5)
	_check(game.fog.can_see(0, spot), "sees far by day")
	_set_hour(22.0)
	await _ticks(10)
	_check(game.day_night.is_night() and game.day_night.night() == 1 and game.day_night.day() == 1, "the first night")
	_check(sun.light_energy * sun.light_color.srgb_to_linear().get_luminance() < by_day * 0.6, "it is dark")
	_check(not game.fog.can_see(0, spot), "and nobody sees as far")
	_set_hour(24.0 + 4.0)
	_check(game.day_night.is_night() and game.day_night.night() == 1 and game.day_night.day() == 2, "still the same night after midnight")
	_set_hour(24.0 + 9.0)
	await _ticks(2)
	_check(not game.day_night.is_night() and game.day_night.darkness() == 0.0, "then it is day again")


func test_creatures_attack_and_leave_at_dawn() -> void:
	await _clear()
	game._place_finished(&"keep", 0, Vector3(0, 0, 22))
	game.night_raids.danger = NightRaids.Danger.NORMAL
	_set_hour(20.2)
	await _until(func() -> bool: return game.night_raids.creatures_out().size() > 0, 30.0)
	var pack := game.night_raids.creatures_out()
	_check(pack.size() > 0, "a pack comes")
	for unit in pack:
		_check(unit.owner_id == game.neutral, "belonging to nobody")
	var keep := game.placement.keeps_of(0)[0]
	await _until(func() -> bool: return keep.health.fraction() < 1.0, 60.0)
	_check(keep.health.fraction() < 1.0, "it attacks the keep")
	_set_hour(24.0 + 5.1)
	await _until(func() -> bool: return game.night_raids.creatures_out().is_empty(), 100.0)
	_check(game.entities.all_units().is_empty(), "and is gone in the morning")


func test_worse_creatures_come_later() -> void:
	await _clear()
	game._place_finished(&"keep", 0, Vector3(0, 0, 22))
	_set_hour(22.0)
	var early := game.night_raids.strength_against(0)
	for i in 5:
		for unit in game.night_raids.send_pack(0, 600.0):
			_check(unit.data.id in [&"wolf", &"goblin", &"bandit"], "only wolves, goblins and bandits in the first night")
	_set_hour(24.0 * 5 + 22.0)
	_check(game.night_raids.strength_against(0) > early * 3.0, "they grow stronger")
	var kinds: Dictionary[StringName, bool] = {}
	for i in 12:
		for unit in game.night_raids.send_pack(0, 900.0):
			kinds[unit.data.id] = true
	_check(kinds.size() >= 6, "all kinds in the sixth: %s" % [kinds.keys()])
	_check(game.night_raids.strength_against(1) == 0.0, "nobody bothers who has nothing")


func test_vampires_drain_and_burn() -> void:
	await _clear()
	_set_hour(23.0)
	var vampire := game.entities.spawn_unit(game.get_unit_data(&"vampire"), game.neutral, Vector3.ZERO)
	var soldier := game.entities.spawn_unit(game.soldier, 0, Vector3(3, 0, 0))
	vampire.health.take_damage(150.0, 0)
	var before := vampire.health.current
	game.combat.hit(vampire.data.attack, vampire.entity_id, soldier.health, 1.0)
	_check(vampire.health.current > before, "heals with each blow")
	_check(vampire.data.burns_in_daylight and not game.get_unit_data(&"werewolf").burns_in_daylight, "burns by day")


func test_night_survives_a_save() -> void:
	game._place_finished(&"keep", 1, Vector3(-24, 0, -44))
	game.night_raids.danger = NightRaids.Danger.NORMAL
	_set_hour(22.0)
	await _ticks(2)
	var pack := game.night_raids.send_pack(0, 300.0)
	_check(pack.size() > 0, "someone is out")
	var state := bytes_to_var(var_to_bytes(game.night_raids.save_state())) as Dictionary
	game.night_raids.load_state(state)
	_check(game.night_raids.creatures_out().size() >= pack.size(), "and still is")


## Counted from the first midnight, so more than 24 is a later day.
func _set_hour(hour: float) -> void:
	game.time_played = (hour - DayNight.FIRST_HOUR) / 24.0 * DayNight.DAY_LENGTH
