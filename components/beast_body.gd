class_name BeastBody
extends Node3D
## One beast on its bones ([BeastBones]), which moves by itself as it is told what it does: its feet stay where they are put down and its
## legs bend to reach them, its tail and wings follow late, its head looks about, and it winds up and lets go when it attacks.
## Nothing of this is recorded beforehand, so that a step is always as long as it is fast, whatever it does besides.
## [BeastPack] tells it; whatever lies dead falls by itself.

## What it does with itself, as added to how it stands: wound up, and as it lets go. Angles are radians, and lengths shares of
## how tall its legs are. pitch, roll and yaw are its body's, up and forward where that goes; neck and head bend up, turn aside;
## rear lifts its front feet with it, paw_* moves the front right one; arms and arm_r raise those, and spread opens its wings.
const ACTS: Dictionary[StringName, Array] = {
	&"bite": [{neck = 0.35, head = -0.15, jaw = 0.6, forward = -0.15, up = -0.08}, {neck = -0.3, head = 0.15, jaw = 0.1, forward = 0.45, pitch = -0.04}],
	&"snap": [{neck = 0.1, turn = 0.6, roll = 0.08, jaw = 0.6, forward = -0.1, up = -0.05}, {neck = -0.1, turn = -0.5, roll = -0.1, jaw = 0.1, forward = 0.35}],
	&"leap": [{up = -0.3, forward = -0.3, neck = 0.15, jaw = 0.3}, {forward = 0.9, up = 0.3, pitch = 0.3, rear = 1.0, jaw = 0.7, neck = -0.1}],
	&"gore": [{neck = -0.6, head = -0.4, forward = -0.25, up = -0.1, pitch = -0.05}, {neck = 0.3, head = 0.35, forward = 0.5, pitch = 0.1}],
	&"pounce": [{pitch = 0.45, rear = 1.0, up = 0.15, forward = -0.35}, {pitch = -0.12, forward = 0.7, up = -0.05, rear = 0.3}],
	&"smash": [{arms = 2.5, pitch = 0.2, up = 0.02, neck = 0.1}, {arms = 0.75, pitch = -0.5, forward = 0.15, up = -0.12}],
	&"swat": [{arm_r = 1.3, yaw = -0.55, pitch = 0.05}, {arm_r = 1.4, yaw = 0.65, pitch = -0.25, forward = 0.1}],
	&"stomp": [{rear = 1.0, pitch = 0.45, up = 0.05, neck = 0.1}, {pitch = -0.07, up = -0.14, forward = 0.2, neck = -0.25}],
	&"claw": [{paw_f = 0.2, paw_u = 0.8, roll = 0.06, yaw = -0.18, forward = -0.1, jaw = 0.3}, {paw_f = 0.75, paw_u = 0.1, yaw = 0.25, pitch = -0.1, forward = 0.2, jaw = 0.5}],
	&"spit": [{neck = 0.45, head = 0.2, forward = -0.25, jaw = 0.1}, {neck = -0.05, head = -0.1, forward = 0.3, jaw = 0.7}],
	&"peck": [{neck = 0.55, head = -0.5, forward = -0.15, jaw = 0.25, spread = 0.35}, {neck = -1.1, head = 0.35, forward = 0.3, pitch = -0.25, spread = 0.2}],
	&"kick": [{paw_f = 0.25, paw_u = 0.55, pitch = 0.2, spread = 0.7, neck = 0.1}, {paw_f = 0.85, paw_u = 0.5, pitch = 0.35, spread = 0.9, up = 0.1, neck = -0.2}],
	&"breath": [{neck = 0.5, head = -0.3, forward = -0.15, jaw = 0.15, spread = 0.4}, {neck = -0.3, head = 0.2, forward = 0.15, jaw = 0.7, spread = 0.25}],
	&"stare": [{}, {neck = 0.4, head = -0.4, spread = 1.0, up = 0.06, forward = 0.1}],
	&"roar": [{}, {neck = 0.35, head = 0.35, jaw = 0.85, spread = 0.9, pitch = 0.1, up = -0.03}],
}
## Seconds that letting go takes to arrive, and that it is held and gone again, for a beast as tall as a man.
const SNAPS := 0.08
const HOLDS := 0.14
const SETTLES := 0.4
## These are held for as long as they are told.
const SHOWS: Array[StringName] = [&"stare", &"roar", &"breath"]
## How much of a stride a foot is on the ground, walking and running, and how much longer a stride gets at a run.
const WALK_DUTY := 0.62
const RUN_DUTY := 0.42
## The faster, the longer it is in the air, rather than taking more steps than this many seconds allow.
const LEAST_DUTY := 0.25
const QUICKEST := 0.42
const RUN_STRIDE := 1.9
## Seconds between looks elsewhere, how far to the side, and how often a beast that grazes does, for so long.
const LOOKS := Vector2(1.5, 5.0)
const ASIDE := 0.55
const GRAZES := 0.45
const GRAZING := Vector2(5.0, 11.0)
const FALLS := 1.15

var skeleton := Skeleton3D.new()
## How much larger than its model it is drawn.
var size := 1.0
## What it does: how fast it goes, as it sees it itself, in metres a second, and turns, in radians a second.
var velocity := Vector3.ZERO
var turning := 0.0
var fighting := false
var aloft := false
## How far it has wound up for a blow, from 0 to 1. Less than before lets it go.
var winding := 0.0
var dying := false

var _spec: Dictionary
var _bones: Array[BeastBones.Bone]
var _index: Dictionary[StringName, int] = {}
var _mesh := MeshInstance3D.new()
var _necks: Array[int] = []
var _tail: Array[int] = []
## Each leg: thigh, shin, foot, and when in a stride it steps.
var _legs: Array[Array] = []
var _tall := 1.0
var _hind := Vector3.ZERO
var _random := RandomNumberGenerator.new()
var _time := 0.0
var _phase := 0.0
## Each of these goes from 0 to 1, and there smoothly.
var _going := 0.0
var _running := 0.0
var _ready := 0.0
var _flying := 0.0
var _graze := 0.0
var _act := 0
var _name := &"bite"
var _wound := 0.0
var _peak := 0.0
var _hit := INF
var _hold := HOLDS
var _look := Vector2.ZERO
var _looks_at := Vector2.ZERO
var _look_left := 0.0
var _graze_left := 0.0
var _swish := 0.0
var _hurt := 0.0
var _hurt_way := Vector3.ZERO
var _dead := 0.0
var _over := 1.0
var _pose: Dictionary[StringName, float] = {}
var _last := Vector3.INF
var _turned := 0.0
var _seat := Vector3.ZERO
## Where every bone is, seen from the beast itself.
var _at: Array[Transform3D] = []


func setup(model: StringName, material: Material, seed_of := 0) -> void:
	_spec = BeastBones.spec(model)
	_seat = BeastBones.turned(BeastBones.SEATS.get(model, Vector3.ZERO))
	_bones = BeastBones.bones(model)
	_random.seed = seed_of
	_time = _random.randf() * 20.0
	_phase = _random.randf()
	_over = 1.0 if _random.randf() < 0.5 else -1.0
	_act = _random.randi() % 8
	for i in _bones.size():
		var bone := _bones[i]
		skeleton.add_bone(bone.name)
		_index[bone.name] = i
		if bone.parent >= 0:
			skeleton.set_bone_parent(i, bone.parent)
		var rest := Transform3D(Basis.IDENTITY, bone.at - (_bones[bone.parent].at if bone.parent >= 0 else Vector3.ZERO))
		skeleton.set_bone_rest(i, rest)
		skeleton.set_bone_pose_position(i, rest.origin)
		_at.append(Transform3D(Basis.IDENTITY, bone.at))
		if bone.name.begins_with("neck"):
			_necks.append(i)
		elif bone.name.begins_with("tail"):
			_tail.append(i)
	for i: int in _spec.legs.size():
		for side in 2:
			var suffix := "_%d_%s" % [i, "l" if side else "r"]
			_legs.append([_index[StringName("thigh" + suffix)], _index[StringName("shin" + suffix)], _index[StringName("foot" + suffix)], i * 2 + side])
	_tall = _bones[_legs[0][0]].at.y
	_hind = _bones[_legs[-1][0]].at * Vector3(0, 1, 1)
	add_child(skeleton)
	_mesh.mesh = load(BeastBones.FOLDER % model)
	_mesh.material_override = material
	skeleton.add_child(_mesh)
	_mesh.skeleton = NodePath("..")
	_mesh.skin = skeleton.create_skin_from_rest_transforms()
	_mesh.custom_aabb = _mesh.mesh.get_aabb().grow(_tall)
	set_process(false)


func show_hidden(value: bool) -> void:
	_mesh.set_instance_shader_parameter(&"hidden", float(value))


## Something it shows for so many seconds: one of [constant SHOWS].
func gesture(what: StringName, seconds: float) -> void:
	if _name != what or _hit > _hold:
		_hit = 0.0
	else:
		_hit = minf(_hit, _snap())
	_name = what
	_peak = 0.0
	_hold = seconds


## Where it is now, every tick of the physics: from that it knows how fast it goes and turns.
func notice(at: Vector3, facing: Basis, delta: float) -> void:
	var turn := facing.get_euler().y
	if _last.is_finite():
		var gone := (at - _last) / delta
		gone = (facing.orthonormalized().inverse() * gone) if gone.length() < 40.0 else Vector3.ZERO
		velocity = velocity.lerp(gone * Vector3(1, 0, 1), 0.35)
		turning = lerpf(turning, clampf(angle_difference(_turned, turn) / delta, -6.0, 6.0), 0.3)
	_last = at
	_turned = turn


## Where somebody sits on it, as it sees it, tilting with its back.
func saddle() -> Transform3D:
	var tilt := Basis(Quaternion.IDENTITY.slerp(_at[0].basis.get_rotation_quaternion(), 0.5))
	return Transform3D(tilt, _at[0] * (_seat - _bones[0].at))


## It was hit that hard, from 0 to 1, and pushed that way as it sees it.
func flinch(strength: float, way: Vector3) -> void:
	_hurt = strength
	_hurt_way = way
	_mesh.set_instance_shader_parameter(&"struck", Vector4(0, strength, 0, 0))


## Takes over how another one stands right now.
func copy(other: BeastBody) -> void:
	for what: StringName in [&"_time", &"_phase", &"_act", &"_ready", &"_graze", &"_look", &"_looks_at", &"_swish", &"_going", &"_running", &"velocity"]:
		set(what, other.get(what))


## It falls down, by itself.
func die() -> void:
	dying = true
	set_process(true)


func _process(delta: float) -> void:
	advance(delta)
	if _dead >= 1.5:
		set_process(false)


## How long a blow takes to land: heavy beasts take longer over everything.
func _snap() -> float:
	return SNAPS * _slow()


func _slow() -> float:
	return clampf(sqrt(_tall * size), 0.7, 1.5)


func advance(delta: float) -> void:
	_time += delta
	_feel(delta)
	_gather_pose()
	_stand()
	for i in _bones.size():
		var parent := _bones[i].parent
		if parent >= 0:
			skeleton.set_bone_pose_rotation(i, (_at[parent].basis.inverse() * _at[i].basis).get_rotation_quaternion())
		else:
			skeleton.set_bone_pose(i, _at[i])


## Everything that changes with time.
func _feel(delta: float) -> void:
	var pace := velocity.length() / size
	var runs_from: float = _spec.runs_from / size
	_going = lerpf(_going, clampf((pace + absf(turning) * _tall * 0.6) / (_spec.stride * 0.5), 0.0, 1.0), 1.0 - exp(-9.0 * delta))
	_running = lerpf(_running, smoothstep(runs_from * 0.85, runs_from * 1.25, pace), 1.0 - exp(-6.0 * delta))
	_ready = lerpf(_ready, float(fighting and not dying), 1.0 - exp(-5.0 * delta))
	_flying = lerpf(_flying, float(aloft and not dying), 1.0 - exp(-3.5 * delta))
	_swish = lerpf(_swish, clampf(-turning * 0.35, -0.7, 0.7), 1.0 - exp(-3.0 * delta))
	_phase = fposmod(_phase + delta * (1.0 / _cycle()), 1.0)
	# The weapon goes up, and comes down.
	if winding > 0.0:
		if _peak <= 0.0 and _hit > _snap():
			_act += 1
			var acts: Array = _spec.acts
			_name = acts[_act % acts.size()]
			_hit = INF
			_hold = HOLDS
		_peak = maxf(_peak, winding)
	if _peak > 0.0 and winding < _peak - 0.1:
		_hit = 0.0 if _peak > 0.4 else INF # Something came in between.
		_hold = maxf(_hold, 0.5) if _name == &"breath" else HOLDS
		_peak = 0.0
	_wound = lerpf(_wound, smoothstep(0.0, 0.7, winding) if _hit == INF else 0.0, 1.0 - exp(-(14.0 if _hit == INF else 30.0) * delta))
	_hit += delta
	_look_about(delta)
	if dying:
		_dead += delta / (FALLS * _slow())


func _look_about(delta: float) -> void:
	_look_left -= delta
	var calm := not fighting and not aloft and not dying
	if _look_left <= 0.0:
		_look_left = _random.randf_range(LOOKS.x, LOOKS.y)
		_looks_at = Vector2(_random.randf_range(-ASIDE, ASIDE), _random.randf_range(-0.1, 0.2)) if _random.randf() < 0.75 else Vector2.ZERO
		if _spec.get("grazes", false) and _graze_left <= 0.0 and _random.randf() < GRAZES:
			_graze_left = _random.randf_range(GRAZING.x, GRAZING.y)
	_graze_left -= delta
	var grazes := calm and _graze_left > 0.0 and _going < 0.3
	_graze = lerpf(_graze, float(grazes), 1.0 - exp(-3.0 * delta))
	_look = _look.lerp(_looks_at * (1.0 - 0.6 * _going) * (1.0 - _graze) if calm else Vector2.ZERO, 1.0 - exp(-4.0 * delta))


## Seconds that one stride of all its feet takes.
func _cycle() -> float:
	var pace := maxf(velocity.length() / size, absf(turning) * _tall * 0.6)
	return clampf(_stride() / maxf(pace * _duty(), 0.01), 0.16 * _slow(), 1.6)


func _stride() -> float:
	var pace := velocity.length() / size
	return _spec.stride * lerpf(0.6, 1.0, clampf(pace / _spec.stride * 0.5, 0.0, 1.0)) * lerpf(1.0, RUN_STRIDE, _running)


func _duty() -> float:
	var pace := maxf(velocity.length() / size, 0.01)
	return lerpf(WALK_DUTY, clampf(_stride() / (pace * QUICKEST * _slow()), LEAST_DUTY, RUN_DUTY), _running)


func _put(what: Dictionary, share: float) -> void:
	for key: StringName in what:
		_pose[key] = _pose.get(key, 0.0) + what[key] * share


func _of(what: StringName) -> float:
	return _pose.get(what, 0.0)


## Adds up how it holds itself.
func _gather_pose() -> void:
	_pose.clear()
	var alive := 1.0 - smoothstep(0.0, 0.25, _dead)
	# Breath.
	var breath := sin(_time * 2.1 / _slow())
	_put({up = 0.008, neck = 0.02, jaw = 0.02}, breath * alive * (1.0 - _flying))
	_put({neck = 0.0, turn = 1.0}, _look.x)
	_put({head = 1.0}, _look.y)
	# Ready for it: low, with its head down.
	_put({up = -0.07, neck = -0.12, jaw = 0.14, spread = 0.3, tail = 0.15}, _ready * (1.0 - _flying))
	var wave := TAU * _phase
	var ground := _going * (1.0 - _flying) * alive
	if _spec.legs.size() > 1 and not _spec.get("slithers", false) and _legs.size() < 8:
		# At a run its back swings like a rocking chair.
		_put({pitch = 0.1, head = -0.06, neck = -0.05}, sin(wave + 0.6) * ground * _running)
		_put({up = 0.1}, (0.5 + 0.5 * sin(wave - 0.7)) * ground * _running)
		_put({up = 0.022, neck = -0.03}, sin(wave * 2.0) * ground * (1.0 - _running))
		_put({roll = 0.025}, sin(wave) * ground * (1.0 - _running))
		_put({neck = -0.16}, ground * _running)
	elif _legs.size() == 2:
		_put({up = 0.035, neck = -0.03, head = 0.03}, sin(wave * 2.0) * ground)
		_put({roll = 0.06, yaw = 0.08}, sin(wave) * ground)
		_put({arms = 0.0, arm_r = 0.45, arm_l = -0.45}, sin(wave) * ground)
		_put({pitch = -0.07, up = -0.06}, ground) # Bent knees reach further.
	_put({pitch = -0.02, head = 0.1, neck = -0.2, spread = 1.0}, _flying)
	var acts: Array = ACTS[_name]
	_put(acts[0], _wound * alive)
	if _hit < INF:
		var slow := _slow()
		_put(acts[1], smoothstep(0.0, SNAPS * slow, _hit) * (1.0 - smoothstep(SNAPS * slow + _hold, (SNAPS + SETTLES) * slow + _hold, _hit)) * alive)
	if _hurt > 0.01:
		_put({neck = 0.25, head = 0.25, jaw = 0.5, up = -0.05}, _hurt * alive)
		_put({roll = -0.16}, _hurt * _hurt_way.x * alive)


func _stand() -> void:
	var fallen := smoothstep(0.0, 1.0, _dead)
	fallen *= fallen # Slowly at first, like anything that tips over.
	var limp := smoothstep(0.1, 0.5, _dead)
	var falls: StringName = _spec.falls if dying else &""
	var middle := _bones[0].at
	var body := Transform3D(Basis.from_euler(Vector3(_of(&"pitch"), _of(&"yaw"), _of(&"roll"))), Vector3.ZERO)
	var pivot := _hind * Vector3(1, 0.5, 1)
	body.origin = pivot - body.basis * pivot + Vector3(0, _of(&"up"), -_of(&"forward")) * _tall + _hurt_way * _hurt * 0.12 * _tall
	var girth: float = _spec.get("girth", 0.35 * _tall)
	match falls:
		&"side":
			var turned := Basis(Vector3.BACK, _over * PI * 0.5 * fallen)
			body = Transform3D(turned * body.basis, Vector3(0, lerpf(middle.y, girth, fallen), middle.z) - turned * body.basis * middle)
		&"back":
			var turned := Basis(Vector3.BACK, _over * PI * fallen)
			body = Transform3D(turned * body.basis, Vector3(0, lerpf(middle.y, girth, fallen) + sin(PI * fallen) * _tall * 0.5, middle.z) - turned * body.basis * middle)
		&"collapse":
			body.origin.y += (girth - middle.y) * fallen
			body.basis = Basis(Vector3.BACK, _over * 0.12 * fallen) * body.basis
		&"forward":
			var turned := Basis(Vector3.RIGHT, -PI * 0.48 * fallen)
			body = Transform3D(turned * body.basis, turned * body.origin + Vector3.UP * girth * 0.9 * fallen)
	_at[0] = body * Transform3D(Basis.IDENTITY, middle)
	var slither := 0.0
	if _spec.get("slithers", false):
		slither = sin(TAU * _phase) * 0.16 * _going * (1.0 - fallen)
		_at[0].basis = _at[0].basis * Basis(Vector3.UP, slither)
	var chest: int = _index[&"chest"]
	_hang(chest, Basis(Vector3.UP, -slither * 2.0 + _swish * -0.2))
	_bend_neck(_of(&"neck") - _graze * 0.1, slither)
	if _graze > 0.01 or falls == &"collapse":
		# Down until it touches the ground.
		var wanted := lerpf(_nose(), (0.06 if falls.is_empty() else 0.16) * _tall, _graze if falls.is_empty() else fallen)
		var low := -2.4
		var high := 0.0
		for i in 7:
			_bend_neck((low + high) * 0.5, slither)
			if _nose() > wanted:
				high = (low + high) * 0.5
			else:
				low = (low + high) * 0.5
	_wag(falls, fallen)
	_fold(falls, fallen)
	_raise_arms(limp)
	for leg in _legs:
		_step(leg, body, falls, limp)


## Puts a bone at the end of the one it hangs on, turned by that much further.
func _hang(index: int, turned := Basis.IDENTITY) -> void:
	var bone := _bones[index]
	var on := _at[bone.parent]
	_at[index] = Transform3D(on.basis * turned, on * (bone.at - _bones[bone.parent].at))


func _nose() -> float:
	var head: int = _index[&"head"]
	return (_at[head] * (_bones[head].end - _bones[head].at)).y


func _bend_neck(up: float, slither: float) -> void:
	var count := maxi(_necks.size(), 1)
	for i in _necks:
		_hang(i, Basis.from_euler(Vector3(up / count, _of(&"turn") * 0.6 / count + slither * 0.5 / count, 0)))
	var alone := up if _necks.is_empty() else 0.0
	# What the neck bends, the head bends back by half, to keep looking ahead.
	_hang(_index[&"head"], Basis.from_euler(Vector3(_of(&"head") + alone - (up * 0.35 if _necks else 0.0), _of(&"turn") * 0.4, 0)))
	if _index.has(&"jaw"):
		_hang(_index[&"jaw"], Basis(Vector3.RIGHT, -maxf(_of(&"jaw"), 0.0) * 0.6))


func _wag(falls: StringName, fallen: float) -> void:
	var count := maxi(_tail.size(), 1)
	var tempo := (1.3 / _slow() + _going * 2.5 + _ready * 1.5) * (1.0 - _flying * 0.4)
	for i in _tail.size():
		var late := float(i) / count
		var aside := (sin(_time * tempo - late * 2.6) * (0.12 + 0.1 * _ready + 0.05 * _going) * (0.4 + late) + _swish * 0.5 / count) * (1.0 - fallen)
		var lifted := -_of(&"tail") * (1.0 - late * 1.6) / count - _of(&"pitch") * (0.6 if i == 0 else 0.0)
		_hang(_tail[i], Basis.from_euler(Vector3(lifted + 0.3 * fallen + sin(_time * 1.9 - late * 2.0) * 0.06 * _flying, aside, 0)))
		if _flying < 0.5:
			_lay(_tail[i])


## Keeps the end of a bone out of the ground.
func _lay(index: int) -> void:
	var bone := _bones[index]
	var way := _at[index].basis * (bone.end - bone.at)
	var low := 0.05 * _tall - _at[index].origin.y
	if way.y >= low:
		return
	var far := way.length()
	var flat := (way * Vector3(1, 0, 1)).normalized()
	low = clampf(low, -far * 0.98, far * 0.98)
	_at[index].basis = Basis(Quaternion(way.normalized(), (flat * sqrt(far * far - low * low) + Vector3.UP * low).normalized())) * _at[index].basis


## Wings are made spread out. Folded, the wrists go up and the fingers lie back along the body.
func _fold(falls: StringName, fallen: float) -> void:
	if not _spec.has("wing"):
		return
	var open := clampf(_of(&"spread"), 0.0, 1.0)
	var beats := _time * TAU * (0.95 / _slow() + 0.55)
	var high := _flying * 0.6 + (1.0 - _flying) * open * 0.07
	if falls:
		open = lerpf(open, 0.85, fallen)
		high *= 1.0 - fallen
	for side: int in [1, -1]:
		var suffix := "_r" if side > 0 else "_l"
		var arm: int = _index[StringName("wing_0" + suffix)]
		_hang(arm)
		var on := _at[arm].basis
		var lift := (sin(beats) * high + 0.1 * _flying + (-0.95 * fallen if falls else 0.25 * open * (1.0 - _flying))) * side
		var bone := _bones[arm]
		var folded := Vector3(side * 0.42, 0.62, 0.42).normalized()
		var rest := (bone.end - bone.at).normalized()
		_at[arm].basis = on * Basis(Quaternion(rest, folded.slerp(Basis(Vector3.BACK, lift) * rest, open)))
		if dying:
			_lay(arm)
		var count: int = _spec.wing[2].size()
		var late := (sin(beats - 0.9) * high * 1.15 + 0.1 * _flying + (-0.75 * fallen if falls else 0.2 * open * (1.0 - _flying))) * side
		for i in count:
			var finger: int = _index[StringName("finger_%d%s" % [i, suffix])]
			_hang(finger)
			bone = _bones[finger]
			rest = (bone.end - bone.at).normalized()
			if i == count - 1: # Where the skin is grown to the body.
				var root := _at[bone_of_chest()] * (bone.end - _bones[bone_of_chest()].at)
				_at[finger].basis = Basis(Quaternion(rest, (root - _at[finger].origin).normalized()))
				continue
			folded = Vector3(side * (0.1 - 0.03 * i), -0.3 - 0.13 * i, 1.0).normalized()
			_at[finger].basis = on * Basis(Quaternion(rest, folded.slerp(Basis(Vector3.BACK, late) * rest, open)))
			if dying:
				_lay(finger)


func bone_of_chest() -> int:
	return _index[&"chest"]


func _raise_arms(limp: float) -> void:
	if not _spec.has("arms"):
		return
	for side: int in [1, -1]:
		var suffix := "_r" if side > 0 else "_l"
		var up := (_of(&"arms") + _of(&"arm_r" if side > 0 else &"arm_l")) * (1.0 - limp) + 0.12 * _ready + 1.1 * limp
		_hang(_index[StringName("arm_0" + suffix)], Basis(Vector3.RIGHT, up))
		_hang(_index[StringName("hand_0" + suffix)], Basis(Vector3.RIGHT, clampf(0.15 + up * 0.25, 0.0, 0.7)))


## Puts one foot where it belongs, and bends the leg to get there.
func _step(leg: Array, body: Transform3D, falls: StringName, limp: float) -> void:
	var thigh: int = leg[0]
	var shin: int = leg[1]
	var foot: int = leg[2]
	var order: int = leg[3]
	_hang(thigh)
	var hip := _at[thigh].origin
	var hip_was := _bones[thigh].at
	var knee_was := _bones[shin].at
	var foot_was := _bones[foot].at
	var front: bool = order < 2 and _spec.legs.size() > 1
	# On the ground it stays where it is, while the body goes on.
	var gait: Array = _spec.gait
	var gallop: Array = _spec.gallop
	var when := fposmod(_phase + lerpf(gait[order], gallop[order], _running), 1.0)
	var duty := _duty()
	var over := (velocity / size + Vector3(0, turning, 0).cross(foot_was)) * Vector3(1, 0, 1) * duty * _cycle()
	over = over.limit_length(_spec.stride * RUN_STRIDE * 1.15)
	var droops := 0.0
	var at := foot_was
	if when < duty:
		at += over * (0.5 - when / duty)
	else:
		var t := (when - duty) / (1.0 - duty)
		at += over * (smoothstep(0.0, 1.0, t) - 0.5)
		at.y += sin(PI * t) * _spec.lift * lerpf(1.0, 1.5, _running) * _going
		droops = sin(PI * t) * _going * (1.0 if not _spec.get("upright", false) else 0.3)
	# Or it goes where the body goes.
	var held := foot_was
	var free := _flying
	if front or _spec.acts[0] == &"pounce" and order < 4:
		free = maxf(free, clampf(_of(&"rear"), 0.0, 1.0))
		held += Vector3(0, 0.25, 0.08 if order % 2 else -0.06) * _tall * clampf(_of(&"rear"), 0.0, 1.0)
	if order == 0:
		held += Vector3(0, _of(&"paw_u"), -_of(&"paw_f")) * _tall
		free = maxf(free, clampf((absf(_of(&"paw_u")) + absf(_of(&"paw_f"))) * 3.0, 0.0, 1.0))
	if _flying > 0.01: # Drawn up, and trailing.
		held = held.lerp(Vector3(foot_was.x * 0.8, hip_was.y - _tall * (0.42 if front else 0.5), hip_was.z + _tall * (0.3 if front else 0.75)), _flying)
		droops = maxf(droops, _flying * 1.1)
	match falls:
		&"side":
			held = held.lerp(hip_was + (foot_was - hip_was) * 0.86 + Vector3(0, 0, (-0.16 if front else 0.2) * _tall), limp)
			free = limp
			droops = limp * 0.5
		&"back":
			held = held.lerp(Vector3(foot_was.x * 0.42, hip_was.y - _tall * 0.45, hip_was.z + (foot_was.z - hip_was.z) * 0.45), smoothstep(0.5, 1.3, _dead))
			free = limp
		&"forward":
			free = limp
		&"collapse":
			at = at.lerp(Vector3(foot_was.x * 1.5, foot_was.y, foot_was.z + (-0.3 if front else 0.25) * _tall), limp)
	at = at.lerp(body * held, free)
	# Two lengths, and the knee on the side it was.
	var upper := hip_was.distance_to(knee_was)
	var lower := knee_was.distance_to(foot_was)
	var line := at - hip
	var far := clampf(line.length(), absf(upper - lower) * 1.02 + 0.001, (upper + lower) * 0.999)
	line = line.normalized()
	var rest_line := (foot_was - hip_was).normalized()
	var pole := knee_was - hip_was
	pole -= rest_line * pole.dot(rest_line)
	if pole.length() < 0.03 * _tall:
		pole += Vector3(0, 0, -0.03 if front or _legs.size() == 2 else 0.03) * _tall
	pole = body.basis * pole
	pole = (pole - line * pole.dot(line)).normalized()
	var along := (upper * upper + far * far - lower * lower) / (2.0 * far)
	var knee := hip + line * along + pole * sqrt(maxf(upper * upper - along * along, 0.0))
	_at[thigh].basis = body.basis * Basis(Quaternion((knee_was - hip_was).normalized(), (body.basis.inverse() * (knee - hip)).normalized()))
	var end := hip + line * far
	_at[shin] = Transform3D(body.basis * Basis(Quaternion((foot_was - knee_was).normalized(), (body.basis.inverse() * (end - knee)).normalized())), knee)
	var flat := Basis(Vector3.UP, body.basis.get_euler().y) * Basis(Vector3.RIGHT, -droops * 0.9)
	_at[foot] = Transform3D(Basis(flat.get_rotation_quaternion().slerp((body.basis * Basis(Vector3.RIGHT, -droops * 0.9)).get_rotation_quaternion(), free)), end)
