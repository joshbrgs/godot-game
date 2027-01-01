class_name Waterfall
extends Node3D
## Water that goes over the edge of a plateau and down into the pool: a sheet that bends over and falls, foam where it lands,
## and spray. z is the way it falls. See [LandForms].

const ACROSS := 10
const DOWN := 18
## How far out it lands, by the square root of how high it falls.
const THROW := 0.55
## How much of it lies on the brook before the edge.
const BEFORE := 2.6


func setup(height: float, width: float) -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/waterfall.gdshader")
	material.set_shader_parameter(&"height", height)
	var sheet := MeshInstance3D.new()
	sheet.name = "Sheet"
	sheet.mesh = _sheet(height, width)
	sheet.material_override = material
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sheet)
	var out := THROW * sqrt(height)
	var foam := MeshInstance3D.new()
	foam.name = "Foam"
	var disc := PlaneMesh.new()
	disc.size = Vector2(width + 4.0, 6.0)
	foam.mesh = disc
	foam.material_override = ShaderMaterial.new()
	(foam.material_override as ShaderMaterial).shader = preload("res://shaders/waterfall_foam.gdshader")
	foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	foam.position = Vector3(0, -height + 0.05, out + 1.0)
	add_child(foam)
	var spray := MultiMeshInstance3D.new()
	spray.name = "Spray"
	spray.multimesh = MultiMesh.new()
	spray.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	var puff := QuadMesh.new()
	puff.size = Vector2.ONE * 2.4
	spray.multimesh.mesh = puff
	spray.multimesh.instance_count = 9
	for i in 9:
		spray.multimesh.set_instance_transform(i, Transform3D(Basis(), Vector3((i / 8.0 - 0.5) * (width + 0.6), 0.5 + 0.35 * (i % 3), 0.25 * (i % 2))))
	spray.material_override = ShaderMaterial.new()
	(spray.material_override as ShaderMaterial).shader = preload("res://shaders/waterfall_spray.gdshader")
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spray.custom_aabb = AABB(Vector3(-width, -1, -2), Vector3(width * 2.0, 5, 5))
	spray.position = Vector3(0, -height, out + 0.3)
	add_child(spray)


## UV.x goes across, and UV.y is how many metres down the water came.
func _sheet(height: float, width: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in DOWN + 1:
		for column in ACROSS + 1:
			var across := float(column) / ACROSS - 0.5
			var at := _along(float(row) / DOWN, height)
			# It draws together a little as it falls, and the middle is ahead.
			var narrow := lerpf(1.0, 0.86, smoothstep(0.0, height, -at.y))
			var ahead := (0.25 - across * across) * 1.1 * smoothstep(0.0, 1.5, -at.y)
			tool.set_uv(Vector2(float(column) / ACROSS, BEFORE + at.z if at.y > -0.02 else BEFORE - at.y))
			tool.add_vertex(Vector3(across * width * narrow, at.y + 0.03, at.z + ahead))
	for row in DOWN:
		for column in ACROSS:
			var a := row * (ACROSS + 1) + column
			var b := a + ACROSS + 1
			for index: int in [a, a + 1, b, a + 1, b + 1, b]:
				tool.add_index(index)
	tool.generate_normals()
	return tool.commit()


## First along the brook, then over the edge like anything thrown.
func _along(part: float, height: float) -> Vector3:
	var level := 0.22
	if part < level:
		return Vector3(0, 0, -BEFORE * (1.0 - part / level))
	var fallen := (part - level) / (1.0 - level)
	return Vector3(0, -height * fallen * fallen, THROW * sqrt(height) * fallen)
