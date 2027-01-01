extends MatchTest
## The gaunt and the banshees; see [Stalkers].


func test_the_gaunt_waits_until_one_looks_away() -> void:
	await _clear()
	_set_hour(23.0)
	var captain := game.entities.spawn_unit(game.soldier, 0, Vector3.ZERO)
	captain.stance = Unit.Stance.HOLD
	await _ticks(2)
	var gaunt := game.stalkers.follow(captain)
	_check(gaunt != null and gaunt.global_position.distance_to(captain.global_position) > 15.0, "it is out there")
	gaunt.global_position = Vector3(0, 0, -18)
	captain.rotation.y = 0.0
	await _ticks(40)
	_check(game.stalkers.is_looked_at(gaunt, captain) and game.stalkers.unseen == 0.0, "it holds still while it is looked at")
	_check(game.stalkers.doing == Stalkers.Doing.FOLLOWING, "and doesn't come")
	gaunt.global_position = Vector3(0, 0, 18)
	await _ticks(20)
	_check(game.stalkers.unseen > 0.0, "it counts the time nobody looks")
	game.stalkers.patience = 1.0
	await _until(func() -> bool: return game.stalkers.doing == Stalkers.Doing.STRIKING, 5.0)
	_check(game.stalkers.doing == Stalkers.Doing.STRIKING, "then it comes")
	await _until(func() -> bool: return captain.health.fraction() < 1.0, 12.0)
	_check(captain.health.fraction() < 1.0, "and hurts")
	gaunt.health.restore(gaunt.health.maximum * 0.3)
	await _ticks(20)
	_check(game.stalkers.doing == Stalkers.Doing.LEAVING or game.stalkers.unit_id == 0, "hurt, it leaves")


func test_a_banshee_screams() -> void:
	await _clear()
	_set_hour(23.0)
	var squad := game.entities.spawn_unit(game.soldier, 0, Vector3(8, 0, 0))
	squad.stance = Unit.Stance.HOLD
	var banshee := game.entities.spawn_unit(game.get_unit_data(&"banshee"), game.neutral, Vector3.ZERO)
	game.night_raids.add(banshee, Vector3.ZERO)
	await _ticks(Stalkers.INTERVAL + 2)
	_check(squad.nerve.value < 1.0 and squad.health.fraction() < 1.0, "they hear her (%.2f)" % squad.nerve.value)
	var shaken := squad.nerve.value
	await _ticks(30)
	_check(squad.nerve.value > shaken - 0.2, "not all the time")


func test_ghosts_are_rare() -> void:
	await _clear()
	game._place_finished(&"keep", 0, Vector3(0, 0, 22))
	_set_hour(24.0 * 6 + 22.0)
	var counts: Dictionary[StringName, int] = {}
	var all := 0
	for i in 25:
		for unit in game.night_raids.send_pack(0, 600.0):
			counts[unit.data.id] = counts.get(unit.data.id, 0) + 1
			all += 1
			game.entities.remove(unit.entity_id)
	_check(counts.get(&"wight", 0) < all * 0.12, "%d of %d are ghosts" % [counts.get(&"wight", 0), all])
	_check(counts.get(&"goblin", 0) > 0 and counts.get(&"bandit", 0) > 0 and counts.get(&"werewolf", 0) > 0, "goblins, bandits and werewolves (%s)" % counts)


func test_it_is_saved() -> void:
	await _clear()
	_set_hour(23.0)
	var captain := game.entities.spawn_unit(game.soldier, 0, Vector3.ZERO)
	await _ticks(2)
	game.stalkers.follow(captain)
	game.stalkers.unseen = 3.0
	var state := bytes_to_var(var_to_bytes(game.stalkers.save_state())) as Dictionary
	var id := game.stalkers.unit_id
	game.stalkers.unit_id = 0
	game.stalkers.load_state(state)
	_check(game.stalkers.unit_id == id and game.stalkers.prey_id == captain.entity_id and game.stalkers.unseen == 3.0, "as it was")


func _set_hour(hour: float) -> void:
	game.time_played = (hour - DayNight.FIRST_HOUR) / 24.0 * DayNight.DAY_LENGTH
