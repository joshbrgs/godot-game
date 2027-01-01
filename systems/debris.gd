class_name Debris
extends Node3D
## Things that break, for the eye: trees tip over and hit the ground, walls topple, buildings cave in, and pieces fly, bounce
## and come to rest. A small simulation of its own, which costs less than rigid bodies and needs no colliders. Changes nothing
## about the match: whom it hurts is up to [CollapseSystem].

## Something heavy came down there.
signal crashed(at: Vector3, weight: float)

const GRAVITY := 9.8
const MOST_PIECES := 320
## How much of its speed a piece keeps when it bounces, upwards and along the ground.
const BOUNCE := 0.34
const DRAG := 0.55
const LIES := 9.0
const SINKS := 2.0
## Of trees and such, how many can fall or lie at the same time, and for how long.
const MOST_TRUNKS := 24
const TRUNK_LIES := 16.0
const SHUDDER := 0.2
const STONE: Array[Color] = [Color("8d8a84"), Color("a19d95"), Color("6f6d69")]
const WOOD: Array[Color] = [Color("7a5a3a"), Color("5f452c"), Color("93704a")]
const LEAVES: Array[Color] = [Color("4c6b35"), Color("5f7d3d"), Color("3d5a2c")]
const EARTH: Array[Color] = [Color("5a4a36"), Color("6b5940"), Color("4a3d2d")]
const DUST := Color(0.66, 0.61, 0.54, 0.62)
const MOST_PUFFS := 90
const PUFF_LASTS := 2.4


class Piece:
	var at: Vector3
	var velocity: Vector3
	var turn: Basis
	var axis: Vector3
	var spin: float
	var size: Vector3
	var color: Color
	## Seconds that it has been lying there, or below zero.
	var rested := -1.0


class Puff:
	var at: Vector3
	var velocity: Vector3
	var size: float
	var age := 0.0
	var life: float


## Something tall that tips over around its foot.
class Trunk:
	var body: Node3D
	var stands: Transform3D
	var axis: Vector3
	var length: float
	var angle := CollapseSystem.LEANS
	var speed := CollapseSystem.TIPS
	## How far it can tip before it lies on the ground.
	var end := PI / 2.0
	var has_hit := false
	var rested := -1.0
	var litter: Array[Color] = []


var pieces: Array[Piece] = []
var puffs: Array[Puff] = []
var trunks: Array[Trunk] = []

var _game: Match
var _drawn := MultiMeshInstance3D.new()
var _dust := MultiMeshInstance3D.new()


func setup(game: Match) -> void:
	_game = game
	var box := BoxMesh.new()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 1.0
	box.material = material
	_prepare(_drawn, box, MOST_PIECES)
	var quad := QuadMesh.new()
	quad.material = _make_puff()
	_prepare(_dust, quad, MOST_PUFFS)
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.forest.felled.connect(_on_felled)
	game.combat.landed.connect(_on_landed)
	game.combat.blasted.connect(_on_blasted)
	game.combat.shield_broke.connect(_on_shield_broke)
	game.entities.building_lost.connect(_on_building_lost)
	game.entities.unit_lost.connect(_on_unit_lost)


func _prepare(drawn: MultiMeshInstance3D, mesh: Mesh, most: int) -> void:
	drawn.multimesh = MultiMesh.new()
	drawn.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	drawn.multimesh.use_colors = true
	drawn.multimesh.mesh = mesh
	drawn.multimesh.instance_count = most
	drawn.multimesh.visible_instance_count = 0
	drawn.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var size := _game.terrain.size
	drawn.custom_aabb = AABB(Vector3(-size / 2.0, -10, -size / 2.0), Vector3(size, 90, size))
	add_child(drawn)


## So many pieces fly from around [param at], up to [param spread] metres from there, most of them towards [param push].
func burst(at: Vector3, count: int, colors: Array[Color], spread := Vector3.ONE * 0.4, push := Vector3.ZERO, size := 0.3) -> void:
	for i in count:
		var piece := Piece.new()
		var beside := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))
		piece.at = at + beside * spread
		piece.velocity = beside * Vector3(2.2, 0, 2.2) + Vector3.UP * randf_range(1.5, 4.5) + push * randf_range(0.4, 1.3)
		piece.turn = Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU)
		piece.axis = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0.3).normalized()
		piece.spin = randf_range(3.0, 11.0)
		piece.size = Vector3(randf_range(0.5, 1.5), randf_range(0.4, 0.9), randf_range(0.5, 1.2)) * size
		piece.color = colors[randi() % colors.size()].darkened(randf() * 0.2)
		pieces.append(piece)
	if pieces.size() > MOST_PIECES:
		pieces = pieces.slice(pieces.size() - MOST_PIECES)


## A cloud of it, up to [param height] metres up.
func dust(at: Vector3, radius: float, height := 0.6) -> void:
	for i in clampi(roundi(radius * 5.0), 6, 26):
		var puff := Puff.new()
		var beside := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
		puff.at = at + beside * radius * 0.7 + Vector3.UP * randf_range(0.2, maxf(height, 0.4))
		puff.velocity = beside * randf_range(0.5, 1.8) + Vector3.UP * randf_range(0.2, 0.9)
		puff.size = randf_range(0.8, 1.4) * (1.0 + radius * 0.15)
		puff.life = randf_range(1.2, PUFF_LASTS)
		puffs.append(puff)
	if puffs.size() > MOST_PUFFS:
		puffs = puffs.slice(puffs.size() - MOST_PUFFS)


## Lets [param body] tip over towards [param away] from where it stands.
func tip(body: Node3D, stands: Transform3D, length: float, away: Vector3, litter: Array[Color] = []) -> void:
	var trunk := Trunk.new()
	away = (away * Vector3(1, 0, 1)).normalized() if (away * Vector3(1, 0, 1)).length() > 0.01 else Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	trunk.body = body
	trunk.stands = stands
	trunk.length = maxf(length, 0.5)
	trunk.axis = Vector3.UP.cross(away).normalized()
	trunk.litter = litter
	# Up a slope it lies down sooner.
	var tip_at := stands.origin + away * trunk.length
	trunk.end = clampf(PI / 2.0 - atan2(_floor(tip_at) - stands.origin.y, trunk.length), 0.8, 2.2) * 0.96
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(body)
	body.global_transform = stands
	trunks.append(trunk)
	if trunks.size() > MOST_TRUNKS:
		trunks.pop_front().body.queue_free()


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	for trunk: Trunk in trunks.duplicate():
		_move_trunk(trunk, delta)
	_move_dust(delta)
	if pieces.is_empty() and _drawn.multimesh.visible_instance_count == 0:
		return
	var left: Array[Piece] = []
	for piece in pieces:
		if _move_piece(piece, delta):
			left.append(piece)
	pieces = left
	for i in pieces.size():
		_drawn.multimesh.set_instance_transform(i, Transform3D(pieces[i].turn.scaled_local(pieces[i].size), pieces[i].at))
		_drawn.multimesh.set_instance_color(i, pieces[i].color)
	_drawn.multimesh.visible_instance_count = pieces.size()


func _move_dust(delta: float) -> void:
	if puffs.is_empty() and _dust.multimesh.visible_instance_count == 0:
		return
	for puff in puffs:
		puff.age += delta
		puff.at += puff.velocity * delta
		puff.velocity *= 1.0 - 1.2 * delta
	puffs.assign(puffs.filter(func(p: Puff) -> bool: return p.age < p.life))
	for i in puffs.size():
		var share := puffs[i].age / puffs[i].life
		_dust.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * puffs[i].size * (0.7 + 1.5 * sqrt(share))), puffs[i].at))
		_dust.multimesh.set_instance_color(i, Color(DUST, DUST.a * minf(share * 12.0, 1.0) * (1.0 - share)))
	_dust.multimesh.visible_instance_count = puffs.size()


## Returns false once it is gone.
func _move_piece(piece: Piece, delta: float) -> bool:
	if piece.rested >= 0.0:
		piece.rested += delta
		if piece.rested > LIES:
			piece.at.y -= delta * piece.size.y / SINKS * 1.5
		return piece.rested < LIES + SINKS
	piece.velocity.y -= GRAVITY * delta
	piece.at += piece.velocity * delta
	piece.turn = Basis(piece.axis, piece.spin * delta) * piece.turn
	var ground := _floor(piece.at) + piece.size.y * 0.35
	if piece.at.y < ground and piece.velocity.y < 0.0:
		piece.at.y = ground
		piece.velocity *= Vector3(DRAG, -BOUNCE, DRAG)
		piece.spin *= 0.5
		if piece.velocity.length() < 0.7:
			piece.rested = 0.0
	return true


## Like a pendulum on its head: slowly at first, then faster and faster.
func _move_trunk(trunk: Trunk, delta: float) -> void:
	if trunk.rested >= 0.0:
		trunk.rested += delta
		if trunk.rested > TRUNK_LIES:
			trunk.body.global_position.y -= delta * 0.6
		if trunk.rested > TRUNK_LIES + SINKS:
			trunks.erase(trunk)
			trunk.body.queue_free()
		return
	trunk.speed += CollapseSystem.quicken(trunk.length, trunk.angle, delta)
	trunk.angle += trunk.speed * delta
	if trunk.angle >= trunk.end:
		trunk.angle = trunk.end
		if not trunk.has_hit:
			trunk.has_hit = true
			_hit_ground(trunk)
		trunk.speed *= -SHUDDER
		if absf(trunk.speed) < 0.12:
			trunk.rested = 0.0
	trunk.body.global_transform = Transform3D(Basis(trunk.axis, trunk.angle) * trunk.stands.basis, trunk.stands.origin)


func _hit_ground(trunk: Trunk) -> void:
	var lies := trunk.body.global_transform.origin + Basis(trunk.axis, trunk.angle) * Vector3.UP * trunk.length * 0.6
	lies.y = _floor(lies) + 0.3
	dust(lies, clampf(trunk.length * 0.35, 0.8, 3.0))
	if trunk.litter:
		burst(lies, 10, trunk.litter, Vector3(1, 0.3, 1) * trunk.length * 0.2, Vector3.ZERO, 0.16)
	Audio.play_at(&"thud", lies, -3.0)
	crashed.emit(lies, trunk.length)


func _on_felled(mesh: Mesh, stands: Transform3D, away: Vector3) -> void:
	var tree := MeshInstance3D.new()
	tree.mesh = mesh
	var length := mesh.get_aabb().end.y * stands.basis.get_scale().y
	tip(tree, stands, length, away, LEAVES)
	burst(stands.origin + Vector3.UP * 0.5, 5, WOOD, Vector3.ONE * 0.2, Vector3.ZERO, 0.14)
	Audio.play_at(&"timber", stands.origin, -4.0)


## Stones and bombs knock pieces out of what they hit.
func _on_landed(attack: AttackData, target: Health, at: Vector3) -> void:
	var engine := target.entity as Unit
	if engine and engine.data.is_engine() and attack.kind != AttackData.Kind.ARROW and _is_seen(at):
		burst(at, 3, WOOD, Vector3(0.6, 0.6, 0.6), Vector3.ZERO, 0.2)
	var building := target.entity as Building
	if building == null or attack.kind != AttackData.Kind.CRUSHING or not _is_seen(at):
		return
	var push := _game.collapses.push_on(building) * 2.0
	burst(at, 7, _made_of(building), Vector3(building.footprint.size.x, 1.0, building.footprint.size.y) * 0.45, push, 0.32)
	dust(at, 1.0)


func _on_blasted(at: Vector3, radius: float, _owner_id: int) -> void:
	if _is_seen(at) and not _game.terrain.is_indoors(at.x):
		burst(at, 8, EARTH, Vector3(0.6, 0.1, 0.6) * radius * 0.6, Vector3.UP * 1.5, 0.18)


func _on_building_lost(building: Building) -> void:
	var push := _game.collapses.push_on(building)
	if not _is_seen(building.global_position) or not _game.collapses.breaks(building):
		return
	var area := building.footprint.size
	var high := building.data.height
	var body := building.likeness()
	var stands := building.global_transform
	if _game.collapses.topples(building):
		tip(body, stands, high, push)
	else:
		_cave_in(body, stands, high, push)
	burst(building.global_position + Vector3.UP * high * 0.5, clampi(roundi(area.x * area.y * 1.6), 12, 70), _made_of(building),
			Vector3(area.x * 0.45, high * 0.45, area.y * 0.45), push * 2.5, 0.42)
	dust(building.global_position, clampf(area.length() * 0.5, 1.6, 6.0), high * 1.3)
	crashed.emit(building.global_position, area.length())


func _on_shield_broke(unit: Unit, is_captains: bool) -> void:
	if _is_seen(unit.global_position):
		if is_captains: # Right in front of their eyes.
			var ahead := Vector3.FORWARD.rotated(Vector3.UP, unit.rotation.y)
			burst(unit.global_position + ahead * 1.3 + Vector3.UP * 1.1, 9, WOOD, Vector3.ONE * 0.2, ahead * 2.5, 0.07)
		else:
			burst(unit.global_position + Vector3.UP * 1.1, 16, WOOD, Vector3(1.2, 0.35, 1.2), Vector3.ZERO, 0.17)
		Audio.play_at(&"crash", unit.global_position, -8.0)


## Siege towers topple, other engines fall apart where they stand.
func _wreck(unit: Unit) -> void:
	var body := MeshInstance3D.new()
	body.mesh = unit.data.body_mesh
	body.material_override = _game.get_player_material(unit.owner_id)
	body.scale = Vector3.ONE * unit.data.soldier_scale
	var stands := unit.global_transform.scaled_local(body.scale)
	var high := body.mesh.get_aabb().end.y * unit.data.soldier_scale
	var push := _game.collapses.push_on_engine(unit)
	if unit.data.scales_walls:
		tip(body, stands, high, push, WOOD)
	else:
		_cave_in(body, stands, high, push)
	burst(unit.global_position + Vector3.UP * high * 0.4, 26, WOOD, Vector3(1.0, high * 0.35, 1.0), push * 1.5, 0.34)
	dust(unit.global_position, 1.8, high * 0.6)
	Audio.play_at(&"collapse", unit.global_position, -5.0)
	crashed.emit(unit.global_position, 2.5)


## A ladder that was pushed over or broken.
func _on_unit_lost(unit: Unit) -> void:
	if unit.data.is_engine() and _is_seen(unit.global_position):
		_wreck(unit)
	if unit.data.is_ladder() and _is_seen(unit.global_position):
		var body := MeshInstance3D.new()
		body.mesh = unit.data.body_mesh
		body.material_override = _game.get_player_material(unit.owner_id)
		tip(body, unit.global_transform, 2.8, unit.global_basis.z)


## Down it goes, leaning to one side.
func _cave_in(body: Node3D, stands: Transform3D, high: float, push: Vector3) -> void:
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(body)
	body.global_transform = stands
	var axis := Vector3.UP.cross(push).normalized() if push else Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
	var lean := randf_range(0.12, 0.26)
	var fall := body.create_tween()
	fall.tween_method(func(t: float) -> void:
		var shake := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * 0.05 * (1.0 - t)
		body.global_transform = Transform3D(Basis(axis, lean * t * t) * stands.basis, stands.origin + shake + Vector3.DOWN * (high * 1.25 + 0.5) * t * t), 0.0, 1.0, CollapseSystem.CAVES_IN)
	fall.tween_callback(body.queue_free)


func _made_of(building: Building) -> Array[Color]:
	if building.health.armor == AttackData.Armor.STONE or building.data.is_rampart():
		return STONE
	return WOOD if building.data.is_line() else STONE + WOOD


## Below ramparts, too, since those are gone in a moment.
func _floor(at: Vector3) -> float:
	return _game.terrain.ground_height_at(at.x, at.z)


func _is_seen(at: Vector3) -> bool:
	return _game.fog.can_see(Match.LOCAL_PLAYER, at)


func _make_puff() -> StandardMaterial3D:
	var round_shape := GradientTexture2D.new()
	round_shape.fill = GradientTexture2D.FILL_RADIAL
	round_shape.fill_from = Vector2(0.5, 0.5)
	round_shape.fill_to = Vector2(1.0, 0.5)
	round_shape.width = 64
	round_shape.height = 64
	round_shape.gradient = Gradient.new()
	round_shape.gradient.set_color(0, Color.WHITE)
	round_shape.gradient.set_color(1, Color(1, 1, 1, 0))
	var material := StandardMaterial3D.new()
	material.albedo_texture = round_shape
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	material.roughness = 1.0
	return material
