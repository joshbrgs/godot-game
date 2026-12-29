class_name Undergrowth
extends Node3D
## Grass and ferns right around a captain. The same few squares of it are moved along, and their shader puts each clump
## on the ground, or hides it where none grows, so that nothing has to be kept for the rest of the map.

## Side of a square, in metres.
const SIDE := 8.0
const SHADER := preload("res://shaders/undergrowth.gdshader")
const BEAMS := preload("res://shaders/beams.gdshader")
const FERNS := preload("res://shaders/ferns.gdshader")


class Layer:
	var reach := 0.0
	## Closer than this another layer takes over.
	var from := 0.0
	var clumps: MultiMesh
	var material: ShaderMaterial
	var squares: Array[MultiMeshInstance3D] = []


var _layers: Array[Layer] = []
var _game: Match
var _at := Vector2i.MAX


func setup(game: Match) -> void:
	_game = game
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Settings.changed.connect(_plant)
	_plant()


## How much one sees of the light that falls through the trees.
func set_beams(strength: float, color: Color) -> void:
	for layer in _layers:
		if layer.material.shader == BEAMS:
			layer.material.set_shader_parameter(&"strength", strength)
			layer.material.set_shader_parameter(&"color", color)


## Moves what has fallen behind to the front.
func follow(eyes: Vector3) -> void:
	for layer in _layers:
		layer.material.set_shader_parameter(&"eyes", Vector2(eyes.x, eyes.z))
	var at := Vector2i((Vector2(eyes.x, eyes.z) / SIDE).floor())
	if at == _at:
		return
	_at = at
	for layer in _layers:
		var side := int(sqrt(layer.squares.size()))
		for i in layer.squares.size():
			var place := Vector2i(i % side, i / side)
			# Each keeps to every so many-th square of the land.
			var square := place + Vector2i(((Vector2(at - place) / side).round()) * side)
			var middle := (Vector2(square) + Vector2.ONE * 0.5) * SIDE
			layer.squares[i].position = Vector3(middle.x, _game.terrain.ground_height_at(middle.x, middle.y), middle.y)


func _plant() -> void:
	for layer in _layers:
		for square in layer.squares:
			square.queue_free()
	_layers.clear()
	_at = Vector2i.MAX
	if Settings.woods == 0:
		return
	var rich := Settings.woods == 2
	_add("grass", SHADER, 620 if rich else 300, 0.0, 15.0 if rich else 9.0)
	_add("grass_far", SHADER, 300 if rich else 150, 15.0 if rich else 9.0, 46.0 if rich else 26.0)
	_add("fern", FERNS, 60 if rich else 26, 0.0, 40.0 if rich else 24.0)
	if rich:
		_add("beam", BEAMS, 9, 0.0, 44.0)


func _add(model: String, shader: Shader, count: int, from: float, reach: float) -> void:
	var layer := Layer.new()
	layer.reach = reach
	layer.from = from
	layer.material = ShaderMaterial.new()
	layer.material.shader = shader
	_game.terrain.describe_to(layer.material)
	layer.material.set_shader_parameter(&"bare", _game.scenery.bare_texture)
	layer.material.set_shader_parameter(&"reach", reach)
	layer.material.set_shader_parameter(&"from", from)
	if shader == FERNS:
		layer.material.set_shader_parameter(&"leaves", preload("res://art/textures/leaves.png"))
	layer.clumps = MultiMesh.new()
	layer.clumps.transform_format = MultiMesh.TRANSFORM_3D
	layer.clumps.mesh = QuadMesh.new() if shader == BEAMS else load("res://art/models/woods/%s.res" % model)
	layer.clumps.instance_count = count
	var random := RandomNumberGenerator.new()
	random.seed = count
	for i in count:
		# Spread evenly: the same steps never line up.
		var at := (Vector2(fposmod(i * 0.7548776662, 1.0), fposmod(i * 0.5698402910, 1.0)) - Vector2.ONE * 0.5) * SIDE
		var clump := Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3.ONE * random.randf_range(0.75, 1.25))
		layer.clumps.set_instance_transform(i, Transform3D(clump, Vector3(at.x, 0.0, at.y)))
	var across := int(ceilf(reach / SIDE)) * 2 + 1
	for i in across * across:
		var square := MultiMeshInstance3D.new()
		square.multimesh = layer.clumps
		square.material_override = layer.material
		square.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		square.custom_aabb = AABB(Vector3(-SIDE / 2.0, -5.0, -SIDE / 2.0), Vector3(SIDE, 10.0, SIDE)).grow(12.0 if shader == BEAMS else 1.0)
		add_child(square)
		layer.squares.append(square)
	_layers.append(layer)

