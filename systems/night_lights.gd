class_name NightLights
extends Node3D
## Real light at night from what burns in the towns: torches beside the roads, fire bowls, forges, the lanterns on
## posts by the doors of homes and halls, and those over the doors in the walls. The lantern posts are put up here too,
## beside each door, and stand by day as well. Windows and embers on models only glow (see
## shaders/model.gdshader); these light the ground, the walls and whoever walks past. There are only [constant MOST]
## lights, given to the flames nearest the camera, and they fade in with the dark.

const INTERVAL := 20
const MOST := 24
## Of the nearest, how many cast shadows too.
const SHADOWED := 4
const WARM := Color(1.0, 0.64, 0.34)
## What burns among a town's props: how high its flame is, how bright and how far it reaches.
const PROPS: Dictionary[StringName, Array] = {
	&"torch_post": [2.1, 1.6, 7.0], &"fire_bowl": [1.1, 2.2, 9.0], &"forge": [0.9, 1.4, 6.0],
}
## The lantern over a door in a wall: how far out from the wall, how high, how bright and how far it reaches.
const WALL_LANTERN := [0.4, 2.5, 1.1, 6.0]
## Buildings with a lantern post by the door.
const DOORS: Array[StringName] = [
	&"house", &"tavern", &"wayside_tavern", &"keep", &"barracks", &"smithy", &"market", &"stable", &"village", &"mill",
	&"lodge",
]
## Where the post stands: how far out from the walls, and to the side of the door.
const POST := Vector2(0.35, 1.05)
## Where its lantern hangs from the post (out in front, and up), how bright and how far it reaches.
const DOOR_LIGHT := [0.4, 1.73, 1.1, 6.0]
const POST_MODEL := "res://art/models/props/lantern_post.res"
## Below this darkness nothing is lit.
const DUSK := 0.02

var _game: Match
## Each flame: where, how bright, how far.
var _flames: Array[Array] = []
var _lights: Array[OmniLight3D] = []
var _bright: PackedFloat32Array = []
## Each lantern post: [owner, transform].
var _posts: Array[Array] = []
var _drawn: Array[MultiMeshInstance3D] = []
var _shown := ""


func setup(game: Match) -> void:
	_game = game
	for i in MOST:
		var light := OmniLight3D.new()
		light.light_color = WARM
		light.omni_attenuation = 1.3
		light.light_specular = 0.15
		light.shadow_enabled = i < SHADOWED
		light.visible = false
		add_child(light)
		_lights.append(light)
	_bright.resize(MOST)


## Every flame there is now, lit or not: [position, energy, range].
func flames() -> Array[Array]:
	return _flames


## Where each lantern post stands.
func posts() -> Array[Transform3D]:
	var all: Array[Transform3D] = []
	for each in _posts:
		all.append(each[1])
	return all


## How many lights shine now.
func lit() -> int:
	return _lights.filter(func(light: OmniLight3D) -> bool: return light.visible).size()


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL == 0:
		refresh()


## Finds the flames again and gives the lights to the nearest.
func refresh() -> void:
	_put_up_posts()
	_flames.clear()
	if _game.day_night.darkness() > DUSK:
		_gather()
	_assign()


func _put_up_posts() -> void:
	_posts.clear()
	var seen := PackedStringArray()
	for building in _game.entities.all_buildings():
		if not DOORS.has(building.data.id) or not building.is_complete() or not building.is_in_view() or building.health.is_dead():
			continue
		var front := building.front()
		var side := front.cross(Vector3.UP)
		var at := building.door(POST.x) + side * POST.y
		at.y = _game.terrain.height_at(at.x, at.z)
		_posts.append([building.owner_id, Transform3D(Basis(Vector3.UP, atan2(front.x, front.z)), at)])
		seen.append("%d@%s" % [building.entity_id, at])
	var line := ",".join(seen)
	if line != _shown:
		_shown = line
		_draw_posts()


func _draw_posts() -> void:
	var groups: Dictionary[int, Array] = {}
	for each in _posts:
		if not groups.has(each[0]):
			groups[each[0]] = []
		groups[each[0]].append(each[1])
	for i in groups.size() - _drawn.size():
		var drawn := MultiMeshInstance3D.new()
		drawn.multimesh = MultiMesh.new()
		drawn.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		drawn.multimesh.mesh = load(POST_MODEL)
		add_child(drawn)
		_drawn.append(drawn)
	var owners := groups.keys()
	for i in _drawn.size():
		var drawn := _drawn[i]
		drawn.multimesh.instance_count = 0
		drawn.visible = i < owners.size()
		if not drawn.visible:
			continue
		var places: Array = groups[owners[i]]
		drawn.material_override = _game.get_player_material(owners[i])
		drawn.multimesh.instance_count = places.size()
		var area := AABB()
		for j in places.size():
			drawn.multimesh.set_instance_transform(j, places[j])
			area = AABB(places[j].origin, Vector3.ZERO) if j == 0 else area.expand(places[j].origin)
		drawn.custom_aabb = AABB(area.position - Vector3(1, 0.5, 1), area.size + Vector3(2, 3, 2))


func _gather() -> void:
	for kind: StringName in PROPS:
		var flame: Array = PROPS[kind]
		for place in _game.town_dressing.placed(kind):
			_flames.append([place.origin + Vector3.UP * flame[0], flame[1], flame[2]])
	for place in _game.wall_dressing.placed(&"wall_door"):
		var out := place.basis * Vector3.BACK
		_flames.append([place.origin + out * WALL_LANTERN[0] + Vector3.UP * WALL_LANTERN[1], WALL_LANTERN[2], WALL_LANTERN[3]])
	for each in _posts:
		var place: Transform3D = each[1]
		var lantern := place.origin + place.basis * Vector3.BACK * DOOR_LIGHT[0] + Vector3.UP * DOOR_LIGHT[1]
		_flames.append([lantern, DOOR_LIGHT[2], DOOR_LIGHT[3]])


func _assign() -> void:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var eye := camera.global_position if camera else Vector3.ZERO
	_flames.sort_custom(func(a: Array, b: Array) -> bool: return eye.distance_squared_to(a[0]) < eye.distance_squared_to(b[0]))
	for i in MOST:
		var light := _lights[i]
		light.visible = i < _flames.size()
		if light.visible:
			light.position = _flames[i][0]
			_bright[i] = _flames[i][1]
			light.omni_range = _flames[i][2]
	_flicker()


func _process(_delta: float) -> void:
	_flicker()


## Flames don't burn evenly.
func _flicker() -> void:
	var dark := _game.day_night.darkness()
	var time := Time.get_ticks_msec() / 1000.0
	for i in MOST:
		var light := _lights[i]
		if light.visible:
			light.light_energy = _bright[i] * dark * (1.0 + 0.09 * sin(time * 9.0 + i * 1.7) + 0.05 * sin(time * 23.0 + i * 3.1))
