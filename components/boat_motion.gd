class_name BoatMotion
extends Node3D
## How a boat sits on the water: it rises and falls, rolls and pitches on the swell, heels into its turns and lifts
## its bow when it gets going, and leaves foam behind it and at the bow while it moves. Only how it looks: the unit
## itself stays level where the mover puts it. Made by [method Unit._set_afloat].

## The swell, in metres and degrees, for a boat of [constant SIZE] metres; small boats are tossed about more.
const HEAVE := 0.07
const ROLL := 2.6
const PITCH := 1.3
const SIZE := 7.0
## Seconds for one swell, and the second, shorter one laid over it.
const PERIOD := 4.6
const CHOP := 2.1
## Degrees of heel at full speed in the tightest turn, and of bow up while getting going.
const HEEL := 7.0
const SQUAT := 2.5
## How quickly what it does follows what it did, per second.
const EASE := 2.5
## Foam: how long it lasts, how far it spreads, and how many bits there are at full speed.
const FOAM_LIFE := 4.5
const FOAM_SIZE := 2.4
const FOAM := 64

var _unit: Unit
var _body: Node3D
var _toss := 1.0
var _time := 0.0
var _phase := 0.0
var _last := Vector3.INF
var _last_yaw := 0.0
var _speed := 0.0
var _turn := 0.0
var _surge := 0.0
var _wake: GPUParticles3D
var _bow: GPUParticles3D


func setup(unit: Unit, body: Node3D) -> void:
	_unit = unit
	_body = body
	var box := unit.data.body_mesh.get_aabb()
	var length := maxf(box.size.z, 1.0) * unit.data.soldier_scale
	_toss = clampf(SIZE / length, 0.6, 1.8)
	# Boats side by side don't rock as one.
	_phase = float(unit.entity_id % 97) * 0.731
	var width := box.size.x * unit.data.soldier_scale
	# The front is towards -z, so the stern is at the far end of +z.
	_wake = _foam(Vector3(0, 0.04, box.end.z * unit.data.soldier_scale), Vector3(width * 0.3, 0, 0.2), 1.0)
	_bow = _foam(Vector3(0, 0.04, box.position.z * unit.data.soldier_scale * 0.85), Vector3(width * 0.45, 0, 0.1), 0.6)


func _process(delta: float) -> void:
	if _unit == null or delta <= 0.0:
		return
	var at := _unit.global_position
	var yaw := _unit.rotation.y
	if _last == Vector3.INF:
		_last = at
		_last_yaw = yaw
	var moved := Vector2(at.x - _last.x, at.z - _last.z).length() / delta
	var turned := wrapf(yaw - _last_yaw, -PI, PI) / delta
	_last = at
	_last_yaw = yaw
	var full := maxf(_unit.data.speed, 0.1)
	var ease := 1.0 - exp(-EASE * delta)
	var speed := clampf(moved / full, 0.0, 1.5)
	_surge = lerpf(_surge, clampf((speed - _speed) / maxf(delta, 0.001) * 0.5, -1.0, 1.0), ease)
	_speed = lerpf(_speed, speed, ease)
	_turn = lerpf(_turn, clampf(turned, -1.5, 1.5), ease)
	_time += delta
	var t := _time + _phase * PERIOD
	var swell := sin(TAU * t / PERIOD)
	var chop := sin(TAU * t / CHOP + _phase * 2.3)
	var heave := (swell * 0.7 + chop * 0.3) * HEAVE * _toss
	var roll := (sin(TAU * t / PERIOD * 0.83 + 1.1) * 0.8 + chop * 0.2) * ROLL * _toss
	var pitch := (cos(TAU * t / PERIOD * 1.13) * 0.7 + chop * 0.3) * PITCH * _toss
	# Into the turn, the way a hull leans when it is pushed round; and the bow up while it gathers way.
	roll += _turn * _speed * HEEL / 1.5
	pitch += maxf(_surge, 0.0) * SQUAT + _speed * SQUAT * 0.3
	_body.transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(pitch), 0.0, deg_to_rad(roll))), Vector3.UP * heave)
	var going := smoothstep(0.08, 0.6, _speed)
	_wake.emitting = going > 0.0
	_wake.amount_ratio = maxf(going, 0.01)
	_bow.emitting = going > 0.2
	_bow.amount_ratio = maxf(going, 0.01)


## Bits of foam left on the water where they were made, growing and fading.
func _foam(at: Vector3, spread: Vector3, scale_by: float) -> GPUParticles3D:
	var foam := GPUParticles3D.new()
	foam.amount = FOAM
	foam.lifetime = FOAM_LIFE * scale_by
	foam.local_coords = false
	foam.emitting = false
	foam.position = at
	foam.visibility_aabb = AABB(Vector3(-30, -2, -30), Vector3(60, 4, 60))
	foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = spread
	process.gravity = Vector3.ZERO
	process.direction = Vector3(1, 0, 0)
	process.spread = 180.0
	process.flatness = 1.0
	process.initial_velocity_min = 0.2
	process.initial_velocity_max = 0.6
	process.damping_min = 0.3
	process.damping_max = 0.6
	process.angle_min = -180.0
	process.angle_max = 180.0
	process.particle_flag_rotate_y = true
	process.scale_min = 0.5 * scale_by
	process.scale_max = 0.9 * scale_by
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.4))
	grow.add_point(Vector2(1, 2.4))
	var growing := CurveTexture.new()
	growing.curve = grow
	process.scale_curve = growing
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.95))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	var fading := GradientTexture1D.new()
	fading.gradient = fade
	process.color_ramp = fading
	foam.process_material = process
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * FOAM_SIZE
	quad.orientation = PlaneMesh.FACE_Y
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.vertex_color_use_as_albedo = true
	look.albedo_texture = blot()
	look.disable_receive_shadows = true
	quad.material = look
	foam.draw_pass_1 = quad
	add_child(foam)
	return foam


static var _blot_texture: Texture2D


## A soft round patch of white, shared by every boat, and by the smoke of fittings.
static func blot() -> Texture2D:
	if _blot_texture == null:
		var gradient := Gradient.new()
		gradient.set_color(0, Color(1, 1, 1, 0.9))
		gradient.set_color(1, Color(1, 1, 1, 0.0))
		gradient.add_point(0.55, Color(0.95, 0.97, 1.0, 0.55))
		var texture := GradientTexture2D.new()
		texture.gradient = gradient
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(1.0, 0.5)
		texture.width = 64
		texture.height = 64
		_blot_texture = texture
	return _blot_texture
