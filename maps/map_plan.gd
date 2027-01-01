class_name MapPlan
extends RefCounted
## A generated map: where players start, water, crossings, resources and forests, and the
## height of the ground. The same seed always gives the same map.
##
## Every player gets the same slice of land, turned around the centre, so that nobody has a
## better start. Only the hills differ. A river runs along each border from the lake in the
## middle to the edge, and can be crossed on foot at its fords.

const HILL_HEIGHT := 7.0
## Mountains are far higher than that, and nobody can cross them. That much land for each.
const AREA_PER_MOUNTAIN := 17000.0
## Metres up for each metre in from the foot.
const MOUNTAIN_SLOPE := 2.1
## How much of their height is really there. The rest is only shown in first person, or they would hide the
## battlefield from above; see [member rises].
const REAL_SHARE := 0.2
## How many places nearby to try for a way around them.
const NEIGHBOURS := 12
const RIVER_HALF_WIDTH := 7.0
const RIVER_DEPTH := 3.0
## Ground level at a ford: under water, but shallow enough to walk through.
const FORD_LEVEL := -0.75
const BANK := 14.0
const START_CLEARING := 26.0
## A bay of the sea, from its middle to the water's edge, how far that is from the keep, and half the way in from the sea.
const BAY_RADIUS := 19.0
const BAY_FROM_HOME := 45.0
const INLET_HALF_WIDTH := 8.5
const SITE_SPACING := 22.0
## Square metres of map for each resource site, grove and lake.
const AREA_PER_SITE := 3600.0
const MOST_CAMPS_FROM := 2048.0
const AREA_PER_CAMP := 14000.0
const CAMP_KINDS := 3
const AREA_PER_TOME := 16000.0
const AREA_PER_DIG := 30000.0
const CAMP_SPACING := 45.0
## How many mountains have a door in them, after the first two.
const DELVE_CHANCE := 0.45
## How far doors stand out from the rock, so that none of it hangs over them.
const DOORSTEP := 2.2
## The vampires' country: how far it reaches, how far it is from where anybody begins, and from how large a land on there is
## one, and two.
const HAUNT := 36.0
const HAUNT_FROM_START := 105.0
const HAUNTED_FROM := 512
const TWICE_FROM := 1024
const AREA_PER_GROVE := 2000.0
const AREA_PER_LAKE := 26000.0
const AREA_PER_FIELD := 12000.0
## Woods cover the ground wherever the noise for them is above this.
const WOODS_ABOVE := -0.2

## Of the water between isles.
const CHANNEL_HALF_WIDTH := 13.0

## Of the whole map, and of the land that everything is placed on. Around that is the [Coast].
var size: int
var land_size: int
## Without fords: everyone has an isle of their own, and needs boats or bridges to get off it.
var isles: bool
var starts: Array[Vector3] = []
## The middle of the bay next to it, for those players who have one.
var bays: Dictionary[int, Vector3] = {}
## Ore in the ground. x and z are the middle, y is how much, up to 1.
var ore := PackedVector3Array()
## Neutral camps. x and z are the middle, y is the level from 1 to 3.
var camps := PackedVector3Array()
## What each of them holds; see [member Match.camps].
var camp_kinds := PackedInt32Array()
## Ancient tomes, y being the level of their guards, and which spell each holds, as an index.
var tomes := PackedVector3Array()
var tome_kinds := PackedInt32Array()
## Where something lies buried, and what it looks like; see [enum DigSite.Kind].
var digs := PackedVector3Array()
var dig_kinds := PackedInt32Array()
## x and z are the middle, y is the radius.
var groves := PackedVector3Array()
## How thick the woods are at each ground point, from 0 to 1. Everything that needs room stands in a clearing.
var woods := PackedFloat32Array()
## Open ground. x and z are the middle, y is the radius.
var fields := PackedVector3Array()
var fords := PackedVector3Array()
## x and z are the middle, y is about how far the foot is from there.
var mountains := PackedVector3Array()
## What to add to the height of the ground in first person; 0 except on mountains.
var rises := PackedFloat32Array()
## Ground heights, row by row; see [Terrain].
var heights := PackedFloat32Array()
## How much of a road there is at each of them, from 0 to 1.
var roads := PackedFloat32Array()

## Doors into the mountains: y is the level from 1 to 3. Then what each is, see [enum Delve.Kind], and which way it looks.
var delves := PackedVector3Array()
var delve_kinds := PackedInt32Array()
var delve_turns := PackedFloat32Array()
## Where the vampires live, y being how hard it is there, and which way their castle looks: an angle about y, 0 being -z.
var haunts := PackedVector3Array()
var haunt_turns := PackedFloat32Array()

## Plateaus and canyons. Null on maps from before there were any.
var forms: LandForms
## How much of the ground is clay, and what a brook runs over, at each ground point.
var clay := PackedFloat32Array()
var wet := PackedFloat32Array()
## Where water falls from a plateau into a pool: where it goes over the edge, and z the way it falls.
var falls: Array[Transform3D] = []

## Bogs. Null on maps from before there were any.
var swamps: Swamps
## How much of the ground is one, at each ground point.
var mire := PackedFloat32Array()

## Beaches, sea and mountains around the land. Null on maps from before there were any, which just end.
var coast: Coast
## How much of the ground is a beach, at each ground point.
var beach := PackedFloat32Array()

var _random := RandomNumberGenerator.new()
var _players: int
var _half_width := RIVER_HALF_WIDTH
var _row: int
## Distance to the nearest water's edge; negative in water.
var _shore := PackedFloat32Array()
## How much of the hills remains, from 0 to 1.
var _hilliness := PackedFloat32Array()
## The same as [member _shore], only for the sea.
var _sea := PackedFloat32Array()
var _ford_strength := PackedFloat32Array()
## How far in from the foot of a mountain it is.
var _inside := PackedFloat32Array()
## For each mountain: which of the shapes it has that every slice has, and how that is turned.
var _shapes := PackedInt32Array()
var _turns := PackedFloat32Array()


func _init(p_size: int, players: int, map_seed: int, p_isles := false, land := true, edge := true, with_bays := PackedInt32Array(), gloom := false, bogs := false) -> void:
	land_size = p_size
	size = p_size + (Coast.margin_of(p_size) * 2 if edge else 0)
	isles = p_isles
	if isles:
		_half_width = CHANNEL_HALF_WIDTH
	_players = players
	_random.seed = map_seed
	_row = size / Terrain.SPACING + 1
	for grid: PackedFloat32Array in [_shore, _hilliness, _ford_strength, roads, heights, woods, rises, _inside, clay, wet, beach, _sea, mire]:
		grid.resize(_row * _row) # Packed arrays inside a literal are references.
	_shore.fill(1000.0)
	_sea.fill(1000.0)
	_hilliness.fill(1.0)
	woods.fill(1.0)
	# In the middle of the first slice; the others follow from it.
	var first := PI / 4 + _random.randf_range(-0.2, 0.2)
	for i in players:
		var at := Vector2.from_angle(first + _slice() * i) * land_size * 0.36
		starts.append(Vector3(_even(at.x), 0, _even(at.y)))
		flatten(at, START_CLEARING, START_CLEARING + 14.0)
		_clear(at, START_CLEARING, START_CLEARING + 16.0)
	_add_centre_lake(first)
	_add_rivers(first + _slice() / 2)
	for player_id in with_bays:
		_add_bay(player_id)
	if gloom:
		_add_haunts(map_seed) # Before all else that needs room, as they need so much of it.
	_add_lakes()
	if land:
		forms = LandForms.new(self, map_seed)
		forms.place(players)
	if bogs:
		swamps = Swamps.new(self, map_seed)
		swamps.place(players)
	_add_mountains()
	_add_home_resources(first)
	_add_deposits()
	_add_camps()
	_add_tomes()
	_add_digs()
	_add_fields()
	_add_groves()
	_add_delves(map_seed)
	for haunt in haunts:
		_cut_pass(Vector2(haunt.x, haunt.z))
	if edge:
		coast = Coast.new(self, map_seed, players)
		coast.place()
	_grow_woods(map_seed)
	_shape_ground(map_seed)


## Whether nothing of [LandForms] is in the way, nor the vampires.
func _has_room(at: Vector2, margin: float) -> bool:
	return (forms == null or forms.leaves_room(at, margin)) and (swamps == null or swamps.leaves_room(at, margin)) and _distance_to(haunts, at) > HAUNT + margin


## Whether no road or site levelled the ground around there.
func is_untouched(at: Vector2, radius: float) -> bool:
	return _hilliness_around(at, radius * 0.5) > 0.95 and _hilliness_around(at, radius) > 0.95


## A point of the ground is this far from water, or that much inside it.
func add_water(index: int, distance: float) -> void:
	_shore[index] = minf(_shore[index], distance)


## A point of the ground is this far from the sea, or that much inside it, and so far in from the foot of a range around the land.
func add_coast(index: int, distance: float, inside: float) -> void:
	_sea[index] = distance
	_shore[index] = minf(_shore[index], distance)
	_inside[index] = maxf(_inside[index], inside)
	if inside > -4.0:
		woods[index] = 0.0


func _slice() -> float:
	return TAU / _players


## Sites sit on even coordinates, in the middle of a 2x2 building.
func _even(value: float) -> float:
	return roundf(value / 2.0) * 2.0


func _add_centre_lake(angle: float) -> void:
	var radius := maxf(land_size * 0.06, 14.0)
	var wobble := _random.randf_range(0.1, 0.25)
	stamp(Vector2.ZERO, radius * (1.0 + wobble) + BANK, func(i: int, at: Vector2) -> void:
		var edge := radius * (1.0 + wobble * cos((at.angle() - angle) * _players))
		_shore[i] = minf(_shore[i], at.length() - edge))


func _add_rivers(first: float) -> void:
	var bends := [_random.randf_range(0, TAU), _random.randf_range(0, TAU)]
	var amplitude := land_size * 0.03
	var course := PackedVector2Array()
	for step in int(land_size * 0.75 / 8.0):
		var along := step * 8.0
		var bend := sin(along * 0.035 + bends[0]) * 0.6 + sin(along * 0.071 + bends[1]) * 0.4
		course.append(Vector2(along, bend * amplitude * smoothstep(0.0, 60.0, along)))
	for i in _players:
		var angle := first + _slice() * i
		for step in course.size() - 1:
			_add_river_piece(course[step].rotated(angle), course[step + 1].rotated(angle))
		if isles:
			continue
		var before := starts[i]
		var after := starts[(i + 1) % _players]
		for share: float in [0.21, 0.42]:
			var step := int(land_size * share / 8.0)
			_add_ford(course[step].rotated(angle), (course[step + 1] - course[step]).angle() + angle,
					Vector2(before.x, before.z), Vector2(after.x, after.z))


func _add_river_piece(from: Vector2, to: Vector2) -> void:
	_stamp_line(from, to, _half_width + BANK, func(i: int, distance: float) -> void:
		_shore[i] = minf(_shore[i], distance - _half_width))


## With roads leading to it from the players on both sides.
func _add_ford(at: Vector2, direction: float, before: Vector2, after: Vector2) -> void:
	fords.append(Vector3(at.x, 0, at.y))
	stamp(at, RIVER_HALF_WIDTH + 10.0, func(i: int, point: Vector2) -> void:
		_ford_strength[i] = maxf(_ford_strength[i],
				smoothstep(RIVER_HALF_WIDTH + 9.0, RIVER_HALF_WIDTH + 1.0, point.distance_to(at))))
	var across := Vector2.from_angle(direction + PI / 2) * (RIVER_HALF_WIDTH + BANK)
	if (at + across).distance_to(before) > (at - across).distance_to(before):
		across = -across
	_add_road(before, at + across)
	_add_road(at + across, at - across)
	_add_road(at - across, after)


func _add_road(from: Vector2, to: Vector2) -> void:
	_stamp_line(from, to, 14.0, func(i: int, distance: float) -> void:
		roads[i] = maxf(roads[i], smoothstep(3.5, 1.5, distance))
		_hilliness[i] = minf(_hilliness[i], smoothstep(5.0, 14.0, distance)))


## An inlet that winds from the sea to right beside where somebody begins. What comes later finds places around it.
func _add_bay(player_id: int) -> void:
	var home := Vector2(starts[player_id].x, starts[player_id].z)
	var out := home.normalized()
	var bay := home + out * BAY_FROM_HOME
	bays[player_id] = Vector3(bay.x, 0, bay.y)
	var turn := out.angle()
	stamp(bay, BAY_RADIUS * 1.25 + BANK, func(i: int, at: Vector2) -> void:
		var offset := at - bay
		_shore[i] = minf(_shore[i], offset.length() - BAY_RADIUS * (1.0 + 0.16 * cos((offset.angle() - turn) * 2.0 + PI))))
	# As far as the corner of the map, if need be.
	var before := bay
	for step in range(1, int(size / 8.0)):
		var along := step * 8.0
		var at := bay + out * along + out.orthogonal() * sin(along * 0.045) * 9.0
		if not Rect2(-size / 2.0, -size / 2.0, size, size).has_point(before):
			break
		_stamp_line(before, at, INLET_HALF_WIDTH + BANK, func(i: int, distance: float) -> void:
			_shore[i] = minf(_shore[i], distance - INLET_HALF_WIDTH))
		before = at


## The same small lakes in every slice.
func _add_lakes() -> void:
	for n in roundi(land_size * land_size / AREA_PER_LAKE / _players):
		var radius := _random.randf_range(9.0, 18.0)
		var stretch := _random.randf_range(0.1, 0.35)
		var turn := _random.randf_range(0, TAU)
		place_in_slices(1, func(at: Vector2) -> bool:
			return (is_inside(at, radius * 0.5) and shore_at(at) > radius + 12.0 and not is_near_start(at, radius + 42.0)
					and _hilliness_around(at, radius * 1.4 + 4.0) > 0.95),
		func(at: Vector2, angle: float) -> void:
			stamp(at, radius * (1.0 + stretch) + BANK, func(i: int, point: Vector2) -> void:
				var offset := point - at
				var edge := radius * (1.0 + stretch * cos((offset.angle() - angle) * 2.0 + turn))
				_shore[i] = minf(_shore[i], offset.length() - edge)))


## The same in every slice as well. Whatever comes later keeps away from them.
func _add_mountains() -> void:
	var largest := lerpf(26.0, 42.0, clampf((land_size - 256.0) / 768.0, 0.0, 1.0))
	for n in maxi(roundi(land_size * land_size / AREA_PER_MOUNTAIN / _players), 1):
		var radius := _random.randf_range(0.7, 1.0) * largest
		var turns := [_random.randf_range(0, TAU), _random.randf_range(0, TAU)]
		place_in_slices(_players, func(at: Vector2) -> bool:
			return (is_inside(at, 4.0) and shore_at(at) > radius + 13.0 and not is_near_start(at, radius + 42.0)
					and not is_on_mountain(at, radius + 14.0) and _has_room(at, radius + 3.0) and _hilliness_around(at, radius * 0.4) > 0.95
					and _hilliness_around(at, radius * 0.75) > 0.95 and _hilliness_around(at, radius * 1.2) > 0.95),
		func(at: Vector2, angle: float) -> void:
			mountains.append(Vector3(at.x, radius, at.y))
			_shapes.append(n)
			_turns.append(angle)
			stamp(at, radius * 1.3, func(i: int, point: Vector2) -> void:
				var offset := point - at
				var around := offset.angle() - angle
				var foot := radius * (1.0 + 0.16 * sin(around * 3.0 + turns[0]) + 0.1 * sin(around * 5.0 + turns[1]))
				_inside[i] = maxf(_inside[i], foot - offset.length())
				if offset.length() < foot + 3.0:
					woods[i] = 0.0))


func is_on_mountain(at: Vector2, margin: float) -> bool:
	for mountain in mountains:
		if Vector2(mountain.x, mountain.z).distance_to(at) < mountain.y + margin:
			return true
	return false


func _add_home_resources(first: float) -> void:
	for i in _players:
		var angle := first + _slice() * i
		var home := Vector2(starts[i].x, starts[i].z)
		add_deposit(1.0, home + Vector2(2, 13).rotated(angle))
		add_deposit(1.0, home + Vector2(-26, 8).rotated(angle))
		add_deposit(0.8, home + Vector2(-14, -24).rotated(angle))
		_add_grove(home + Vector2(18, -12).rotated(angle), 7.0)
		_add_grove(home + Vector2(20, 22).rotated(angle), 6.0)


func _add_deposits() -> void:
	for n in roundi(land_size * land_size / AREA_PER_SITE / _players) - 3:
		var richness := [1.0, 0.75, 0.5][n % 3] as float
		place_in_slices(_players, func(at: Vector2) -> bool:
			return (is_inside(at, 10.0) and shore_at(at) > 9.0 and not is_near_start(at, 46.0) and not is_on_mountain(at, 12.0) and _has_room(at, 6.0)
					and _distance_to(ore, at) > SITE_SPACING),
		func(at: Vector2, _angle: float) -> void: add_deposit(richness, at))


## A mine, a tavern and a shrine in turns. Further from home they are better guarded.
func _add_camps() -> void:
	# The largest maps have no more of them than the one before, only further apart: everyone in them has to be moved.
	var land := minf(land_size, MOST_CAMPS_FROM)
	for n in maxi(roundi(land * land / AREA_PER_CAMP / _players), 1):
		place_in_slices(_players, func(at: Vector2) -> bool:
			return (is_inside(at, 16.0) and shore_at(at) > 14.0 and not is_near_start(at, 58.0) and not is_on_mountain(at, 17.0) and _has_room(at, 11.0)
					and _road_at(at) == 0.0 and _distance_to(ore, at) > SITE_SPACING
					and _distance_to(camps, at) > CAMP_SPACING),
		func(at: Vector2, _angle: float) -> void:
			_cut_pass(at)
			flatten(at, 10.0, 18.0)
			_clear(at, 11.0, 16.0)
			var level := clampi(int(_distance_to(PackedVector3Array(starts), at) / 58.0), 1, 3)
			camps.append(Vector3(_even(at.x), level, _even(at.y)))
			camp_kinds.append(n % CAMP_KINDS))


## In out-of-the-way places. Everyone finds the same spells, in the same order.
func _add_tomes() -> void:
	for n in maxi(roundi(land_size * land_size / AREA_PER_TOME / _players), 1):
		place_in_slices(_players, func(at: Vector2) -> bool:
			return (is_inside(at, 12.0) and shore_at(at) > 9.0 and not is_near_start(at, 48.0) and not is_on_mountain(at, 9.0) and _has_room(at, 6.0)
					and _road_at(at) == 0.0 and _distance_to(ore, at) > 14.0
					and _distance_to(camps, at) > 26.0 and _distance_to(tomes, at) > 40.0),
		func(at: Vector2, _angle: float) -> void:
			_cut_pass(at)
			flatten(at, 5.0, 12.0)
			_clear(at, 4.0, 7.0)
			var level := clampi(int(_distance_to(PackedVector3Array(starts), at) / 58.0) + 1, 1, 3)
			tomes.append(Vector3(at.x, level, at.y))
			tome_kinds.append(n))


## Barrows, ruins and standing stones, with room for a camp next to them. Never close to anyone's home.
func _add_digs() -> void:
	var kinds := DigSite.Kind.size() - 1
	var first := _random.randi_range(0, kinds - 1)
	for n in maxi(roundi(land_size * land_size / AREA_PER_DIG / _players), 1):
		place_in_slices(_players, func(at: Vector2) -> bool:
			return (is_inside(at, 18.0) and shore_at(at) > 15.0 and not is_near_start(at, 56.0) and not is_on_mountain(at, 17.0) and _has_room(at, 11.0)
					and _road_at(at) == 0.0 and _distance_to(ore, at) > SITE_SPACING
					and _distance_to(camps, at) > 32.0 and _distance_to(tomes, at) > 20.0 and _distance_to(digs, at) > CAMP_SPACING),
		func(at: Vector2, _angle: float) -> void:
			_cut_pass(at)
			flatten(at, 12.0, 20.0)
			_clear(at, 11.0, 16.0)
			digs.append(Vector3(_even(at.x), 0, _even(at.y)))
			dig_kinds.append((first + n) % kinds))


## Meadows between the woods, with room for a village or a battle.
func _add_fields() -> void:
	for n in maxi(roundi(land_size * land_size / AREA_PER_FIELD / _players), 1):
		var radius := _random.randf_range(15.0, 24.0)
		place_in_slices(1, func(at: Vector2) -> bool:
			return (is_inside(at, radius) and shore_at(at) > radius * 0.6 and not is_near_start(at, 50.0) and not is_on_mountain(at, radius + 4.0) and _has_room(at, radius)
					and _distance_to(fields, at) > radius * 2.0 + 20.0),
		func(at: Vector2, _angle: float) -> void:
			fields.append(Vector3(at.x, radius, at.y))
			flatten(at, radius * 0.7, radius + 12.0)
			_clear(at, radius * 0.85, radius))


## The same in every slice, so that nobody has more cover. The rivers hide where those meet.
func _grow_woods(map_seed: int) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = map_seed + 1
	noise.frequency = 0.016
	var turns: Array[float] = []
	for start in starts:
		turns.append(Vector2(start.x, start.z).angle())
	for iz in _row:
		for ix in _row:
			var i := iz * _row + ix
			if woods[i] <= 0.0 or _shore[i] < 3.0 or roads[i] > 0.0:
				woods[i] = 0.0
				continue
			var at := Vector2(ix, iz) * Terrain.SPACING - Vector2.ONE * size / 2.0
			var slice := posmod(roundi((at.angle() - turns[0]) / _slice()), _players)
			at = at.rotated(-_slice() * slice)
			woods[i] *= smoothstep(WOODS_ABOVE, WOODS_ABOVE + 0.12, noise.get_noise_2d(at.x, at.y))


## Doors at the foot of some mountains, on the same side of it in every slice. Has dice of its own, so that everything
## else stays where it was.
func _add_delves(map_seed: int) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([map_seed, "delves"])
	var first := dice.randi() % 2
	var count := 0
	for shape in (Array(_shapes).max() + 1 if _shapes else 0):
		if count >= 2 and dice.randf() > DELVE_CHANCE:
			continue
		for attempt in 40:
			var turn := dice.randf() * TAU
			var found: Array[Array] = []
			for i in mountains.size():
				if _shapes[i] == shape:
					var spot := _foot_of(i, Vector2.from_angle(_turns[i] + turn))
					if spot:
						found.append(spot)
			if found.size() < Array(_shapes).count(shape):
				continue
			for spot in found:
				_add_delve(spot[0], spot[1], (first + count) % 2)
			count += 1
			break


## Where a mountain begins on that side and which way that is, if a door would fit there. Otherwise empty.
func _foot_of(mountain: int, way: Vector2) -> Array:
	var middle := Vector2(mountains[mountain].x, mountains[mountain].z)
	var far := mountains[mountain].y * 1.35
	while far > 4.0 and _inside_at(middle + way * far) <= 0.0:
		far -= 0.5
	var at := middle + way * (far + DOORSTEP)
	var before := at + way * 12.0
	for each: PackedVector3Array in [camps, tomes, digs, ore, groves]:
		if _distance_to(each, before) < 15.0:
			return []
	if (not is_inside(before, 8.0) or shore_at(at) < 12.0 or shore_at(before) < 9.0 or is_near_start(at, 50.0) or _hilliness[_index_of(at - way * 7.0)] < 0.9
			or _inside_at(at - way * 7.0) < 3.0 or _inside_at(at + way * 5.0) > 0.0 or _inside_at(before) > 0.0 or not _has_room(before, 8.0)):
		return []
	return [at, way]


func _add_delve(at: Vector2, way: Vector2, what: int) -> void:
	var before := at + way * 12.0
	_cut_pass(before)
	_stamp_line(at + way * 2.0, before, 9.0, func(i: int, distance: float) -> void:
		if _inside[i] <= 0.0:
			_hilliness[i] = minf(_hilliness[i], smoothstep(4.0, 9.0, distance)))
	_clear(at, 6.0, 9.0)
	_clear(before, 3.0, 6.0)
	var level := clampi(int(_distance_to(PackedVector3Array(starts), at) / 70.0), 1, 3)
	delves.append(Vector3(at.x, level, at.y))
	delve_kinds.append(what)
	delve_turns.append(atan2(-way.x, -way.y))


## As far from everybody as there is room. Has dice of its own as well.
func _add_haunts(map_seed: int) -> void:
	if land_size < HAUNTED_FROM:
		return
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([map_seed, "haunts"])
	for n in 2 if land_size >= TWICE_FROM else 1:
		var best := Vector2.INF
		var furthest := 0.0
		for attempt in 900:
			var at := Vector2(dice.randf_range(-0.5, 0.5), dice.randf_range(-0.5, 0.5)) * (land_size - HAUNT * 2.0)
			# Not at the end of the world either, if it is a large one.
			var far := minf(minf(_distance_to(PackedVector3Array(starts), at), _distance_to(haunts, at)), 260.0) + dice.randf() * 25.0
			if far > furthest and is_near_start(at, HAUNT_FROM_START) == false and _suits_haunt(at):
				furthest = far
				best = at
		if best == Vector2.INF:
			return
		var to := Vector2.ZERO - best
		for start in starts:
			if Vector2(start.x, start.z).distance_to(best) < to.length():
				to = Vector2(start.x, start.z) - best
		flatten(best, HAUNT, HAUNT + 16.0)
		_clear(best, HAUNT * 0.8, HAUNT + 6.0)
		haunts.append(Vector3(best.x, clampi(int(_distance_to(PackedVector3Array(starts), best) / 100.0), 1, 3), best.y))
		haunt_turns.append(roundf(atan2(-to.x, -to.y) / (PI / 2.0)) * PI / 2.0)


func _suits_haunt(at: Vector2) -> bool:
	return is_inside(at, HAUNT + 6.0) and shore_at(at) > HAUNT + 4.0


func _inside_at(at: Vector2) -> float:
	return _inside[_index_of(at)]


func _clear(at: Vector2, inner: float, outer: float) -> void:
	stamp(at, outer, func(i: int, point: Vector2) -> void:
		woods[i] = minf(woods[i], smoothstep(inner, outer, point.distance_to(at))))


func _add_groves() -> void:
	for n in roundi(land_size * land_size / AREA_PER_GROVE / _players):
		var radius := _random.randf_range(5.0, 9.0)
		place_in_slices(_players, func(at: Vector2) -> bool:
			return (is_inside(at, radius) and shore_at(at) > radius * 0.5 and not is_near_start(at, 30.0) and not is_on_mountain(at, radius + 7.0) and _has_room(at, radius + 1.0)
					and _road_at(at) == 0.0 and _distance_to(groves, at) > radius + 8.0
					and _distance_to(ore, at) > radius + 3.0 and _distance_to(camps, at) > radius + 11.0
					and _distance_to(tomes, at) > radius + 3.0 and _distance_to(digs, at) > radius + 13.0),
		func(at: Vector2, _angle: float) -> void: _add_grove(at, radius))


## Looks for a spot in the first slice that suits, then uses it in all of them. Where the
## map's corners get in the way, at least [param needed] of the copies must fit.
func place_in_slices(needed: int, suits: Callable, place: Callable, dice := _random, attempts := 120) -> void:
	for attempt in attempts:
		var spot := Vector2(dice.randf_range(-0.7, 0.7), dice.randf_range(-0.7, 0.7)) * land_size
		var fitting := range(_players).filter(func(i: int) -> bool: return suits.call(spot.rotated(_slice() * i)))
		if fitting.size() < needed and not (_players == 3 or _players > 4) or fitting.is_empty():
			continue
		for i: int in fitting:
			place.call(spot.rotated(_slice() * i), spot.angle() + _slice() * i)
		return


func add_deposit(richness: float, at: Vector2) -> void:
	_cut_pass(at)
	ore.append(Vector3(_even(at.x), richness, _even(at.y)))
	flatten(at, 6.0, 14.0)
	_clear(at, 9.0, 15.0)


## Opens a way through the hills to the nearest place that already has one, so that no
## site is ever shut in by cliffs.
func _cut_pass(at: Vector2) -> void:
	# By distance, with the place in the list.
	var places := PackedVector2Array()
	var all := PackedVector3Array(starts) + ore
	for i in all.size():
		places.append(Vector2(Vector2(all[i].x, all[i].z).distance_squared_to(at), i))
	places.sort()
	# Around the mountains rather than through them, if there is a way.
	for around: bool in [true, false]:
		for n in mini(NEIGHBOURS if around else places.size(), places.size()):
			var place := all[int(places[n].y)]
			var goal := Vector2(place.x, place.z)
			if _is_dry(at, goal) and (not around or _is_open_way(at, goal)):
				_stamp_line(at, goal, 10.0, func(i: int, distance: float) -> void:
					_hilliness[i] = minf(_hilliness[i], smoothstep(3.0, 10.0, distance)))
				return


func _is_open_way(from: Vector2, to: Vector2) -> bool:
	for i in 25:
		if is_on_mountain(from.lerp(to, i / 24.0), 8.0):
			return false
	return true


func _is_dry(from: Vector2, to: Vector2) -> bool:
	for i in 17:
		if shore_at(from.lerp(to, i / 16.0)) < 4.0:
			return false
	return true


func _add_grove(at: Vector2, radius: float) -> void:
	groves.append(Vector3(at.x, radius, at.y))
	flatten(at, radius * 0.8, radius + 9.0)


func _shape_ground(map_seed: int) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = map_seed
	noise.frequency = 0.018
	for iz in _row:
		for ix in _row:
			var i := iz * _row + ix
			var x := ix * Terrain.SPACING - size / 2.0
			var z := iz * Terrain.SPACING - size / 2.0
			var shore := _shore[i]
			if shore > 0.0:
				var hill := smoothstep(0.1, 0.4, noise.get_noise_2d(x, z)) * HILL_HEIGHT * _hilliness[i]
				var bumps := noise.get_noise_2d(x * 4.0, z * 4.0) * 0.35
				heights[i] = (hill + bumps) * smoothstep(0.0, BANK, shore)
			else:
				var bed := -RIVER_DEPTH * smoothstep(0.0, 5.0, -shore)
				heights[i] = lerpf(bed, maxf(bed, FORD_LEVEL), _ford_strength[i])
			if _sea[i] < Coast.BEACH:
				# A beach slopes down slowly, and then the sea gets deep.
				beach[i] = smoothstep(Coast.BEACH, Coast.BEACH * 0.6, _sea[i])
				if _sea[i] > 0.0 and _shore[i] < _sea[i] and _shore[i] < BANK:
					beach[i] *= smoothstep(0.0, BANK, _shore[i]) # Where a river gets there, its bed stays open.
				elif _sea[i] > 0.0:
					heights[i] = lerpf(Terrain.WATER_LEVEL + 0.02 + _sea[i] * 0.06, heights[i], smoothstep(Coast.BEACH * 0.4, Coast.BEACH, _sea[i]))
				else:
					heights[i] = minf(heights[i], Terrain.WATER_LEVEL - (Coast.SEA_DEPTH + Terrain.WATER_LEVEL) * smoothstep(0.0, 26.0, -_sea[i]) + _sea[i] * 0.08)
	if forms:
		forms.shape(func(point: Vector2) -> float: return noise.get_noise_2d(point.x * 4.0, point.y * 4.0) * 0.35)
	if swamps:
		swamps.shape(map_seed)
	_raise_mountains(map_seed)


func _raise_mountains(map_seed: int) -> void:
	var ridges := FastNoiseLite.new()
	ridges.seed = map_seed + 2
	ridges.frequency = 0.022
	ridges.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	ridges.fractal_octaves = 4
	# The same mountains with and without a coast.
	var around := (size - land_size) / 2.0
	for i in _inside.size():
		if _inside[i] <= 0.0 or _shore[i] <= 0.0:
			continue
		var ridge := ridges.get_noise_2d(i % _row * Terrain.SPACING - around, i / _row * Terrain.SPACING - around) * 0.5 + 0.5
		# Passes and shores stay open.
		var height := _inside[i] * MOUNTAIN_SLOPE * lerpf(0.55, 1.35, ridge) * _hilliness[i] * smoothstep(0.0, BANK, _shore[i])
		heights[i] += height * REAL_SHARE
		rises[i] = height * (1.0 - REAL_SHARE)


func flatten(at: Vector2, inner: float, outer: float) -> void:
	stamp(at, outer, func(i: int, point: Vector2) -> void:
		_hilliness[i] = minf(_hilliness[i], smoothstep(inner, outer, point.distance_to(at))))


## Calls [param change] with the index and position of every ground point near [param center].
func stamp(center: Vector2, radius: float, change: Callable) -> void:
	var points := _points_in(Rect2(center, Vector2.ZERO).grow(radius))
	for iz in range(points.position.y, points.end.y):
		for ix in range(points.position.x, points.end.x):
			change.call(iz * _row + ix, Vector2(ix, iz) * Terrain.SPACING - Vector2.ONE * size / 2.0)


## Like [method stamp] along a line, passing the distance to it.
func _stamp_line(from: Vector2, to: Vector2, radius: float, change: Callable) -> void:
	# In short pieces, as a long diagonal line would have a huge box around it.
	var pieces := maxi(ceili(from.distance_to(to) / 24.0), 1)
	for n in pieces:
		var a := from.lerp(to, float(n) / pieces)
		var b := from.lerp(to, float(n + 1) / pieces)
		var points := _points_in(Rect2(a, Vector2.ZERO).expand(b).grow(radius))
		for iz in range(points.position.y, points.end.y):
			for ix in range(points.position.x, points.end.x):
				var at := Vector2(ix, iz) * Terrain.SPACING - Vector2.ONE * size / 2.0
				var distance := at.distance_to(Geometry2D.get_closest_point_to_segment(at, a, b))
				if distance < radius:
					change.call(iz * _row + ix, distance)


func _points_in(area: Rect2) -> Rect2i:
	var offset := Vector2.ONE * size / 2.0
	var from := Vector2i(((area.position + offset) / Terrain.SPACING).floor())
	var to := Vector2i(((area.end + offset) / Terrain.SPACING).ceil())
	return Rect2i(from, to - from + Vector2i.ONE).intersection(Rect2i(0, 0, _row, _row))


func _index_of(at: Vector2) -> int:
	var cell := Vector2i(((at + Vector2.ONE * size / 2.0) / Terrain.SPACING).round()).clampi(0, _row - 1)
	return cell.y * _row + cell.x


func shore_at(at: Vector2) -> float:
	return _shore[_index_of(at)]


func _road_at(at: Vector2) -> float:
	return roads[_index_of(at)]


## The lowest of a ring of samples: 1 if nothing nearby needs flat ground.
func _hilliness_around(at: Vector2, radius: float) -> float:
	var lowest := _hilliness[_index_of(at)]
	for i in 12:
		lowest = minf(lowest, _hilliness[_index_of(at + Vector2.from_angle(TAU * i / 12) * radius)])
	return lowest


func is_inside(at: Vector2, margin: float) -> bool:
	return absf(at.x) < land_size / 2.0 - margin and absf(at.y) < land_size / 2.0 - margin


func is_near_start(at: Vector2, radius: float) -> bool:
	return starts.any(func(s: Vector3) -> bool: return Vector2(s.x, s.z).distance_to(at) < radius)


func _distance_to(places: PackedVector3Array, at: Vector2) -> float:
	var nearest := INF
	for place in places:
		nearest = minf(nearest, Vector2(place.x, place.z).distance_to(at))
	return nearest
