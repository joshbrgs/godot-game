class_name Impacts
extends Node3D
## Where a captain's blade lands: blood from flesh, sparks from a weapon or a shield held up against it, and grit from
## walls. Follows [CombatSystem], and changes nothing about the match.

## How many of each may be in the air at once; the oldest is used again.
const POOL := 8
const BLOOD := Color(0.42, 0.03, 0.03)
const SPARK := Color(1.0, 0.72, 0.3)
const GRIT := Color(0.55, 0.5, 0.44)

enum Kind { BLOOD, SPARKS, GRIT, WATER }

var _game: Match
var _pools: Dictionary[Kind, Array] = {}
var _next: Dictionary[Kind, int] = {}
## The last place a captain's blade touched, and what it turned out to be, until the end of the frame.
var _at := Vector3.INF
var _kind := Kind.GRIT
## What the blade struck just before it touches, as [CombatSystem] says so first; -1 for nothing yet.
var _struck := -1


func setup(game: Match) -> void:
	_game = game
	for kind: Kind in [Kind.BLOOD, Kind.SPARKS, Kind.GRIT, Kind.WATER]:
		_pools[kind] = []
		_next[kind] = 0
	game.combat.contact.connect(func(captain: Unit, at: Vector3, _part: HurtBoxes.Part) -> void:
		if captain.owner_id != Match.LOCAL_PLAYER:
			return
		if _at == Vector3.INF:
			_show.call_deferred()
		_at = at
		_kind = _struck as Kind if _struck >= 0 else Kind.GRIT
		_struck = -1)
	game.combat.captain_hit.connect(func(captain: Unit, target: Health, _head: bool) -> void:
		if captain.owner_id == Match.LOCAL_PLAYER and target.entity is Unit:
			_struck = Kind.SPARKS if (target.entity as Unit).data.is_machine() else Kind.BLOOD)
	game.combat.warded_off.connect(func(_captain: Unit, _by: Unit) -> void:
		_kind = Kind.SPARKS)


## Whatever the blade met this frame.
func _show() -> void:
	if _at != Vector3.INF:
		burst(_kind, _at)
	_at = Vector3.INF
	_struck = -1


func burst(kind: Kind, at: Vector3) -> GPUParticles3D:
	var pool: Array = _pools[kind]
	var spray: GPUParticles3D
	if pool.size() < POOL:
		spray = _make(kind)
		add_child(spray)
		pool.append(spray)
	else:
		spray = pool[_next[kind]]
		_next[kind] = (_next[kind] + 1) % POOL
	spray.global_position = at
	spray.restart()
	spray.emitting = true
	return spray


static func _make(kind: Kind) -> GPUParticles3D:
	var spray := GPUParticles3D.new()
	spray.one_shot = true
	spray.explosiveness = 0.95
	spray.local_coords = false
	spray.emitting = false
	var motion := ParticleProcessMaterial.new()
	motion.direction = Vector3.UP
	motion.gravity = Vector3(0, -9.8, 0)
	var dot := QuadMesh.new()
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.vertex_color_use_as_albedo = true
	look.disable_fog = true
	match kind:
		Kind.BLOOD:
			spray.amount = 22
			spray.lifetime = 0.7
			motion.spread = 70.0
			motion.initial_velocity_min = 1.2
			motion.initial_velocity_max = 3.4
			motion.scale_min = 0.6
			motion.scale_max = 1.6
			motion.color = BLOOD
			dot.size = Vector2(0.035, 0.035)
		Kind.SPARKS:
			spray.amount = 20
			spray.lifetime = 0.3
			motion.spread = 65.0
			motion.initial_velocity_min = 1.5
			motion.initial_velocity_max = 3.5
			motion.scale_min = 0.5
			motion.scale_max = 1.0
			motion.color = SPARK * 1.5 # Bright enough to glow a little.
			dot.size = Vector2(0.012, 0.06)
			motion.particle_flag_align_y = true
			look.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
			look.cull_mode = BaseMaterial3D.CULL_DISABLED
		Kind.WATER:
			spray.amount = 34
			spray.lifetime = 0.9
			motion.spread = 48.0
			motion.initial_velocity_min = 2.0
			motion.initial_velocity_max = 5.2
			motion.scale_min = 0.6
			motion.scale_max = 2.0
			motion.color = Color(0.34, 0.44, 0.2)
			dot.size = Vector2(0.07, 0.07)
		Kind.GRIT:
			spray.amount = 14
			spray.lifetime = 0.6
			motion.spread = 60.0
			motion.initial_velocity_min = 1.0
			motion.initial_velocity_max = 2.5
			motion.color = GRIT
			dot.size = Vector2(0.03, 0.03)
	dot.material = look
	spray.process_material = motion
	spray.draw_pass_1 = dot
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spray.visibility_aabb = AABB(Vector3(-3, -3, -3), Vector3(6, 6, 6))
	return spray
