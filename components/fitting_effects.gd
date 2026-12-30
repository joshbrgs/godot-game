class_name FittingEffects
extends Node3D
## What a fitting on a wall does while it works, in looks only. A machine that throws, such as a mangonel, swings its
## arm over and is wound back down; a cauldron tips its pot when it pours, and its fire burns and smokes, with steam over
## the oil, all the time. The arm is the model's ARM part, turned by the shader's `thrown` (see shaders/model.gdshader).
## A child of [member Building._fitting], so it turns with it; positions are in the fitting's own space, outwards being -z.

## Seconds for a throw, and how long the arm rests before it is wound back over most of the time until the next.
const THROW := 0.18
const REST := 0.7
const WIND := 0.6
## Seconds to tip the pot, to hold it over, and to bring it back.
const TIP := 0.4
const HOLD := 0.7
const RIGHTEN := 1.2
## Where the cauldron's fire and its pot are, in its model (art/blender/siege.py, cauldron).
const HEARTH := Vector3(0, 0.55, -0.1)
const POT := Vector3(0, 1.35, -2.3)

var _mesh: GeometryInstance3D
var _pours := false
var _cooldown := 1.0
var _swing: Tween
var _smoke: GPUParticles3D
var _steam: GPUParticles3D
var _glow: OmniLight3D
var _flicker := 0.0


## Shows what goes with the fitting, or nothing when it has no attack.
func show_for(mesh: GeometryInstance3D, technology: Technology) -> void:
	_mesh = mesh
	var attack := technology.attack if technology else null
	var pours := attack != null and attack.pours
	if pours != _pours or (attack == null and _smoke):
		_clear()
	_pours = pours
	_cooldown = attack.cooldown if attack else 1.0
	if _swing:
		_swing.kill()
	# A throwing arm waits wound back and loaded; a pot waits upright.
	_set_thrown(0.0 if pours or attack == null else 1.0)
	if pours and _smoke == null:
		_smoke = _puffs(HEARTH, Color(0.32, 0.3, 0.28, 0.5), 18, 4.0, 1.1, Vector3(0.25, 0, 0.25))
		_steam = _puffs(POT, Color(0.92, 0.92, 0.9, 0.35), 14, 2.2, 0.6, Vector3(0.35, 0, 0.35))
		_glow = OmniLight3D.new()
		_glow.light_color = Color(1.0, 0.6, 0.25)
		_glow.omni_range = 3.5
		_glow.light_energy = 1.2
		_glow.position = HEARTH
		add_child(_glow)
	set_process(_glow != null)


## The fitting has just struck: the arm comes over, or the pot tips.
func strike() -> void:
	if _mesh == null:
		return
	if _swing:
		_swing.kill()
	_swing = create_tween()
	if _pours:
		_swing.tween_method(_set_thrown, 0.0, 1.0, TIP).set_trans(Tween.TRANS_SINE)
		_swing.tween_callback(func() -> void: _steam.amount_ratio = 1.0)
		_swing.tween_interval(HOLD)
		_swing.tween_method(_set_thrown, 1.0, 0.0, RIGHTEN).set_trans(Tween.TRANS_SINE)
		_swing.tween_callback(func() -> void: _steam.amount_ratio = 0.4)
	else:
		_swing.tween_method(_set_thrown, 1.0, 0.0, THROW).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_swing.tween_interval(REST)
		_swing.tween_method(_set_thrown, 0.0, 1.0, maxf(_cooldown * WIND, 0.5)).set_trans(Tween.TRANS_SINE)


func _process(delta: float) -> void:
	_flicker += delta
	_glow.light_energy = 1.0 + 0.25 * sin(_flicker * 13.0) + 0.15 * sin(_flicker * 31.0)


func _set_thrown(value: float) -> void:
	_mesh.set_instance_shader_parameter(&"thrown", value)


func _clear() -> void:
	for child in get_children():
		child.queue_free()
	_smoke = null
	_steam = null
	_glow = null


## Puffs that rise from a place, spread and fade.
func _puffs(at: Vector3, color: Color, amount: int, life: float, size: float, spread: Vector3) -> GPUParticles3D:
	var puffs := GPUParticles3D.new()
	puffs.amount = amount
	puffs.lifetime = life
	puffs.position = at
	puffs.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 10, 8))
	puffs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puffs.amount_ratio = 0.4 if color.a < 0.4 else 1.0
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = spread
	process.direction = Vector3.UP
	process.spread = 12.0
	process.gravity = Vector3(0.15, 0.35, 0)
	process.initial_velocity_min = 0.4
	process.initial_velocity_max = 0.8
	process.angle_min = -180.0
	process.angle_max = 180.0
	process.scale_min = 0.6
	process.scale_max = 1.0
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.5))
	grow.add_point(Vector2(1, 2.2))
	var growing := CurveTexture.new()
	growing.curve = grow
	process.scale_curve = growing
	var fade := Gradient.new()
	fade.set_color(0, Color(color, 0.0))
	fade.add_point(0.15, color)
	fade.set_color(1, Color(color, 0.0))
	var fading := GradientTexture1D.new()
	fading.gradient = fade
	process.color_ramp = fading
	puffs.process_material = process
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.vertex_color_use_as_albedo = true
	look.albedo_texture = BoatMotion.blot()
	quad.material = look
	puffs.draw_pass_1 = quad
	add_child(puffs)
	return puffs
