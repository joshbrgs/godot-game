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


func _build_hold() -> void:
	_place("buildings/keep_3", Vector3(0, 0, -3))
	_place("buildings/barracks_2", Vector3(-9, 0, 3), 30.0)
	_place("buildings/market_2", Vector3(8.5, 0, 4), -20.0)
	_place("buildings/shrine_2", Vector3(9, 0, -5))
	_place("buildings/tavern_1", Vector3(-10, 0, -7), 20.0)
	for i in range(-RING, RING + 1):
		var gate := i == 0
		_place("buildings/gate_3" if gate else "buildings/wall_3", Vector3(i * 2, 0, 12))
		if absi(i) == 2:
			_place("buildings/ballista_tower", Vector3(i * 2, 3.45, 12), 180.0)
		elif absi(i) == 6:
			_place("buildings/arrow_tower", Vector3(i * 2, 3.45, 12))
	for side: float in [-1.0, 1.0]:
		for i in 9:
			_place("buildings/wall_3", Vector3(side * RING * 2, 0, 10 - i * 2))
		# A column of soldiers on either side of the way in.
		for i in 5:
			_place("units/ironguard" if i % 2 == 0 else "units/soldier", Vector3(side * 2.6, 0, 15.5 + i * 1.7), 180.0)
	_place("units/rider", Vector3(0, 0, 19), 160.0)
	_place("units/stormcaller", Vector3(-4.4, 0, 21), 150.0)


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
	var kinds: Array[Mesh] = [Forest.MODELS[Forest.Kind.SPRUCE], Forest.MODELS[Forest.Kind.PINE], Forest.MODELS[Forest.Kind.BIRCH]]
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
