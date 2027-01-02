extends SceneTree
## Hangs the models of beasts on their bones; see [BeastBones]. Run it after tools/bake_storybook.gd:
##   godot --headless --path . -s res://tools/bake_beasts.gd [-- names...]
## It reads art/models/units/<name>.res and writes art/models/rigs/<name>.res. What a point belongs to is known already, for the shader
## swings legs and wings too; near which bones it is decides the rest. Small things, like teeth and plates, keep their shape.

const FROM := "res://art/models/units/%s.res"
## Pieces with fewer points than this don't bend, unless they are on a tail.
const SMALL := 110
## How sharply it goes over from one bone to the next.
const SHARP := 5.0
const Baker := preload("res://tools/bake_storybook.gd")

var _bones: Array[BeastBones.Bone]


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://art/models/rigs")
	var wanted := OS.get_cmdline_user_args()
	for name: StringName in BeastBones.ALL.keys() + BeastBones.LIKE.keys():
		if wanted and String(name) not in wanted:
			continue
		_bones = BeastBones.bones(name)
		var mesh := _hang(load(FROM % name))
		var error := ResourceSaver.save(mesh, BeastBones.FOLDER % name, ResourceSaver.FLAG_COMPRESS)
		print("%s: %d bones%s" % [name, _bones.size(), "" if error == OK else ", NOT SAVED"])
	quit()


func _hang(model: ArrayMesh) -> ArrayMesh:
	var arrays := model.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var uv2s: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var piece_of := _pieces(points, arrays[Mesh.ARRAY_INDEX])
	var members: Dictionary[int, PackedInt32Array] = {}
	for i in points.size():
		if not members.has(piece_of[i]):
			members[piece_of[i]] = PackedInt32Array()
		members[piece_of[i]].append(i)
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	bones.resize(points.size() * 4)
	weights.resize(points.size() * 4)
	for piece in members:
		var all := members[piece]
		var part := _part_of(int(uvs[all[0]].x + 0.5) & 3, uv2s[all[0]].y)
		var middle := Vector3.ZERO
		for i in all:
			middle += points[i] / all.size()
		var places: Dictionary[Vector3, bool] = {}
		for i in all:
			places[points[i]] = true
		var side := signf(middle.x) if part != BeastBones.Part.BODY else 0.0
		var leg := _leg_near(points, all, side) if part == BeastBones.Part.LEG else -1
		var choice: Array[int] = []
		for b in _bones.size():
			var bone := _bones[b]
			if bone.part == part and (side == 0.0 or bone.side == int(side)) and (leg < 0 or _bones[b].name.get_slice("_", 1).to_int() == leg):
				choice.append(b)
		if choice.is_empty(): # A part that has no bones of its own.
			for b in _bones.size():
				if _bones[b].part == BeastBones.Part.BODY:
					choice.append(b)
		var nearest := _nearest(middle, choice)
		var bends := places.size() >= SMALL or part != BeastBones.Part.BODY or _bones[nearest].name.begins_with("tail")
		if not bends:
			# As a whole, by where it is rooted: the jaw takes what is mostly within it.
			if _bones[nearest].name != &"jaw":
				var root := all[0]
				var least := INF
				for i in all:
					var away := _away(points[i], _bones[_nearest(points[i], choice)])
					if away < least:
						least = away
						root = i
				nearest = _nearest(points[root], choice)
			for i in all:
				bones[i * 4] = nearest
				weights[i * 4] = 1.0
			continue
		if part == BeastBones.Part.BODY: # Nothing large hangs on the jaw.
			choice = choice.filter(func(b: int) -> bool: return _bones[b].name != &"jaw")
		for i in all:
			_weigh(points[i], choice, i, bones, weights)
	for i in points.size(): # The shader leaves it alone.
		uvs[i] = Vector2((int(uvs[i].x + 0.5) >> 2) << 2, 0)
		uv2s[i] = Vector2.ZERO
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], Baker._simpler(arrays))
	return mesh


static func _part_of(code: int, swing: float) -> BeastBones.Part:
	return BeastBones.Part.BODY if code == 0 else BeastBones.Part.ARM if code == 3 else BeastBones.Part.WING if swing > 150.0 else BeastBones.Part.LEG


## Which leg of that side a piece belongs to.
func _leg_near(points: PackedVector3Array, all: PackedInt32Array, side: float) -> int:
	var best := 0
	var least := INF
	var sums: Dictionary[int, float] = {}
	for bone in _bones:
		if bone.part == BeastBones.Part.LEG and bone.side == int(side):
			var which := bone.name.get_slice("_", 1).to_int()
			var total := 0.0
			for i in all:
				total += _away(points[i], bone)
			sums[which] = minf(sums.get(which, INF), total)
	for which in sums:
		if sums[which] < least:
			least = sums[which]
			best = which
	return best


func _nearest(at: Vector3, choice: Array[int]) -> int:
	var best := choice[0]
	for b in choice:
		if _away(at, _bones[b]) < _away(at, _bones[best]):
			best = b
	return best


static func _away(at: Vector3, bone: BeastBones.Bone) -> float:
	return at.distance_to(Geometry3D.get_closest_point_to_segment(at, bone.at, bone.end))


func _weigh(at: Vector3, choice: Array[int], index: int, bones: PackedInt32Array, weights: PackedFloat32Array) -> void:
	var found: Array[Array] = []
	for b in choice:
		found.append([pow(maxf(_away(at, _bones[b]), 0.01), -SHARP), b])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	found = found.slice(0, 4)
	var total := 0.0
	for each in found:
		total += each[0]
	for k in found.size():
		bones[index * 4 + k] = found[k][1]
		weights[index * 4 + k] = found[k][0] / total


## Which points hang together, by the lowest number among them. Points in the same place are the same.
static func _pieces(points: PackedVector3Array, indices: PackedInt32Array) -> PackedInt32Array:
	var first: Dictionary[Vector3, int] = {}
	var top := PackedInt32Array()
	top.resize(points.size())
	for i in points.size():
		var key := points[i].snappedf(0.0005)
		top[i] = first.get(key, i)
		if not first.has(key):
			first[key] = i
	var root := func(i: int) -> int:
		while top[i] != i:
			top[i] = top[top[i]]
			i = top[i]
		return i
	for t in range(0, indices.size(), 3):
		var a: int = root.call(indices[t])
		for k: int in [1, 2]:
			var b: int = root.call(indices[t + k])
			if a != b:
				top[maxi(a, b)] = mini(a, b)
				a = mini(a, b)
	for i in points.size():
		top[i] = root.call(i)
	return top
