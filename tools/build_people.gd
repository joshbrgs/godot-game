extends SceneTree
## Makes the hair, beards and other features of people with bones, in art/models/people. Run it after changing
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


func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://art/models/people")
	for id: String in ["hair_short", "hair_long", "hair_tail", "hair_braid", "hair_topknot", "hair_mohawk",
			"beard_short", "beard_full", "beard_long", "moustache", "scar", "circlet", "eyepatch", "ears", "tusks", "face", "brows", "nose", "glow_eyes", "fangs", "wolf_head", "hat_straw", "hood", "cap", "cape"]:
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
func _hair_short() -> Kit:
	return _egg(Kit.new(), Vector3(0, 0.142, 0.021), Vector3(0.094, 0.15, 0.125), HAIR)


## Down to the shoulders behind, and over the ears.
func _hair_long() -> Kit:
	var kit := _hair_short()
	_egg(kit, Vector3(0, 0.03, 0.07), Vector3(0.085, 0.13, 0.07), HAIR)
	for side: float in [-1.0, 1.0]:
		_egg(kit, Vector3(0.07 * side, 0.06, 0.02), Vector3(0.03, 0.1, 0.07), HAIR)
	return kit


func _hair_tail() -> Kit:
	var kit := _hair_short()
	kit.ball(0.03, Vector3(0, 0.11, 0.13), HAIR)
	return kit.rod(Vector3(0, 0.14, 0.14), Vector3(0, -0.08, 0.17), 0.022, HAIR, 5)


## A plait down the back, in knots.
func _hair_braid() -> Kit:
	var kit := _hair_short()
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
	kit.within(Transform3D(Basis.from_scale(Vector3(HEAD.x * 1.08, 1.0, HEAD.z * 1.06)), Vector3(0, 0.16, MIDDLE.z)))
	kit.cylinder(1.0, 1.0, 0.026, Vector3.ZERO, GOLD, Vector3.ZERO, 12)
	kit.within(Transform3D.IDENTITY)
	return kit.box(Vector3(0.026, 0.03, 0.012), Vector3(0, 0.158, -0.118), RUBY, Vector3(0, 0, 45))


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


## A wolf's head over a werewolf's own, in the colour of their fur: a long snout with a dark nose, ears up, a ruff.
func _wolf_head() -> Kit:
	var kit := Kit.new()
	_egg(kit, MIDDLE + Vector3(0, 0.0, 0.0), HEAD * Vector3(1.12, 1.0, 1.08), HAIR)
	kit.within(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-96.0)) * Basis.from_scale(Vector3(1.0, 1.0, 0.8)),
			Vector3(0, 0.07, -0.06)))
	kit.cylinder(0.035, 0.07, 0.17, Vector3.ZERO, HAIR, Vector3.ZERO, 10)
	kit.within(Transform3D.IDENTITY)
	_egg(kit, Vector3(0, 0.076, -0.236), Vector3(0.024, 0.018, 0.018), NOSE_TIP)
	kit.box(Vector3(0.06, 0.012, 0.13), Vector3(0, 0.02, -0.16), NOSE_TIP)
	for side: float in [-1.0, 1.0]:
		kit.within(Transform3D(Basis.from_euler(Vector3(deg_to_rad(-10.0), 0, deg_to_rad(-14.0 * side))) * Basis.from_scale(Vector3(1.0, 1.0, 0.45)),
				Vector3(0.055 * side, 0.215, 0.02)))
		kit.cylinder(0.0, 0.04, 0.12, Vector3.ZERO, HAIR, Vector3.ZERO, 6)
	kit.within(Transform3D.IDENTITY)
	return _egg(kit, Vector3(0, -0.01, 0.03), Vector3(0.13, 0.08, 0.13), HAIR)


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


## From the shoulders to the knees behind, in the skeleton's own space (the body faces +z); hung from the chest.
func _cape() -> Kit:
	var kit := Kit.new()
	for i in 6:
		var y := 1.45 - i * 0.17
		var wide := 0.42 + i * 0.05
		var back := -0.17 - i * 0.025
		kit.box(Vector3(wide, 0.18, 0.025), Vector3(0, y - 0.18, back), HAIR, Vector3(-6, 0, 0))
	kit.box(Vector3(0.44, 0.06, 0.2), Vector3(0, 1.42, -0.09), HAIR)
	return kit

