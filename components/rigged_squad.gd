class_name RiggedSquad
extends Node3D
## The soldiers of a [Squad] as people with bones ([member UnitData.rig]), drawn instead of its blocks while the
## camera is near. They stand wherever the squad puts each of them, and only the looks differ: health, formation
## and who falls stay with the squad. Far away, on horseback or in another shape, the blocks come back.
##
## Bodies are made the first time they are needed, so squads that are never seen up close cost nothing.

## Metres from the camera within which the bodies are drawn. They go back to blocks a little further out,
## so that a squad on the edge doesn't flicker between the two.
const NEAR := 32.0
const FAR := 38.0
## Seconds to blend from one animation into the next.
const BLEND := 0.2
## Metres a second each pace covers at the rig's own size, to match the feet to the ground.
const WALK_PACE := 1.5
const JOG_PACE := 3.4
## Faster than this share between the two, they jog.
const JOG_FROM := 0.75
## How far the speed of an animation may be stretched to match the feet.
const SLOWEST := 0.6
## Metres a second below which somebody on their own stands still.
const STANDS := 0.25
const FASTEST := 1.8
## Played once and then back to what the squad is doing.
const STRIKE := &"Sword_Attack"
const FLINCH := &"Hit_Chest"
const DEATH := &"Death01"
## These repeat; the library leaves some of them playing once.
const LOOPED: Array[StringName] = [&"Idle", &"Sword_Idle", &"Pistol_Idle", &"Fixing_Kneeling", &"Walk", &"Jog_Fwd", &"Crouch_Idle", &"Crouch_Fwd"]
## Work, looped: a swing for wood, ore and gold, and kneeling for building and the fields. The swing is the sword's
## blow, which ends as it begins, under a name of its own so that it repeats while the blow doesn't.
const CHOP := &"Chop"
const KNEEL := &"Fixing_Kneeling"
## How each weapon is fought with, by [member UnitData.weapon]: the stance between blows, and the blow. The rest are
## swung like a sword. The library has no bow, but holding a pistol in both hands looks like drawing one.
const STANCES: Dictionary[StringName, Array] = {
	&"spear": [&"Sword_Idle", &"Punch_Cross"],
	&"bow": [&"Pistol_Idle", &"Pistol_Shoot"],
}
## A flinch this much harder than the last one is a new blow.
const NEW_BLOW := 0.2
## Bones that carry things, by the names of the rig (the Unreal mannequin's).
const RIGHT_HAND := &"hand_r"
const LEFT_HAND := &"hand_l"
const LEFT_FOREARM := &"lowerarm_l"
const HEAD := &"Head"
## Where a grip sits in a fist, with what is held pointing out past the thumb. In a hand the fingers run along +y and
## the knuckles from the little finger to the forefinger along +z; the palm is towards -x on the right, +x on the left.
const RIGHT_GRIP := Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)), Vector3(-0.03, 0.085, 0.0))
const LEFT_GRIP := Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)), Vector3(0.03, 0.085, 0.0))
## A bow is held the other way round, with the string towards whoever holds it.
const BOW_GRIP := Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0)), Vector3(0.03, 0.085, 0.0))
## Held like this while thrusting: along the forearm, so that the point goes where the fist goes. Carried otherwise,
## where it would drag along the ground.
const THRUSTS: Dictionary[StringName, Transform3D] = {&"spear": Transform3D(Basis(), Vector3(-0.02, 0.06, 0.0))}
## A shield on the outside of the left forearm (-x of its bone), facing away from it.
const STRAP := Transform3D(Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)), Vector3(-0.09, 0.14, 0.0))
## Helmets face -z, and heads +z.
const CAP := Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
## Weapons alone, made by tools/build_models.gd, by [member UnitData.weapon] and by the shield's gear id.
const WEAPONS := "res://art/models/weapons/%s.res"
const SHIELDS: Dictionary[StringName, String] = {&"round_shield": "shield", &"kite_shield": "kite", &"oathwall": "oathwall"}
## Held in the left hand rather than the right.
const LEFT_HANDED: Array[StringName] = [&"bow"]

## Materials by team colour and cloth: the body, then the joints, in the team colour. Shared by all squads alike.
static var _materials: Dictionary[String, Array] = {}
static var _prepared: Dictionary[PackedScene, bool] = {}
## Only for looks, so that the bodies don't draw from the global numbers the match itself uses.
static var _looks := RandomNumberGenerator.new()
static var _weapon_meshes: Dictionary[String, Mesh] = {}

## Drawn whatever the distance; for tests and for looking at them without a camera.
var forced := false

var _squad: Squad
var _data: UnitData
var _team := Color.GRAY
## The owner's material for ModelKit models, for what they carry.
var _gear_material: Material
## What they carry besides the weapon of their kind: the name of a model in [constant WEAPONS], or "" for none.
var _shield := ""
var _helmet := false
## A tool of [HandTools] in the right hand instead of the weapon, or empty.
var _tool := &""
var _bodies: Array[Node3D] = []
var _players: Array[AnimationPlayer] = []
var _meshes: Array[MeshInstance3D] = []
## Seconds until each one's single animation is over, or zero while it does what the others do.
var _busy := PackedFloat32Array()
var _flinches := PackedFloat32Array()
## Whether each one is in the middle of a blow of their own; see [Companions].
var _striking := PackedByteArray()
## How much larger the rig must be drawn than the blocks, for the same height.
var _fit := 1.0
var _shown := false
var _raised := false
var _hidden := false
var _last_position := Vector3.INF
var _speed := 0.0


func setup(squad: Squad, data: UnitData, material: Material) -> void:
	_squad = squad
	_data = data
	_gear_material = material
	var team: Variant = material.get_shader_parameter(&"team_color") if material is ShaderMaterial else null
	_team = team if team is Color else Color.GRAY
	_shield = _own_shield()
	_helmet = data.has_helmet
	_prepare(data.rig)


## A shield or armour they found or were given, or null to take it off; see [method Squad.show_gear]. Only shields and
## helmets show for now: armour isn't made to fit the rig.
func show_gear(slot: GearData.Slot, piece: GearData) -> void:
	if slot == GearData.Slot.SHIELD:
		_shield = SHIELDS.get(piece.id, "shield") if piece else _own_shield()
	elif slot == GearData.Slot.ARMOR:
		_helmet = _data.has_helmet or (piece != null and piece.has_helmet)
	for body in _bodies:
		_equip(body)


## See [method Squad.hold].
func hold(tool: StringName) -> void:
	if tool == _tool:
		return
	_tool = tool
	for body in _bodies:
		_equip(body)


## The shield of their kind, or "" for none.
func _own_shield() -> String:
	if _data.rig_shield:
		return String(_data.rig_shield)
	return "shield" if _data.has_shield else ""


func is_shown() -> bool:
	return _shown


## A body that falls down by itself, for one of them who dies, or null while the blocks are drawn.
func corpse(index: int) -> Node3D:
	if not _shown or index >= _bodies.size():
		return null
	var body := _make_body()
	_equip(body)
	body.scale = _bodies[index].scale
	body.rotation.y = PI
	var player := _player_of(body)
	player.play(DEATH)
	var holder := Node3D.new()
	holder.add_child(body)
	holder.set_meta(&"falls_itself", true)
	return holder


## One of them swings for a blow that is about to come; see [method Squad.raise_weapons].
func raise(value: float, index: int) -> void:
	var raising := value > 0.0
	if raising and not _raised:
		_play_once(index, _strike())
	_raised = raising


## See [method Squad.show_flinch].
func flinch(index: int, strength: float) -> void:
	if index < 0 or index >= _flinches.size():
		return
	if strength > _flinches[index] + NEW_BLOW:
		_play_once(index, FLINCH)
	_flinches[index] = strength


func show_hidden(hidden: bool) -> void:
	_hidden = hidden
	for body in _bodies:
		for part: GeometryInstance3D in body.find_children("*", "GeometryInstance3D", true, false):
			part.transparency = 0.6 if hidden else 0.0


func _process(delta: float) -> void:
	_track_speed(delta)
	var wanted := _is_wanted()
	if wanted != _shown:
		_set_shown(wanted)
	if _shown:
		_follow(delta)


## Where the squad is. Its own node stays at the origin while everyone goes their own way.
func _place() -> Vector3:
	return (_squad.get_parent() as Node3D).global_position if _squad.top_level else global_position


func _is_wanted() -> bool:
	if not _squad.can_be_rigged():
		return false
	if forced:
		return true
	var camera := get_viewport().get_camera_3d()
	if camera == null or not _squad.is_visible_in_tree():
		return false
	return camera.global_position.distance_to(_place()) < (FAR if _shown else NEAR)


func _set_shown(value: bool) -> void:
	_shown = value
	if value and _bodies.is_empty():
		_make_bodies()
	visible = value
	_squad.show_blocks(not value)


func _make_bodies() -> void:
	var tallest := 0.0
	for i in _squad.size:
		var body := _make_body()
		_equip(body)
		add_child(body)
		_bodies.append(body)
		var player := _player_of(body)
		_players.append(player)
		var mesh := body.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		_meshes.append(mesh)
		tallest = maxf(tallest, mesh.get_aabb().end.y)
		# Not all in step.
		player.play(&"Idle")
		player.seek(_looks.randf() * player.current_animation_length, true)
	_busy.resize(_squad.size)
	_flinches.resize(_squad.size)
	_striking.resize(_squad.size)
	var blocks := minf(_data.body_mesh.get_aabb().end.y, Squad.TALLEST)
	_fit = blocks / tallest if tallest > 0.0 else 1.0
	show_hidden(_hidden)


func _make_body() -> Node3D:
	var body := _data.rig.instantiate() as Node3D
	var materials := _materials_for(_team, _data.rig_cloth)
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			mesh.set_surface_override_material(surface, materials[mini(surface, materials.size() - 1)])
	return body


## Puts the weapon in the hand, the shield on the arm and the helmet on the head, instead of whatever was there.
func _equip(body: Node3D) -> void:
	var skeleton := body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for old in skeleton.get_children():
		if old is BoneAttachment3D:
			skeleton.remove_child(old)
			old.queue_free()
	if body.has_meta(&"held"):
		body.remove_meta(&"held")
	var weapon := String(_data.weapon)
	if _tool:
		_attach_node(skeleton, RIGHT_HAND, HandTools.FILES[_tool].instantiate(), RIGHT_GRIP)
	elif ResourceLoader.exists(WEAPONS % weapon):
		var left := _data.weapon in LEFT_HANDED
		body.set_meta(&"held", _attach(skeleton, LEFT_HAND if left else RIGHT_HAND, weapon, _carried()))
	if _shield and _data.weapon not in LEFT_HANDED:
		_attach(skeleton, LEFT_FOREARM, _shield, STRAP)
	elif _data.rig_off_hand and not _tool and ResourceLoader.exists(WEAPONS % _data.rig_off_hand):
		_attach(skeleton, LEFT_HAND, String(_data.rig_off_hand), LEFT_GRIP)
	if _helmet:
		_attach(skeleton, HEAD, "helmet", CAP)


func _attach(skeleton: Skeleton3D, bone: StringName, model: String, where: Transform3D) -> Node3D:
	var part := MeshInstance3D.new()
	part.mesh = _weapon_mesh(model)
	part.material_override = _gear_material
	return _attach_node(skeleton, bone, part, where)


## Something made elsewhere, in its own colours.
func _attach_node(skeleton: Skeleton3D, bone: StringName, part: Node3D, where: Transform3D) -> Node3D:
	if skeleton.find_bone(bone) < 0:
		part.free()
		return null
	var holder := BoneAttachment3D.new()
	holder.bone_name = bone
	skeleton.add_child(holder)
	part.transform = where
	holder.add_child(part)
	return part


static func _weapon_mesh(model: String) -> Mesh:
	if not _weapon_meshes.has(model):
		_weapon_meshes[model] = load(WEAPONS % model) as Mesh
	return _weapon_meshes[model]


func _follow(delta: float) -> void:
	var together := _looped_animation(_speed, _squad.is_walking(), _squad.is_fighting())
	var company := _squad.company()
	for i in _bodies.size():
		var body := _bodies[i]
		var placed := _squad.member(i)
		var size := placed.basis.get_scale().x
		body.visible = i < _squad.alive and size > 0.01
		if not body.visible:
			continue
		# The rig looks towards +z, and squads towards -z.
		body.transform = Transform3D(placed.basis.orthonormalized() * Basis.from_scale(Vector3.ONE * size * _fit) * Basis(Vector3.UP, PI), placed.origin)
		var looping := together
		var speed := _speed
		var one := company.mate(i) if company else null
		if one:
			speed = company.speed_of(one)
			looping = _looped_animation(speed, speed > STANDS, one.doing == Companions.Doing.FIGHT)
			if one.blow >= 0.0 and not _striking[i]:
				_play_once(i, _strike())
			_striking[i] = int(one.blow >= 0.0)
		var player := _players[i]
		_grip(body, _busy[i] > 0.0 and player.current_animation == _strike())
		if _busy[i] > 0.0:
			_busy[i] -= delta
			if _busy[i] > 0.0:
				continue
		if player.current_animation != looping:
			player.play(looping, BLEND)
		player.speed_scale = _pace_of(looping, speed, size * _fit)


func _looped_animation(speed: float, walking: bool, fighting: bool) -> StringName:
	if _squad.is_crouching():
		return &"Crouch_Fwd" if walking else &"Crouch_Idle"
	if walking:
		var size := _bodies[0].scale.y if not _bodies.is_empty() else 1.0
		return &"Jog_Fwd" if speed > lerpf(WALK_PACE, JOG_PACE, JOG_FROM) * size else &"Walk"
	var work := _work()
	if work:
		return work
	if fighting:
		return STANCES[_data.weapon][0] if STANCES.has(_data.weapon) else &"Sword_Idle"
	return &"Idle"


## How fast to play it, so that feet keep up with the ground.
func _pace_of(animation: StringName, speed: float, size: float) -> float:
	var pace := WALK_PACE if animation in [&"Walk", &"Crouch_Fwd"] else JOG_PACE if animation == &"Jog_Fwd" else 0.0
	if pace == 0.0 or speed < 0.1:
		return 1.0
	return clampf(speed / (pace * size), SLOWEST, FASTEST)


## What they do with their hands while they work, or empty while they don't.
func _work() -> StringName:
	var unit := _squad.get_parent() as Unit
	if unit == null or not unit.is_working():
		return &""
	if unit.order.state == &"Gather" and unit.order.kind != Account.Kind.FOOD:
		return CHOP
	return KNEEL


func _strike() -> StringName:
	return STANCES[_data.weapon][1] if STANCES.has(_data.weapon) else STRIKE


## Holds the weapon for a thrust, or as it is carried.
func _grip(body: Node3D, thrusting: bool) -> void:
	var held := (body.get_meta(&"held") if body.has_meta(&"held") else null) as Node3D
	if held == null or not THRUSTS.has(_data.weapon):
		return
	var where: Transform3D = THRUSTS[_data.weapon] if thrusting else _carried()
	if not held.transform.is_equal_approx(where):
		held.transform = where


## How the weapon sits in the hand when nobody thrusts with it.
func _carried() -> Transform3D:
	if _data.weapon == &"bow":
		return BOW_GRIP
	return LEFT_GRIP if _data.weapon in LEFT_HANDED else RIGHT_GRIP


func _play_once(index: int, animation: StringName) -> void:
	if not _shown or index < 0 or index >= _players.size():
		return
	var player := _players[index]
	player.play(animation, BLEND * 0.5)
	player.speed_scale = 1.0
	_busy[index] = player.current_animation_length - BLEND


func _track_speed(delta: float) -> void:
	var at := _place()
	if _last_position.is_finite() and delta > 0.0:
		_speed = lerpf(_speed, at.distance_to(_last_position) / delta, minf(delta * 8.0, 1.0))
	_last_position = at


static func _player_of(body: Node) -> AnimationPlayer:
	return body.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer


## Makes the animations that should repeat repeat, once for each rig.
static func _prepare(rig: PackedScene) -> void:
	if _prepared.has(rig):
		return
	_prepared[rig] = true
	var body := rig.instantiate()
	var player := _player_of(body)
	for animation in LOOPED:
		if player.has_animation(animation):
			player.get_animation(animation).loop_mode = Animation.LOOP_LINEAR
	if player.has_animation(STRIKE) and not player.has_animation(CHOP):
		var chop := player.get_animation(STRIKE).duplicate() as Animation
		chop.loop_mode = Animation.LOOP_LINEAR
		player.get_animation_library(&"").add_animation(CHOP, chop)
	body.free()


static func _materials_for(team: Color, clothes: Color) -> Array:
	var key := "%s %s" % [team.to_html(), clothes.to_html()]
	if not _materials.has(key):
		var cloth := StandardMaterial3D.new()
		cloth.albedo_color = clothes
		cloth.roughness = 0.9
		var joints := StandardMaterial3D.new()
		joints.albedo_color = team
		joints.roughness = 0.7
		_materials[key] = [cloth, joints]
	return _materials[key]
