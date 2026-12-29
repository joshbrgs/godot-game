extends SceneTree
## Grows the trees and plants of first person, which [Forest], [Scenery] and [Undergrowth] show there instead of the
## simple ones: tall trunks with bark, and branches and leaves cut out of art/textures/leaves.png. Each tree has a
## second model for further away. Run with
##   godot --headless --path . -s res://tools/build_woods.gd
##
## Surface 0 is bark or stems, surface 1 leaves. UV2.x is the picture, UV2.y how much it bends in the wind.

enum Leaf { PINE, SPRUCE, BIRCH, OAK, FERN, BUSH }
enum Bark { PINE, BIRCH, OAK, STONE }

const BARK_MATERIAL := "res://art/woods/bark.tres"
const LEAF_MATERIAL := "res://art/woods/leaves.tres"

var _random := RandomNumberGenerator.new()
var _tools: Array[SurfaceTool] = []
var _triangles := 0
## Where the crown is, so that its leaves are lit as one round thing.
var _crown := Vector3.ZERO
var _bend := 0.0


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://art/models/woods")
	for kind: String in ["pine", "spruce", "birch", "oak", "dead_tree"]:
		for far in [false, true]:
			_grow(kind + ("_far" if far else ""), "_" + kind, far)
	for kind: String in ["fern", "bush", "daisies", "poppies", "bluebells", "rock", "sapling"]:
		_grow(kind, "_" + kind, false)
	for blades: Array in [["grass", 9, 2, 0.02], ["grass_far", 6, 1, 0.045]]:
		_save_grass(blades[0], blades[1], blades[2], blades[3])
	quit()


func _grow(id: String, how: String, far: bool) -> void:
	_random.seed = 11
	_tools = [SurfaceTool.new(), SurfaceTool.new()]
	_triangles = 0
	for tool in _tools:
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	call(how, far)
	var mesh := ArrayMesh.new()
	for i in 2:
		var arrays := _tools[i].commit_to_arrays()
		if arrays[Mesh.ARRAY_VERTEX] == null or arrays[Mesh.ARRAY_VERTEX].is_empty():
			continue
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, load([BARK_MATERIAL, LEAF_MATERIAL][i]))
	assert(ResourceSaver.save(mesh, "res://art/models/woods/%s.res" % id, ResourceSaver.FLAG_COMPRESS) == OK)
	print("%s: %d triangles" % [id, _triangles])


# Trees -----------------------------------------------------------------------------------------------------------

## A tall one with a long bare trunk.
func _pine(far: bool) -> void:
	_bend = 0.0016
	_crown = Vector3(0, 8.6, 0)
	var top := Vector3(0.25, 12.2, 0.1)
	_trunk([Vector3(0, -0.4, 0), Vector3(0.04, 0.5, 0), Vector3(0.16, 4.2, 0.08), Vector3(0.1, 8.0, 0.12), top],
			[0.36, 0.23, 0.18, 0.12, 0.03], Bark.PINE, 4 if far else 8)
	if not far:
		for i in 9: # What is left of lower branches.
			var from := Vector3(0.12, 2.2 + 0.42 * i, 0.06)
			_limb(from, from + _way(i * 2.4, -0.1) * _random.randf_range(0.3, 0.9), 0.025, 0.006, Bark.PINE, 3)
	var count := 11 if far else 40
	for i in count:
		var t := (i + 0.5) / count
		var high := lerpf(5.6, 11.6, t)
		var long := 2.5 * pow(sin(PI * lerpf(0.24, 0.93, t)), 0.8) * _random.randf_range(0.8, 1.15)
		var from := Vector3(0.12, high, 0.1)
		_branch(from, _way(i * 2.4, lerpf(-0.05, 0.65, t)), long, long * (1.5 if far else 0.95), Leaf.PINE, lerpf(0.72, 1.08, t), 0.12, far)
	_branch(top - Vector3.UP * 1.3, Vector3.UP, 1.7, 1.5, Leaf.PINE, 1.1, 0.0, far)


## Dense, with branches that hang down almost to the ground.
func _spruce(far: bool) -> void:
	_bend = 0.0014
	_crown = Vector3(0, 5.5, 0)
	_trunk([Vector3(0, -0.4, 0), Vector3(0, 0.4, 0), Vector3(0.05, 6.0, 0), Vector3(0, 11.6, 0)], [0.32, 0.22, 0.13, 0.02], Bark.PINE, 4 if far else 7)
	var count := 14 if far else 58
	for i in count:
		var t := (i + 0.5) / count
		var long := lerpf(2.6, 0.55, pow(t, 0.85)) * _random.randf_range(0.82, 1.12)
		_branch(Vector3(0, lerpf(1.7, 11.0, t), 0), _way(i * 2.4, lerpf(-0.22, 0.4, t)), long, long * (1.5 if far else 0.9), Leaf.SPRUCE,
				lerpf(0.68, 1.12, t), 0.2, far)
	_branch(Vector3(0, 10.4, 0), Vector3.UP, 1.6, 0.9, Leaf.SPRUCE, 1.1, 0.0, far)


func _birch(far: bool) -> void:
	_bend = 0.0026
	_crown = Vector3(0, 6.4, 0)
	_trunk([Vector3(0, -0.3, 0), Vector3(0.05, 0.5, 0), Vector3(0.3, 4.0, 0.1), Vector3(0.2, 7.0, 0.3), Vector3(0.35, 9.0, 0.3)],
			[0.2, 0.13, 0.1, 0.06, 0.015], Bark.BIRCH, 4 if far else 7)
	var count := 9 if far else 30
	for i in count:
		var t := (i + 0.5) / count
		var from := Vector3(0.25, lerpf(3.4, 8.6, t), 0.18)
		var long := lerpf(2.1, 1.0, t) * _random.randf_range(0.8, 1.15)
		var way := _way(i * 2.4, lerpf(0.35, 0.9, t))
		if not far:
			_limb(from, from + way * long * 0.45, 0.028, 0.012, Bark.BIRCH, 3)
		_branch(from + way * long * (0.0 if far else 0.25), way, long, long * (1.5 if far else 1.0), Leaf.BIRCH, lerpf(0.8, 1.12, t), 0.35, far)


func _oak(far: bool) -> void:
	_bend = 0.0012
	_crown = Vector3(0, 5.6, 0)
	_trunk([Vector3(0, -0.4, 0), Vector3(0, 0.35, 0), Vector3(0.1, 1.8, 0.05), Vector3(0.05, 3.2, 0.1)], [0.66, 0.42, 0.34, 0.3], Bark.OAK, 5 if far else 9)
	for i in 6:
		var from := Vector3(0.05, 2.7 + 0.1 * i, 0.1)
		var way := _way(i * TAU / 6.0 + 0.3, 0.55 + 0.5 * (i % 2))
		var elbow := from + way * 1.7
		var end := elbow + (way + Vector3.UP * 0.35).normalized() * 1.7
		_limb(from, elbow, 0.2, 0.13, Bark.OAK, 3 if far else 6)
		if not far:
			_limb(elbow, end, 0.13, 0.04, Bark.OAK, 5)
		for j in (2 if far else 9):
			var at := elbow.lerp(end, 0.15 + 0.85 * (j / (1.0 if far else 8.0)))
			var out := (way + _way(j * 2.4 + i, _random.randf_range(-0.2, 1.1)) * 1.1).normalized()
			var long := _random.randf_range(1.5, 2.0) * (1.5 if far else 1.0)
			_branch(at, out, long, long * 1.05, Leaf.OAK, clampf(0.62 + 0.09 * (at.y + out.y - 2.0), 0.6, 1.12), 0.2, far)
	for j in (3 if far else 9):
		var long := _random.randf_range(1.6, 2.1) * (1.4 if far else 1.0)
		_branch(Vector3(0, 5.2, 0), _way(j * 2.4, 0.9), long, long, Leaf.OAK, 1.1, 0.1, far)


func _dead_tree(far: bool) -> void:
	_bend = 0.0008
	_trunk([Vector3(0, -0.4, 0), Vector3(0.05, 0.4, 0), Vector3(0.3, 3.6, 0.1), Vector3(0.15, 7.4, 0.35)], [0.4, 0.25, 0.17, 0.03], Bark.OAK, 4 if far else 7)
	for i in (5 if far else 13):
		var from := Vector3(0.24, 2.0 + 0.38 * i, 0.12)
		var end := from + _way(i * 2.4, _random.randf_range(0.1, 0.7)) * _random.randf_range(0.8, 2.0)
		_limb(from, end, 0.055, 0.012, Bark.OAK, 3 if far else 4)
		if not far:
			_limb(from.lerp(end, 0.55), end + _way(i * 2.4 + 1.0, 0.8) * 0.6, 0.025, 0.006, Bark.OAK, 3)


# Plants ----------------------------------------------------------------------------------------------------------

func _fern(_far: bool) -> void:
	_bend = 0.12
	_crown = Vector3(0, -0.3, 0)
	for i in 9:
		var long := _random.randf_range(0.55, 0.8)
		_branch(Vector3.ZERO, _way(i * 2.4, _random.randf_range(0.5, 1.1)), long, long * 0.62, Leaf.FERN, _random.randf_range(0.8, 1.1), 0.75, false, true)


func _bush(_far: bool) -> void:
	_bend = 0.03
	_crown = Vector3(0, 0.2, 0)
	for i in 14:
		var long := _random.randf_range(0.7, 1.05)
		_branch(Vector3(0, 0.05, 0) + _way(i * 2.4, 0.0) * 0.12, _way(i * 2.4, _random.randf_range(0.35, 1.3)), long, long * 0.95, Leaf.BUSH,
				_random.randf_range(0.75, 1.1), 0.15, false)


## A young spruce.
func _sapling(_far: bool) -> void:
	_bend = 0.02
	_crown = Vector3(0, 0.5, 0)
	_limb(Vector3.ZERO, Vector3(0, 1.6, 0), 0.03, 0.006, Bark.PINE, 4)
	for i in 20:
		var t := (i + 0.5) / 20.0
		var long := lerpf(0.75, 0.2, t) * _random.randf_range(0.85, 1.1)
		_branch(Vector3(0, lerpf(0.12, 1.45, t), 0), _way(i * 2.4, lerpf(0.0, 0.6, t)), long, long * 0.9, Leaf.SPRUCE, lerpf(0.75, 1.15, t), 0.15, false, true)
	_branch(Vector3(0, 1.3, 0), Vector3.UP, 0.45, 0.25, Leaf.SPRUCE, 1.15, 0.0, false, true)


func _daisies(_far: bool) -> void:
	_flowers(Color("dedacb"), Color("c79a2e"), 9, 0.028, 0.9)


func _poppies(_far: bool) -> void:
	_flowers(Color("a93a28"), Color("26201d"), 5, 0.04, 0.35)


func _bluebells(_far: bool) -> void:
	_flowers(Color("5d64b4"), Color("8d92d8"), 6, 0.022, -0.5)


## Stems with a ring of petals, which open up less with a smaller [param open].
func _flowers(petals: Color, heart: Color, count: int, size: float, open: float) -> void:
	_bend = 0.4
	for i in 11:
		var foot := _way(i * 2.4, 0.0) * 0.13 * sqrt(i)
		var head := foot + Vector3(_random.randf_range(-0.05, 0.05), _random.randf_range(0.2, 0.36), _random.randf_range(-0.05, 0.05))
		var across := _way(i * 1.3, 0.0) * 0.004
		_face([foot - across, foot + across, head + across, head - across], Color("55683a"), Vector3.UP)
		for j in count:
			var turn := TAU * j / count + i
			var out := (_way(turn, 0.0) + Vector3.UP * (1.0 - open)).normalized() if open > 0.0 else (_way(turn, 0.0) * 0.7 + Vector3.DOWN).normalized()
			var side := _way(turn + PI / 2.0, 0.0) * size * 0.42
			var tip := head + out * size
			_face([head, head + out * size * 0.6 - side, tip, head + out * size * 0.6 + side], petals.darkened(0.12 * (j % 2)), Vector3.UP)
		for j in 3:
			var a := head + _way(TAU * j / 3.0, 0.4) * size * 0.3
			var b := head + _way(TAU * (j + 1) / 3.0, 0.4) * size * 0.3
			_face([a, b, head + Vector3.UP * size * 0.35, head + Vector3.UP * size * 0.35], heart, Vector3.UP)


## Boulders, half sunk in.
func _rock(_far: bool) -> void:
	_bend = 0.0
	var noise := FastNoiseLite.new()
	noise.frequency = 0.9
	for stone: Array in [[Vector3(0, 0.02, 0), 0.5], [Vector3(0.55, -0.02, 0.2), 0.24], [Vector3(-0.3, -0.03, 0.5), 0.17]]:
		var sphere := SphereMesh.new()
		sphere.radial_segments = 12
		sphere.rings = 7
		var arrays := sphere.get_mesh_arrays()
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for index: int in arrays[Mesh.ARRAY_INDEX]:
			var way := points[index].normalized()
			var at: Vector3 = way * stone[1] * (1.0 + 0.55 * noise.get_noise_3dv(way * 1.3 + stone[0] * 9.0)) * Vector3(1.15, 0.72, 0.9)
			# Cut off flat here and there.
			at.y = minf(at.y, stone[1] * 0.46 + at.x * 0.2)
			_point(0, at + stone[0], way, Vector2(way.x + way.z, way.y) * 0.8, Bark.STONE, Color("d8d8d2").lerp(Color("8a9a62"), smoothstep(0.5, 1.0, way.y) * 0.7))
		_triangles += arrays[Mesh.ARRAY_INDEX].size() / 3


## Blades in a clump. The colour is only how far up it is: undergrowth.gdshader does the rest.
func _save_grass(id: String, count: int, parts: int, wide: float) -> void:
	_random.seed = 5
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_triangles = 0
	for i in count:
		var foot := _way(i * 2.4, 0.0) * 0.17 * sqrt(float(i) / count)
		var way := _way(_random.randf() * TAU, 0.0)
		var side := _way(_random.randf() * TAU, 0.0) * wide * _random.randf_range(0.7, 1.1)
		var high := _random.randf_range(0.55, 1.0)
		var lean := _random.randf_range(0.1, 0.5)
		var rows: Array[PackedVector3Array] = []
		for part in parts + 1:
			var t := float(part) / parts
			var at := foot + Vector3.UP * high * t * (1.0 - 0.18 * lean * t) + way * lean * high * t * t
			var half := side * (1.0 - t * t * 0.9) * 0.5
			rows.append([at - half, at + half] if part < parts else [at])
		for part in parts:
			var a := rows[part]
			var b := rows[part + 1]
			var corners: Array[Vector3] = [a[0], a[1], b[0]]
			if b.size() > 1:
				corners.append_array([a[1], b[1], b[0]])
			for corner in corners:
				tool.set_normal((Vector3.UP + way * 0.25).normalized())
				tool.set_uv(Vector2(float(i) / count, clampf(corner.y / high, 0.0, 1.0)))
				tool.add_vertex(corner)
			_triangles += corners.size() / 3
	assert(ResourceSaver.save(tool.commit(), "res://art/models/woods/%s.res" % id, ResourceSaver.FLAG_COMPRESS) == OK)
	print("%s: %d triangles" % [id, _triangles])


# Parts -----------------------------------------------------------------------------------------------------------

static func _way(turn: float, rise: float) -> Vector3:
	return Vector3(sin(turn), rise, cos(turn)).normalized()


func _trunk(points: Array[Vector3], radii: Array[float], bark: Bark, sides: int) -> void:
	var up := 0.0
	for i in points.size() - 1:
		up = _tube(points[i], points[i + 1], radii[i], radii[i + 1], bark, sides, up)


func _limb(from: Vector3, to: Vector3, wide: float, thin: float, bark: Bark, sides: int) -> void:
	_tube(from, to, wide, thin, bark, sides, 0.0)


func _tube(from: Vector3, to: Vector3, wide: float, thin: float, bark: Bark, sides: int, up: float) -> float:
	var way := (to - from).normalized()
	# Rings lie flat along a trunk, so that its pieces meet.
	var flat := absf(way.y) > 0.9
	var side := Vector3.RIGHT if flat else way.cross(Vector3.UP).normalized()
	var other := Vector3.BACK if flat else way.cross(side).normalized()
	var next := up + from.distance_to(to) / 1.6
	# Whole pictures around it, so without a seam.
	var around := maxf(roundf(TAU * wide / 0.9), 1.0)
	for i in sides:
		var corners: Array[Array] = []
		for step: Array in [[i, 0], [i + 1, 0], [i + 1, 1], [i, 1]]:
			var angle: float = TAU * step[0] / sides
			var out := side * cos(angle) + other * sin(angle)
			corners.append([(to if step[1] else from) + out * (thin if step[1] else wide), out, Vector2(around * step[0] / sides, -next if step[1] else -up)])
		for index: int in ([0, 1, 2, 0, 2, 3] if (corners[1][0] - corners[0][0]).cross(corners[2][0] - corners[0][0]).dot(corners[0][1]) < 0.0 else [0, 2, 1, 0, 3, 2]):
			var corner := corners[index]
			_point(0, corner[0], corner[1], corner[2], bark, Color.WHITE)
		_triangles += 2
	return next


## Cut out of a picture: two halves that meet along its stem, which hangs down by [param droop] towards the tip.
func _branch(from: Vector3, way: Vector3, long: float, wide: float, leaf: Leaf, shade: float, droop: float, far := false, whole := false) -> void:
	var side := way.cross(Vector3.UP)
	side = Vector3.RIGHT if side.length() < 0.1 else side.normalized()
	var up := side.cross(way).normalized()
	var roll := _random.randf_range(-0.5, 0.5)
	side = side.rotated(way, roll)
	up = up.rotated(way, roll)
	var parts := 1 if far else (3 if whole else 2)
	for half: float in ([1.0, -1.0] if not far else [0.0]):
		for part in parts:
			var corners: Array[Array] = []
			for step: Array in [[0, part], [1, part], [1, part + 1], [0, part + 1]]:
				var t := float(step[1]) / parts
				var at := from + way * long * t + Vector3.DOWN * droop * long * t * t
				var u := 0.5
				if far:
					u = step[0]
					at += side * wide * (step[0] - 0.5)
				else:
					u = 0.5 + 0.5 * half * step[0]
					# The halves hang down a little from the stem.
					at += (side * half - up * 0.35) * wide * 0.5 * step[0]
				corners.append([at, Vector2(u, 1.0 - t)])
			for index: int in [0, 1, 2, 0, 2, 3]:
				var at: Vector3 = corners[index][0]
				var normal := ((at - _crown).normalized() + up * 0.8).normalized()
				# Dark inside of the crown.
				var deep := lerpf(0.62, 1.0, 1.0 - corners[index][1].y)
				var tone := shade * deep * _tone(from)
				_point(1, at, normal, corners[index][1], leaf, Color(tone, tone, tone))
			_triangles += 2


## Each branch a little different, but the same in both of its halves.
func _tone(at: Vector3) -> float:
	return 0.92 + 0.16 * fposmod(at.y * 7.3 + at.x * 3.1, 1.0)


func _face(corners: Array[Vector3], color: Color, normal: Vector3) -> void:
	for index: int in [0, 1, 2, 0, 2, 3]:
		_point(0, corners[index], normal, Vector2.ZERO, -1, color)
	_triangles += 2


func _point(surface: int, at: Vector3, normal: Vector3, uv: Vector2, picture: int, color: Color) -> void:
	var tool := _tools[surface]
	tool.set_normal(normal)
	tool.set_uv(uv)
	tool.set_uv2(Vector2(picture, _bend))
	tool.set_color(color)
	tool.add_vertex(at)
