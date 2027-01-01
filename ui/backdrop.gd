class_name Backdrop
extends Node3D
## The scene behind the main menu: a hold in the snow at dusk, with the camera drifting past.

const TEAM := Color("3f6fb8")
## Radius of the ring of walls.
const RING := 9
const TREES := 260
const DRIFT := 0.12

var _material := ShaderMaterial.new()
var _time := 0.0
var _flames: Array[OmniLight3D] = []

@onready var _terrain: Terrain = $Terrain
@onready var _camera: Camera3D = $Camera3D


func _ready() -> void:
	Settings.follow($Sun, $WorldEnvironment)
	_material.shader = preload("res://shaders/model.gdshader")
	_material.set_shader_parameter(&"team_color", TEAM)
	_terrain.setup()
	($Scenery as Scenery).setup(_terrain)
	_build_hold()
	_plant()
	_camera.position.y = _terrain.height_at(_camera.position.x, _camera.position.z) + 4.2


func _process(delta: float) -> void:
	_time += delta
	_camera.rotation.y = deg_to_rad(15.0) + sin(_time * DRIFT) * 0.05
	_camera.rotation.x = deg_to_rad(-1.0) + sin(_time * DRIFT * 0.7) * 0.012
	for i in _flames.size():
		_flames[i].light_energy = 1.5 + 0.35 * sin(_time * 9.0 + i * 2.1) * sin(_time * 5.3 + i)


func _build_hold() -> void:
	_place("buildings/keep_3", Vector3(-1, 0, -5))
	_place("buildings/tavern_2", Vector3(9, 0, 5), -25.0)
	_place("buildings/house/house_2_0", Vector3(-9, 0, 5), 20.0)
	for i in range(-RING, RING + 1):
		if absi(i) > 1:
			_place("buildings/wall_3", Vector3(i * 2, 0, 12))
		if absi(i) == 3 or absi(i) == 8:
			_place("buildings/crossbow_turret", Vector3(i * 2, 3.45, 12), 180.0)
	_place("buildings/joined/gatehouse_3", Vector3(0, 0, 12))
	for side: float in [-1.0, 1.0]:
		for i in 9:
			_place("buildings/wall_3", Vector3(side * RING * 2, 0, 10 - i * 2))
	# The village before the gate, and the fire where those who come late wait for the morning.
	_place("buildings/house/house_1_0", Vector3(15.5, 0, 19.5), -60.0)
	_place("buildings/house/house_2_0", Vector3(11.5, 0, 16), -20.0)
	_place("props/fire_bowl", Vector3(5.2, 0, 23.4))
	_place("props/cart", Vector3(8.6, 0, 20.4), 40.0)
	_place("props/hay", Vector3(10.4, 0, 22.0))
	_place("props/barrels", Vector3(9.8, 0, 19.2))
	_place("props/log_pile", Vector3(12.2, 0, 21.0), 25.0)
	for at: Vector3 in [Vector3(-2.6, 0, 14.2), Vector3(2.6, 0, 14.2), Vector3(2.4, 0, 19.0), Vector3(-2.4, 0, 19.0)]:
		_place("props/torch_post", at)
		_light(at + Vector3(0, 2.0, 0), 5.0)
	_light(Vector3(5.2, 1.0, 23.4), 7.0)
	_people(&"ironguard", Vector3(-3.4, 0, 16.4), 90.0)
	_people(&"soldier", Vector3(3.6, 0, 16.6), -90.0)
	_people(&"stormcaller", Vector3(4.4, 0, 24.6), 150.0)
	_people(&"archer", Vector3(7.0, 0, 24.0), 80.0)


## A squad that stands about, as people with bones like everywhere up close.
func _people(id: StringName, at: Vector3, degrees: float) -> void:
	var data: UnitData = load("res://data/units/%s.tres" % id)
	var place := Node3D.new()
	place.position = at + Vector3.UP * _terrain.height_at(at.x, at.z)
	place.rotation_degrees.y = degrees
	add_child(place)
	var health := Health.new()
	place.add_child(health)
	var squad := Squad.new()
	place.add_child(squad)
	squad.setup(data, health, _material)
	if squad.rig():
		squad.rig().forced = true


func _light(at: Vector3, reach: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.62, 0.3)
	light.light_energy = 1.6
	light.omni_range = reach
	light.position = at + Vector3.UP * _terrain.height_at(at.x, at.z)
	add_child(light)
	_flames.append(light)


func _place(model: String, at: Vector3, degrees := 0.0) -> void:
	var visual := MeshInstance3D.new()
	visual.mesh = load("res://art/models/%s.res" % model)
	visual.material_override = _material
	visual.position = at + Vector3.UP * _terrain.height_at(at.x, at.z)
	visual.rotation_degrees.y = degrees
	add_child(visual)


func _plant() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 3
	var kinds: Array[Mesh] = [Forest.model_of(Forest.Kind.SPRUCE), Forest.model_of(Forest.Kind.OAK), Forest.model_of(Forest.Kind.PLUM)]
	for kind in kinds.size():
		var trees := MultiMesh.new()
		trees.transform_format = MultiMesh.TRANSFORM_3D
		trees.use_colors = true
		trees.mesh = kinds[kind]
		trees.instance_count = TREES / (kind + 2)
		for i in trees.instance_count:
			var at := Vector2.from_angle(random.randf() * TAU) * random.randf_range(27.0, 60.0)
			# Keep the view open.
			if at.y > 0.0 and absf(at.x) < 9.0 + at.y * 0.3:
				at.y = -at.y
			var basis_now := Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3.ONE * random.randf_range(0.9, 1.9))
			trees.set_instance_transform(i, Transform3D(basis_now, Vector3(at.x, _terrain.height_at(at.x, at.y) - 0.1, at.y)))
			trees.set_instance_color(i, Color.WHITE)
		var visual := MultiMeshInstance3D.new()
		visual.multimesh = trees
		visual.material_override = Forest.MATERIAL
		add_child(visual)
