extends MatchTest
## Swamps and who lies in them; see [Swamps] and [Drowners].


func _start_realm(size: int, map_seed: int) -> void:
	await end_match() # Or the other one would go on beside it.
	var settings := MatchSettings.new()
	settings.size = size
	settings.map_seed = map_seed
	MatchSettings.current = settings
	game = preload("res://maps/realm.tscn").instantiate()
	add_child(game)
	for child in game.get_children():
		if child is AiPlayer:
			child.queue_free()
	await _navmesh_settled()


func test_every_map_has_swamps() -> void:
	for map_seed in 4:
		var plan := MapPlan.new(512, 2, map_seed + 1, false, true, true, PackedInt32Array(), true, true)
		_check(plan.swamps.all.size() >= 2, "seed %d: %d of them" % [map_seed + 1, plan.swamps.all.size()])
		for swamp in plan.swamps.all:
			_check(not plan.is_near_start(swamp.at, swamp.radius + 30.0), "not where anybody begins")
	var before := MapPlan.new(512, 2, 3, false, true, true, PackedInt32Array(), true)
	_check(before.swamps == null and Array(before.mire).max() == 0.0, "none where there were none")
	var settings := MatchSettings.new()
	var old := settings.save_state()
	_check(old.bogs, "new matches have them")
	old.erase("bogs")
	settings.load_state(old)
	_check(not settings.bogs, "saved ones stay as they were")


func test_one_can_wade_through() -> void:
	await _start_realm(512, 3)
	var swamp := game.plan.swamps.all[0]
	var terrain := game.terrain
	var wet := 0
	var all := 0
	for x in range(-int(swamp.radius), int(swamp.radius), 2):
		for z in range(-int(swamp.radius), int(swamp.radius), 2):
			if Vector2(x, z).length() > swamp.radius * 0.65:
				continue
			var at := swamp.at + Vector2(x, z)
			all += 1
			wet += int(terrain.is_water(at.x, at.y))
			_check(terrain.is_swamp(at.x, at.y), "a swamp all over")
			_check(terrain.height_at(at.x, at.y) > Terrain.WADING_LEVEL, "shallow enough")
	_check(wet > all * 0.5 and wet < all, "mostly water, with islets (%d of %d)" % [wet, all])
	var side := Vector2.from_angle(0.4) * swamp.radius * 1.5
	var from := game.navigation.closest_point(Vector3(swamp.at.x - side.x, 0, swamp.at.y - side.y))
	var to := Vector3(swamp.at.x, 0, swamp.at.y)
	var path := game.navigation.find_path(from, to)
	_check(path.size() > 0 and Vector2(path[-1].x - to.x, path[-1].z - to.z).length() < 2.0, "there is a way into its middle")
	_check(is_equal_approx(game.navigation.pace_at(to), NavigationSystem.SWAMP_PACE), "a slow one")
	game.fog.explore(0, to, 20.0)
	game.fog.update_all()
	_check(game.placement.check_cell(Vector2i((Vector2(to.x, to.z) / PlacementSystem.CELL).floor()), 0) == PlacementSystem.Result.WATER, "nobody builds there")
	_check(game.forest.count_near(swamp.at, swamp.radius) > 12, "trees stand in it")
	_check(not game.drowners.pools.is_empty(), "and it isn't empty")
	_check(game.entities.units_of(game.neutral).all(func(u: Unit) -> bool: return u.data.id != &"drowner"), "though nobody can see that")


func test_drowners_come_up_around_whoever_wades_by() -> void:
	await _clear()
	_set_hour(12.0)
	var pool := game.drowners.add_pool(Vector3.ZERO, 3)
	var squad := game.entities.spawn_unit(game.soldier, 0, Vector3(Drowners.WAKES + 4.0, 0, 0))
	squad.stance = Unit.Stance.HOLD
	await _ticks(30)
	_check(pool.up.is_empty() and game.entities.units_of(game.neutral).is_empty(), "nothing to see from further off")
	squad.global_position = Vector3(3, 0, 0)
	await _ticks(30)
	_check(pool.up.size() == 3 and pool.count == 0, "they come up")
	await _until(func() -> bool: return squad.health.fraction() < 1.0, 10.0)
	_check(squad.health.fraction() < 1.0, "and hurt")
	game.entities.get_unit(pool.up[0]).health.take_damage(9999.0, 0)
	await _ticks(4)
	_check(pool.up.size() == 2, "one is dead")
	game.entities.remove(squad.entity_id)
	await _until(func() -> bool: return pool.up.is_empty(), Drowners.PATIENCE + 6.0)
	_check(pool.up.is_empty() and pool.count == 2, "the others lie down again (%d)" % pool.count)
	_check(game.entities.units_of(game.neutral).is_empty(), "and can't be seen")
	var state := game.drowners.save_state()
	game.drowners.load_state(bytes_to_var(var_to_bytes(state)))
	_check(game.drowners.pools.size() == 1 and game.drowners.pools[0].count == 2, "it is saved")
	game.day_night.night_fell.emit()
	_check(game.drowners.pools[0].count == 3, "the swamp finds new ones at night")


func _set_hour(hour: float) -> void:
	game.time_played = (hour - DayNight.FIRST_HOUR) / 24.0 * DayNight.DAY_LENGTH
