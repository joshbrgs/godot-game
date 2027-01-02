class_name Reactions
extends Node3D
## What a blow does to those it lands on, for the eye: soldiers flinch and flash, and the dead fall over rather than
## vanish. Once they have fallen, [SpoilsSystem] shows them where they lie. Follows [CombatSystem], and changes nothing
## about the match.

## Seconds that somebody flinches, and that he is held in it first when a captain struck him.
const FLINCH := 0.24
const CAUGHT := 0.07
const MOST_FLINCHES := 24
## How far from a captain his horse goes down.
const CLEAR := 1.5
## Bodies on the ground at the same time. When there are more, the oldest goes.
const MOST_BODIES := 40
const FALLING := 0.5
## Indoors, where they don't stay.
const LYING := 60.0
## Seconds until the one who fell makes way for the one who lies there. Close to the eye they stay who they were.
const FALLEN := 1.6
const CLOSE := 26.0
## Seconds to fall off a horse.
const DROPS := 0.35
const SINKING := 2.5
## How far somebody is thrown, and how high he then lies.
const THROWN := 0.45
const THICKNESS := 0.12
## Seconds in which another soldier steps into the gap.
const STEP := 0.35


class Flinch:
	var squad: Squad
	var index: int
	var way: Vector3
	var left := FLINCH
	var held := 0.0
	## Great beasts hardly feel it.
	var share := 1.0


var bodies: Array[Node3D] = []

var _game: Match
var _flinches: Array[Flinch] = []
## What [SpoilsSystem] has of those who fall, and for how long they have.
var _remains: Dictionary[Node3D, Spoils] = {}
var _ages: Dictionary[Node3D, float] = {}


func setup(game: Match) -> void:
	_game = game
	game.combat.landed.connect(_on_landed)
	game.mounts.killed.connect(_on_mount_killed)
	game.entities.unit_added.connect(func(unit: Unit) -> void: unit.squad.fell.connect(_on_fell.bind(unit)))


func _on_landed(_attack: AttackData, target: Health, _at: Vector3) -> void:
	var unit := target.entity as Unit
	if unit == null or unit.data.is_machine() or _flinches.size() >= MOST_FLINCHES or not _is_seen(unit):
		return
	var squad := unit.squad
	var flinch := Flinch.new()
	flinch.squad = squad
	flinch.share = minf(1.0 / (unit.data.radius * unit.data.radius), 1.0) if squad.size == 1 else 1.0
	flinch.held = CAUGHT if squad.struck >= 0 else 0.0
	flinch.index = squad.struck if squad.struck >= 0 else randi_range(0, squad.alive - 1)
	flinch.way = _away(unit) * squad.facing(flinch.index) # Seen from where they stand.
	# Nobody flinches twice at once.
	for other in _flinches.duplicate():
		if other.squad == squad:
			_flinches.erase(other)
	_flinches.append(flinch)


func _process(delta: float) -> void:
	_settle(delta)
	for flinch in _flinches.duplicate():
		if not is_instance_valid(flinch.squad):
			_flinches.erase(flinch)
			continue
		if flinch.held > 0.0:
			flinch.held -= delta
		else:
			flinch.left -= delta
		var strength := clampf(flinch.left / FLINCH, 0.0, 1.0)
		flinch.squad.show_flinch(flinch.index, strength * strength * flinch.share, flinch.way)
		if flinch.left <= 0.0:
			_flinches.erase(flinch)


func _on_fell(count: int, unit: Unit) -> void:
	var squad := unit.squad
	if unit.data.is_machine() or not _is_seen(unit) or _game.beasts.petrifies:
		return
	var before := squad.alive + count
	for i in count:
		var last := before - 1 - i
		var index := squad.struck if i == 0 and squad.struck >= 0 and squad.struck < before else last
		_lay_down(unit, index, _game.spoils.just_fell[i] if i < _game.spoils.just_fell.size() else null)
		# Those at the end of the list go, so whoever stood there takes the place of the one who was struck.
		if index < squad.alive:
			squad.step_into(index, last, STEP)


func _on_mount_killed(unit: Unit, index: int) -> void:
	if not _is_seen(unit):
		return
	var body := Node3D.new()
	var bones := BeastBones.of_mesh(MountSystem.mesh_of(unit.mount_kind()))
	if bones and unit.squad.is_rigged():
		var fallen := BeastBody.new()
		fallen.setup(bones, _game.get_player_material(unit.owner_id), index)
		fallen.size = unit.data.soldier_scale
		fallen.scale = Vector3.ONE * fallen.size
		var was := unit.squad.rig().steed(index)
		if was:
			fallen.copy(was)
		fallen.die()
		body.add_child(fallen)
		body.set_meta(&"falls_itself", true)
	var part := MeshInstance3D.new()
	part.visible = body.get_child_count() == 0
	part.mesh = MountSystem.mesh_of(unit.mount_kind())
	part.material_override = _game.get_player_material(unit.owner_id)
	part.scale = Vector3.ONE * unit.data.soldier_scale
	body.add_child(part)
	var side := unit.global_basis.x.normalized() * (1.0 if randf() < 0.5 else -1.0)
	var at := unit.squad.stands_at(index)
	if index == 0 and unit.led():
		at += side * CLEAR # Out of the captain's eyes.
	if _game.interiors.outside(at) == at:
		var who := SpoilsSystem.portrait(unit, unit.global_rotation.y)
		who.id = unit.mount_kind()
		who.name = String(unit.mount_kind()).capitalize()
		_show_fallen(body, _game.spoils.lay_body(who, Vector3(at.x, _game.terrain.height_at(at.x, at.z), at.z)))
	_topple(body, unit, at, 0.0, side)
	Audio.play_at(&"neigh" if unit.mount_kind() != &"wolf" else &"growl", unit.global_position, -2.0)


func _lay_down(unit: Unit, index: int, remains: Spoils) -> void:
	var body := unit.squad.figure(index)
	_show_fallen(body, remains)
	_topple(body, unit, unit.squad.stands_at(index), unit.squad.seat_of(index), _away(unit), unit.squad.facing(index))


## They fall in front of everybody, and then lie there.
func _show_fallen(body: Node3D, remains: Spoils) -> void:
	if remains:
		remains.falling = body
		remains.model.hide()
		_remains[body] = remains
		_ages[body] = 0.0


func _settle(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	for body: Node3D in _ages.keys():
		_ages[body] += delta
		if _ages[body] > FALLEN and (camera == null or camera.global_position.distance_to(body.global_position) > CLOSE or not body.has_meta(&"falls_itself")):
			make_way(body)



func make_way(body: Node3D) -> void:
	var remains: Spoils = _remains.get(body)
	_remains.erase(body)
	_ages.erase(body)
	bodies.erase(body)
	if remains and remains.model:
		remains.falling = null
		remains.model.visible = remains.known.has(Match.LOCAL_PLAYER) or _game.fog.can_see(Match.LOCAL_PLAYER, remains.position)
	body.queue_free()


## Tips over that way, from so high up.
func _topple(body: Node3D, unit: Unit, at: Vector3, high: float, way: Vector3, facing := unit.global_basis) -> void:
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(body)
	bodies.append(body)
	if bodies.size() > MOST_BODIES:
		make_way(bodies[0])
	var from := at + Vector3.UP * high
	var to := at + way * THROWN
	if not _game.terrain.is_indoors(to.x) and not _game.combat.is_on_wall(unit.global_position):
		to.y = _game.terrain.height_at(to.x, to.z)
	var upright := facing.orthonormalized()
	if body.has_meta(&"falls_itself"):
		_lie_where_fallen(body, Transform3D(upright, Vector3(at.x, to.y, at.z)), high)
		return
	var axis := Vector3.UP.cross(way).normalized()
	var angle := PI / 2.0 * randf_range(0.92, 1.0)
	body.global_transform = Transform3D(upright, from)
	var fall := body.create_tween()
	# Slowly at first, like anything that tips over.
	fall.tween_method(func(t: float) -> void:
		body.global_transform = Transform3D(Basis(axis, angle * t * t) * upright, from.lerp(to, t) + Vector3.UP * THICKNESS * t), 0.0, 1.0, FALLING)
	if _remains.has(body):
		return
	fall.tween_interval(LYING)
	fall.tween_property(body, ^"position:y", to.y - 1.0, SINKING)
	fall.tween_callback(func() -> void:
		bodies.erase(body)
		body.queue_free())


## For bodies that fall down by themselves: they lie where they are, and sink in later like the others.
func _lie_where_fallen(body: Node3D, where: Transform3D, high := 0.0) -> void:
	body.global_transform = where.translated(Vector3.UP * Remains.LIFT)
	if high > 0.05: # Out of the saddle.
		var drop := body.get_child(0) as Node3D
		drop.position.y += high
		drop.create_tween().tween_property(drop, ^"position:y", 0.0, DROPS).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	if _remains.has(body):
		return
	var fall := body.create_tween()
	fall.tween_interval(FALLING + LYING)
	fall.tween_property(body, ^"position:y", where.origin.y - 1.0, SINKING)
	fall.tween_callback(func() -> void:
		bodies.erase(body)
		body.queue_free())


## Which way the blow pushed. Backwards, if it isn't known where it came from.
func _away(unit: Unit) -> Vector3:
	var from := unit.squad.struck_from
	var way := (unit.global_position - from) * Vector3(1, 0, 1) if from.is_finite() else Vector3.ZERO
	return way.normalized() if way.length() > 0.1 else unit.global_basis.z.normalized()


func _is_seen(unit: Unit) -> bool:
	return unit.is_inside_tree() and unit.visible and _game.fog.can_see(Match.LOCAL_PLAYER, unit.global_position)
