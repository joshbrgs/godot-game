class_name Realm
extends Match
## A match on a generated map, as set up in [MatchSettings].

const REBEL_SEATS := 2
## The way that a player's people come in an opening, in metres, and how far apart the wagons are.
const ROAD := 36.0
const WAGON_GAP := 6.5
## How far beside it trees are in the way.
const ROADSIDE := 3.0

## Where everyone of theirs stops at the end of it.
var _goals: Dictionary[int, Vector3] = {}


func _ready() -> void:
	var settings := MatchSettings.current
	if not MatchSave.pending:
		settings.find_bays()
	plan = MapPlan.new(settings.size, settings.opponents + 1, settings.map_seed, settings.isles, settings.land, settings.coast, settings.bays, settings.gloom, settings.bogs)
	player_count = plan.starts.size()
	rebel_seats = REBEL_SEATS
	if settings.start == MatchSettings.Start.WANDERER and not MatchSave.pending:
		free_folk = plan.starts.size() + rebel_seats
		rebel_seats += 1
	($EconomySystem as EconomySystem).deposits = plan.ore
	($Forest as Forest).groves = plan.groves
	($Forest as Forest).woods = plan.woods
	super()
	night_raids.danger = settings.nights
	outlaw.enabled = true
	curses.spread = settings.curses
	economy.population_limit = MatchSettings.POPULATION_LIMITS[settings.size]
	for player_id in founder_count():
		if player_id != LOCAL_PLAYER:
			_add_ai(player_id)
	if _load_pending():
		return
	for player_id in founder_count():
		if player_id == LOCAL_PLAYER and free_folk >= 0:
			continue
		var keep := plan.starts[player_id]
		_start_journey(player_id, keep, Vector3.BACK if keep.z < 0.0 else Vector3.FORWARD)
	if settings.sieges == MatchSettings.Sieging.LONG:
		sieges.begin(settings.size)
	diplomacy.begin_peace(settings.peace_days())
	for player_id in settings.bays:
		if player_id != LOCAL_PLAYER or free_folk < 0:
			_start_harbour(player_id)
	if free_folk < 0:
		legacy.bring.call_deferred(settings.heirloom)
	for i in plan.camps.size():
		_place_camp(camps[plan.camp_kinds[i]], plan.camps[i] * Vector3(1, 0, 1), int(plan.camps[i].y))
	for i in plan.digs.size():
		digs.place(plan.dig_kinds[i] as DigSite.Kind, plan.digs[i], hash([settings.map_seed, i]))
	for i in plan.delves.size():
		delves.place(plan.delve_kinds[i] as Delve.Kind, plan.delves[i] * Vector3(1, 0, 1), plan.delve_turns[i], int(plan.delves[i].y), hash([settings.map_seed, "delve", i]))
	for i in plan.haunts.size():
		dark_lands.place(plan.haunts[i] * Vector3(1, 0, 1), plan.haunt_turns[i], int(plan.haunts[i].y), hash([settings.map_seed, "haunt", i]))
	if free_folk >= 0:
		_set_out_alone.call_deferred()
	beasts.settle(plan, settings.map_seed)
	drowners.settle(plan, settings.map_seed)
	($CameraRig as CameraRig).look_at_point(plan.starts[LOCAL_PLAYER])
	fog.update_all()
	if MatchSettings.opening and not MatchSettings.settled:
		($HUD as HUD).show_opening()


## Once there is ground to walk on.
func _set_out_alone() -> void:
	while not navigation.is_ready():
		await get_tree().physics_frame
	wanderer.begin(plan.starts[LOCAL_PLAYER])
	fog.update_all()


## A boathouse at the bay of those who live by the water, and somebody out fishing.
func _start_harbour(player_id: int) -> void:
	var bay := plan.bays[player_id]
	var start := plan.starts[player_id]
	fog.explore(player_id, bay, MapPlan.BAY_RADIUS + 12.0)
	fog.update_all()
	var data := get_building_data(&"boathouse")
	var inland := ((start - bay) * Vector3(1, 0, 1)).normalized()
	for turned: float in [0.0, 0.35, -0.35, 0.7, -0.7, 1.05, -1.05, 1.4, -1.4]:
		for away in range(4, 34):
			var at := bay + inland.rotated(Vector3.UP, turned) * away
			if placement.check(data, placement.cells_at(data, at, 0).position, 0, player_id) != PlacementSystem.Result.OK:
				continue
			_place_finished(data.id, player_id, at)
			var skiff := entities.spawn_unit(get_unit_data(&"fishing_boat"), player_id, water.closest(bay, water.main_body()))
			var shoal := water.shoal_near(bay, INF, water.main_body())
			if shoal != WaterSystem.NOWHERE:
				commands.submit(FishCommand.new(player_id, PackedInt32Array([skiff.entity_id]), shoal))
			return


## Puts the player's people some way back on the road, for [Opening]. Returns the wagon in the middle, or null if there is
## no good road.
func come_by_road() -> Unit:
	while not navigation.is_ready():
		await get_tree().physics_frame
	var start := plan.starts[LOCAL_PLAYER]
	var path := _road_to(start)
	var wagons := entities.units_of(LOCAL_PLAYER).filter(func(u: Unit) -> bool: return u.data.is_caravan)
	if path.is_empty() or wagons.is_empty():
		return null
	var others := 0
	for unit in entities.units_of(LOCAL_PLAYER):
		_goals[unit.entity_id] = unit.global_position
		var wagon := wagons.find(unit)
		var along := (wagons.size() - 1.0 - wagon if wagon >= 0 else others + 0.5) * WAGON_GAP
		var at := NavigationSystem.point_along(path, along)
		var ahead := NavigationSystem.point_along(path, along + 1.0)
		var way := ((ahead - at) * Vector3(1, 0, 1)).normalized()
		if wagon < 0:
			at += way.cross(Vector3.UP) * 3.0
			others += 1
		at = navigation.closest_point(at)
		unit.global_position = Vector3(at.x, terrain.height_at(at.x, at.z), at.z)
		unit.rotation.y = atan2(-way.x, -way.z)
		unit.reset_physics_interpolation()
	return wagons[1 % wagons.size()]


## Everyone goes to where they would have begun.
func set_out() -> void:
	for id in _goals:
		var unit := entities.get_unit(id)
		if unit and unit.led() == null:
			commands.submit(MoveCommand.new(LOCAL_PLAYER, PackedInt32Array([id]), _goals[id]))
	_goals.clear()


## The straightest way to there with the fewest trees on it, or empty.
func _road_to(start: Vector3) -> PackedVector3Array:
	var best := PackedVector3Array()
	var least := INF
	var long := ROAD + WAGON_GAP * 2.0
	for i in 16:
		var from := start + Vector3.BACK.rotated(Vector3.UP, TAU * i / 16) * long
		if not terrain.bounds().grow(-8.0).has_point(Vector2(from.x, from.z)):
			continue
		var path := navigation.find_path(navigation.closest_point(from), start, LOCAL_PLAYER)
		var length := NavigationSystem.length_of(path)
		if path.is_empty() or length < long * 0.9 or length > long * 1.25 or (path[-1] - start).length() > 3.0:
			continue
		var trouble := (length - long) * 2.0
		for metre in int(length):
			var at := NavigationSystem.point_along(path, metre)
			trouble += forest.trees_near(at, ROADSIDE) + absf(terrain.height_at(at.x, at.z) - start.y) * 0.1
		if trouble < least:
			least = trouble
			best = path
	return best


func _choose_factions() -> Array[StringName]:
	return MatchSettings.current.draw_factions(founder_count())


func describe() -> String:
	var settings := MatchSettings.current
	return "%s, %d opponent%s%s" % [str(MatchSettings.SIZES.find_key(settings.size)).get_slice(" (", 0),
			settings.opponents, "" if settings.opponents == 1 else "s",
			", " + faction_of(LOCAL_PLAYER).display_name if faction_of(LOCAL_PLAYER) else ""]
