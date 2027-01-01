class_name Storybook
extends Node3D
## A scene to judge the storybook look by: a camp by a lake under a big moon, with the models of
## art/blender/storybook.py and storybook_people.py. Nothing here is part of a match.
##   godot --path . res://maps/storybook.tscn
## Left and right (or LB and RB) go from view to view, up and down (or Y) from night to dusk to day.

enum Mood { NIGHT, DUSK, DAY }

const MODELS := "res://art/models/storybook/%s.glb"
const PAINT := preload("res://shaders/storybook.gdshader")
const ANIMATIONS := preload("res://art/people/animations/ual/UAL1_Standard.glb")
## Where the camera stands and what it looks at.
const VIEWS: Array[Array] = [
	[Vector3(-1.1, 1.75, 7.0), Vector3(0.75, 1.72, -4.0)],
	[Vector3(-0.3, 1.5, 3.6), Vector3(0.1, 0.95, -1.0)],
	[Vector3(5.1, 1.6, 4.3), Vector3(8.0, 2.2, -3.4)],
	[Vector3(-1.3, 1.3, -4.4), Vector3(-4.6, 1.75, -10.0)],
	[Vector3(1.5, 17.0, 13.5), Vector3(2.2, 0.0, -2.0)],
]
const LAKE := -1.75
## Top, middle and low of the sky; the moon or sun, where it is, how big; the light from it and around; mist.
const MOODS: Dictionary[Mood, Dictionary] = {
	Mood.NIGHT: {top = Color("0d1033"), middle = Color("2b2f6e"), low = Color("8a6aa0"), disc = Color("fff1d6"), way = Vector3(0.2, 0.27, -0.9), size = 0.085,
		sun = Color("93a8ff"), sun_energy = 0.95, from = Vector3(-38, 155, 0), around = Color("5a62b4"), around_energy = 0.62, mist = Color("4c4a8c"), thick = 0.0085, stars = 1.0, lights = 0.75, low_mist = 0.11, fire = 1.0},
	Mood.DUSK: {top = Color("2c2a66"), middle = Color("b0587e"), low = Color("ffb06a"), disc = Color("ffdf9e"), way = Vector3(-0.28, 0.075, -0.95), size = 0.07,
		sun = Color("ffab6e"), sun_energy = 1.5, from = Vector3(-17, 198, 0), around = Color("8a6cb0"), around_energy = 0.75, mist = Color("c47a86"), thick = 0.0075, stars = 0.25, lights = 0.0, low_mist = 0.1, fire = 0.8},
	Mood.DAY: {top = Color("3f7cc8"), middle = Color("8cc3e6"), low = Color("f3e6cf"), disc = Color("fffbe8"), way = Vector3(-0.5, 0.75, 0.3), size = 0.045,
		sun = Color("fff0cf"), sun_energy = 1.05, from = Vector3(-46, -42, 0), around = Color("8fa6e0"), around_energy = 0.5, mist = Color("9cbfe0"), thick = 0.0022, stars = 0.0, lights = 0.0, low_mist = 0.0, fire = 0.35},
}
const FIRELIGHT := Color(1.0, 0.56, 0.24)
const LAMPLIGHT := Color(1.0, 0.72, 0.38)

var mood := Mood.NIGHT
var view := 0

var _paints: Dictionary[String, ShaderMaterial] = {}
var _meshes: Dictionary[String, Mesh] = {}
var _random := RandomNumberGenerator.new()
var _land: TriangleMesh
var _sky := ShaderMaterial.new()
var _water := ShaderMaterial.new()
var _sun := DirectionalLight3D.new()
var _air := Environment.new()
var _camera := Camera3D.new()
var _fires: Array[OmniLight3D] = []
var _bright: Array[float] = []
var _time := 0.0


func _ready() -> void:
	_random.seed = 12
	# What the fog of war hides is a matter for matches.
	RenderingServer.global_shader_parameter_set(&"fog_enabled", false)
	_make_air()
	_make_land()
	_make_camp()
	_make_woods()
	_make_undergrowth()
	add_child(_camera)
	_camera.fov = 55.0
	_camera.far = 600.0
	_camera.current = true
	look(0)
	set_mood(Mood.NIGHT)


func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventJoypadButton
	var pad := button.button_index if button and button.pressed else JOY_BUTTON_INVALID
	if event.is_action_pressed(&"ui_right") or pad == JOY_BUTTON_RIGHT_SHOULDER:
		look(view + 1)
	elif event.is_action_pressed(&"ui_left") or pad == JOY_BUTTON_LEFT_SHOULDER:
		look(view - 1)
	elif event.is_action_pressed(&"ui_up") or pad == JOY_BUTTON_Y:
		set_mood(wrapi(mood + 1, 0, MOODS.size()) as Mood)
	elif event.is_action_pressed(&"ui_down"):
		set_mood(wrapi(mood - 1, 0, MOODS.size()) as Mood)


func _process(delta: float) -> void:
	_time += delta
	var eye: Vector3 = VIEWS[view][0]
	_camera.position = eye + Vector3(sin(_time * 0.17) * 0.16, sin(_time * 0.23) * 0.05, 0.0)
	_camera.look_at(VIEWS[view][1])
	for i in _fires.size():
		_fires[i].light_energy = _bright[i] * (1.0 + 0.09 * sin(_time * 9.0 + i * 2.1) + 0.07 * sin(_time * 14.3 + i))


func look(which: int) -> void:
	view = wrapi(which, 0, VIEWS.size())


func set_mood(value: Mood) -> void:
	mood = value
	var now := MOODS[mood]
	for each: Array in [[&"top", now.top], [&"middle", now.middle], [&"low", now.low], [&"disc_color", now.disc], [&"disc_way", now.way],
			[&"disc_size", now.size], [&"stars", now.stars], [&"lights", now.lights]]:
		_sky.set_shader_parameter(each[0], each[1])
	_water.set_shader_parameter(&"deep", (now.top as Color).lerp(Color("1c6a78"), 0.35))
	_water.set_shader_parameter(&"sky_low", now.low)
	_water.set_shader_parameter(&"sky_high", now.middle)
	_water.set_shader_parameter(&"disc_color", now.disc)
	_water.set_shader_parameter(&"disc_way", now.way)
	_sun.light_color = now.sun
	_sun.light_energy = now.sun_energy
	_sun.rotation_degrees = now.from
	_air.ambient_light_color = now.around
	_air.ambient_light_energy = now.around_energy
	_air.fog_light_color = now.mist
	_air.fog_density = now.thick
	# From above one looks through a lot of it.
	_air.fog_height_density = now.low_mist
	for paint in _paints.values():
		paint.set_shader_parameter(&"rim_color", now.sun)
	for i in _fires.size():
		_bright[i] = (_fires[i].get_meta(&"bright") as float) * (now.fire as float)


# What is there --------------------------------------------------------------------------------------------------------

func _make_air() -> void:
	_sky.shader = preload("res://shaders/storybook_sky.gdshader")
	_air.background_mode = Environment.BG_SKY
	_air.sky = Sky.new()
	_air.sky.sky_material = _sky
	_air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_air.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_air.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_air.tonemap_white = 2.2
	_air.fog_enabled = true
	_air.fog_sky_affect = 0.0
	_air.fog_sun_scatter = 0.12
	_air.fog_height = LAKE + 0.6
	_air.glow_enabled = true
	_air.glow_intensity = 0.55
	_air.glow_bloom = 0.06
	_air.glow_hdr_threshold = 0.95
	_air.ssao_enabled = true
	_air.ssao_radius = 0.8
	_air.adjustment_enabled = true
	_air.adjustment_saturation = 1.08
	_air.adjustment_contrast = 1.04
	var world := WorldEnvironment.new()
	world.environment = _air
	add_child(world)
	_sun.shadow_enabled = true
	_sun.shadow_blur = 1.6
	_sun.directional_shadow_max_distance = 70.0
	add_child(_sun)


func _make_land() -> void:
	var land := _put("land", Vector3.ZERO)
	_land = land.mesh.generate_triangle_mesh()
	var lake := MeshInstance3D.new()
	var surface := PlaneMesh.new()
	surface.size = Vector2(320, 170)
	surface.subdivide_width = 150
	surface.subdivide_depth = 80
	lake.mesh = surface
	_water.shader = preload("res://shaders/storybook_water.gdshader")
	lake.material_override = _water
	lake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lake.position = Vector3(0, LAKE, -80)
	add_child(lake)
	_put("mountains_far", Vector3(20, -4, -190))
	_put("mountains_near", Vector3(-60, -1, -112))
	_put("mountains_near", Vector3(120, -3, -125), 8.0, 0.9)
	_put("castle", Vector3(-17, -4, -88), -18.0, 1.0)


func _make_camp() -> void:
	_put("campfire", Vector3.ZERO)
	_put("flames", Vector3(0, 0.1, 0), 0.0, 0.95, "fire")
	_light(Vector3(0, 0.85, 0), FIRELIGHT, 3.3, 11.0, true)
	_sparks()
	_put("log_seat", _ground(-1.75, -0.35), 78.0)
	_put("log_seat", _ground(1.7, -0.75), -66.0)
	_put("tent", _ground(-4.4, -3.3), 38.0, 1.15)
	_put("cottage", _ground(8.2, -3.5) - Vector3(0, 0.12, 0), -24.0, 1.12)
	_light(_ground(6.1, -0.9) + Vector3(0, 1.7, 0), LAMPLIGHT, 2.3, 6.0)
	_light(_ground(9.0, -0.9) + Vector3(0, 1.3, 0), LAMPLIGHT, 1.3, 4.0)
	_put("lantern_post", _ground(4.0, -0.6), 200.0)
	_light(_ground(3.55, -0.76) + Vector3(0, 1.95, 0), LAMPLIGHT, 1.6, 5.5)
	_put("rune_stone", _ground(-3.3, -8.4), 12.0, 1.3)
	_put("rune_stone", _ground(-6.6, -7.3), 40.0, 1.0)
	_put("rune_stone", _ground(-0.9, -9.5), -12.0, 0.85)
	_light(_ground(-3.3, -7.7) + Vector3(0, 1.3, 0), Color("6ff0e0"), 1.0, 4.5)
	_person("footman", _ground(-1.62, -0.3), 80.0, &"Sitting_Talking", 0.0)
	_person("northerner", _ground(1.55, -0.7), -70.0, &"Sitting_Idle", 0.7)
	_person("ranger", _ground(-0.75, -2.1), 18.0, &"Idle", 0.4, {&"hand_l": "bow"})
	_person("hedge_witch", _ground(0.65, -2.25), -14.0, &"Idle_Torch", 1.1, {&"hand_l": "staff"})
	_person("goblin", _ground(3.3, 1.9), -138.0, &"Crouch_Idle", 0.2, {}, 0.72)
	_put("boulder", _ground(2.75, 1.5), 60.0, 0.5)
	# What they have put down.
	var shield := _put("round_shield", _ground(-2.35, 0.85) + Vector3(0, 0.3, 0))
	shield.rotation_degrees = Vector3(-18, 148, 0)
	var sword := _put("sword", _ground(-2.0, 0.95) + Vector3(0, 0.83, 0))
	sword.rotation_degrees = Vector3(172, 30, 6)
	var axe := _put("axe", _ground(2.35, 0.2) + Vector3(0, 0.28, 0))
	axe.rotation_degrees = Vector3(0, 60, -14)


func _make_woods() -> void:
	for tree: Array in [["oak_plum", -3.9, 2.6, 1.15], ["oak_gold", 12.6, -6.5, 1.25], ["oak", 5.3, -8.0, 0.95], ["dead_tree", -8.6, -6.2, 1.2],
			["spruce_tall", -8.5, -1.2, 1.0], ["spruce", -11, 1.8, 1.1], ["oak", -12.5, -9.0, 1.1], ["spruce_small", -6.4, 0.4, 1.0], ["spruce", 13.5, 0.5, 1.0],
			["spruce_tall", 15.5, -3.5, 1.1], ["spruce_small", 10.9, 1.4, 1.0]]:
		_put(tree[0], _ground(tree[1], tree[2]), _random.randf() * 360.0, tree[3], "leaves")
	for stone: Array in [["boulder", -5.6, -5.4, 1.0], ["boulder_flat", 3.3, -6.4, 1.0], ["boulder", 5.6, 2.9, 0.7], ["boulder_flat", -9.8, -4.0, 1.3], ["boulder", 11.5, -11.0, 1.5]]:
		_put(stone[0], _ground(stone[1], stone[2]), _random.randf() * 360.0, stone[3])
	var kinds: Array[String] = ["spruce_tall", "spruce", "spruce", "oak", "spruce_small", "oak_plum"]
	var spots: Dictionary[String, Array] = {}
	for i in 900:
		var at := Vector2(_random.randf_range(-50, 50), _random.randf_range(-24, 24))
		if absf(at.x) < 14.0 or _ground(at.x, at.y).y < LAKE + 0.5 or at.y > absf(at.x) * 0.9:
			continue
		var kind := kinds[mini(int(_random.randf() ** 1.5 * kinds.size()), kinds.size() - 1)]
		if spots.values().any(func(all: Array) -> bool: return all.any(func(t: Transform3D) -> bool: return Vector2(t.origin.x, t.origin.z).distance_to(at) < 2.3)):
			continue
		_strew(spots, kind, at, _random.randf_range(0.8, 1.4))
	for kind in spots:
		_many(kind, spots[kind], "leaves", true)


func _make_undergrowth() -> void:
	var spots: Dictionary[String, Array] = {}
	for i in 5200:
		var at := Vector2(_random.randf_range(-22, 22), _random.randf_range(-17, 8))
		var here := _ground(at.x, at.y)
		var along := clampf(at.x / 8.0, 0.0, 1.0)
		var beside := Vector2(at.x - 8.0 * along, -at.y - (-0.2 + 1.6 * along + 0.7 * sin(along * 4.0))).length()
		if here.y < LAKE + 0.25 or at.length() < 2.4 or beside < 1.0 or Rect2(5.4, -6.2, 5.6, 5.0).has_point(at):
			continue
		var luck := _random.randf()
		if luck < 0.7:
			_strew(spots, "grass", at, _random.randf_range(0.7, 1.35))
		elif luck < 0.9:
			_strew(spots, "grass_tall", at, _random.randf_range(0.6, 1.1))
		elif luck < 0.925:
			_strew(spots, "fern", at, _random.randf_range(0.7, 1.15))
		elif luck < 0.95:
			_strew(spots, "bellflowers", at, _random.randf_range(0.7, 1.1))
		elif luck < 0.958:
			_strew(spots, "bush", at, _random.randf_range(0.7, 1.2))
		elif luck < 0.966:
			_strew(spots, "mushrooms", at, _random.randf_range(0.6, 1.2))
		elif luck < 0.972:
			_strew(spots, "mushrooms_red", at, _random.randf_range(0.5, 0.9))
	for corner: Array in [["mushrooms", -3.2, 2.5, 1.25], ["mushrooms", -4.5, 3.35, 0.8], ["fern", -2.75, 3.3, 0.9], ["fern", 2.3, 4.2, 0.9], ["bellflowers", -2.2, 3.9, 1.0],
			["bellflowers", 1.35, 4.2, 1.0], ["bush", 5.0, -2.2, 1.0], ["mushrooms_red", 3.3, 2.7, 0.9], ["bush", 11.9, -2.0, 1.2]]:
		_strew(spots, corner[0], Vector2(corner[1], corner[2]), corner[3])
	for kind in spots:
		_many(kind, spots[kind], "stone" if kind == "bush" or kind.begins_with("mushrooms") else "grass")
	for at: Vector2 in [Vector2(-3.2, 2.5), Vector2(3.3, 2.7)]:
		_light(_ground(at.x, at.y) + Vector3(0, 0.55, 0.2), Color("b6a0ff") if at.x < 0 else Color("ffb48a"), 0.7, 2.2)
	_fireflies()


# How it is put there ---------------------------------------------------------------------------------------------------

## The land at a point.
func _ground(x: float, z: float) -> Vector3:
	var found := _land.intersect_ray(Vector3(x, 50, z), Vector3.DOWN)
	return found.position if found else Vector3(x, LAKE - 3.0, z)


func _mesh(model: String) -> Mesh:
	if not _meshes.has(model):
		var scene := (load(MODELS % model) as PackedScene).instantiate()
		_meshes[model] = (scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		scene.free()
	return _meshes[model]


## The same paint, for what stands still ("stone"), bends ("leaves", "grass") or burns ("fire").
func _paint(kind: String) -> ShaderMaterial:
	if not _paints.has(kind):
		var paint := ShaderMaterial.new()
		paint.shader = PAINT
		paint.set_shader_parameter(&"bends", {"leaves": 0.0035, "grass": 0.3}.get(kind, 0.0))
		paint.set_shader_parameter(&"variety", {"leaves": 0.7, "grass": 0.8}.get(kind, 0.0))
		paint.set_shader_parameter(&"burns", 0.09 if kind == "fire" else 0.0)
		paint.set_shader_parameter(&"shine", 1.7 if kind == "fire" else 1.15)
		paint.set_shader_parameter(&"facets", 0.42 if kind == "people" else 0.6)
		_paints[kind] = paint
	return _paints[kind]


func _put(model: String, at: Vector3, degrees := 0.0, size := 1.0, paint := "stone") -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.mesh = _mesh(model)
	visual.material_override = _paint(paint)
	visual.position = at
	visual.rotation_degrees.y = degrees
	visual.scale = Vector3.ONE * size
	if paint == "fire":
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visual)
	return visual


func _strew(spots: Dictionary[String, Array], kind: String, at: Vector2, size: float) -> void:
	if not spots.has(kind):
		spots[kind] = []
	spots[kind].append(Transform3D(Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3.ONE * size), _ground(at.x, at.y)))


func _many(kind: String, places: Array, paint: String, shadows := false) -> void:
	var all := MultiMesh.new()
	all.transform_format = MultiMesh.TRANSFORM_3D
	all.mesh = _mesh(kind)
	all.instance_count = places.size()
	for i in places.size():
		all.set_instance_transform(i, places[i])
	var visual := MultiMeshInstance3D.new()
	visual.multimesh = all
	visual.material_override = _paint(paint)
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visual)


## Somebody, doing one of the animations everybody in the game has. [param holds] is what is in which hand.
func _person(model: String, at: Vector3, degrees: float, does: StringName, from: float, holds: Dictionary[StringName, String] = {}, size := 1.0) -> void:
	var person := (load(MODELS % model) as PackedScene).instantiate() as Node3D
	add_child(person)
	person.position = at
	person.rotation_degrees.y = degrees
	person.scale = Vector3.ONE * size
	for visual: MeshInstance3D in person.find_children("*", "MeshInstance3D", true, false):
		visual.material_override = _paint("people")
	var skeleton := person.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for hand in holds:
		var grip := BoneAttachment3D.new()
		skeleton.add_child(grip)
		grip.bone_name = hand
		var thing := MeshInstance3D.new()
		thing.mesh = _mesh(holds[hand])
		thing.material_override = _paint("people")
		thing.transform = RiggedSquad.LEFT_GRIP if hand == RiggedSquad.LEFT_HAND else RiggedSquad.RIGHT_GRIP
		if holds[hand] == "bow":
			thing.transform = RiggedSquad.BOW_GRIP
		grip.add_child(thing)
	var library := ANIMATIONS.instantiate()
	var source := library.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var moves := AnimationLibrary.new()
	var move := source.get_animation(does).duplicate() as Animation
	move.loop_mode = Animation.LOOP_LINEAR
	moves.add_animation(does, move)
	library.free()
	var player := AnimationPlayer.new()
	person.add_child(player)
	player.add_animation_library(&"", moves)
	player.play(does)
	player.seek(from, true)


func _light(at: Vector3, color: Color, energy: float, reach: float, shadows := false) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.omni_range = reach
	light.omni_attenuation = 1.25
	light.shadow_enabled = shadows
	light.shadow_blur = 1.5
	light.set_meta(&"bright", energy)
	add_child(light)
	_fires.append(light)
	_bright.append(energy)


func _specks(at: Vector3, count: int, size: float, color: Color) -> CPUParticles3D:
	var specks := CPUParticles3D.new()
	var speck := SphereMesh.new()
	speck.radial_segments = 4
	speck.rings = 2
	speck.radius = size
	speck.height = size * 2.0
	var shine := StandardMaterial3D.new()
	shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shine.albedo_color = color
	shine.disable_fog = true
	speck.material = shine
	specks.mesh = speck
	specks.amount = count
	specks.position = at
	specks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fades := Curve.new()
	fades.add_point(Vector2(0, 0))
	fades.add_point(Vector2(0.2, 1))
	fades.add_point(Vector2(0.7, 0.8))
	fades.add_point(Vector2(1, 0))
	specks.scale_amount_curve = fades
	add_child(specks)
	return specks


func _sparks() -> void:
	var sparks := _specks(Vector3(0, 0.7, 0), 26, 0.013, Color(2.0, 1.05, 0.4))
	sparks.lifetime = 2.6
	sparks.preprocess = 2.6
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = 0.22
	sparks.direction = Vector3.UP
	sparks.spread = 22.0
	sparks.gravity = Vector3(0.1, 0.35, 0)
	sparks.initial_velocity_min = 0.4
	sparks.initial_velocity_max = 1.1


func _fireflies() -> void:
	var flies := _specks(Vector3(-1, 1.0, -3), 60, 0.017, Color(1.3, 1.6, 0.6))
	flies.lifetime = 7.0
	flies.preprocess = 7.0
	flies.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	flies.emission_box_extents = Vector3(12, 1.0, 8)
	flies.gravity = Vector3.ZERO
	flies.direction = Vector3(1, 0.3, 0)
	flies.spread = 180.0
	flies.initial_velocity_min = 0.05
	flies.initial_velocity_max = 0.22
