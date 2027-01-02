class_name Interior
extends Node3D
## A room inside a building: the great hall of a keep, or the taproom of a tavern. It lies far outside of the map, where
## nothing else is, so that people walk, fight and see in it the way they do anywhere. The middle of the floor is at
## the origin and the door at the end towards z. See [InteriorSystem], and tools/build_models.gd for the models.

const HALL := &"great_hall"
const INN := &"inn"
const LIBRARY := &"library"
## Where bouts are fought, in the proving grounds; see [Bouts].
const RING := &"proving_hall"
const LOOK_INTERVAL := 0.4
## How far down somebody at a table sits.
const SEATED := 0.3
## How close one has to be to do something there.
const REACH := 2.1

## In the corner behind the high seat.
const CHEST_AT := Vector3(2.4, 0, -9.3)

const WARM := Color("ffa65a")
const CANDLE := Color("ffc98a")

## Everything is in metres. Floors are measured from the middle; where one can't walk is [x, z, width, depth].
## How high one can look from, and how thick the walls are.
const CEILINGS: Dictionary[StringName, float] = {HALL: 4.8, INN: 2.6, LIBRARY: 4.5, RING: 5.0}
const WALL := 0.35
const SIZES: Dictionary[StringName, Vector2] = {HALL: Vector2(12.96, 20.16), INN: Vector2(11.52, 10.08), LIBRARY: Vector2(11.52, 14.4), RING: Vector2(17.28, 20.16)}
const BLOCKED: Dictionary[StringName, Array] = {
	HALL: [
		[4.18, -6.48, 0.7, 0.7], [4.18, -2.16, 0.7, 0.7], [4.18, 2.16, 0.7, 0.7], [4.18, 6.48, 0.7, 0.7],
		[-4.18, -6.48, 0.7, 0.7], [-4.18, -2.16, 0.7, 0.7], [-4.18, 2.16, 0.7, 0.7], [-4.18, 6.48, 0.7, 0.7],
		[0, -1.3, 1.75, 3.8], [2.52, 5.04, 1.85, 5.4], [-2.52, 5.04, 1.85, 5.4], [0, -9.2, 1.7, 1.5],
		[3.3, -7.35, 0.5, 0.5], [-3.3, -7.35, 0.5, 0.5], [5.95, 8.9, 0.8, 1.6], [-5.95, 8.9, 0.8, 1.6],
		[6.05, -7.9, 0.7, 1.1], [-6.05, -7.9, 0.7, 1.1],
	],
	INN: [
		[-2.6, -3.9, 5.8, 2.5], [-1.87, -1.22, 0.3, 0.3], [2.0, -1.22, 0.3, 0.3], [5.3, -2.45, 1.1, 2.4],
		[-3.3, 1.15, 1.9, 2.5], [3.17, 1.73, 1.9, 2.5], [-4.54, 3.8, 1.1, 1.1], [5.1, 3.6, 1.2, 2.8],
	],
	LIBRARY: [
		# Books along the walls, a ladder on either side, tables with their stools, the lectern, a globe and a tub of scrolls.
		[5.55, 0, 0.5, 14.4], [-5.55, 0, 0.5, 14.4], [3.6, -6.95, 4.0, 0.55], [-3.6, -6.95, 4.0, 0.55],
		[2.55, 3.3, 2.1, 2.3], [-2.55, 3.3, 2.1, 2.3], [2.55, -1.1, 2.1, 2.3], [-2.55, -1.1, 2.1, 2.3],
		[0, -5.5, 2.3, 1.2], [-4.4, 6.2, 0.9, 0.9], [4.45, 6.25, 0.6, 0.6], [4.95, -0.9, 0.7, 0.6], [-4.95, 0.8, 0.7, 0.6],
	],
	RING: [
		# The steps on three sides, the rail in front with a gap in the middle, benches, and the master-at-arms.
		[7.25, -2.0, 3.3, 11.8], [-7.25, -2.0, 3.3, 11.8], [0, -9.05, 17.3, 2.8], [3.55, 3.75, 4.6, 0.4], [-3.55, 3.75, 4.6, 0.4],
		[7.6, 6.3, 0.7, 2.8], [-7.6, 6.3, 0.7, 2.8], [2.7, 5.3, 0.7, 0.7],
	],
}
## Around the middle of the ring, this far to each side, is sand.
const SAND := 5.75
const SAND_AT := Vector3(0, 0, -2.0)
const MASTER_AT := Vector3(2.7, 0, 5.3)
## Props from art/blender/props.py: [what, where, turned about y, and where one can't walk as [width, depth] or empty].
## They face +z unturned; wall pieces have their backs to the wall.
const FURNISHINGS: Dictionary[StringName, Array] = {
	HALL: [
		[&"fireplace", Vector3(4.15, 0, 10.08), PI, [2.3, 1.3]], [&"fireplace", Vector3(-4.15, 0, 10.08), PI, [2.3, 1.3]],
		[&"armour_stand", Vector3(5.85, 0, -4.32), -PI / 2, [0.6, 0.6]], [&"armour_stand", Vector3(-5.85, 0, -4.32), PI / 2, [0.6, 0.6]],
		[&"armour_stand", Vector3(5.85, 0, 4.32), -PI / 2, [0.6, 0.6]], [&"armour_stand", Vector3(-5.85, 0, 4.32), PI / 2, [0.6, 0.6]],
		[&"sword_rack", Vector3(6.2, 0, 7.4), -PI / 2, [0.45, 1.4]], [&"sword_rack", Vector3(-6.2, 0, 7.4), PI / 2, [0.45, 1.4]],
		[&"chandelier", Vector3(2.52, 3.74, 6.48), 0.0, []], [&"chandelier", Vector3(-2.52, 3.74, 6.48), 0.0, []],
		# Where the lord plans a war, and fires either side of the high seat.
		[&"war_table", Vector3(-2.7, 0, -3.3), PI / 2, [1.4, 2.35]],
		[&"brazier", Vector3(1.5, 0, -8.6), 0.0, [0.6, 0.6]], [&"brazier", Vector3(-1.5, 0, -8.6), 0.0, [0.6, 0.6]],
	],
	INN: [
		[&"fireplace", Vector3(5.76, 0, -2.45), -PI / 2, [1.3, 2.3]],
		[&"keg_rack", Vector3(-5.5, 0, -0.37), PI / 2, [0.6, 1.65]],
		[&"shelf", Vector3(1.2, 0, -5.04), 0.0, [1.3, 0.4]],
		[&"chandelier", Vector3(0.1, 2.66, 0.2), 0.0, []],
		[&"hanging_goods", Vector3(-3.0, 2.66, -3.0), 0.0, []],
		[&"weapon_wall", Vector3(-4.3, -0.4, 5.04), PI, []],
		# What stands along the counter, more to hang from the beams, a stew by the hearth and wood for it.
		[&"bar_goods", Vector3(-2.45, 0.842, -3.02), 0.0, []],
		[&"hanging_goods", Vector3(-1.1, 2.66, -2.9), 0.2, []],
		[&"cauldron", Vector3(5.2, 0, -0.75), 0.0, [0.8, 0.8]],
		[&"firewood", Vector3(4.7, 0, -4.7), 0.0, [1.9, 0.5]],
		# A round table with stools under the candles, in the middle of the room.
		[&"round_table", Vector3(0.9, 0, 0.1), 0.0, [1.9, 1.9]],
	],
	LIBRARY: [
		[&"chandelier", Vector3(0, 4.6, 1.1), 0.0, []], [&"chandelier", Vector3(0, 4.6, -3.0), 0.4, []],
		[&"chair", Vector3(4.6, 0, 4.9), -PI / 2, [0.5, 0.5]], [&"candle_stand", Vector3(4.75, 0, 4.1), 0.0, [0.4, 0.4]],
		[&"chest", Vector3(-4.8, 0, -5.9), 0.8, [0.9, 0.9]],
	],
	RING: [
		[&"chandelier", Vector3(0, 4.3, -2.0), 0.0, []], [&"brazier", Vector3(6.3, 0, 4.7), 0.0, [0.7, 0.7]], [&"brazier", Vector3(-6.3, 0, 4.7), 0.0, [0.7, 0.7]],
		[&"weapon_rack", Vector3(4.6, 0, 9.4), PI, [1.6, 0.8]], [&"weapon_rack", Vector3(-4.6, 0, 9.4), PI, [1.6, 0.8]],
		[&"training_dummy", Vector3(-5.2, 0, 6.6), 0.6, [0.7, 0.7]], [&"training_dummy", Vector3(-3.4, 0, 7.4), -0.3, [0.7, 0.7]],
		[&"armour_stand", Vector3(6.6, 0, 9.3), PI, [0.6, 0.6]], [&"armour_stand", Vector3(-6.6, 0, 9.3), PI, [0.6, 0.6]],
		[&"stool", Vector3(4.0, 0, 5.5), 0.0, [0.4, 0.4]],
	],
}
## What may go on a wall or the floor of each room, the likelier ones more than once.
const WALL_HALL: Array[StringName] = [&"tapestry", &"tapestry", &"tapestry", &"wall_shield", &"wall_shield", &"antlers", &"sconce"]
const WALL_INN: Array[StringName] = [&"wall_shelf", &"wall_shelf", &"antlers", &"sconce", &"sconce", &"wall_shield"]
const FLOOR_HALL: Array[StringName] = [&"chest", &"candle_stand", &"candle_stand", &"basket", &"stool"]
const FLOOR_INN: Array[StringName] = [&"stool", &"basket", &"sacks", &"chest"]
## Places on the walls and floors that a hall or inn may or may not fill, so that no two look the same:
## [where, turned about y, how likely it is filled, what may go there]. Wall pieces have their backs to the wall.
## Which piece, and whether, follows from the building, so a room looks the same each time one goes in.
const DECOR: Dictionary[StringName, Array] = {
	HALL: [
		# Behind the lord's seat, and along the long walls.
		[Vector3(-2.6, 0, -10.0), 0.0, 0.9, [&"tapestry"]], [Vector3(2.6, 0, -10.0), 0.0, 0.9, [&"tapestry"]],
		[Vector3(-4.9, 0, -10.0), 0.0, 0.6, [&"tapestry", &"wall_shield", &"antlers"]],
		[Vector3(4.9, 0, -10.0), 0.0, 0.6, [&"tapestry", &"wall_shield", &"antlers"]],
		[Vector3(6.4, 0, -8.4), -PI / 2, 0.7, WALL_HALL], [Vector3(-6.4, 0, -8.4), PI / 2, 0.7, WALL_HALL],
		[Vector3(6.4, 0, -6.0), -PI / 2, 0.7, WALL_HALL], [Vector3(-6.4, 0, -6.0), PI / 2, 0.7, WALL_HALL],
		[Vector3(6.4, 0, -1.0), -PI / 2, 0.7, WALL_HALL], [Vector3(-6.4, 0, -1.0), PI / 2, 0.7, WALL_HALL],
		[Vector3(6.4, 0, 1.4), -PI / 2, 0.7, WALL_HALL], [Vector3(-6.4, 0, 1.4), PI / 2, 0.7, WALL_HALL],
		[Vector3(6.4, 0, 5.9), -PI / 2, 0.6, WALL_HALL], [Vector3(-6.4, 0, 5.9), PI / 2, 0.6, WALL_HALL],
		# A rug before the lord, and things in the corners and between the pillars and the walls.
		[Vector3(0, 0, -5.3), 0.0, 0.7, [&"rug"]],
		[Vector3(5.5, 0, -9.35), PI, 0.7, FLOOR_HALL], [Vector3(-5.5, 0, -9.35), PI, 0.7, FLOOR_HALL],
		[Vector3(5.45, 0, -0.9), -PI / 2, 0.5, FLOOR_HALL], [Vector3(-5.45, 0, -0.9), PI / 2, 0.5, FLOOR_HALL],
		[Vector3(5.45, 0, 1.5), -PI / 2, 0.5, FLOOR_HALL], [Vector3(-5.45, 0, 1.5), PI / 2, 0.5, FLOOR_HALL],
	],
	INN: [
		[Vector3(-5.7, 0, 2.1), PI / 2, 0.7, WALL_INN], [Vector3(-5.7, 0, -3.9), PI / 2, 0.8, [&"wall_shelf", &"sconce"]],
		[Vector3(5.7, 0, 0.5), -PI / 2, 0.7, WALL_INN], [Vector3(3.6, 0, -4.98), 0.0, 0.7, WALL_INN],
		[Vector3(-2.2, 0, 4.98), PI, 0.6, WALL_INN], [Vector3(2.4, 0, 4.98), PI, 0.6, WALL_INN],
		[Vector3(-5.15, 0, 2.2), PI / 2, 0.6, FLOOR_INN],
		[Vector3(2.9, 0, -4.5), 0.0, 0.5, FLOOR_INN],
		[Vector3(0.2, 0, 1.2), PI / 2, 0.5, [&"rug"]], [Vector3(0.0, 0, 3.3), 0.4, 0.5, [&"straw"]],
	],
	LIBRARY: [],
	RING: [],
}
## Where trophies hang in a hall, the best places first. They are places from [constant DECOR].
const TROPHY_WALLS: Array[Vector3] = [
	Vector3(-2.6, 0, -10.0), Vector3(2.6, 0, -10.0), Vector3(-4.9, 0, -10.0), Vector3(4.9, 0, -10.0), Vector3(6.4, 0, -6.0), Vector3(-6.4, 0, -6.0),
	Vector3(6.4, 0, -1.0), Vector3(-6.4, 0, -1.0), Vector3(6.4, 0, 1.4), Vector3(-6.4, 0, 1.4), Vector3(6.4, 0, 5.9), Vector3(-6.4, 0, 5.9),
	Vector3(6.4, 0, -8.4), Vector3(-6.4, 0, -8.4),
]
## Where loose things are in the way, as [width, depth]; anything not here is walked over or hangs on a wall.
const UNDERFOOT: Dictionary[StringName, Array] = {
	&"chest": [0.85, 0.55], &"candle_stand": [0.45, 0.45], &"basket": [0.5, 0.5], &"stool": [0.4, 0.4], &"sacks": [0.9, 0.8],
}
const LIGHTS: Dictionary[StringName, Array] = {
	HALL: [
		[Vector3(0, 1.7, -1.3), WARM, 3.2, 12.0], [Vector3(3.3, 2.4, 4.3), CANDLE, 1.7, 8.0], [Vector3(-3.3, 2.4, 4.3), CANDLE, 1.7, 8.0],
		[Vector3(3.2, 1.9, -7.0), WARM, 1.8, 7.5], [Vector3(-3.2, 1.9, -7.0), WARM, 1.8, 7.5], [Vector3(0, 3.6, 8.2), CANDLE, 1.1, 7.0],
		[Vector3(4.15, 0.8, 8.9), WARM, 1.6, 6.5], [Vector3(-4.15, 0.8, 8.9), WARM, 1.6, 6.5],
		[Vector3(1.5, 1.6, -8.6), WARM, 1.2, 5.5], [Vector3(-1.5, 1.6, -8.6), WARM, 1.2, 5.5],
	],
	INN: [
		[Vector3(4.3, 1.0, -2.4), WARM, 2.8, 8.5], [Vector3(-3.3, 1.35, 1.15), CANDLE, 1.3, 5.5], [Vector3(3.17, 1.35, 1.73), CANDLE, 1.3, 5.5],
		[Vector3(-0.8, 1.6, -2.7), CANDLE, 1.6, 6.5], [Vector3(0.4, 1.9, 3.4), CANDLE, 0.8, 5.5],
		[Vector3(5.2, 0.5, -0.75), WARM, 0.6, 3.0],
	],
	LIBRARY: [
		[Vector3(0, 3.4, 1.1), CANDLE, 2.2, 8.5], [Vector3(0, 3.4, -3.0), CANDLE, 1.9, 8.0], [Vector3(0, 2.2, -5.6), WARM, 1.9, 6.5],
		[Vector3(2.85, 1.3, 3.1), CANDLE, 1.0, 4.5], [Vector3(-2.25, 1.3, 3.1), CANDLE, 1.0, 4.5],
		[Vector3(2.85, 1.3, -1.3), CANDLE, 1.0, 4.5], [Vector3(-2.25, 1.3, -1.3), CANDLE, 1.0, 4.5], [Vector3(4.6, 1.7, 4.1), CANDLE, 0.8, 4.0],
	],
	RING: [
		[Vector3(0, 4.0, -2.0), CANDLE, 4.6, 13.0], [Vector3(6.3, 1.7, 4.7), WARM, 2.0, 8.0], [Vector3(-6.3, 1.7, 4.7), WARM, 2.0, 8.0],
		[Vector3(5.5, 3.4, -7.0), CANDLE, 1.6, 8.0], [Vector3(-5.5, 3.4, -7.0), CANDLE, 1.6, 8.0], [Vector3(0, 3.2, 7.6), CANDLE, 1.3, 7.5],
	],
}

var kind: StringName
var building_id := 0
var slot := 0
## Seconds without anybody in there who is led in person.
var alone := 0.0
## Seconds that somebody has been in there.
var visited := 0.0
## Units on their way in, with who leads them first.
var arriving: Array[PackedInt32Array] = []

var _game: Match
var _look_in := 0.0
var _seen := ""
var _figures: Node3D
var _lights: Array[OmniLight3D] = []
var _feast: MeshInstance3D
var _chest: MeshInstance3D
var _decor: Array = []
var _trophies: Array[MeshInstance3D] = []
## Those who have yielded, and watch from the rail now.
var _aside: Node3D


func setup(game: Match, building: Building, in_slot: int) -> void:
	_game = game
	kind = game.interiors.kind_of(building)
	building_id = building.entity_id
	slot = in_slot
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var walls := MeshInstance3D.new()
	walls.mesh = load("res://art/models/interiors/%s.res" % kind)
	add_child(walls)
	for each: Array in FURNISHINGS[kind] + decor():
		var thing := MeshInstance3D.new()
		thing.mesh = load("res://art/models/props/%s.res" % each[0])
		thing.position = each[1]
		thing.rotation.y = each[2]
		add_child(thing)
	for each: Array in LIGHTS[kind]:
		var light := OmniLight3D.new()
		light.position = each[0]
		light.light_color = each[1]
		light.light_energy = each[2]
		light.omni_range = each[3]
		light.omni_attenuation = 0.9
		light.light_specular = 0.2
		add_child(light)
		_lights.append(light)
	if kind == HALL:
		_feast = MeshInstance3D.new()
		_feast.mesh = load("res://art/models/interiors/feast.res")
		add_child(_feast)
		_chest = MeshInstance3D.new()
		_chest.position = CHEST_AT
		_chest.rotation.y = PI
		add_child(_chest)
	if kind == HALL:
		_hang_trophies(building)
	_dress(building)


func building() -> Building:
	return _game.entities.get_building(building_id)


## One of each kind, the finest behind the lord's seat. Banners have the colours of those who lost them.
func _hang_trophies(home: Building) -> void:
	var won := _game.trophies.of_player(home.owner_id)
	for i in mini(won.size(), TROPHY_WALLS.size()):
		var thing := MeshInstance3D.new()
		thing.mesh = load("res://art/models/props/trophy_%s.res" % won[i].kind)
		thing.position = TROPHY_WALLS[i]
		thing.rotation.y = 0.0 if thing.position.z < -9.0 else -PI / 2 * signf(thing.position.x)
		thing.material_override = _game.get_player_material(won[i].of if won[i].of >= 0 else home.owner_id)
		add_child(thing)
		_trophies.append(thing)


## Whether what it belongs to is still there.
func is_there() -> bool:
	return building() != null


## Where one stands after going outside.
func way_out() -> Vector3:
	return _game.interiors.door_of(building())


func size() -> Vector2:
	return SIZES[kind]


## Where one can't walk.
func blocked() -> Array:
	var all := BLOCKED[kind].duplicate()
	for each: Array in FURNISHINGS[kind] + decor():
		var foot: Array = each[3]
		if not foot.is_empty():
			# From the wall into the room, to where the middle of what is in the way is.
			var middle: Vector3 = each[1] + Basis(Vector3.UP, each[2]) * Vector3(0, 0, _depth(each[0]) / 2.0)
			all.append([middle.x, middle.z, foot[0], foot[1]])
	return all


## What fills this room's [constant DECOR], in the form of [constant FURNISHINGS].
func decor() -> Array:
	if _decor.is_empty() and kind:
		_decor = decor_of(kind, building_id)
		# Trophies hang in the best places.
		if kind == HALL:
			var taken := TROPHY_WALLS.slice(0, _game.trophies.of_player(building().owner_id).size()) if building() else []
			_decor = _decor.filter(func(each: Array) -> bool: return not taken.has(each[1]))
	return _decor


## What fills the [constant DECOR] of that kind of room in that building.
static func decor_of(of_kind: StringName, id: int) -> Array:
	var chosen: Array = []
	var random := RandomNumberGenerator.new()
	random.seed = hash([of_kind, id])
	for each: Array in DECOR[of_kind]:
		var could: Array = each[3]
		var what: StringName = could[random.randi_range(0, could.size() - 1)]
		if random.randf() < each[2]:
			chosen.append([what, each[0], each[1], UNDERFOOT.get(what, [])])
	return chosen


## How far something stands out from its wall, for props whose back is against one; others are centred.
static func _depth(prop: StringName) -> float:
	return {&"fireplace": 1.3, &"shelf": 0.4}.get(prop, 0.0)


## Where the one who comes in [param index]th stands, and that they look into the room.
func entrance(index: int) -> Vector3:
	var back := size().y / 2.0 - 1.4
	return to_global([Vector3(0, 0, back), Vector3(-2.6, 0, back + 0.2), Vector3(2.6, 0, back + 0.2)][index % 3])


## Before the high seat, and beside it.
func place_of_honour(index: int) -> Vector3:
	return to_global([Vector3(0, 0, -7.1), Vector3(-2.2, 0, -5.8), Vector3(2.2, 0, -5.8)][index % 3])


func contains(point: Vector3) -> bool:
	var at := to_local(point)
	return absf(at.x) <= size().x / 2.0 + 1.0 and absf(at.z) <= size().y / 2.0 + 1.0


## Whether there is so much room around that point, for somebody to look from.
func has_room(point: Vector3, room: float) -> bool:
	var at := to_local(point)
	return (at.y > room and at.y < CEILINGS[kind] and absf(at.x) < size().x / 2.0 - WALL - room
			and absf(at.z) < size().y / 2.0 - WALL - room)


func units() -> Array[Unit]:
	return _game.entities.all_units().filter(func(u: Unit) -> bool:
		return _game.terrain.is_indoors(u.global_position.x) and contains(u.global_position))


## What [param unit] can do where it stands: [what it is called, what it is], or empty.
func at_hand(unit: Unit) -> Array:
	var at := to_local(unit.global_position)
	var best := []
	var closest := REACH
	for spot: Array in _spots(unit.owner_id):
		var gap := Vector2(at.x - spot[0].x, at.z - spot[0].z).length()
		if gap < closest:
			closest = gap
			best = [spot[1], spot[2]]
	return best


## Each with where it is, what it is called, and what [VisitCommand] calls it.
func _spots(player_id: int) -> Array[Array]:
	var home := building()
	var spots: Array[Array] = [[Vector3(0, 0, size().y / 2.0 - 0.6), "go outside", InteriorSystem.LEAVE]]
	if home == null:
		return spots
	if kind == RING:
		if _game.bouts.bout_at(building_id) == null:
			spots.append([MASTER_AT, "talk to the master-at-arms", InteriorSystem.BOUT])
		return spots
	if kind == INN:
		var trouble := _game.interiors.round_trouble(home, player_id)
		if trouble == "":
			spots.append([Vector3(-0.9, 0, -2.2), "a round for everyone (%d gold)" % InteriorSystem.ROUND, InteriorSystem.DRINKS])
			spots.append([Vector3(-3.6, 0, -2.2), "a round for everyone (%d gold)" % InteriorSystem.ROUND, InteriorSystem.DRINKS])
		if _game.interiors.has_stranger(home):
			spots.append([Vector3(-3.6, 0, 3.4), "ask the stranger for news (%d gold)" % InteriorSystem.NEWS, InteriorSystem.RUMOUR])
		if _game.day_night.is_night():
			spots.append([Vector3(4.2, 0, 4.0), "sleep until morning", InteriorSystem.SLEEP])
		return spots
	if kind == LIBRARY:
		if _game.interiors.can_read(home):
			spots.append([Vector3(0, 0, -4.3), "read in the oldest book (%d gold)" % InteriorSystem.READING, InteriorSystem.READ])
		if _game.interiors.has_news(home):
			spots.append([Vector3(1.9, 0, -5.9), "ask the keeper of the books about ruins (%d gold)" % InteriorSystem.NEWS, InteriorSystem.RUMOUR])
		return spots
	if home.owner_id != player_id or home.breached:
		return spots
	if not home.is_ruled():
		if _game.spoils.has_chest(home):
			spots.append([CHEST_AT + Vector3(0, 0, 0.8), "open the lord's chest", SpoilsSystem.CHEST])
		return spots
	if not home.garrison.lord.has("away"):
		spots.append([Vector3(0, 0, -5.9), "talk to %s" % home.garrison.lord.name, InteriorSystem.TALK])
	if _game.spoils.has_chest(home):
		spots.append([CHEST_AT + Vector3(0, 0, 0.8), "open the lord's chest", SpoilsSystem.CHEST])
	var guest := _game.court.next_toast(home)
	for x: float in [-1.0, 1.0]:
		if guest:
			spots.append([Vector3(x, 0, 5.0), "drink to %s" % guest.garrison.lord.name, InteriorSystem.TOAST])
		elif _game.court.feast_trouble(home) == "":
			spots.append([Vector3(x, 0, 5.0), "call a feast (%s)" % _game.court.feast_price(home).describe(), InteriorSystem.FEAST])
	return spots


func _process(delta: float) -> void:
	for i in _lights.size():
		var time := _game.time_played * (7.0 + i)
		_lights[i].light_energy = LIGHTS[kind][i][2] * (1.0 + 0.07 * sin(time) + 0.05 * sin(time * 2.3 + i))
	_look_in -= delta
	if _look_in <= 0.0 and building():
		_look_in = LOOK_INTERVAL
		_dress(building())


## Who is there, and what is on the tables. They are only for looks.
func _dress(home: Building) -> void:
	var guests: Array = _game.court.guests_at(home) if kind == HALL else []
	var is_in: bool = not home.garrison.lord.is_empty() and not home.garrison.lord.has("away") and not home.breached
	var seen := "%s %s %s %s" % [home.owner_id, is_in, home.garrison.lord.get("name", ""), guests.map(func(g: Building) -> int: return g.entity_id)]
	seen += str(_game.interiors.has_news(home), _game.day_night.is_night())
	seen += str(_game.spoils.was_opened(home))
	if seen == _seen:
		return
	_seen = seen
	if _figures:
		_figures.queue_free()
	_figures = Node3D.new()
	add_child(_figures)
	var material := _game.get_player_material(home.owner_id)
	for child in get_children():
		if child is MeshInstance3D and child not in _trophies:
			child.material_override = material
	if kind == INN:
		_fill_inn(home)
		return
	if kind == LIBRARY:
		_fill_library(home)
		return
	if kind == RING:
		_fill_ring(home)
		return
	_chest.mesh = load("res://art/models/interiors/delve_chest%s.res" % ("_open" if _game.spoils.was_opened(home) else ""))
	_feast.visible = not guests.is_empty()
	if is_in:
		_stand(_game.lords.figure_of(home), home.owner_id, Vector3(0, 0, -7.1), PI)
	if home.breached:
		return
	for side: float in [-1.0, 1.0]:
		_stand(_game.own_unit(_game.soldier, home.owner_id), home.owner_id, Vector3(5.7 * side, 0, 3.6), PI / 2.0 * side)
	# The other lords and their people, on both sides of the tables.
	var seats: Array[Vector3] = []
	for along in 6:
		for x: float in [-1.76, 1.76, -3.28, 3.28]:
			seats.append(Vector3(x, 0, 2.9 + along * 0.8))
	var random := RandomNumberGenerator.new()
	random.seed = building_id
	for i in seats.size() if guests else 0:
		var lord: Building = guests[i] if i < guests.size() else null
		if lord == home or (lord == null and random.randf() < 0.3):
			continue
		var who: UnitData = _game.lords.figure_of(lord) if lord else _game.get_unit_data(&"militia") if random.randf() < 0.4 else null
		_stand(who, home.owner_id, seats[i], PI / 2.0 if seats[i].x > 2.52 or (seats[i].x < 0.0 and seats[i].x > -2.52) else -PI / 2.0, true)


func _fill_inn(home: Building) -> void:
	_stand(null, home.owner_id, Vector3(-2.6, 0, -4.0), PI)
	if _game.interiors.has_stranger(home):
		_stand(_game.get_unit_data(&"mender"), _game.neutral, Vector3(-4.9, 0, 4.4), -PI / 4.0, true)
	var random := RandomNumberGenerator.new()
	random.seed = building_id
	for seat: Array in [[Vector3(-4.05, 0, 0.6), -1.0], [Vector3(-4.05, 0, 1.6), -1.0], [Vector3(-2.55, 0, 0.8), 1.0], [Vector3(-2.55, 0, 1.9), 1.0],
			[Vector3(2.42, 0, 1.2), -1.0], [Vector3(2.42, 0, 2.3), -1.0], [Vector3(3.92, 0, 1.0), 1.0], [Vector3(3.92, 0, 2.1), 1.0]]:
		if random.randf() < (0.85 if _game.day_night.is_night() else 0.5):
			_stand(_game.get_unit_data(&"sellsword") if random.randf() < 0.2 else null, home.owner_id if random.randf() < 0.5 else _game.neutral, seat[0], PI / 2.0 * seat[1], true)


func _fill_library(home: Building) -> void:
	_stand(_game.get_unit_data(&"mender"), home.owner_id, Vector3(2.4, 0, -6.3), PI)
	var random := RandomNumberGenerator.new()
	random.seed = building_id
	for z: float in [3.3, -1.1]:
		for side: float in [-1.0, 1.0]:
			for along: float in [-0.55, 0.55]:
				for which: float in [-1.0, 1.0]:
					if random.randf() < (0.15 if _game.day_night.is_night() else 0.35):
						_stand(_game.get_unit_data(&"stormcaller") if random.randf() < 0.4 else null, home.owner_id, Vector3(side * 2.55 + which * 0.82, 0, z + along), PI / 2.0 * which, true)


## The master-at-arms, and those who have nothing better to do than watch.
func _fill_ring(home: Building) -> void:
	_stand(_game.get_unit_data(&"ironguard"), home.owner_id, MASTER_AT, PI)
	var random := RandomNumberGenerator.new()
	random.seed = building_id
	var night := _game.day_night.is_night()
	for step in 2:
		for i in 5:
			for side: float in [-1.0, 1.0]:
				if random.randf() < (0.2 if night else 0.42):
					_watcher(home, random, Vector3(side * (SAND + 0.65 + 0.85 * step), 0.05 + 0.5 * step, -6.6 + 2.1 * i + random.randf_range(-0.5, 0.5)), PI / 2.0 * side)
		for i in 6:
			if random.randf() < (0.2 if night else 0.42):
				_watcher(home, random, Vector3(-5.5 + 2.2 * i + random.randf_range(-0.5, 0.5), 0.05 + 0.5 * step, -8.35 - 0.85 * step), PI)


func _watcher(home: Building, random: RandomNumberGenerator, at: Vector3, yaw: float) -> void:
	_stand(_game.own_unit(_game.soldier, home.owner_id) if random.randf() < 0.35 else null, home.owner_id, at, yaw, true)


## Somebody has yielded: they walk over to the rail and stand there.
func stand_aside(unit: Unit) -> void:
	if _aside == null:
		_aside = Node3D.new()
		add_child(_aside)
	var from := to_local(unit.global_position)
	var at := Vector3((SAND - 0.55) * (1.0 if from.x > 0.0 else -1.0), 0, clampf(from.z, SAND_AT.z - SAND + 1.2, SAND_AT.z + SAND - 1.5))
	for other: Node3D in _aside.get_children(): # Not on somebody's feet.
		if other.get_meta(&"goes", Vector3.INF).distance_to(at) < 0.9:
			at.z += 1.1 if at.z < SAND_AT.z else -1.1
	var figure := Bystander.of(unit.data, _game.get_player_material(unit.owner_id), unit.entity_id, 0, &"", Color.WHITE, &"Walk")
	figure.set_meta(&"goes", at)
	figure.position = from
	var way := at - from
	figure.rotation.y = atan2(-way.x, -way.z)
	_aside.add_child(figure)
	var walk := figure.create_tween()
	walk.tween_property(figure, ^"position", at, maxf(way.length() / 1.5, 0.1))
	walk.tween_callback(figure.do.bind(&"Idle"))
	walk.tween_property(figure, ^"rotation:y", PI / 2.0 * signf(at.x), 0.4)


func clear_ring() -> void:
	if _aside:
		_aside.queue_free()
		_aside = null


## Without [param who], somebody from the village.
func _stand(who: UnitData, owner_id: int, at: Vector3, yaw: float, seated := false) -> void:
	var number := _figures.get_child_count()
	var figure: Node3D
	if who == null or who.rig:
		figure = Bystander.of(who if who else _game.get_unit_data(&"worker"), _game.get_player_material(owner_id), building_id, number + 211,
				&"", Color.WHITE, &"Sitting_Idle" if seated else &"Idle")
	else:
		var plain := MeshInstance3D.new()
		plain.mesh = who.body_mesh
		plain.material_override = _game.get_player_material(owner_id)
		plain.scale = Vector3.ONE * who.soldier_scale
		figure = plain
	figure.position = at
	figure.rotation.y = yaw
	_figures.add_child(figure)
