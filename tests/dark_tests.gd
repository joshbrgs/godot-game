extends MatchTest
## The vampires' country; see [DarkLands].


func test_who_lives_there() -> void:
	await _clear()
	var land := await _settle()
	_check(land.houses.size() >= 5 and game.entities.get_building(land.castle) != null, "a castle and a village (%d)" % land.houses.size())
	_check(game.dark_lands.castle_of(land) != null and game.dark_lands.castle_of(land).kind == Delve.Kind.CASTLE, "one can go in")
	_check(_watch(land, &"thrall") > 0 and _watch(land, &"vampire") == 0, "thralls by day")
	_check(game.blight.is_barren(Vector2(land.at.x, land.at.z)) and game.dark_lands.gloom_at(land.at) == 1.0, "nothing grows there")
	_set_hour(21.0)
	await _ticks(70)
	_check(_watch(land, &"vampire") > 0, "the others come out at night")
	_set_hour(24.0 + 6.0)
	await _ticks(70)
	_check(_watch(land, &"vampire") == 0, "and go back in")


func test_an_army_marches_until_the_ruler_is_dead() -> void:
	await _clear()
	var land := await _settle()
	game._place_finished(&"keep", 0, Vector3(0, 0, 48))
	await _navmesh_settled()
	_set_hour(24.0 + 22.0)
	var full := game.dark_lands.strength(land)
	_check(game.dark_lands._pick_prey(land) == 0, "after whoever has something")
	var host := game.dark_lands.march(land, 0)
	_check(host.size() >= 4 and host.all(func(u: Unit) -> bool: return u.owner_id == game.neutral), "an army: %d" % host.size())
	for unit in host:
		game.entities.remove(unit.entity_id)
	for id in land.houses:
		game.entities.get_building(id).health.take_damage(1e6, 0)
	await _ticks(2)
	_check(game.dark_lands.standing(land) == 0 and game.dark_lands.strength(land) < full * 0.5, "burnt houses send nobody")
	_check(game.dark_lands.is_held(game.entities.get_building(land.castle)), "nobody takes the castle")
	game.entities.spawn_unit(game.soldier, 0, land.door)
	await _ticks(300)
	_check(game.entities.get_building(land.castle).owner_id == game.neutral, "not by standing there")
	game.dark_lands.castle_of(land).emptied = game.time_played
	await _ticks(40)
	_check(land.is_free and land.watch.is_empty(), "free")
	var place := game.entities.get_building(land.castle).global_position
	var taken := func() -> bool: return game.entities.get_building(game.placement.building_id_at(place)).owner_id == 0
	await _until(taken, 14.0)
	_check(taken.call(), "then it can be taken")


func test_the_ruler_sits_in_the_hall() -> void:
	await _clear()
	var delve := Delve.new()
	delve.kind = Delve.Kind.CASTLE
	delve.secret = 4
	for level in [1, 2, 3]:
		delve.level = level
		var who := game.delves.dwellers(delve, delve.layout().last)
		_check(who[0].id == &"pale_lord" and who.size() == level + 1, "the ruler, and %d more" % (who.size() - 1))
		delve.kind = Delve.Kind.TEMPLE
		for i in range(1, delve.layout().chambers.size()):
			_check(not game.delves.dwellers(delve, i).any(func(u: UnitData) -> bool: return u.carries_curse == Curse.Kind.VAMPIRISM), "no vampires in temples")
		delve.kind = Delve.Kind.CASTLE


func test_it_is_saved() -> void:
	await _clear()
	var land := await _settle()
	land.last_march = 3
	var state: Dictionary = bytes_to_var(var_to_bytes({lands = game.dark_lands.save_state(), patches = game.blight.save_state()}))
	_check(state.patches.is_empty(), "dead for good needs no saving")
	game.dark_lands.lands.clear()
	game.dark_lands.load_state(state.lands)
	_check(game.dark_lands.lands.size() == 1 and game.dark_lands.lands[0].last_march == 3 and game.dark_lands.lands[0].houses == land.houses, "as it was")


func test_where_it_lies() -> void:
	for map_seed in 3:
		var plan := MapPlan.new(512, 2, map_seed + 1, false, true, true, PackedInt32Array(), true)
		_check(plan.haunts.size() == 1, "%d: one on a medium map" % map_seed)
		for i in plan.haunts.size():
			var at := Vector2(plan.haunts[i].x, plan.haunts[i].z)
			_check(not plan.is_near_start(at, MapPlan.HAUNT_FROM_START), "%d: far from everybody" % map_seed)
			for other: PackedVector3Array in [plan.camps, plan.ore, plan.digs]:
				_check(plan._distance_to(other, at) > MapPlan.HAUNT, "%d: nothing else there" % map_seed)
		await get_tree().process_frame


func _settle() -> DarkLands.Land:
	var land := game.dark_lands.place(Vector3(0, 0, -20), PI, 1, 4)
	await _navmesh_settled()
	return land


func _watch(land: DarkLands.Land, id: StringName) -> int:
	return land.watch.filter(func(i: int) -> bool: return game.entities.get_unit(i) != null and game.entities.get_unit(i).data.id == id).size()


func _set_hour(hour: float) -> void:
	game.time_played = (hour - DayNight.FIRST_HOUR) / 24.0 * DayNight.DAY_LENGTH
