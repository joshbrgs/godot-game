class_name Vista
extends MeshInstance3D
## What lies beyond the map: foothills and high ranges, or where the map ends in the sea, open water with isles far off. Only
## for looks. From above it is low, like all mountains.

## Metres between points along the edge of the map, and how far out from there each ring is.
const SPACING := 6.0
const RINGS: Array[float] = [0, 6, 14, 26, 42, 60, 78, 97, 117, 138, 160, 183, 207, 232, 258, 285, 313, 342, 372, 403, 436, 470]
const PEAKS := 230.0
const FOOTHILLS := 14.0
const SEA_BED := -9.0
## How high the mountains at the edge of the map are behind it.
const RANGE := 105.0
## Points to either side along the edge over which land turns to sea.
const SHORES := 5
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
	var edges := PackedVector2Array()
	var wet := PackedFloat32Array()
	for n in around:
		var along := -half + terrain.size * float(n % steps) / steps
		edges.append([Vector2(along, -half), Vector2(half, along), Vector2(-along, half), Vector2(-half, -along)][n / steps % 4])
		wet.append(float(terrain.ground_height_at(edges[n].x, edges[n].y) < Terrain.WATER_LEVEL))
	# A river that runs into the hills is no sea.
	var is_coast := terrain.has_coast()
	for n in around + 1:
		var edge := edges[n % around]
		var sea := 0.0
		for other in range(-SHORES, SHORES + 1):
			sea += wet[posmod(n + other, around)] / (SHORES * 2.0 + 1.0) if is_coast else 0.0
		sea = smoothstep(0.15, 0.85, sea)
		var level := terrain.full_height_at(edge.x, edge.y)
		if not is_coast:
			level = maxf(level, Terrain.WATER_LEVEL + 0.05)
		for ring in RINGS:
			var at := edge * (1.0 + ring / half)
			var ridge := ridges.get_noise_2d(at.x, at.y) * 0.5 + 0.5
			var height := (FOOTHILLS * smoothstep(0.0, 90.0, ring) * (rolling.get_noise_2d(at.x, at.y) + 0.7)
					+ PEAKS * smoothstep(50.0, 330.0, ring) * lerpf(0.25, 1.0, ridge * ridge))
			if is_coast:
				# The ranges go down to the sea again on the far side.
				var isles := SEA_BED + PEAKS * 0.7 * smoothstep(0.66, 0.95, ridge) * smoothstep(210.0, 330.0, ring)
				var range_height := RANGE * lerpf(0.45, 1.2, ridge) * smoothstep(200.0, 50.0, ring) + SEA_BED * smoothstep(120.0, 200.0, ring)
				height = lerpf(maxf(range_height, isles), isles, sea)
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
