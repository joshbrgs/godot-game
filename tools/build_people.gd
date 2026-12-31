extends SceneTree
## Makes the hair, beards and other features of people with bones, in art/models/people (the wolf's head and the troll's
## face come from Blender instead: art/blender/people_parts.py and tools/bake_people_parts.gd). Run it after changing
## something here:
##   godot --headless --path . -s res://tools/build_people.gd
## They sit on the Head bone of the Universal Animation Library's mannequin, like the helmets of build_models.gd: the
## origin at the bone, the face towards -z. Most are white, to be coloured by [Features]; the rest are in their own colours.

## Smoother than ModelKit's shapes, as the mannequin is smooth.
const SEGMENTS := 14
const RINGS := 7

## The mannequin's head is an egg about this big, around this middle.
const HEAD := Vector3(0.087, 0.138, 0.116)
const MIDDLE := Vector3(0, 0.122, 0.006)
const HAIR := Color.WHITE
const GOLD := Color("d6a53c")
const RUBY := Color("a8333a")
const BLACK := Color("1d1a18")
const LEATHER := Color("3b2a1e")
const BONE := Color("e6dcc4")
const EYES := Color("2a1e18")
const WHITES := Color("e8e2d6")
const LIPS := Color("5a3430")
const STRAW := Color("cfb06a")
const NOSE_TIP := Color("231c19")
const MOSS := Color("4f6a3a")
const LICHEN := Color("9aa070")
const ROCK := Color("6d6a62")
const SOCKET := Color("15110f")
const CLAW := Color("2a2420")
const DARK_LEATHER := Color("2c1f16")
const IRON := Color("7d858c")
const WOOD := Color("6a4a2c")


func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://art/models/people")
	for id: String in ["hair_short", "hair_long", "hair_tail", "hair_braid", "hair_topknot", "hair_mohawk",
			"beard_short", "beard_full", "beard_long", "moustache", "scar", "circlet", "eyepatch", "ears", "tusks", "face", "brows", "nose", "glow_eyes", "fangs", "hat_straw", "hood", "cap", "cape",
			"collar", "troll_lumps", "sunken", "rags", "mane", "tail", "claw", "pouch", "knife", "satchel", "amulet"]:
		var kit: Kit = call("_" + id)
		assert(ResourceSaver.save(kit.build(), "res://art/models/people/%s.res" % id, ResourceSaver.FLAG_COMPRESS) == OK)
		print("people/%s: %d triangles" % [id, kit.triangles()])
	quit()


## Shapes in vertex colours, put together into one mesh.
class Kit:
	var _vertices := PackedVector3Array()
	var _normals := PackedVector3Array()
	var _colors := PackedColorArray()
	var _indices := PackedInt32Array()
	var _frame := Transform3D.IDENTITY
	## Coarser balls, for small parts.
	var coarse := false

	func within(frame: Transform3D) -> Kit:
		_frame = frame
		return self

	## The middle of its bottom is at [param at].
	func ball(radius: float, at: Vector3, color: Color, stretch := 1.0) -> Kit:
		var mesh := SphereMesh.new()
		mesh.radius = radius
		mesh.height = radius * 2.0 * stretch
		mesh.radial_segments = 8 if coarse else SEGMENTS
		mesh.rings = 3 if coarse else RINGS
		return _add(mesh, Transform3D(Basis(), at + Vector3(0, radius * stretch, 0)), color)

	func box(size: Vector3, at: Vector3, color: Color, turn := Vector3.ZERO) -> Kit:
		var mesh := BoxMesh.new()
		mesh.size = size
		return _add(mesh, Transform3D(Basis.from_euler(turn * PI / 180.0), at) * Transform3D(Basis(), Vector3(0, size.y / 2.0, 0)), color)

	func cylinder(top: float, bottom: float, height: float, at: Vector3, color: Color, turn := Vector3.ZERO,
			segments := SEGMENTS) -> Kit:
		var mesh := CylinderMesh.new()
		mesh.top_radius = top
		mesh.bottom_radius = bottom
		mesh.height = height
		mesh.radial_segments = segments
		mesh.rings = 1
		return _add(mesh, Transform3D(Basis.from_euler(turn * PI / 180.0), at) * Transform3D(Basis(), Vector3(0, height / 2.0, 0)), color)

	func rod(from: Vector3, to: Vector3, radius: float, color: Color, segments := 8) -> Kit:
		var up := (to - from).normalized()
		var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
		var mesh := CylinderMesh.new()
		mesh.top_radius = radius
		mesh.bottom_radius = radius
		mesh.height = from.distance_to(to)
		mesh.radial_segments = segments
		mesh.rings = 1
		return _add(mesh, Transform3D(Basis(side, up, side.cross(up)), (from + to) / 2.0), color)

	## A sheet of cloth where [param shape] puts each point of it, from two shares (across and down), seen from both
	## sides, the inside a little darker.
	func sheet(shape: Callable, across: int, down: int, color: Color) -> Kit:
		var points := PackedVector3Array()
		for j in down + 1:
			for i in across + 1:
				points.append(_frame * (shape.call(float(i) / across, float(j) / down) as Vector3))
		for side: float in [1.0, -1.0]:
			var first := _vertices.size()
			for j in down + 1:
				for i in across + 1:
					var along := points[j * (across + 1) + mini(i + 1, across)] - points[j * (across + 1) + maxi(i - 1, 0)]
					var below := points[mini(j + 1, down) * (across + 1) + i] - points[maxi(j - 1, 0) * (across + 1) + i]
					var normal := along.cross(below).normalized() * side
					_vertices.append(points[j * (across + 1) + i] - normal * (0.003 if side < 0.0 else 0.0))
					_normals.append(normal)
					_colors.append(color if side > 0.0 else color.darkened(0.3))
			for j in down:
				for i in across:
					var k := first + j * (across + 1) + i
					var corners: Array[int] = []
					corners.assign([k, k + across + 2, k + 1, k, k + across + 1, k + across + 2] if side > 0.0
							else [k, k + 1, k + across + 2, k, k + across + 2, k + across + 1])
					for index in corners:
						_indices.append(index)
		return self

	func triangles() -> int:
		return _indices.size() / 3

	func build() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _vertices
		arrays[Mesh.ARRAY_NORMAL] = _normals
		arrays[Mesh.ARRAY_COLOR] = _colors
		arrays[Mesh.ARRAY_INDEX] = _indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh

	func _add(mesh: PrimitiveMesh, place: Transform3D, color: Color) -> Kit:
		var whole := _frame * place
		var arrays := mesh.get_mesh_arrays()
		var first := _vertices.size()
		var turn := whole.basis.inverse().transposed()
		for point: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			_vertices.append(whole * point)
			_colors.append(color)
		for normal: Vector3 in arrays[Mesh.ARRAY_NORMAL]:
			_normals.append((turn * normal).normalized())
		for index: int in arrays[Mesh.ARRAY_INDEX]:
			_indices.append(first + index)
		return self


## An egg around [param middle], this far out each way.
func _egg(kit: Kit, middle: Vector3, size: Vector3, color: Color) -> Kit:
	kit.within(Transform3D(Basis.from_scale(size), middle))
	kit.ball(1.0, Vector3(0, -1, 0), color)
	return kit.within(Transform3D.IDENTITY)


## Over the top and the back of the head, leaving the face.
## Only a stand-in: art/blender/hair.py fits the cap to the head, and puts it under the long hair, the tail and the plait.
func _hair_short() -> Kit:
	return _egg(Kit.new(), Vector3(0, 0.142, 0.021), Vector3(0.094, 0.15, 0.125), HAIR)


## Down to the shoulders behind, and over the ears.
func _hair_long() -> Kit:
	var kit := Kit.new()  # Over the cap of art/blender/hair.py.
	_egg(kit, Vector3(0, 0.03, 0.07), Vector3(0.085, 0.13, 0.07), HAIR)
	for side: float in [-1.0, 1.0]:
		_egg(kit, Vector3(0.07 * side, 0.06, 0.02), Vector3(0.03, 0.1, 0.07), HAIR)
	return kit


func _hair_tail() -> Kit:
	var kit := Kit.new()  # Over the cap of art/blender/hair.py.
	kit.ball(0.03, Vector3(0, 0.11, 0.13), HAIR)
	return kit.rod(Vector3(0, 0.14, 0.14), Vector3(0, -0.08, 0.17), 0.022, HAIR, 5)


## A plait down the back, in knots.
func _hair_braid() -> Kit:
	var kit := Kit.new()  # Over the cap of art/blender/hair.py.
	for i in 6:
		kit.ball(0.03 - i * 0.002, Vector3(0, 0.08 - i * 0.055, 0.135 + i * 0.006), HAIR, 1.3)
	return kit


## Shaved but for a knot on top.
func _hair_topknot() -> Kit:
	var kit := Kit.new()
	_egg(kit, Vector3(0, 0.25, 0.03), Vector3(0.035, 0.03, 0.035), HAIR)
	return kit.cylinder(0.02, 0.035, 0.07, Vector3(0, 0.27, 0.03), HAIR, Vector3(-20, 0, 0), 6)


## A ridge from the brow to the nape.
func _hair_mohawk() -> Kit:
	return _egg(Kit.new(), Vector3(0, 0.16, 0.035), Vector3(0.024, 0.135, 0.128), HAIR)


## Along the jaw and round the chin.
func _beard_short() -> Kit:
	return _egg(Kit.new(), Vector3(0, 0.04, -0.06), Vector3(0.076, 0.058, 0.058), HAIR)


func _beard_full() -> Kit:
	var kit := _egg(Kit.new(), Vector3(0, 0.035, -0.06), Vector3(0.083, 0.07, 0.066), HAIR)
	return _egg(kit, Vector3(0, -0.035, -0.09), Vector3(0.055, 0.06, 0.04), HAIR)


## A dwarf's: down to the belt, plaited at the end.
func _beard_long() -> Kit:
	var kit := _beard_full()
	_egg(kit, Vector3(0, -0.13, -0.11), Vector3(0.06, 0.11, 0.04), HAIR)
	for i in 3:
		kit.ball(0.022, Vector3(0, -0.24 - i * 0.04, -0.12), HAIR, 1.2)
	return kit


func _moustache() -> Kit:
	var kit := Kit.new()
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.05, 0.018, 0.02), Vector3(0.027 * side, 0.058, -0.108), HAIR, Vector3(0, 18 * side, -14 * side))
	return kit


## A short weal, laid on the skin by [Features] wherever it falls.
func _scar() -> Kit:
	var kit := Kit.new()
	kit.box(Vector3(0.009, 0.05, 0.005), Vector3(0, -0.025, 0), HAIR)
	for i in 3:
		kit.box(Vector3(0.022, 0.004, 0.006), Vector3(0, -0.017 + i * 0.012, 0), HAIR)
	return kit


## A lord's: a band of gold round the brow, with a stone in front.
func _circlet() -> Kit:
	var kit := Kit.new()
	kit.within(Transform3D(Basis.from_scale(Vector3(HEAD.x * 1.19, 1.0, HEAD.z * 1.15)), Vector3(0, 0.16, MIDDLE.z)))
	kit.cylinder(1.0, 1.0, 0.026, Vector3.ZERO, GOLD, Vector3.ZERO, 12)
	kit.within(Transform3D.IDENTITY)
	return kit.box(Vector3(0.026, 0.03, 0.012), Vector3(0, 0.158, -0.13), RUBY, Vector3(0, 0, 45))


## Over the right eye, on a strap round the head.
func _eyepatch() -> Kit:
	var kit := Kit.new()
	kit.within(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-14.0)) * Basis.from_scale(Vector3(HEAD.x * 1.04, 1.0, HEAD.z * 1.03)),
			Vector3(0, 0.12, MIDDLE.z)))
	kit.cylinder(1.0, 1.0, 0.012, Vector3.ZERO, LEATHER, Vector3.ZERO, 12)
	kit.within(Transform3D.IDENTITY)
	return _egg(kit, Vector3(0.033, 0.098, -0.103), Vector3(0.026, 0.022, 0.012), BLACK)


## Pointed, for goblins and elves: out to the sides and up behind.
func _ears() -> Kit:
	var kit := Kit.new()
	for side: float in [-1.0, 1.0]:
		kit.within(Transform3D(Basis.from_euler(Vector3(deg_to_rad(-25.0), 0, deg_to_rad(-62.0 * side))) * Basis.from_scale(Vector3(1.0, 1.0, 0.35)),
				Vector3(0.075 * side, 0.1, 0.03)))
		kit.cylinder(0.0, 0.032, 0.1, Vector3.ZERO, HAIR, Vector3.ZERO, 8)
	return kit.within(Transform3D.IDENTITY)


## An orc's, up from the lower jaw.
func _tusks() -> Kit:
	var kit := Kit.new()
	for side: float in [-1.0, 1.0]:
		kit.cylinder(0.0, 0.012, 0.05, Vector3(0.03 * side, 0.015, -0.098), BONE, Vector3(-18, 0, -10 * side), 8)
	return kit


## Where the face is at [param x] across and [param y] up, a little way out from it.
func _on_face(x: float, y: float, out := 0.0) -> Vector3:
	var share := 1.0 - pow(x / HEAD.x, 2.0) - pow((y - MIDDLE.y) / HEAD.y, 2.0)
	return Vector3(x, y, MIDDLE.z - HEAD.z * sqrt(maxf(share, 0.0)) - out)


## Eyes and a mouth, in their own colours.
func _face() -> Kit:
	var kit := Kit.new()
	kit.coarse = true
	for side: float in [-1.0, 1.0]:
		var eye := _on_face(0.031 * side, 0.1, -0.004)
		_egg(kit, eye, Vector3(0.015, 0.009, 0.006), WHITES)
		_egg(kit, eye + Vector3(0, 0, -0.004), Vector3(0.008, 0.008, 0.004), EYES)
	return _egg(kit, _on_face(0.0, 0.05, 0.012), Vector3(0.019, 0.005, 0.006), LIPS)


## Above the eyes, in the colour of the hair.
func _brows() -> Kit:
	var kit := Kit.new()
	for side: float in [-1.0, 1.0]:
		var at := _on_face(0.032 * side, 0.122, -0.003)
		kit.box(Vector3(0.032, 0.007, 0.008), at, HAIR, Vector3(0, 0, -8.0 * side))
	return kit


## In the colour of the skin, a little darker.
func _nose() -> Kit:
	var kit := Kit.new()
	var tip := _on_face(0.0, 0.07, 0.0)
	kit.within(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-12.0)), tip + Vector3(0, 0, 0.004)))
	kit.box(Vector3(0.022, 0.042, 0.022), Vector3.ZERO, HAIR)
	kit.within(Transform3D.IDENTITY)
	return kit


## Over the eyes, for those whose eyes shine: drawn in a light of their own.
func _glow_eyes() -> Kit:
	var kit := Kit.new()
	kit.coarse = true
	for side: float in [-1.0, 1.0]:
		_egg(kit, _on_face(0.031 * side, 0.1, 0.001), Vector3(0.012, 0.0075, 0.005), HAIR)
	return kit


## Two pointed teeth over the lower lip.
func _fangs() -> Kit:
	var kit := Kit.new()
	for side: float in [-1.0, 1.0]:
		kit.cylinder(0.0, 0.004, 0.014, _on_face(0.009 * side, 0.034, 0.013), BONE, Vector3(180, 0, 0), 5)
	return kit


## Broad and flat, for villagers in the fields.
func _hat_straw() -> Kit:
	var kit := Kit.new()
	kit.cylinder(0.2, 0.21, 0.012, Vector3(0, 0.17, MIDDLE.z), STRAW, Vector3(-6, 0, 0), 16)
	kit.cylinder(0.07, 0.1, 0.1, Vector3(0, 0.175, MIDDLE.z + 0.005), STRAW, Vector3(-6, 0, 0), 12)
	return kit.cylinder(0.101, 0.101, 0.02, Vector3(0, 0.178, MIDDLE.z + 0.005), LEATHER, Vector3(-6, 0, 0), 12)


## A cloth hood down over the shoulders, open at the face; in the colour it is given.
func _hood() -> Kit:
	var kit := Kit.new()
	_egg(kit, MIDDLE + Vector3(0, 0.012, 0.012), HEAD * Vector3(1.18, 1.12, 1.1), HAIR)
	kit.cylinder(0.11, 0.17, 0.12, Vector3(0, -0.07, 0.01), HAIR, Vector3.ZERO, 14)
	return kit.cylinder(0.0, 0.05, 0.12, Vector3(0, 0.2, 0.11), HAIR, Vector3(-70, 0, 0), 8)


## A close linen cap, tied under the chin.
func _cap() -> Kit:
	var kit := Kit.new()
	return _egg(kit, MIDDLE + Vector3(0, 0.03, 0.012), HEAD * Vector3(1.07, 0.92, 1.06), HAIR)


## From the shoulders to the knees behind, in the skeleton's own space (the body faces +z); hung from the chest. It
## comes forward over the shoulders, widens as it falls, and hangs in folds.
func _cape() -> Kit:
	var kit := Kit.new()
	var shape := func(u: float, v: float) -> Vector3:
		var across := 2.0 * u - 1.0
		var wide := lerpf(0.21, 0.36, v)
		var round := 1.0 - across * across
		var fold := sin(u * TAU * 3.5) * 0.028 * smoothstep(0.1, 0.8, v)
		var y := lerpf(1.47, 0.52, v) + absf(across) * 0.04 * (1.0 - v)
		var z := lerpf(-0.03, -0.17, smoothstep(0.0, 0.25, v)) - 0.07 * round * (1.0 - v * 0.5) - 0.07 * v + fold
		return Vector3(across * wide, y, z)
	return kit.sheet(shape, 18, 12, HAIR)


# On the body. These are in the skeleton's own space, standing in the mannequin's rest pose (arms straight out, the body
# facing +z, its left towards +x), and [RiggedSquad] hangs each from the bone it moves with. -------------------------

## A tall collar standing up behind the neck, for a vampire's cape; in the cape's colour.
func _collar() -> Kit:
	var kit := Kit.new()
	for i in 9:
		var round := deg_to_rad(-160.0 + i * 17.5)
		var at := Vector3(sin(round) * 0.105, 1.41, -0.01 + cos(round) * 0.095)
		kit.box(Vector3(0.042, 0.17, 0.012), at, HAIR, Vector3(-14.0 * cos(round), rad_to_deg(round), 14.0 * sin(round)))
	return kit


## Lumps of stone grown into a troll's shoulders and back, with moss and lichen on them.
func _troll_lumps() -> Kit:
	var kit := Kit.new()
	var lumps := [[Vector3(0.15, 1.45, -0.04), 0.045, ROCK], [Vector3(-0.17, 1.44, -0.02), 0.04, ROCK],
		[Vector3(0.05, 1.38, -0.13), 0.05, ROCK], [Vector3(-0.08, 1.3, -0.14), 0.04, ROCK],
		[Vector3(0.1, 1.22, -0.13), 0.03, ROCK], [Vector3(0.0, 1.46, -0.1), 0.035, ROCK]]
	for lump: Array in lumps:
		var at: Vector3 = lump[0]
		var size: float = lump[1]
		_egg(kit, at, Vector3(size, size * 0.7, size * 0.9), lump[2])
		_egg(kit, at + Vector3(0, size * 0.55, -size * 0.1), Vector3(size * 0.85, size * 0.3, size * 0.75), MOSS)
	for at: Vector3 in [Vector3(0.12, 1.32, -0.12), Vector3(-0.13, 1.38, -0.1), Vector3(-0.02, 1.18, -0.14)]:
		_egg(kit, at, Vector3(0.035, 0.03, 0.012), LICHEN)
	return kit


## Dark hollows round an undead's shining eyes, and teeth bared where the lips have gone.
func _sunken() -> Kit:
	var kit := Kit.new()
	kit.coarse = true
	for side: float in [-1.0, 1.0]:
		_egg(kit, _on_face(0.031 * side, 0.1, -0.002), Vector3(0.02, 0.016, 0.006), SOCKET)
	_egg(kit, _on_face(0.0, 0.05, 0.011), Vector3(0.024, 0.008, 0.006), SOCKET)
	for i in 6:
		var x := -0.0175 + i * 0.007
		kit.box(Vector3(0.0055, 0.009, 0.004), _on_face(x, 0.046, 0.015), BONE)
	return kit


## Strips of cloth hanging all round from the waist, torn to different lengths; in the colour they are given.
func _rags() -> Kit:
	var kit := Kit.new()
	for i in 14:
		var round := TAU * i / 14.0
		var long := 0.22 + 0.2 * absf(sin(i * 2.7))
		var at := Vector3(sin(round) * 0.175, 1.0, -0.03 + cos(round) * 0.14)
		var wide := 0.05 + 0.02 * absf(cos(i * 1.9))
		kit.within(Transform3D(Basis(Vector3.UP, round) * Basis(Vector3.RIGHT, deg_to_rad(8.0)), at))
		kit.box(Vector3(wide, long, 0.008), Vector3(0, -long, 0), HAIR)
		kit.box(Vector3(wide * 0.45, 0.08, 0.008), Vector3(wide * 0.2 * (1 if i % 2 else -1), -long - 0.07, 0), HAIR)
	return kit.within(Transform3D.IDENTITY)


## A werewolf's ruff round the neck and shoulders, and a ridge down the back; in the colour of the fur.
func _mane() -> Kit:
	var kit := Kit.new()
	for i in 22:
		var round := deg_to_rad(-170.0 + i * 16.0)
		var ring := 0.13 + 0.03 * (i % 2)
		var at := Vector3(sin(round) * ring, 1.5 - 0.03 * (i % 3), -0.01 + cos(round) * ring * 0.85)
		kit.within(Transform3D(Basis(Vector3.UP, round) * Basis(Vector3.RIGHT, deg_to_rad(150.0)), at))
		kit.cylinder(0.0, 0.035, 0.13 + 0.03 * (i % 3), Vector3.ZERO, HAIR, Vector3.ZERO, 5)
	for i in 6:
		kit.within(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-150.0)), Vector3(0, 1.42 - i * 0.07, -0.13 - 0.004 * i)))
		kit.cylinder(0.0, 0.03, 0.1, Vector3.ZERO, HAIR, Vector3.ZERO, 5)
	return kit.within(Transform3D.IDENTITY)


## A werewolf's tail, hanging down and back from below the waist: tufts lying along it, bushier towards its end.
func _tail() -> Kit:
	var kit := Kit.new()
	var points: Array[Vector3] = [Vector3(0, 0.95, -0.12), Vector3(0, 0.86, -0.22), Vector3(0, 0.74, -0.3),
		Vector3(0, 0.6, -0.36), Vector3(0, 0.46, -0.38)]
	for i in points.size() - 1:
		var thick := 0.03 + 0.025 * float(i) / (points.size() - 2.0)
		kit.rod(points[i], points[i + 1], thick, HAIR, 8)
		var down := (points[i + 1] - points[i]).normalized()
		for j in 6:
			var round := TAU * j / 6.0 + i
			var out := Vector3(cos(round), 0, sin(round)) * thick * 0.8
			var lie := Basis(Vector3.RIGHT.cross(down).normalized() if absf(down.x) < 0.9 else Vector3.BACK, 0.0)
			kit.within(Transform3D(Basis.looking_at(-down, Vector3.FORWARD) * Basis(Vector3.RIGHT, deg_to_rad(-80.0)) * lie, points[i] + out + down * 0.03))
			kit.cylinder(0.0, thick * 0.7, 0.12, Vector3.ZERO, HAIR, Vector3.ZERO, 5)
			kit.within(Transform3D.IDENTITY)
	_egg(kit, points[-1] + Vector3(0, -0.05, -0.01), Vector3(0.055, 0.09, 0.055), HAIR)
	return kit


## A long hooked claw, on the last bone of a werewolf's finger: along it (+y in the bone's own space), bending down
## towards the palm (+z).
func _claw() -> Kit:
	var kit := Kit.new()
	kit.rod(Vector3(0, 0.012, 0.002), Vector3(0, 0.04, 0.006), 0.0065, CLAW, 6)
	kit.within(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(35.0)), Vector3(0, 0.04, 0.006)))
	kit.cylinder(0.0, 0.0065, 0.035, Vector3.ZERO, CLAW, Vector3.ZERO, 6)
	return kit.within(Transform3D.IDENTITY)


## A leather purse hanging from the belt at the right hip, its flap buckled.
func _pouch() -> Kit:
	var kit := Kit.new()
	_egg(kit, Vector3(-0.165, 0.9, 0.05), Vector3(0.028, 0.05, 0.045), LEATHER)
	_egg(kit, Vector3(-0.172, 0.93, 0.05), Vector3(0.024, 0.026, 0.047), DARK_LEATHER)
	kit.box(Vector3(0.008, 0.012, 0.014), Vector3(-0.196, 0.915, 0.05), GOLD)
	return kit.box(Vector3(0.01, 0.07, 0.02), Vector3(-0.168, 0.94, 0.05), DARK_LEATHER)


## A knife in its sheath at the left hip, the handle forward.
func _knife() -> Kit:
	var kit := Kit.new()
	kit.within(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-20.0)), Vector3(0.17, 0.95, 0.06)))
	kit.cylinder(0.006, 0.016, 0.17, Vector3(0, -0.17, 0), DARK_LEATHER, Vector3.ZERO, 6)
	kit.cylinder(0.011, 0.011, 0.07, Vector3(0, 0.0, 0), WOOD, Vector3.ZERO, 6)
	kit.box(Vector3(0.016, 0.01, 0.04), Vector3(0, -0.005, 0), IRON)
	_egg(kit, Vector3(0, 0.075, 0), Vector3(0.014, 0.012, 0.014), IRON)
	return kit.within(Transform3D.IDENTITY)


## A bag on the right hip, on a strap over the left shoulder.
func _satchel() -> Kit:
	var kit := Kit.new()
	var front: Array[Vector3] = [Vector3(0.12, 1.47, 0.0), Vector3(0.07, 1.38, 0.13), Vector3(-0.06, 1.18, 0.145),
		Vector3(-0.17, 0.98, 0.07)]
	var back: Array[Vector3] = [Vector3(0.12, 1.47, 0.0), Vector3(0.06, 1.36, -0.125), Vector3(-0.08, 1.15, -0.12),
		Vector3(-0.18, 0.98, -0.04)]
	for strap: Array[Vector3] in [front, back]:
		for i in strap.size() - 1:
			kit.rod(strap[i], strap[i + 1], 0.012, DARK_LEATHER, 6)
	kit.box(Vector3(0.06, 0.15, 0.2), Vector3(-0.2, 0.83, 0.01), LEATHER, Vector3(0, 0, 4))
	kit.box(Vector3(0.064, 0.07, 0.205), Vector3(-0.202, 0.92, 0.01), DARK_LEATHER, Vector3(0, 0, 4))
	return kit.box(Vector3(0.008, 0.02, 0.022), Vector3(-0.236, 0.9, 0.01), GOLD)


## A chain round the neck, with a gilt pendant and a red stone on the chest.
func _amulet() -> Kit:
	var kit := Kit.new()
	kit.coarse = true
	for side: float in [-1.0, 1.0]:
		var points: Array[Vector3] = [Vector3(0.065 * side, 1.47, -0.02), Vector3(0.075 * side, 1.44, 0.07),
			Vector3(0.04 * side, 1.37, 0.135), Vector3(0.0, 1.335, 0.15)]
		for i in points.size() - 1:
			kit.rod(points[i], points[i + 1], 0.003, GOLD, 4)
	kit.within(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(80.0)), Vector3(0, 1.305, 0.15)))
	kit.cylinder(0.022, 0.022, 0.006, Vector3.ZERO, GOLD, Vector3.ZERO, 10)
	kit.within(Transform3D.IDENTITY)
	return _egg(kit, Vector3(0, 1.305, 0.157), Vector3(0.009, 0.011, 0.005), RUBY)

