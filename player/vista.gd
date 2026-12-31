class_name Vista
extends MeshInstance3D
## Foothills and high ranges all around the map, so that the land goes on in first person. Only for looks.

## Metres between points along the edge of the map, and how far out from there each ring is.
const SPACING := 6.0
const RINGS: Array[float] = [0, 6, 14, 26, 42, 60, 78, 97, 117, 138, 160, 183, 207, 232, 258, 285, 313, 342, 372, 403, 436, 470]
const PEAKS := 230.0
const FOOTHILLS := 14.0
const SHADER := preload("res://shaders/vista.gdshader")


func setup(terrain: Terrain) -> void:
	var ridges := FastNoiseLite.new()
	ridges.seed = 3
	ridges.frequency = 0.0034
	ridges.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	ridges.fractal_octaves = 4
	ridges.fractal_gain = 0.42
	var rolling := FastNoiseLite.new()
	rolling.frequency = 0.012
	var half := terrain.size / 2.0
	var steps := int(terrain.size / SPACING)
	var around := steps * 4
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in around + 1:
		var along := -half + terrain.size * float(n % steps) / steps
		var edge: Vector2 = [Vector2(along, -half), Vector2(half, along), Vector2(-along, half), Vector2(-half, -along)][n / steps % 4]
		var level := maxf(terrain.ground_height_at(edge.x, edge.y), Terrain.WATER_LEVEL + 0.05)
		for ring in RINGS:
			var at := edge * (1.0 + ring / half)
			var ridge := ridges.get_noise_2d(at.x, at.y) * 0.5 + 0.5
			var height := (FOOTHILLS * smoothstep(0.0, 90.0, ring) * (rolling.get_noise_2d(at.x, at.y) + 0.7)
					+ PEAKS * smoothstep(50.0, 330.0, ring) * lerpf(0.25, 1.0, ridge * ridge))
			tool.set_smooth_group(0)
			tool.add_vertex(Vector3(at.x, lerpf(level, height, smoothstep(0.0, 40.0, ring)), at.y))
	var wide := RINGS.size()
	for n in around:
		for ring in wide - 1:
			var a := n * wide + ring
			for index: int in [a, a + 1, a + wide + 1, a, a + wide + 1, a + wide]:
				tool.add_index(index)
	tool.generate_normals()
	mesh = tool.commit()
	var look := ShaderMaterial.new()
	look.shader = SHADER
	look.set_shader_parameter(&"ground", Settings.ground_texture())
	Settings.detail_changed.connect(func() -> void: look.set_shader_parameter(&"ground", Settings.ground_texture()))
	for kind: String in ["grass", "rock", "snow"]:
		look.set_shader_parameter(kind + "_color", Terrain.COLORS[Terrain.Ground[kind.to_upper()]])
	material_override = look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
