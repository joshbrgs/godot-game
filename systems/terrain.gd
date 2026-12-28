class_name Terrain
extends StaticBody3D
## Placeholder procedural heightfield, centred on the origin. Everything else uses
## only the query methods, so this can be swapped for authored maps later.

const SIZE := 128
## Matches the build grid so that every cell is one quad.
const SPACING := 2
const QUADS := SIZE / SPACING

@export var noise_seed := 7
@export var hill_height := 7.0

var _heights := PackedFloat32Array()


func _ready() -> void:
	_generate_heights()
	var faces := get_faces(bounds())
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	for i in range(0, faces.size(), 3):
		var normal := (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i]).normalized()
		var tint := Color("6b6357") if normal.y < 0.88 else Color("55703f")
		for j in 3:
			surface.set_color(tint)
			surface.add_vertex(faces[i + j])
	surface.generate_normals()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 1.0
	surface.set_material(material)
	($MeshInstance3D as MeshInstance3D).mesh = surface.commit()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	($CollisionShape3D as CollisionShape3D).shape = shape


func bounds() -> Rect2:
	return Rect2(-SIZE / 2.0, -SIZE / 2.0, SIZE, SIZE)


func height_at(x: float, z: float) -> float:
	var gx := clampf((x + SIZE / 2.0) / SPACING, 0.0, QUADS)
	var gz := clampf((z + SIZE / 2.0) / SPACING, 0.0, QUADS)
	var ix := mini(int(gx), QUADS - 1)
	var iz := mini(int(gz), QUADS - 1)
	var fx := gx - ix
	var fz := gz - iz
	var h00 := _vertex(ix, iz).y
	var h11 := _vertex(ix + 1, iz + 1).y
	# Same diagonal as get_faces(), so units stand exactly on the visible surface.
	if fx >= fz:
		var h10 := _vertex(ix + 1, iz).y
		return h00 + fx * (h10 - h00) + fz * (h11 - h10)
	var h01 := _vertex(ix, iz + 1).y
	return h00 + fz * (h01 - h00) + fx * (h11 - h01)


## Lowest (x) and highest (y) ground in a grid-aligned area.
func height_range(area: Rect2) -> Vector2:
	var result := Vector2(INF, -INF)
	var quads := _quads_in(area)
	for iz in range(quads.position.y, quads.end.y + 1):
		for ix in range(quads.position.x, quads.end.x + 1):
			var height := _vertex(ix, iz).y
			result = Vector2(minf(result.x, height), maxf(result.y, height))
	return result


## Triangles of all quads touching [param area].
func get_faces(area: Rect2) -> PackedVector3Array:
	var faces := PackedVector3Array()
	var quads := _quads_in(area)
	for iz in range(quads.position.y, quads.end.y):
		for ix in range(quads.position.x, quads.end.x):
			var a := _vertex(ix, iz)
			var b := _vertex(ix + 1, iz)
			var c := _vertex(ix + 1, iz + 1)
			var d := _vertex(ix, iz + 1)
			faces.append_array([a, b, c, a, c, d])
	return faces


func _quads_in(area: Rect2) -> Rect2i:
	var offset := Vector2.ONE * SIZE / 2.0
	var from := Vector2i(((area.position + offset) / SPACING).floor())
	var to := Vector2i(((area.end + offset) / SPACING).ceil())
	return Rect2i(from, to - from).intersection(Rect2i(0, 0, QUADS, QUADS))


func _vertex(ix: int, iz: int) -> Vector3:
	return Vector3(ix * SPACING - SIZE / 2.0, _heights[iz * (QUADS + 1) + ix], iz * SPACING - SIZE / 2.0)


func _generate_heights() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = noise_seed
	noise.frequency = 0.018
	_heights.resize((QUADS + 1) * (QUADS + 1))
	for iz in QUADS + 1:
		for ix in QUADS + 1:
			var x := ix * SPACING - SIZE / 2.0
			var z := iz * SPACING - SIZE / 2.0
			var hill := smoothstep(0.1, 0.4, noise.get_noise_2d(x, z)) * hill_height
			var bumps := noise.get_noise_2d(x * 4.0, z * 4.0) * 0.4
			# Keep the starting area in the middle flat.
			var open := smoothstep(16.0, 30.0, Vector2(x, z).length())
			_heights[iz * (QUADS + 1) + ix] = (hill + bumps) * open
