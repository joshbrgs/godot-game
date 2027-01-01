class_name SwampAir
extends Node3D
## What hangs over swamps: mist by day and night, and in the dark small green lights that go nowhere.

const LIGHTS := 9

var _wisps: Array[CPUParticles3D] = []
var _game: Match


func setup(game: Match) -> void:
	_game = game
	if game.plan == null or game.plan.swamps == null:
		return
	for swamp in game.plan.swamps.all:
		var at := Vector3(swamp.at.x, Terrain.WATER_LEVEL, swamp.at.y)
		add_child(mist(at + Vector3.UP * 0.9, swamp.radius * 0.85, 34, Color(0.56, 0.66, 0.44), 0.24))
		var wisps := _make_wisps(swamp.radius * 0.8)
		wisps.position = at + Vector3.UP * 1.3
		add_child(wisps)
		_wisps.append(wisps)


func _process(_delta: float) -> void:
	for wisps in _wisps:
		wisps.visible = _game.day_night.darkness() > 0.55


## A low bank of it around [param at], [param reach] metres each way.
static func mist(at: Vector3, reach: float, amount: int, color: Color, thickness: float) -> CPUParticles3D:
	var mist_bank := CPUParticles3D.new()
	mist_bank.amount = amount
	mist_bank.lifetime = 16.0
	mist_bank.preprocess = 16.0
	mist_bank.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	mist_bank.emission_box_extents = Vector3(reach, 0.5, reach)
	mist_bank.direction = Vector3.RIGHT
	mist_bank.spread = 180.0
	mist_bank.flatness = 1.0
	mist_bank.gravity = Vector3.ZERO
	mist_bank.initial_velocity_min = 0.15
	mist_bank.initial_velocity_max = 0.6
	mist_bank.angle_max = 360.0
	mist_bank.scale_amount_min = 9.0
	mist_bank.scale_amount_max = 17.0
	var fade := Gradient.new()
	fade.set_color(0, Color(color, 0.0))
	fade.set_color(1, Color(color, 0.0))
	fade.add_point(0.35, Color(color, thickness))
	fade.add_point(0.65, Color(color.darkened(0.05), thickness))
	mist_bank.color_ramp = fade
	var paint := _glowing()
	paint.proximity_fade_enabled = true
	paint.proximity_fade_distance = 1.5
	var quad := QuadMesh.new()
	quad.material = paint
	quad.size = Vector2(1.0, 0.45)
	mist_bank.mesh = quad
	mist_bank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mist_bank.position = at
	var wide := reach * 1.4 + 10.0
	mist_bank.visibility_aabb = AABB(Vector3(-wide, -4, -wide), Vector3(wide * 2, 16, wide * 2))
	return mist_bank


static func _glowing() -> StandardMaterial3D:
	var puff := GradientTexture2D.new()
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(1.0, 0.5)
	puff.gradient = Gradient.new()
	puff.gradient.set_color(0, Color.WHITE)
	puff.gradient.set_color(1, Color(1, 1, 1, 0))
	var paint := StandardMaterial3D.new()
	paint.albedo_texture = puff
	paint.vertex_color_use_as_albedo = true
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	return paint


func _make_wisps(reach: float) -> CPUParticles3D:
	var wisps := CPUParticles3D.new()
	wisps.amount = LIGHTS
	wisps.lifetime = 9.0
	wisps.preprocess = 9.0
	wisps.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	wisps.emission_box_extents = Vector3(reach, 0.6, reach)
	wisps.direction = Vector3.UP
	wisps.spread = 180.0
	wisps.gravity = Vector3.ZERO
	wisps.initial_velocity_min = 0.1
	wisps.initial_velocity_max = 0.45
	wisps.scale_amount_min = 0.35
	wisps.scale_amount_max = 0.8
	var fade := Gradient.new()
	fade.set_color(0, Color(0.6, 1.0, 0.5, 0.0))
	fade.set_color(1, Color(0.6, 1.0, 0.5, 0.0))
	fade.add_point(0.2, Color(0.7, 1.0, 0.55, 0.9))
	fade.add_point(0.5, Color(0.5, 1.0, 0.6, 0.35))
	fade.add_point(0.75, Color(0.7, 1.0, 0.55, 0.9))
	wisps.color_ramp = fade
	var quad := QuadMesh.new()
	quad.material = _glowing()
	wisps.mesh = quad
	wisps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wisps.visibility_aabb = AABB(Vector3(-reach, -3, -reach) * 1.4, Vector3(reach * 2, 8, reach * 2) * 1.4)
	return wisps
