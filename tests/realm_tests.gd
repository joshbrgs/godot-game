extends MatchTest
## Generated maps, water, and pathfinding across long distances.


func start_match() -> void:
	pass # Every test makes its own.


func end_match() -> void:
	if is_instance_valid(game):
		await super()


func test_maps_are_fair_and_connected() -> void:
	# Size, opponents, seed.
	for setup: Vector3i in [Vector3i(256, 1, 1), Vector3i(256, 2, 2), Vector3i(512, 3, 3), Vector3i(768, 3, 3), Vector3i(512, 5, 4)]:
		await _start_realm(setup.x, setup.y, setup.z)
		var plan := game.plan
		_check(plan.starts.size() == setup.y + 1, "a start for everyone")
		var from := _beside(plan.starts[0])
		var goals: Array[Vector3] = []
		goals.assign(Array(plan.starts).map(_beside) + Array(plan.ore) + Array(plan.fords))
		for goal in goals:
			var path := game.navigation.find_path(from, goal)
			_check(path.size() > 0 and _flat_distance(path[-1], goal) < 2.0, "%s: %s can be reached" % [setup, goal])
		for start in plan.starts:
			var deposits := Array(plan.ore).filter(func(v: Vector3) -> bool: return _flat_distance(v, start) < Match.HOME_RADIUS)
			_check(deposits.size() == 3, "%s: equal resources at home" % setup)
		var mine := game.get_building_data(&"mine")
		for site in game.economy.deposits:
			game.fog.explore(0, site, 10.0)
		game.fog.update_all()
		for site in game.economy.deposits:
			var cell := game.placement.cells_at(mine, site, 0).position
			_check(game.placement.check(mine, cell, 0, 0) in [PlacementSystem.Result.OK, PlacementSystem.Result.TOO_FAR], "%s: room on %s" % [setup, site])
		await super.end_match()


func test_doors_in_the_mountains() -> void:
	var found := 0
	var kinds := {}
	for map_seed in 6:
		var plan := MapPlan.new(512, 2, map_seed + 1)
		found += plan.delves.size()
		_check(plan.delves.size() % plan.starts.size() == 0, "as many for everyone")
		for i in plan.delves.size():
			kinds[plan.delve_kinds[i]] = true
	_check(found >= 24 and kinds.size() == 2, "mines and temples on most maps (%d)" % found)
	await _start_realm(512, 2, 1)
	_check(game.delves.delves.size() == game.plan.delves.size() + game.plan.haunts.size() and game.delves.delves.size() > 0, "they are there")
	for delve in game.delves.delves:
		if delve.kind == Delve.Kind.CASTLE:
			continue # Stands in the open; see dark_tests.gd.
		var before := delve.position + Vector3.FORWARD.rotated(Vector3.UP, delve.facing) * 1.5
		var path := game.navigation.find_path(_beside(game.plan.starts[0]), before)
		_check(path.size() > 0 and _flat_distance(path[-1], before) < 2.0, "%s can be reached" % delve.title())
		var behind := delve.position - Vector3.FORWARD.rotated(Vector3.UP, delve.facing) * 8.0
		_check(game.terrain.height_at(behind.x, behind.z) > delve.position.y + 1.5, "%s is in the rock" % delve.title())


func test_same_seed_same_map() -> void:
	var first := MapPlan.new(256, 2, 9)
	var second := MapPlan.new(256, 2, 9)
	_check(first.heights == second.heights and first.ore == second.ore, "identical")
	_check(MapPlan.new(256, 2, 10).heights != first.heights, "another seed differs")


func test_rivers_are_crossed_at_fords() -> void:
	await _start_realm(256, 1, 1)
	var path := game.navigation.find_path(_beside(game.plan.starts[0]), _beside(game.plan.starts[1]))
	var wet := 0
	for i in range(1, path.size()):
		for step in 20:
			var at := path[i - 1].lerp(path[i], step / 20.0)
			_check(game.terrain.height_at(at.x, at.z) > Terrain.WADING_LEVEL - 0.1, "never through deep water")
			wet += int(game.terrain.is_water(at.x, at.z))
	_check(wet > 0, "but through a ford")
	var lake := Vector3.ZERO
	game.fog.explore(0, lake, 10.0)
	game.fog.update_all()
	var market := game.get_building_data(&"market")
	_check(game.placement.check(market, Vector2i(-1, -1), 0, 0) == PlacementSystem.Result.WATER, "no building on water")


func test_army_crosses_the_map() -> void:
	await _start_realm(256, 1, 1)
	var goal := game.navigation.closest_point(game.plan.fords[0] * 1.15)
	var ids := PackedInt32Array()
	for i in 12:
		ids.append(game.entities.spawn_unit(game.rider, 0, _beside(game.plan.starts[0]) + Vector3(i % 4, 0, i / 4) * 1.5).entity_id)
	game.commands.submit(MoveCommand.new(0, ids, goal))
	var arrived := func(id: int) -> bool: return _flat_distance(game.entities.get_unit(id).global_position, goal) < 9.0
	await _until(func() -> bool: return Array(ids).all(arrived), 60.0)
	_check(Array(ids).all(arrived), "all arrive")


func test_route_changes_only_where_the_map_does() -> void:
	await _start_realm(256, 1, 1)
	var from := _beside(game.plan.starts[0])
	var to := _beside(game.plan.starts[1])
	await _ticks(30) # Until the starting keeps are old news.
	var before := game.navigation.find_path(from, to)
	var middle := before[before.size() / 2]
	var keep := game.get_building_data(&"keep")
	var cells := game.placement.cells_at(keep, middle, 0)
	var building := game.entities.spawn_building(keep, 0, cells.position, 0)
	building.add_work(1.0)
	while game.navigation.is_busy():
		await _ticks(1)
	_check(game.navigation.has_changed_along(before, 0), "noticed along the route")
	_check(not game.navigation.has_changed_along(PackedVector3Array([from, from + Vector3.RIGHT]), 0), "but not at home")
	await _navmesh_settled()
	var after := game.navigation.find_path(from, to)
	for i in range(1, after.size()):
		var hit := false
		for step in 21:
			var at := after[i - 1].lerp(after[i], step / 20.0)
			hit = hit or building.footprint.grow(-0.2).has_point(Vector2(at.x, at.z))
		_check(not hit, "goes around")


func _start_realm(size: int, opponents: int, map_seed: int, faction := MatchSettings.FACTIONS[0]) -> void:
	var settings := MatchSettings.new()
	settings.faction = faction
	settings.size = size
	settings.opponents = opponents
	settings.map_seed = map_seed
	settings.peace = MatchSettings.Peace.NONE
	settings.sieges = MatchSettings.Sieging.SHORT
	MatchSettings.current = settings
	game = preload("res://maps/realm.tscn").instantiate()
	add_child(game)
	for child in game.get_children():
		if child is AiPlayer:
			child.queue_free()
	await _navmesh_settled()


func _beside(keep: Vector3) -> Vector3:
	return keep + Vector3(0, 0, 8)


func test_bridges_open_a_way_and_can_fall() -> void:
	await _start_realm(256, 1, 1)
	# A straight piece of river, away from the fords.
	var data := game.get_building_data(&"bridge")
	var from: Variant = null
	var to: Variant = null
	for z in range(-60, 60):
		for x in range(-60, 40):
			if from != null or not _is_dry(Vector2i(x, z)):
				continue
			for width in range(6, 14):
				var wet := range(1, width).filter(func(i: int) -> bool: return game.terrain.height_at((x + i) * 2 + 1, z * 2 + 1) < Terrain.WADING_LEVEL).size()
				if _is_dry(Vector2i(x + width, z)) and wet > 3 and wet == range(1, width).filter(func(i: int) -> bool: return game.terrain.height_at((x + i) * 2 + 1, z * 2 + 3) < Terrain.WADING_LEVEL).size():
					from = Vector2i(x, z)
					to = Vector2i(x + width, z)
					break
	_check(from != null, "a place for a bridge")
	var west := Vector3(from.x * 2 - 1, 0, from.y * 2 + 2)
	var east := Vector3(to.x * 2 + 3, 0, to.y * 2 + 2)
	for at: Vector3 in [west, east]:
		game.fog.explore(0, at, 30.0)
	game.fog.update_all()
	var length := func() -> float:
		var path := game.navigation.find_path(game.navigation.closest_point(west), game.navigation.closest_point(east))
		var total := _flat_distance(path[-1], east)
		for i in path.size() - 1:
			total += path[i].distance_to(path[i + 1])
		return total
	var before: float = length.call()
	_check(game.placement.check(data, from, 0, 0) == PlacementSystem.Result.LAND, "not on land")
	var account := game.economy.account(0)
	account.gold = 2000.0
	account.wood = 2000.0
	account.ore = 2000.0
	var builder := game.entities.spawn_unit(game.worker, 0, game.navigation.closest_point(west))
	game.commands.submit(BuildWallCommand.new(0, PackedInt32Array([builder.entity_id]), &"bridge", from, to))
	await _ticks(3)
	var pieces := game.entities.all_buildings().filter(func(b: Building) -> bool: return b.data.is_bridge)
	_check(pieces.size() >= 10 and account.wood < 2000.0 - 30 * pieces.size() + 1.0, "it costs a lot (%d pieces)" % pieces.size())
	await _until(func() -> bool: return pieces.all(func(b: Building) -> bool: return b.is_complete()), 260.0)
	_check(pieces.all(func(b: Building) -> bool: return b.is_complete()), "one worker gets it done")
	await _navmesh_settled()
	var after: float = length.call()
	_check(after < before * 0.7 and after < 50.0, "a short way over (%d m instead of %d)" % [after, before])
	var walker := game.entities.spawn_unit(game.soldier, 0, game.navigation.closest_point(west))
	walker.issue_order(UnitOrder.move(east))
	await _until(walker.is_idle, 30.0)
	_check(_flat_distance(walker.global_position, east) < 3.0, "and soldiers take it")
	var middle: Building = pieces[pieces.size() / 2]
	var x := middle.global_position.x
	walker.global_position = middle.global_position
	middle.health.take_damage(10000.0, 0)
	await _navmesh_settled()
	_check(not is_instance_valid(walker) or walker.health.is_dead(), "whoever stands on it falls")
	for piece: Variant in pieces:
		if is_instance_valid(piece) and absf(piece.global_position.x - x) < 1.0:
			game.entities.remove(piece.entity_id)
	await _navmesh_settled()
	_check(length.call() > before * 0.9, "and the way is cut (%d m)" % length.call())


func _is_dry(cell: Vector2i) -> bool:
	return game.placement.check_cell(cell, 0) != PlacementSystem.Result.WATER and game.placement.check_cell(cell + Vector2i.DOWN, 0) != PlacementSystem.Result.WATER \
			and game.terrain.height_range(Rect2(Vector2(cell) * 2.0, Vector2(2, 4))).x > Terrain.WATER_LEVEL


func test_mountains_stand_in_the_way() -> void:
	for map_seed in [4, 7]:
		await _start_realm(256, 1, map_seed)
		var plan := game.plan
		_check(plan.mountains.size() >= 2 and plan.mountains.size() % 2 == 0, "as many for everyone, %d" % plan.mountains.size())
		_check(Array(plan.rises).max() + Array(plan.heights).max() > 40.0, "high into the sky, %.0f m" % (Array(plan.rises).max() + Array(plan.heights).max()))
		_check(Array(plan.heights).max() < 24.0, "but not in the way from above, %.0f m" % Array(plan.heights).max())
		var peak := plan.mountains[0]
		var top := Vector3(peak.x, 0, peak.z)
		var cell := Vector2i((Vector2(peak.x, peak.z) / Terrain.SPACING).floor())
		_check(game.terrain.is_mountain(cell), "steep")
		var near := game.navigation.closest_point(top)
		_check(_flat_distance(near, top) > peak.y * 0.5, "nobody gets up there, %.0f m away" % _flat_distance(near, top))
		game.fog.explore(0, top, 10.0)
		game.fog.update_all()
		_check(game.placement.check_cell(cell, 0) == PlacementSystem.Result.TOO_STEEP, "or builds there")
		for site in Array(plan.ore) + Array(plan.camps) + Array(plan.tomes) + Array(plan.starts):
			_check(not game.terrain.is_mountain(Vector2i((Vector2(site.x, site.z) / Terrain.SPACING).floor())), "nothing is buried")
		await super.end_match()


func test_the_road_there() -> void:
	for map_seed: int in [3, 8]:
		MatchSettings.settled = false
		await _start_realm(256, 1, map_seed)
		MatchSettings.settled = true
		await _travel()
		await end_match()


func _travel() -> void:
	var before := {}
	for unit in game.entities.units_of(0):
		before[unit.entity_id] = unit.global_position
	var wagon: Unit = await (game as Realm).come_by_road()
	_check(wagon != null and wagon.data.is_caravan, "there is a road")
	for unit in game.entities.units_of(0):
		_check(unit.global_position.distance_to(before[unit.entity_id]) > 15.0, "%s starts further back" % unit.data.id)
	(game as Realm).set_out()
	await _ticks(3)
	await _until(func() -> bool: return game.entities.units_of(0).all(func(u: Unit) -> bool: return u.is_idle()), 40.0)
	for unit in game.entities.units_of(0):
		_check(unit.global_position.distance_to(before[unit.entity_id]) < 6.0, "%s gets there (%.1f from it, order %s)" % [unit.data.id, unit.global_position.distance_to(before[unit.entity_id]), unit.order.state if unit.order else &"none"])
	var ids := PackedInt32Array()
	for unit in game.entities.units_of(0):
		if unit.data.is_caravan:
			ids.append(unit.entity_id)
	var cell := Vector2i((Vector2(game.plan.starts[0].x, game.plan.starts[0].z) / PlacementSystem.CELL).floor())
	game.commands.submit(BuildCommand.new(0, ids, &"keep", cell))
	await _until(func() -> bool: return game.entities.units_of(0).size() == 2, 30.0)
	_check(game.entities.units_of(0).size() == 2, "and a keep founded there uses up the wagons")


func test_plateaus_falls_and_canyons() -> void:
	for map_seed in 4:
		var plan := MapPlan.new(512, 2, map_seed + 1)
		for forms: Array in [plan.forms.canyons, plan.falls, plan.forms.plateaus]:
			_check(forms.size() >= 2 and forms.size() % 2 == 0, "seed %d: some, and as many for everyone (%d)" % [map_seed + 1, forms.size()])
	await _start_realm(512, 1, 3)
	var plan := game.plan
	var from := _beside(plan.starts[0])
	for plateau in plan.forms.plateaus:
		# Off the brook.
		var side := plateau.at + Vector2.from_angle(plateau.falls_way + PI / 2.0) * plateau.radius * 0.45
		var top := Vector3(side.x, 0, side.y)
		_check(game.terrain.height_at(top.x, top.z) > LandForms.PLATEAU_HEIGHT - 1.0, "up there")
		var path := game.navigation.find_path(from, top)
		_check(path.size() > 0 and _flat_distance(path[-1], top) < 2.0, "ramps lead up")
	for canyon in plan.forms.canyons:
		var heart := Vector3(canyon.at.x, 0, canyon.at.y)
		_check(Array(plan.ore).any(func(site: Vector3) -> bool: return _flat_distance(site, heart) < 3.0), "ore in its heart")
		_check(game.terrain.ground_at(heart.x + 6.0, heart.z) == Terrain.Ground.CLAY, "on clay")
		var path := game.navigation.find_path(from, heart)
		_check(path.size() > 0 and _flat_distance(path[-1], heart) < 2.0, "which can be reached")
		for mesa in canyon.mesas:
			_check(game.terrain.is_mountain(Vector2i((Vector2(mesa.x, mesa.y) / Terrain.SPACING).floor())), "nobody gets up its walls")
	for lip in plan.falls:
		var ahead := lip * Vector3(0, 0, 6)
		_check(game.terrain.is_water(ahead.x, ahead.z), "it falls into a pool")
		var behind := lip * Vector3(0, 0, -4)
		game.fog.explore(0, behind, 10.0)
		game.fog.update_all()
		_check(game.placement.check_cell(Vector2i((Vector2(behind.x, behind.z) / Terrain.SPACING).floor()), 0) == PlacementSystem.Result.WATER, "nobody builds in the brook")
	_check(game.terrain.find_children("*", "Waterfall", true, false).size() == plan.falls.size(), "and can be seen")


func test_saved_land_stays_as_it_was() -> void:
	var before := MapPlan.new(256, 2, 9, false, false, false)
	_check(before.forms == null and before.falls.is_empty() and Array(before.clay).max() == 0.0, "no plateaus where there were none")
	var settings := MatchSettings.new()
	_check(settings.land and settings.save_state().land, "new matches have them")
	var old := settings.save_state()
	old.erase("land")
	settings.load_state(old)
	_check(not settings.land, "matches saved before don't")


## Whoever walks to the edge of the land gets to the sea or to the foot of mountains, never to the end of the map.
func test_the_world_ends_in_sea_and_mountains() -> void:
	var kinds := {}
	for map_seed in range(1, 7):
		var plan := MapPlan.new(256, 2, map_seed)
		_check(plan.size == 256 + Coast.MARGIN * 2, "the coast is around the land")
		var row := plan.size / Terrain.SPACING + 1
		for n in row:
			for at: Vector2i in [Vector2i(n, 0), Vector2i(n, row - 1), Vector2i(0, n), Vector2i(row - 1, n)]:
				var i := at.y * row + at.x
				var is_sea := plan.heights[i] < Terrain.WATER_LEVEL + 0.2
				var is_range := plan.rises[i] > Terrain.MOUNTAIN
				kinds["sea" if is_sea else "range" if is_range else "open"] = true
				if not is_sea and not is_range:
					_check(false, "map %d is open at %s" % [map_seed, at])
					return
		_check(plan.beach.find(1.0) >= 0, "there is a beach")
		for place in plan.starts + Array(plan.ore) + Array(plan.camps):
			_check(plan.beach[(roundi((place.z + plan.size / 2.0) / Terrain.SPACING)) * row + roundi((place.x + plan.size / 2.0) / Terrain.SPACING)] < 0.5, "nobody lives on the beach")
	_check(kinds.has("sea") and kinds.has("range"), "there is both")


## Vikingr begin at a bay that leads to the sea, with a boathouse and a boat, whatever the map is like.
func test_vikingr_begin_by_the_water() -> void:
	for setup: Vector3i in [Vector3i(256, 1, 1), Vector3i(256, 3, 3), Vector3i(512, 2, 5), Vector3i(512, 5, 8)]:
		MatchSettings.settled = false
		await _start_realm(setup.x, setup.y, setup.z, &"vikingr")
		MatchSettings.settled = true
		var plan := game.plan
		var start := plan.starts[0]
		_check(0 in plan.bays and range(plan.starts.size()).all(func(i: int) -> bool: return plan.bays.has(i) == game.faction_of(i).by_the_water), "%s: a bay for them and nobody else" % setup)
		_check(plan.shore_at(Vector2(start.x, start.z)) > 20.0 and game.water.body_at(plan.bays[0]) == game.water.main_body(), "%s: room for a town, and a way to sea" % setup)
		var out := plan.bays[0].normalized() * (plan.land_size * 0.5)
		_check(game.water.body_at(game.water.closest(out)) == game.water.main_body(), "%s: all the way" % setup)
		var houses := game.entities.all_buildings().filter(func(b: Building) -> bool: return b.owner_id == 0 and b.data.is_shore and b.is_complete())
		_check(houses.size() == 1 and houses[0].distance_to(start) < 40.0, "%s: a boathouse close by" % setup)
		var boats := game.entities.units_of(0).filter(func(u: Unit) -> bool: return u.data.fish_rate > 0.0)
		await _ticks(5)
		_check(boats.size() == 1 and not boats[0].is_idle(), "%s: and somebody out fishing" % setup)
		var around := MatchSettings.new()
		around.load_state(MatchSettings.current.save_state())
		_check(around.bays == MatchSettings.current.bays, "the same map after loading")
		await end_match()


## A match from before there was a coast keeps the map that it was played on.
func test_older_maps_just_end() -> void:
	var settings := MatchSettings.new()
	_check(settings.coast, "new ones have a coast")
	var state := settings.save_state()
	state.erase("coast")
	settings.load_state(state)
	_check(not settings.coast, "older ones don't")
	var plan := MapPlan.new(256, 2, 3, false, true, false)
	_check(plan.size == 256 and plan.coast == null and Array(plan.beach).max() == 0.0, "and end where they did")
