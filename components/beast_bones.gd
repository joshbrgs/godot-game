class_name BeastBones
extends RefCounted
## The skeletons of beasts: where the bones of each are, measured on its model in art/blender/storybook_beasts.py as it
## stands there (x to its right, y ahead, z up). tools/bake_beasts.gd hangs the model on them, and [BeastBody] moves them.
## No bone is turned at rest, so that turning one is turning what hangs on it.

enum Part { BODY, LEG, WING, ARM }

const FOLDER := "res://art/models/rigs/%s.res"

## spine: from the back of the hips to the nose, as (y, z); the last but one is where the head begins, and the third where the neck does.
## jaw, tail: the same along them. legs: hip, knee and foot of those on the right, from front to back. wing: shoulder, wrist
## and the tips of its fingers, the last one being where the skin meets the body. arms: shoulder, elbow, hand.
## gait: when in a stride each leg of [member legs] steps, the right one and the left one; gallop the same at a run.
## stride: how far one goes with a foot on the ground, lift how high it is raised. falls: how it dies.
## acts: how it attacks, in turns; see [constant BeastBody.ACTS].
const ALL: Dictionary[StringName, Dictionary] = {
	&"wolf": {
		spine = [Vector2(-0.45, 0.58), Vector2(-0.1, 0.57), Vector2(0.36, 0.66), Vector2(0.58, 0.86), Vector2(0.99, 0.84)],
		tail = [Vector3(0, -0.48, 0.63), Vector3(0, -0.68, 0.6), Vector3(0, -0.85, 0.48), Vector3(0, -0.98, 0.42)],
		legs = [[Vector3(0.11, 0.38, 0.5), Vector3(0.13, 0.41, 0.2), Vector3(0.13, 0.39, 0.03)], [Vector3(0.11, -0.34, 0.5), Vector3(0.13, -0.48, 0.2), Vector3(0.13, -0.39, 0.03)]],
		gait = [0.0, 0.5, 0.5, 0.0], gallop = [0.0, 0.12, 0.5, 0.62], runs_from = 3.6, stride = 0.5, lift = 0.11, falls = &"side", girth = 0.16, acts = [&"bite", &"snap", &"leap"],
	},
	&"boar": {
		spine = [Vector2(-0.5, 0.56), Vector2(-0.1, 0.58), Vector2(0.4, 0.6), Vector2(0.58, 0.54), Vector2(0.97, 0.43)],
		tail = [Vector3(0, -0.58, 0.66), Vector3(0, -0.72, 0.52), Vector3(0, -0.74, 0.4)],
		legs = [[Vector3(0.12, 0.34, 0.4), Vector3(0.15, 0.36, 0.17), Vector3(0.15, 0.34, 0.03)], [Vector3(0.12, -0.34, 0.4), Vector3(0.15, -0.42, 0.17), Vector3(0.15, -0.36, 0.03)]],
		gait = [0.0, 0.5, 0.5, 0.0], gallop = [0.0, 0.1, 0.5, 0.6], runs_from = 3.0, stride = 0.34, lift = 0.08, falls = &"side", girth = 0.25, acts = [&"gore"],
	},
	&"deer": {
		spine = [Vector2(-0.5, 0.95), Vector2(-0.1, 0.95), Vector2(0.4, 1.05), Vector2(0.62, 1.5), Vector2(0.95, 1.45)],
		legs = [[Vector3(0.12, 0.36, 0.86), Vector3(0.14, 0.38, 0.36), Vector3(0.14, 0.36, 0.03)], [Vector3(0.12, -0.36, 0.86), Vector3(0.14, -0.48, 0.36), Vector3(0.14, -0.38, 0.03)]],
		gait = [0.0, 0.5, 0.5, 0.0], gallop = [0.0, 0.08, 0.5, 0.58], runs_from = 3.4, stride = 0.62, lift = 0.2, falls = &"side", girth = 0.2, acts = [&"gore"], grazes = true,
	},
	&"cave_spiders": {
		spine = [Vector2(-0.7, 0.52), Vector2(-0.12, 0.4), Vector2(0.1, 0.36), Vector2(0.2, 0.37), Vector2(0.4, 0.38)],
		legs = [[Vector3(0.1, 0.25, 0.34), Vector3(0.45, 0.56, 0.62), Vector3(0.66, 0.83, 0.02)], [Vector3(0.1, 0.15, 0.34), Vector3(0.45, 0.24, 0.62), Vector3(0.71, 0.33, 0.02)],
			[Vector3(0.1, 0.05, 0.34), Vector3(0.45, -0.08, 0.62), Vector3(0.71, -0.17, 0.02)], [Vector3(0.1, -0.05, 0.34), Vector3(0.45, -0.4, 0.62), Vector3(0.66, -0.67, 0.02)]],
		gait = [0.0, 0.5, 0.5, 0.0, 0.12, 0.62, 0.62, 0.12], gallop = [0.0, 0.5, 0.5, 0.0, 0.12, 0.62, 0.62, 0.12], runs_from = 99.0, stride = 0.34, lift = 0.16, falls = &"back", girth = 0.42, acts = [&"pounce", &"bite"],
	},
	&"stone_guardian": {
		spine = [Vector2(-0.02, 0.8), Vector2(0.0, 1.05), Vector2(0.02, 1.8), Vector2(0.15, 1.9), Vector2(0.2, 2.25)],
		legs = [[Vector3(0.34, 0.0, 0.85), Vector3(0.35, 0.05, 0.35), Vector3(0.36, 0.04, 0.04)]],
		arms = [Vector3(0.68, 0.0, 1.6), Vector3(0.84, 0.08, 1.05), Vector3(0.9, 0.18, 0.4)],
		gait = [0.0, 0.5], gallop = [0.0, 0.5], runs_from = 99.0, stride = 0.6, lift = 0.16, falls = &"forward", girth = 0.45, acts = [&"smash", &"swat"], upright = true,
	},
	&"mossback": {
		spine = [Vector2(-1.3, 1.2), Vector2(-0.4, 1.3), Vector2(0.85, 1.42), Vector2(1.15, 1.38), Vector2(1.97, 1.18)],
		jaw = [Vector2(1.25, 1.05), Vector2(1.8, 0.94)],
		legs = [[Vector3(0.42, 0.78, 1.05), Vector3(0.5, 0.82, 0.45), Vector3(0.5, 0.8, 0.06)], [Vector3(0.42, -0.68, 1.05), Vector3(0.5, -0.86, 0.45), Vector3(0.5, -0.72, 0.06)]],
		gait = [0.0, 0.5, 0.75, 0.25], gallop = [0.0, 0.5, 0.75, 0.25], runs_from = 99.0, stride = 0.95, lift = 0.24, falls = &"collapse", girth = 0.72, acts = [&"stomp", &"claw", &"bite"],
	},
	&"hollow_hart": {
		spine = [Vector2(-0.7, 1.45), Vector2(-0.1, 1.6), Vector2(0.55, 1.66), Vector2(0.9, 2.28), Vector2(1.4, 2.1)],
		jaw = [Vector2(1.0, 2.18), Vector2(1.28, 2.02)],
		tail = [Vector3(0, -0.85, 1.5), Vector3(0, -0.98, 1.36), Vector3(0, -1.0, 1.14)],
		legs = [[Vector3(0.18, 0.55, 1.42), Vector3(0.22, 0.6, 0.55), Vector3(0.22, 0.56, 0.05)], [Vector3(0.18, -0.5, 1.42), Vector3(0.22, -0.7, 0.55), Vector3(0.22, -0.57, 0.05)]],
		gait = [0.0, 0.5, 0.5, 0.0], gallop = [0.0, 0.1, 0.5, 0.6], runs_from = 3.6, stride = 0.85, lift = 0.26, falls = &"side", girth = 0.27, acts = [&"gore", &"stomp"],
	},
	&"fenwyrm": {
		spine = [Vector2(-1.35, 0.48), Vector2(-0.45, 0.58), Vector2(0.3, 0.6), Vector2(1.25, 0.68), Vector2(2.1, 0.76)],
		jaw = [Vector2(1.4, 0.55), Vector2(1.95, 0.6)],
		tail = [Vector3(0.0, -1.4, 0.47), Vector3(0.1, -1.9, 0.4), Vector3(0.28, -2.35, 0.3), Vector3(0.3, -2.8, 0.22)],
		legs = [[Vector3(0.28, 0.95, 0.52), Vector3(0.7, 1.03, 0.45), Vector3(0.8, 1.11, 0.05)], [Vector3(0.28, 0.0, 0.52), Vector3(0.7, 0.08, 0.45), Vector3(0.8, 0.16, 0.05)], [Vector3(0.28, -0.95, 0.52), Vector3(0.7, -0.87, 0.45), Vector3(0.8, -0.79, 0.05)]],
		gait = [0.0, 0.5, 0.5, 0.0, 0.0, 0.5], gallop = [0.0, 0.5, 0.5, 0.0, 0.0, 0.5], runs_from = 99.0, stride = 0.6, lift = 0.16, falls = &"collapse", girth = 0.42, acts = [&"spit"], slithers = true,
	},
	&"cockatrice": {
		spine = [Vector2(-0.6, 1.14), Vector2(-0.1, 1.22), Vector2(0.45, 1.5), Vector2(0.75, 2.0), Vector2(0.8, 2.4), Vector2(1.36, 2.42)],
		jaw = [Vector2(0.95, 2.37), Vector2(1.2, 2.33)],
		tail = [Vector3(0, -0.6, 1.14), Vector3(-0.05, -1.15, 0.9), Vector3(-0.35, -1.7, 0.5), Vector3(-0.3, -2.3, 0.28), Vector3(0.15, -2.7, 0.3), Vector3(0.4, -3.05, 0.55), Vector3(0.38, -3.25, 0.85)],
		legs = [[Vector3(0.25, 0.02, 1.05), Vector3(0.29, -0.08, 0.38), Vector3(0.29, 0.02, 0.07)]],
		wing = [Vector3(0.3, 0.3, 1.55), Vector3(1.0, 0.6, 2.05), [Vector3(1.95, 0.75, 2.15), Vector3(2.05, 0.0, 1.95), Vector3(1.6, -0.6, 1.7), Vector3(0.3, -0.35, 1.4)]],
		gait = [0.0, 0.5], gallop = [0.0, 0.5], runs_from = 99.0, stride = 0.75, lift = 0.24, falls = &"side", girth = 0.38, acts = [&"peck", &"kick", &"peck"],
	},
	&"horse": {
		spine = [Vector2(-0.62, 0.98), Vector2(-0.1, 0.93), Vector2(0.5, 1.02), Vector2(0.77, 1.25), Vector2(0.98, 1.57), Vector2(1.4, 1.34)],
		tail = [Vector3(0, -0.82, 1.12), Vector3(0, -1.0, 0.97), Vector3(0, -1.02, 0.64), Vector3(0.03, -1.05, 0.36)],
		legs = [[Vector3(0.16, 0.52, 0.84), Vector3(0.19, 0.55, 0.34), Vector3(0.19, 0.53, 0.06)], [Vector3(0.16, -0.5, 0.84), Vector3(0.19, -0.62, 0.34), Vector3(0.19, -0.53, 0.06)]],
		gait = [0.0, 0.5, 0.75, 0.25], gallop = [0.0, 0.12, 0.5, 0.62], runs_from = 3.2, stride = 0.62, lift = 0.17, falls = &"side", girth = 0.32, acts = [&"stomp"],
	},
	&"dragon": {
		spine = [Vector2(-1.3, 1.34), Vector2(-0.2, 1.4), Vector2(1.3, 1.62), Vector2(1.85, 2.0), Vector2(2.2, 2.5), Vector2(2.55, 2.98), Vector2(2.95, 3.14), Vector2(4.1, 3.04)],
		jaw = [Vector2(2.95, 2.92), Vector2(3.9, 2.82)],
		tail = [Vector3(0, -1.3, 1.32), Vector3(0.1, -2.1, 1.12), Vector3(0.42, -2.95, 0.82), Vector3(0.62, -3.8, 0.62), Vector3(0.45, -4.6, 0.62), Vector3(0.1, -5.7, 0.9)],
		legs = [[Vector3(0.48, 0.95, 1.22), Vector3(0.71, 0.75, 0.43), Vector3(0.68, 0.95, 0.12)], [Vector3(0.52, -0.75, 1.38), Vector3(0.78, -0.95, 0.5), Vector3(0.75, -0.75, 0.12)]],
		wing = [Vector3(0.5, 0.95, 1.95), Vector3(2.35, 1.75, 2.75), [Vector3(4.9, 2.3, 2.75), Vector3(5.3, 0.55, 2.55), Vector3(4.5, -1.15, 2.3), Vector3(2.9, -1.95, 2.05), Vector3(0.5, -0.8, 1.75)]],
		gait = [0.0, 0.5, 0.75, 0.25], gallop = [0.0, 0.5, 0.75, 0.25], runs_from = 99.0, stride = 1.0, lift = 0.3, falls = &"collapse", girth = 0.68, acts = [&"breath"],
	},
}
## Those that are another in other colours or another size.
const LIKE: Dictionary[StringName, StringName] = {&"spirit_wolf": &"wolf", &"brood_mother": &"cave_spiders", &"charger": &"horse", &"stag": &"deer", &"warg": &"wolf"}
## Their size next to that one, and where their riders sit.
const LARGER: Dictionary[StringName, float] = {&"stag": 1.18, &"warg": 1.3333}
const SEATS: Dictionary[StringName, Vector3] = {&"horse": Vector3(0, -0.06, 1.28), &"charger": Vector3(0, -0.06, 1.28), &"stag": Vector3(0, -0.06, 1.38), &"warg": Vector3(0, -0.06, 1.05)}
## The models of mounts, by what they are called here.
const MOUNTS: Dictionary[StringName, String] = {&"horse": "horse", &"charger": "charger", &"stag": "stag", &"warg": "wolf"}
const OF_MOUNTS := "res://art/models/mounts/%s.res"
const OF_UNITS := "res://art/models/units/%s.res"

static var _sized: Dictionary[StringName, Dictionary] = {}


class Bone:
	var name: StringName
	var parent := -1
	var at: Vector3
	var end: Vector3
	var part := Part.BODY
	## Which side it is on: 1 for the right, -1 for the left, and 0 for the middle.
	var side := 0


static func has(model: StringName) -> bool:
	return (ALL.has(model) or LIKE.has(model)) and ResourceLoader.exists(FOLDER % model)


static func spec(model: StringName) -> Dictionary:
	if not LARGER.has(model):
		return ALL[LIKE.get(model, model)]
	if not _sized.has(model):
		_sized[model] = _resized(ALL[LIKE[model]], LARGER[model])
	return _sized[model]


static func _resized(what: Variant, by: float) -> Variant:
	if what is Dictionary:
		var made := {}
		for key: StringName in what:
			made[key] = what[key] if key in [&"gait", &"gallop", &"runs_from"] else _resized(what[key], by)
		return made
	if what is Array:
		return (what as Array).map(func(each: Variant) -> Variant: return _resized(each, by))
	return what * by if what is float or what is Vector2 or what is Vector3 else what


## Which bones belong to that model, or empty.
static func of_mesh(mesh: Mesh) -> StringName:
	if mesh == null:
		return &""
	var path := mesh.resource_path
	for name in MOUNTS:
		if path == OF_MOUNTS % MOUNTS[name]:
			return name if has(name) else &""
	var own := StringName(path.get_file().get_basename())
	return own if path == OF_UNITS % own and has(own) else &""


static func source_of(model: StringName) -> String:
	return OF_MOUNTS % MOUNTS[model] if MOUNTS.has(model) else OF_UNITS % model


## From how it is measured to how the game has it.
static func turned(at: Vector3) -> Vector3:
	return Vector3(at.x, at.z, -at.y)


## In order, each after the one it hangs on.
static func bones(model: StringName) -> Array[Bone]:
	var of := spec(model)
	var made: Array[Bone] = []
	var line: Array = of.spine.map(func(p: Vector2) -> Vector3: return Vector3(0, p.x, p.y))
	_add(made, &"hips", -1, line[1], line[0])
	var chest := _add(made, &"chest", 0, line[1], line[2])
	var last := chest
	for i in range(2, line.size() - 2):
		last = _add(made, StringName("neck_%d" % (i - 2)), last, line[i], line[i + 1])
	var head := _add(made, &"head", last, line[-2], line[-1])
	if of.has("jaw"):
		_add(made, &"jaw", head, Vector3(0, of.jaw[0].x, of.jaw[0].y), Vector3(0, of.jaw[1].x, of.jaw[1].y))
	last = 0
	var tail: Array = of.get("tail", [])
	for i in tail.size() - 1:
		last = _add(made, StringName("tail_%d" % i), last, tail[i], tail[i + 1])
	for side: int in [1, -1]:
		var out := Vector3(side, 1, 1)
		for i in of.legs.size():
			var leg: Array = of.legs[i]
			# The front ones hang on the chest.
			var on := chest if leg[0].y > line[1].y and not of.get("upright", false) else 0
			var thigh := _add(made, _named("thigh", i, side), on, leg[0] * out, leg[1] * out, Part.LEG, side)
			var shin := _add(made, _named("shin", i, side), thigh, leg[1] * out, leg[2] * out, Part.LEG, side)
			_add(made, _named("foot", i, side), shin, leg[2] * out, (leg[2] + Vector3(0, 0.18 * leg[0].z, -leg[2].z)) * out, Part.LEG, side)
		if of.has("wing"):
			var arm := _add(made, _named("wing", 0, side), chest, of.wing[0] * out, of.wing[1] * out, Part.WING, side)
			for i in of.wing[2].size():
				_add(made, _named("finger", i, side), arm, of.wing[1] * out, of.wing[2][i] * out, Part.WING, side)
		if of.has("arms"):
			var upper := _add(made, _named("arm", 0, side), chest, of.arms[0] * out, of.arms[1] * out, Part.ARM, side)
			_add(made, _named("hand", 0, side), upper, of.arms[1] * out, of.arms[2] * out, Part.ARM, side)
	return made


static func _named(kind: String, index: int, side: int) -> StringName:
	return StringName("%s_%d_%s" % [kind, index, "r" if side > 0 else "l"])


static func _add(made: Array[Bone], name: StringName, parent: int, at: Vector3, end: Vector3, part := Part.BODY, side := 0) -> int:
	var bone := Bone.new()
	bone.name = name
	bone.parent = parent
	bone.at = turned(at)
	bone.end = turned(end)
	bone.part = part
	bone.side = side
	made.append(bone)
	return made.size() - 1
