class_name SpellEffects
extends Node3D
## How spells look: bolts of fire that burn and smoke as they fly and burst where they land, lightning that strikes
## from the sky, shards of ice, and a ring that spreads where any spell lands. Only for looks: what spells do is in
## [CombatSystem].

enum Look { GLOW, FIRE, LIGHTNING, FROST }

const TIME := 0.7
## Lights that spells may have lit at once, since every one costs a little in every frame.
const MAX_LIGHTS := 8
## How high lightning comes from.
const CLOUD := 32.0
const FIRE_HOT := Color(1.0, 0.92, 0.62)
const FIRE := Color(1.0, 0.5, 0.14)
const FROST := Color(0.66, 0.88, 1.0)
const LIGHTNING := Color(0.78, 0.88, 1.0)

var _game: Match
var _ring := TorusMesh.new()
## What each spell's strike looks like, found from the spells there are.
var _looks: Dictionary[AttackData, Look] = {}
## What is drawn for every spell in the air, and where it was last seen.
var _flying: Dictionary[Object, Node3D] = {}
var _last_seen: Dictionary[Object, Vector3] = {}
var _lights := 0
var _dot: GradientTexture2D


func setup(game: Match) -> void:
	_game = game
	_ring.inner_radius = 0.86
	_ring.outer_radius = 1.0
	_ring.rings = 40
	_ring.ring_segments = 4
	_dot = GradientTexture2D.new()
	_dot.fill = GradientTexture2D.FILL_RADIAL
	_dot.fill_from = Vector2(0.5, 0.5)
	_dot.fill_to = Vector2(0.5, 0.0)
	_dot.width = 64
	_dot.height = 64
	var soft := Gradient.new()
	soft.set_color(0, Color.WHITE)
	soft.set_color(1, Color(1, 1, 1, 0))
	soft.add_point(0.35, Color(1, 1, 1, 0.75))
	_dot.gradient = soft
	for spell in Arms.SPELLS:
		_learn(spell)
	game.combat.spell_cast.connect(_show)


func _learn(ability: Ability) -> void:
	if ability.strike:
		_looks[ability.strike] = ability.look as Look


## Dragons have no spell to go by.
func _look_of(attack: AttackData) -> Look:
	return _looks.get(attack, Look.FIRE if attack.launch_sound == &"breath" else Look.GLOW)


func _show(ability: Ability, at: Vector3) -> void:
	_learn(ability)
	if not _game.fog.can_see(Match.LOCAL_PLAYER, at):
		return
	# What flies shows where it lands, when it gets there.
	if ability.strike and ability.strike.projectile_speed > 0.0:
		return
	if ability.look == Look.LIGHTNING:
		_lightning(at)
	_spread_ring(at, maxf(ability.radius, 1.5), ability.color)


func _process(_delta: float) -> void:
	var ahead := Engine.get_physics_interpolation_fraction() / Engine.physics_ticks_per_second
	var still: Dictionary[Object, bool] = {}
	for projectile in _game.combat.spells_in_flight():
		still[projectile] = true
		var at := projectile.position_at(projectile.time + ahead)
		if not _flying.has(projectile):
			_flying[projectile] = _bolt(_look_of(projectile.attack), projectile.attack.projectile_scale, at)
		var bolt := _flying[projectile]
		bolt.visible = _game.fog.can_see(Match.LOCAL_PLAYER, at)
		var way: Vector3 = at - _last_seen.get(projectile, projectile.from)
		bolt.global_position = at
		if way.length() > 0.001 and absf(way.normalized().y) < 0.99:
			bolt.global_basis = Basis.looking_at(way)
		_last_seen[projectile] = at
		var light := bolt.get_node_or_null(^"Light") as OmniLight3D
		if light:
			light.light_energy = light.get_meta(&"energy") * (0.8 + 0.4 * randf())
	for projectile: Object in _flying.keys():
		if still.has(projectile):
			continue
		var bolt := _flying[projectile]
		var attack: AttackData = projectile.get(&"attack")
		if bolt.visible:
			_burst(_look_of(attack), bolt.global_position, attack.splash, attack.projectile_scale)
		_let_go(bolt)
		_flying.erase(projectile)
		_last_seen.erase(projectile)


## What flies: a bright heart, a trail behind it, and light around it.
func _bolt(look: Look, size: float, at: Vector3) -> Node3D:
	var bolt := Node3D.new()
	bolt.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# There before the trail starts, or its first specks are left where it was made.
	bolt.position = at
	add_child(bolt)
	size = maxf(size, 1.0)
	match look:
		Look.FIRE:
			bolt.add_child(_heart(SphereMesh.new(), 0.1 * size, Color(1.0, 0.7, 0.3)))
			bolt.add_child(_trail(64, 0.4, 0.2 * size, [Color(1.0, 0.75, 0.3, 0.5), Color(FIRE, 0.4),
					Color(0.6, 0.12, 0.02, 0.2), Color(0, 0, 0, 0)], Vector3.UP * 2.0, 0.6, true))
			if Settings.effects > 0:
				bolt.add_child(_trail(14, 1.0, 0.35 * size, [Color(0.1, 0.09, 0.08, 0.0), Color(0.12, 0.1, 0.09, 0.45),
						Color(0.2, 0.19, 0.18, 0.0)], Vector3.UP * 1.2, 0.3, false))
			_light_up(bolt, FIRE, 2.6 * size, 5.0 * size)
		Look.FROST:
			var shard := PrismMesh.new()
			shard.size = Vector3(0.3, 1.0, 0.3) * 0.5 * size
			var heart := _heart(shard, 0.0, FROST * 1.1)
			heart.rotation.x = -PI / 2.0
			bolt.add_child(heart)
			bolt.add_child(_trail(28, 0.3, 0.12 * size, [Color(0.85, 0.95, 1.0, 0.6), Color(FROST, 0.4), Color(FROST, 0.0)], Vector3.DOWN * 0.5,
					0.3, true))
			_light_up(bolt, FROST, 1.2 * size, 3.5 * size)
		_:
			bolt.add_child(_heart(SphereMesh.new(), 0.12 * size, Color.WHITE * 2.0))
			bolt.add_child(_trail(24, 0.3, 0.14 * size, [Color.WHITE * 2.0, Color(1.0, 0.85, 0.5) * 1.4, Color(1, 0.8, 0.4, 0)],
					Vector3.ZERO, 0.3, true))
	return bolt


## Where it lands: a flash of light, sparks, and for what hits all around, the ring.
func _burst(look: Look, at: Vector3, radius: float, size: float) -> void:
	var burst := Node3D.new()
	burst.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(burst)
	burst.global_position = at
	size = maxf(size, 1.0)
	var wide := maxf(radius, 0.8 * size)
	match look:
		Look.FIRE:
			burst.add_child(_sparks(int(18 * size), 0.6, 0.4 * size, Vector2(2.0, 5.5) * sqrt(wide),
					[Color(1.0, 0.7, 0.25, 0.45), Color(FIRE, 0.35), Color(0.55, 0.1, 0.02, 0.18), Color(0, 0, 0, 0)],
					Vector3.UP * 2.0, true))
			burst.add_child(_sparks(int(14 * size), 0.9, 0.06, Vector2(4.0, 9.0), [Color(1.0, 0.8, 0.4), FIRE, Color(FIRE, 0)],
					Vector3.DOWN * 9.0, true))
			if Settings.effects > 0:
				burst.add_child(_sparks(int(10 * size), 1.8, 0.9 * size, Vector2(0.5, 1.5), [Color(0.1, 0.09, 0.08, 0.0),
						Color(0.13, 0.11, 0.1, 0.55), Color(0.2, 0.2, 0.2, 0.0)], Vector3.UP * 1.0, false))
			_flash(burst, FIRE, 7.0 * size, 4.0 + wide * 2.0, 0.5)
			if radius > 0.0:
				_spread_ring(at, radius, FIRE)
		Look.FROST:
			burst.add_child(_sparks(18, 0.6, 0.1, Vector2(2.0, 5.0), [Color(0.85, 0.95, 1.0), FROST, Color(FROST, 0)],
					Vector3.DOWN * 9.0, true))
			burst.add_child(_sparks(8, 0.9, 0.5, Vector2(0.3, 1.0), [Color(FROST, 0.6), Color(FROST, 0.3), Color(FROST, 0)],
					Vector3.ZERO, false))
			_flash(burst, FROST, 3.0, 4.0, 0.3)
		_:
			burst.add_child(_sparks(14, 0.4, 0.15, Vector2(1.5, 3.5), [Color.WHITE * 2.0, Color(1, 0.85, 0.5, 0)],
					Vector3.ZERO, true))
	get_tree().create_timer(2.0).timeout.connect(burst.queue_free)


## A jagged bolt out of the sky, struck twice in the same breath, as lightning does, and sparks where it hits.
func _lightning(at: Vector3) -> void:
	var strike := Node3D.new()
	strike.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(strike)
	strike.global_position = at
	var top := Vector3(randf_range(-4.0, 4.0), CLOUD, randf_range(-4.0, 4.0))
	var first := _bolt_of_lightning(top)
	var second := _bolt_of_lightning(top)
	strike.add_child(first)
	strike.add_child(second)
	second.visible = false
	strike.add_child(_sparks(36, 0.5, 0.07, Vector2(3.0, 9.0), [Color.WHITE * 5.0, LIGHTNING * 3.0, Color(LIGHTNING, 0)],
			Vector3.DOWN * 12.0, true))
	if Settings.effects > 0:
		strike.add_child(_sparks(10, 1.6, 1.0, Vector2(0.4, 1.4), [Color(0.12, 0.12, 0.13, 0.0), Color(0.15, 0.15, 0.16, 0.5),
				Color(0.2, 0.2, 0.2, 0.0)], Vector3.UP * 0.8, false))
	var light := _flash(strike, LIGHTNING, 14.0, 22.0, 0.45)
	if light:
		light.position = Vector3.UP * 4.0
	var tween := strike.create_tween()
	tween.tween_interval(0.07)
	tween.tween_callback(func() -> void: first.visible = false)
	tween.tween_interval(0.05)
	tween.tween_callback(func() -> void: second.visible = true)
	tween.tween_interval(0.1)
	tween.tween_callback(func() -> void: first.visible = true)
	tween.tween_property(second, "transparency", 1.0, 0.25)
	tween.parallel().tween_property(first, "transparency", 1.0, 0.25)
	get_tree().create_timer(2.0).timeout.connect(strike.queue_free)


## One path down from up there to the ground beneath, which wanders, and splits off a few times on the way.
func _bolt_of_lightning(top: Vector3) -> MeshInstance3D:
	var paths: Array[PackedVector3Array] = [_jag(top, Vector3.ZERO, 7, 2.6)]
	for i in 3:
		var main := paths[0]
		var from := main[randi_range(main.size() / 5, main.size() * 3 / 4)]
		var out := Vector3(randf_range(-1.0, 1.0), randf_range(-1.6, -0.6), randf_range(-1.0, 1.0)) * randf_range(3.0, 7.0)
		paths.append(_jag(from, from + out, 4, 1.0))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in paths.size():
		_ribbons(tool, paths[n], 0.14 if n == 0 else 0.07, Color.WHITE)
		_ribbons(tool, paths[n], 0.6 if n == 0 else 0.25, Color(0.35, 0.5, 1.0, 0.12))
	var instance := MeshInstance3D.new()
	instance.mesh = tool.commit()
	instance.material_override = _glowing(Color(2.2, 2.5, 3.2), true)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


## A line that wanders: every middle pushed aside, again and again, less each time.
func _jag(from: Vector3, to: Vector3, depth: int, push: float) -> PackedVector3Array:
	var points := PackedVector3Array([from, to])
	for level in depth:
		var finer := PackedVector3Array()
		for i in points.size() - 1:
			finer.append(points[i])
			finer.append((points[i] + points[i + 1]) / 2.0 + Vector3(randf_range(-1, 1), randf_range(-0.3, 0.3),
					randf_range(-1, 1)) * push)
		finer.append(points[-1])
		points = finer
		push *= 0.55
	return points


## Two flat strips crossed along the path, so that it looks as wide from anywhere.
func _ribbons(tool: SurfaceTool, path: PackedVector3Array, width: float, color: Color) -> void:
	for across: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
		for i in path.size() - 1:
			var a := path[i]
			var b := path[i + 1]
			var side := (b - a).cross(across).normalized() * width / 2.0
			if side.length() < 0.001:
				continue
			for corner: Vector3 in [a - side, a + side, b + side, a - side, b + side, b - side]:
				tool.set_color(color)
				tool.add_vertex(corner)


## A solid that glows; a sphere is made the radius given.
func _heart(mesh: PrimitiveMesh, radius: float, color: Color) -> MeshInstance3D:
	if mesh is SphereMesh:
		(mesh as SphereMesh).radius = radius
		(mesh as SphereMesh).height = radius * 2.0
		(mesh as SphereMesh).radial_segments = 12
		(mesh as SphereMesh).rings = 6
	var heart := MeshInstance3D.new()
	heart.mesh = mesh
	heart.material_override = _glowing(color, false)
	heart.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return heart


## Specks left behind as it flies, which rise or fall and fade through the colours given.
func _trail(amount: int, lifetime: float, size: float, colors: Array, gravity: Vector3, spread: float,
		bright: bool) -> GPUParticles3D:
	var specks := _specks(amount, lifetime, size, colors, gravity, bright)
	var motion := specks.process_material as ParticleProcessMaterial
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	motion.emission_sphere_radius = size * 0.5
	motion.direction = Vector3.BACK
	motion.spread = 180.0
	motion.initial_velocity_min = 0.0
	motion.initial_velocity_max = spread
	specks.local_coords = false
	return specks


## Specks thrown out all at once, all around.
func _sparks(amount: int, lifetime: float, size: float, speed: Vector2, colors: Array, gravity: Vector3,
		bright: bool) -> GPUParticles3D:
	var specks := _specks(amount, lifetime, size, colors, gravity, bright)
	specks.one_shot = true
	specks.explosiveness = 0.95
	var motion := specks.process_material as ParticleProcessMaterial
	motion.direction = Vector3.UP
	motion.spread = 180.0
	motion.initial_velocity_min = speed.x
	motion.initial_velocity_max = speed.y
	motion.damping_min = 1.0
	motion.damping_max = 3.0
	return specks


## Soft round specks facing the camera, fewer when effects are Low, going from colour to colour as they age; bright
## ones add light, the others (smoke) cover what is behind them.
func _specks(amount: int, lifetime: float, size: float, colors: Array, gravity: Vector3, bright: bool) -> GPUParticles3D:
	var specks := GPUParticles3D.new()
	specks.amount = maxi(int(amount * (0.5 if Settings.effects == 0 else 1.0)), 1)
	specks.lifetime = lifetime
	specks.randomness = 0.4
	specks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	specks.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	specks.visibility_aabb = AABB(Vector3.ONE * -8.0, Vector3.ONE * 16.0)
	var motion := ParticleProcessMaterial.new()
	motion.gravity = gravity
	motion.scale_min = 0.6
	motion.scale_max = 1.2
	motion.angle_min = -180.0
	motion.angle_max = 180.0
	var fade := Gradient.new()
	fade.remove_point(1)
	fade.set_color(0, colors[0])
	for i in range(1, colors.size()):
		fade.add_point(float(i) / (colors.size() - 1), colors[i])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	ramp.use_hdr = true
	motion.color_ramp = ramp
	var shrink := Curve.new()
	shrink.max_value = 2.0
	shrink.add_point(Vector2(0.0, 0.6))
	shrink.add_point(Vector2(0.25, 1.0))
	shrink.add_point(Vector2(1.0, 0.4 if bright else 1.6))
	var curve := CurveTexture.new()
	curve.curve = shrink
	motion.scale_curve = curve
	specks.process_material = motion
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size * 2.0
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.vertex_color_use_as_albedo = true
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if bright else BaseMaterial3D.BLEND_MODE_MIX
	look.albedo_texture = _dot
	look.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	quad.material = look
	specks.draw_pass_1 = quad
	return specks


## Unlit and adding light to what is behind; brighter than white, so that it glows.
func _glowing(color: Color, by_vertex: bool) -> StandardMaterial3D:
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.vertex_color_use_as_albedo = by_vertex
	look.albedo_color = color
	look.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return look


## Light that stays with it, if there is light to spare.
func _light_up(at: Node3D, color: Color, energy: float, reach: float) -> void:
	var light := _light(color, energy, reach)
	if light:
		light.name = &"Light"
		light.set_meta(&"energy", energy)
		at.add_child(light)


## Light that flares and dies away.
func _flash(at: Node3D, color: Color, energy: float, reach: float, time: float) -> OmniLight3D:
	var light := _light(color, energy, reach)
	if light:
		at.add_child(light)
		light.position = Vector3.UP * 0.6
		light.create_tween().tween_property(light, "light_energy", 0.0, time).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	return light


## None when effects are Low, or when enough are lit already.
func _light(color: Color, energy: float, reach: float) -> OmniLight3D:
	if Settings.effects == 0 or _lights >= MAX_LIGHTS:
		return null
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.omni_attenuation = 1.6
	light.shadow_enabled = false
	light.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_lights += 1
	light.tree_exiting.connect(func() -> void: _lights -= 1)
	return light


## Stops the trail where it is, and lets what is already in the air fade before going.
func _let_go(bolt: Node3D) -> void:
	for child in bolt.get_children():
		if child is GPUParticles3D:
			(child as GPUParticles3D).emitting = false
		elif child is VisualInstance3D:
			(child as VisualInstance3D).visible = false
	get_tree().create_timer(1.2).timeout.connect(bolt.queue_free)


func _spread_ring(at: Vector3, radius: float, color: Color) -> void:
	var ring := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_color = color
	ring.mesh = _ring
	ring.material_override = material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(ring)
	ring.global_position = at + Vector3.UP * 0.4
	ring.scale = Vector3.ONE * 0.3
	var tween := ring.create_tween().set_parallel()
	tween.tween_property(ring, "scale", Vector3(radius, 1.5, radius), TIME).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(material, "albedo_color:a", 0.0, TIME)
	tween.chain().tween_callback(ring.queue_free)
