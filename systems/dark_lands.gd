class_name DarkLands
extends Node3D
## The vampires' country: a castle with a village at its feet, where the grass is dead and mist lies on the ground. Thralls
## keep watch there by day, and when it gets dark the others come out of their houses. Some nights an army sets out for
## whoever lives closest or is richest, a larger one each time. That ends when the ruler does, in the hall of the castle,
## where one only gets in person; see [Delve] for the castle's inside. Every house that burns down before then
## leaves fewer of them. Afterwards the castle belongs to whoever holds it.


const INTERVAL := 30
## How far the dead grass and the gloom reach, in metres.
const REACH := 46.0
## Houses stand at so many degrees from the way that the castle looks, and so far from the middle of the village; x is the
## angle and y the distance.
const PLACES: Array[Vector2] = [Vector2(-52, 15), Vector2(52, 15), Vector2(-92, 17), Vector2(92, 17), Vector2(-22, 22), Vector2(24, 23), Vector2(-128, 20), Vector2(128, 20)]
const CASTLE_BEHIND := 15.0
## Hours after dusk at which an army sets out, from which night on, and how many nights lie between two.
const MARCH_HOUR := 1.2
const FIRST_MARCH := 2
const BETWEEN_MARCHES := 2
## What the first one is worth in gold, and how much more each night adds.
const ARMY := 260.0
const ARMY_PER_NIGHT := 75.0
const MOST_ARMY := 2600.0
## Who is at home, for each house still standing.
const THRALLS := 0.75
const VAMPIRES := 0.5
## Things that stand about in the village: [what, angle, distance, turn].
const THINGS: Array[Array] = [
	[&"dead_tree_1", -35, 9.5, 0.4], [&"dead_tree_2", 74, 10.0, 2.0], [&"dead_tree_3", -72, 25.0, 1.1], [&"dead_tree_1", 40, 29.0, 3.0], [&"dead_tree_2", -8, 31.0, 5.0],
	[&"dead_tree_3", 110, 27.0, 4.0], [&"dead_tree_1", -110, 28.0, 5.2], [&"dread_lamp", -14, 8.0, 0.0], [&"dread_lamp", 14, 16.0, 3.1], [&"dread_lamp", -36, 18.0, 1.5],
	[&"dread_lamp", 72, 18.5, 4.4], [&"coffins", 60, 9.0, 0.7], [&"coffins", 150, 12.0, 2.2],
	[&"dead_tree_2", 24, 11.0, 2.4], [&"dead_tree_3", -150, 24.0, 0.2], [&"dead_tree_1", 148, 25.0, 3.6], [&"dead_tree_3", 58, 32.0, 2.9], [&"dead_tree_1", -56, 33.0, 0.8],
]
const LAMP := [Vector3(0.45, 2.15, 0), 1.5, 8.0]
const GLOW := Color(1.0, 0.68, 0.36)


class Land:
	## The middle of the village.
	var at := Vector3.ZERO
	## Which way the castle looks, about y, 0 being -z.
	var facing := 0.0
	var castle := -1
	## Before the door of the castle.
	var door := Vector3.ZERO
	var houses := PackedInt32Array()
	## Everybody who belongs there and isn't on a march.
	var watch: Array[int] = []
	var last_march := 0
	var is_free := false
	var known: Array[int] = []


# Loaded here, as units know of everything that knows of this.
var castle_data: BuildingData = load("res://data/buildings/dread_castle.tres")
var crypt_data: BuildingData = load("res://data/buildings/crypt.tres")
var house_data: Array[BuildingData] = [load("res://data/buildings/dread_house_1.tres"), load("res://data/buildings/dread_house_2.tres"), load("res://data/buildings/dread_house_3.tres")]
var thrall: UnitData = load("res://data/units/thrall.tres")
var vampire: UnitData = load("res://data/units/vampire.tres")
var wolf: UnitData = load("res://data/units/wolf.tres")

var lands: Array[Land] = []

var _game: Match
var _lamps: Array[OmniLight3D] = []
var _mist: Array[CPUParticles3D] = []
var _was_night := false
var _random := RandomNumberGenerator.new()


func setup(game: Match) -> void:
	_game = game
	_random.randomize()


## [param level] is how hard the castle is; see [Delve].
func place(at: Vector3, facing: float, level: int, secret: int) -> Land:
	var land := Land.new()
	land.at = Vector3(at.x, _game.terrain.height_at(at.x, at.z), at.z)
	land.facing = facing
	var turns := posmod(roundi(facing / (PI / 2.0)) + 2, 4)
	land.castle = _game._place_finished(castle_data.id, _game.neutral, land.at - _way(land, 0.0) * CASTLE_BEHIND, turns).entity_id
	land.door = _game.entities.get_building(land.castle).door(0.9)
	_game.delves.place(Delve.Kind.CASTLE, land.door, facing, level, secret)
	for i in PLACES.size():
		var spot := land.at + _way(land, PLACES[i].x) * PLACES[i].y
		var data := crypt_data if i == PLACES.size() - 1 else house_data[(i + secret) % house_data.size()]
		var side := roundi(atan2(land.at.x - spot.x, land.at.z - spot.z) / (PI / 2.0))
		if _fits(_game.placement.cells_at(data, spot, posmod(side, 4))):
			land.houses.append(_game._place_finished(data.id, _game.neutral, spot, posmod(side, 4)).entity_id)
	lands.append(land)
	_dress(land)
	_people(land, false)
	return land


func _fits(cells: Rect2i) -> bool:
	for y in range(cells.position.y, cells.end.y):
		for x in range(cells.position.x, cells.end.x):
			if _game.placement.building_id_in(Vector2i(x, y)) != 0 or _game.terrain.is_mountain(Vector2i(x, y)):
				return false
	var area := _game.placement.cells_to_world(cells)
	return _game.terrain.bounds().encloses(area) and _game.terrain.height_range(area).x > Terrain.WATER_LEVEL


func castle_of(land: Land) -> Delve:
	return _game.delves.door_near(land.door, 3.0)


## Whether nobody can take that building yet, because of who sits in it.
func is_held(building: Building) -> bool:
	return building.data.is_haunt and lands.any(func(l: Land) -> bool: return l.castle == building.entity_id and not l.is_free)


## From 0 to 1, for how the air is there.
func gloom_at(point: Vector3) -> float:
	var most := 0.0
	for land in lands:
		var off := Vector2(land.at.x - point.x, land.at.z - point.z).length()
		most = maxf(most, (1.0 - smoothstep(REACH * 0.55, REACH * 1.25, off)) * (0.25 if land.is_free else 1.0))
	return most


## How many houses are still standing.
func standing(land: Land) -> int:
	return Array(land.houses).filter(func(id: int) -> bool: return _game.entities.get_building(id) != null).size()


## What the next army is worth, in gold.
func strength(land: Land) -> float:
	var houses := standing(land) / maxf(land.houses.size(), 1.0)
	return minf(ARMY + ARMY_PER_NIGHT * _game.day_night.night(), MOST_ARMY) * (0.3 + 0.7 * houses) * (1.5 if _game.night_raids.danger == NightRaids.Danger.DEADLY else 1.0)


## Sends an army from there after a player. Returns who marches.
func march(land: Land, player_id: int) -> Array[Unit]:
	var host: Array[UnitData] = []
	var left := strength(land)
	while left > 0.0 and host.size() < 24:
		var next: UnitData = [thrall, vampire, thrall, wolf][host.size() % 4]
		if next.cost.total() > left + 60.0:
			next = thrall
		host.append(next)
		left -= next.cost.total()
	var gate := land.at + _way(land, 0.0) * 30.0
	return _game.night_raids.send_host(host, _game.navigation.closest_point(gate), player_id)


func save_state() -> Array:
	return lands.map(func(l: Land) -> Dictionary: return {at = l.at, facing = l.facing, castle = l.castle, door = l.door, houses = l.houses, watch = l.watch, last_march = l.last_march,
			is_free = l.is_free, known = l.known})


func load_state(state: Array) -> void:
	for each: Dictionary in state:
		var land := Land.new()
		for key: String in ["at", "facing", "castle", "door", "houses", "last_march", "is_free"]:
			land.set(key, each[key])
		land.watch.assign(each.watch)
		land.known.assign(each.known)
		lands.append(land)
		_dress(land)
	_was_night = _game.day_night.is_night()


func _physics_process(_delta: float) -> void:
	if lands.is_empty() or Engine.get_physics_frames() % INTERVAL != 0:
		return
	var night := _game.day_night.is_night()
	for land in lands:
		_look(land)
		if land.is_free:
			continue
		var castle := castle_of(land)
		if castle and castle.emptied < INF:
			_set_free(land)
			continue
		if night != _was_night:
			_people(land, night)
		if night and _game.night_raids.danger != NightRaids.Danger.NONE and _is_time(land):
			land.last_march = _game.day_night.night()
			var prey := _pick_prey(land)
			if prey >= 0 and march(land, prey):
				EventBus.notice.emit(prey, "Torches on the road from %s. An army of the dead is coming" % castle.title())
				if prey == Match.LOCAL_PLAYER:
					Audio.play(&"horn", -4.0)
	_was_night = night


func _process(_delta: float) -> void:
	var dark := maxf(_game.day_night.darkness(), 0.35)
	for i in _lamps.size():
		_lamps[i].light_energy = LAMP[1] * dark * (1.0 + 0.1 * sin(_game.time_played * 9.0 + i * 1.7) + 0.06 * sin(_game.time_played * 23.0 + i))


func _is_time(land: Land) -> bool:
	var night := _game.day_night.night()
	return night >= FIRST_MARCH and night >= land.last_march + BETWEEN_MARCHES and fposmod(_game.day_night.hour() - DayNight.DUSK, 24.0) >= MARCH_HOUR


## Whoever is close, but rather the one who has more. Nobody they fear. -1 for none.
func _pick_prey(land: Land) -> int:
	var best := -1
	var most := 0.0
	for player_id in _game.player_count:
		var worth := _game.night_raids.strength_against(player_id)
		if worth <= 0.0 or _game.renown.is_feared(player_id):
			continue
		var off := INF
		for building in _game.entities.all_buildings():
			if building.owner_id == player_id and not building.data.is_line():
				off = minf(off, building.distance_to(land.at))
		var score := (200.0 + worth) / (80.0 + off)
		if score > most:
			most = score
			best = player_id
	return best


## Everybody takes their place: thralls by day, and others with them at night.
func _people(land: Land, night: bool) -> void:
	for id: int in land.watch.duplicate():
		var unit := _game.entities.get_unit(id)
		if unit == null:
			land.watch.erase(id)
		elif not night and unit.data == vampire and not _is_seen(unit.global_position) and unit.is_idle():
			land.watch.erase(id)
			_game.entities.remove(id)
	var houses := standing(land)
	_fill(land, thrall, roundi(houses * THRALLS))
	if night:
		_fill(land, vampire, roundi(houses * VAMPIRES))


func _fill(land: Land, data: UnitData, wanted: int) -> void:
	var there := land.watch.filter(func(id: int) -> bool: return _game.entities.get_unit(id).data == data).size()
	var homes := Array(land.houses).filter(func(id: int) -> bool: return _game.entities.get_building(id) != null)
	for i in range(there, wanted):
		var home := _game.entities.get_building(homes[(i * 3 + (1 if data == vampire else 0)) % homes.size()])
		var at := _game.navigation.closest_point(home.door(1.8))
		if _game.time_played > 1.0 and _is_seen(at) and data == thrall:
			continue # They don't grow back before one's eyes.
		var unit := _game.entities.spawn_unit(data, _game.neutral, at)
		unit.rotation.y = _random.randf() * TAU
		land.watch.append(unit.entity_id)


func _is_seen(at: Vector3) -> bool:
	return range(_game.player_count).any(func(player_id: int) -> bool: return _game.fog.enabled and _game.fog.can_see(player_id, at))


func _set_free(land: Land) -> void:
	land.is_free = true
	for id in land.watch:
		var unit := _game.entities.get_unit(id)
		if unit and unit.data == vampire:
			unit.health.take_damage(unit.health.maximum * 2.0, 0)
		elif unit:
			_game.entities.remove(id) # They wake up, and go home.
	land.watch.clear()
	for player_id in _game.player_count:
		EventBus.notice.emit(player_id, "The lord of %s is dust. Its thralls wake up and go home, and nobody marches from there any more" % castle_of(land).title())


func _look(land: Land) -> void:
	for player_id in _game.player_count:
		if player_id not in land.known and _game.fog.is_explored(player_id, land.at):
			land.known.append(player_id)
			if _game.time_played > 2.0:
				EventBus.notice.emit(player_id, "The grass is dead here, and every curtain is drawn. Above it all stands %s" % castle_of(land).title())


## [param angle] in degrees from the way that the castle looks.
func _way(land: Land, angle: float) -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, land.facing + deg_to_rad(angle))


# What it looks like -----------------------------------------------------------------------------------------------------

func _dress(land: Land) -> void:
	_game.blight.doom(Vector2(land.at.x, land.at.z), REACH)
	for each: Array in THINGS:
		var at := land.at + _way(land, each[1]) * (each[2] as float)
		at.y = _game.terrain.height_at(at.x, at.z)
		if _game.placement.building_id_at(at) != 0:
			continue
		var made := MeshInstance3D.new()
		made.mesh = load("res://art/models/props/%s.res" % each[0])
		made.material_override = _game.get_player_material(_game.neutral)
		made.position = at
		made.rotation.y = each[3]
		made.visibility_range_end = 160.0
		add_child(made)
		if each[0] == &"dread_lamp":
			var light := OmniLight3D.new()
			light.position = LAMP[0]
			light.light_color = GLOW
			light.omni_range = LAMP[2]
			light.light_specular = 0.1
			light.distance_fade_enabled = true
			light.distance_fade_begin = 90.0
			made.add_child(light)
			_lamps.append(light)
	_fence(land)
	_bury(land)
	_lay_mist(land)


## Row upon row, between the crypt and the last house.
func _bury(land: Land) -> void:
	var drawn := MultiMesh.new()
	drawn.transform_format = MultiMesh.TRANSFORM_3D
	drawn.mesh = load("res://art/models/nature/gravestone.res")
	var places: Array[Transform3D] = []
	for i in 21:
		var at := land.at + _way(land, 96.0 + 6.5 * (i % 7)) * (23.0 + 2.6 * (i / 7) + 0.4 * sin(i * 2.1))
		at.y = _game.terrain.height_at(at.x, at.z) - 0.06
		if _game.placement.building_id_at(at) == 0:
			places.append(Transform3D(Basis(Vector3.UP, land.facing + 2.0 + 0.3 * sin(i * 5.0)) * Basis(Vector3.BACK, 0.16 * sin(i * 3.3)), at))
	_show_many(drawn, places)


func _show_many(drawn: MultiMesh, places: Array[Transform3D]) -> void:
	drawn.instance_count = places.size()
	for i in places.size():
		drawn.set_instance_transform(i, places[i])
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = drawn
	shown.material_override = _game.get_player_material(_game.neutral)
	shown.visibility_range_end = 170.0
	add_child(shown)


## Iron, in two arcs before the village, with a gap where the road goes through.
func _fence(land: Land) -> void:
	var mesh: Mesh = load("res://art/models/props/iron_fence.res")
	var around := 30.0
	var drawn := MultiMesh.new()
	drawn.transform_format = MultiMesh.TRANSFORM_3D
	drawn.mesh = mesh
	var places: Array[Transform3D] = []
	var step := rad_to_deg(2.0 / around)
	for side: float in [-1.0, 1.0]:
		for i in 11:
			var angle := side * (9.0 + step * i)
			var at := land.at + _way(land, angle) * around
			at.y = _game.terrain.height_at(at.x, at.z) - 0.05
			places.append(Transform3D(Basis(Vector3.UP, land.facing + deg_to_rad(angle)), at))
	_show_many(drawn, places)


func _lay_mist(land: Land) -> void:
	var mist := CPUParticles3D.new()
	mist.amount = 80
	mist.lifetime = 16.0
	mist.preprocess = 16.0
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	mist.emission_box_extents = Vector3(REACH * 0.72, 0.5, REACH * 0.72)
	mist.direction = Vector3.RIGHT
	mist.spread = 180.0
	mist.flatness = 1.0
	mist.gravity = Vector3.ZERO
	mist.initial_velocity_min = 0.15
	mist.initial_velocity_max = 0.6
	mist.angle_max = 360.0
	mist.scale_amount_min = 9.0
	mist.scale_amount_max = 17.0
	var fade := Gradient.new()
	fade.set_color(0, Color(0.56, 0.54, 0.72, 0.0))
	fade.set_color(1, Color(0.56, 0.54, 0.72, 0.0))
	fade.add_point(0.35, Color(0.56, 0.54, 0.72, 0.34))
	fade.add_point(0.65, Color(0.52, 0.5, 0.7, 0.34))
	mist.color_ramp = fade
	var puff := GradientTexture2D.new()
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(1.0, 0.5)
	puff.gradient = Gradient.new()
	puff.gradient.set_color(0, Color.WHITE)
	puff.gradient.set_color(1, Color(1, 1, 1, 0))
	var paint := StandardMaterial3D.new()
	paint.albedo_texture = puff
	paint.vertex_color_use_as_albedo = true
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.proximity_fade_enabled = true
	paint.proximity_fade_distance = 1.5
	var quad := QuadMesh.new()
	quad.material = paint
	quad.size = Vector2(1.0, 0.45)
	mist.mesh = quad
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mist.position = land.at + Vector3.UP * 1.2
	mist.visibility_aabb = AABB(Vector3(-REACH, -4, -REACH), Vector3(REACH * 2, 16, REACH * 2))
	add_child(mist)
	_mist.append(mist)
