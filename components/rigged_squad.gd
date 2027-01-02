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
## Blows are not all taken alike, nor does everybody fall the same way.
const FLINCHES: Array[StringName] = [FLINCH, &"Hit_Head"]
const DEATH := &"Death01"
## These repeat; the library leaves some of them playing once.
const LOOPED: Array[StringName] = [&"Idle", &"Sword_Idle", &"Pistol_Idle", &"Fixing_Kneeling", &"Walk", &"Jog_Fwd", &"Crouch_Idle", &"Crouch_Fwd"]
## Work, looped: a swing for wood, ore and gold, and kneeling for building and the fields. The swing is the sword's
## blow, which ends as it begins, under a name of its own so that it repeats while the blow doesn't.
const CHOP := &"Chop"
const KNEEL := &"Fixing_Kneeling"
## The sword's blow mirrored, for the weapon in the left hand of those who carry two; see [method _mirrored].
const LEFT_STRIKE := &"Sword_Attack_Left"
## So much faster than in the library, so that the body bends into a blow when the arm is there.
const STRIKE_PACE := 1.45
const OTHER_DEATH := &"Death01_Left"
## How each weapon is fought with, by [member UnitData.weapon]: the stance between blows, and the blow. The rest are
## swung like a sword. The library has no bow, but holding a pistol in both hands looks like drawing one.
const STANCES: Dictionary[StringName, Array] = {
	&"spear": [&"Sword_Idle", &"Punch_Cross"],
	&"bow": [&"Pistol_Idle", &"Pistol_Shoot"],
	&"crossbow": [&"Pistol_Idle", &"Pistol_Shoot"],
}
## A flinch this much harder than the last one is a new blow.
const NEW_BLOW := 0.2
## Radians that somebody leans to the side a blow comes from.
const LEAN := 0.3
## Bones that carry things, by the names of the rig (the Unreal mannequin's).
const RIGHT_HAND := &"hand_r"
const LEFT_HAND := &"hand_l"
const LEFT_FOREARM := &"lowerarm_l"
## Seconds to lift a shield or lower it.
const SHIELD_LIFT := 0.25
const HEAD := &"Head"
## Where a grip sits in a fist, with what is held pointing out past the thumb. In a hand the fingers run along +y and
## the knuckles from the little finger to the forefinger along +z; the palm is towards -x on the right, +x on the left.
const RIGHT_GRIP := Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)), Vector3(-0.03, 0.085, 0.0))
const LEFT_GRIP := Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)), Vector3(0.03, 0.085, 0.0))
## A bow is held the other way round, with the string towards whoever holds it.
const BOW_GRIP := Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0)), Vector3(0.03, 0.085, 0.0))
## A crossbow points where the fist does.
const STOCK_GRIP := Transform3D(Basis(), Vector3(-0.02, 0.06, 0.0))
## Lowered by those who ride.
const THRUSTING: Array[StringName] = [&"spear"]
## A shield on the outside of the left forearm (-x of its bone), facing away from it.
const STRAP := Transform3D(Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)), Vector3(-0.09, 0.14, 0.0))
const PERSON := preload("res://shaders/person.gdshader")
const SPIRIT := preload("res://shaders/spirit.gdshader")
## How high spirits float, in metres of their own size, and the colour of the mist off them.
const HOVER := 0.22
const WISP := Color(0.75, 0.9, 1.0)
## Parts on the body rather than the head, by the bone each moves with. All parts are made where they are on the
## mannequin in its rest pose. A cape bends with more than one.
const BONED: Dictionary[StringName, StringName] = {&"collar": &"spine_03", &"mantle": &"spine_03", &"lumps": &"spine_03",
	&"amulet": &"spine_03", &"satchel": &"spine_03", &"quiver": &"spine_03", &"pouch": &"pelvis", &"knife": &"pelvis"}
const CAPE := &"cape"
const TORCHLIGHT := Color(1.0, 0.72, 0.42)
## Seconds between looks at what the captain holds.
const CAPTAIN_CHECK := 0.25
## Helmets by whose cut they wear; see [member UnitData.rig_helmet] for kinds of their own.
const FOLK_HELMETS: Dictionary[StringName, String] = {&"dwarf": "helmet_dwarf", &"orc": "helmet_orc",
	&"goblin": "helmet_goblin", &"elf": "helmet_elf", &"vikingr": "helmet_spectacle"}
## How tall the mannequin is with a storybook head on.
const TALL := 2.0
## Metres from the camera within which faces move, and how often those further away than half of that do, in frames.
const FACES_NEAR := 16.0
## Seconds that somebody's face shows a blow, a victory, and the loss of a comrade.
const WINCES := 0.7
const CHEERS := 7.0
const MOURNS := 14.0
## Seconds that saying something takes, and each letter of it.
const SAYING := Vector2(0.5, 0.045)
## Below this share of their health they look it.
const AILING := 0.3
## Weapons and shields, made by art/blender/storybook_arms.py, by [member UnitData.weapon] and by the shield's gear id.
const ARMS := "arms/%s"
const SHIELDS: Dictionary[StringName, String] = {&"round_shield": "shield", &"kite_shield": "kite", &"oathwall": "oathwall"}
## Held in the left hand rather than the right.
const LEFT_HANDED: Array[StringName] = [&"bow"]

## All of everybody, in the colours of each person; see [Features] and shaders/person.gdshader.
static var _person: ShaderMaterial
## Bodies of spirits, with how high each point is when standing still.
static var _ghosts: Dictionary[String, Mesh] = {}
static var _spirits: Dictionary[int, ShaderMaterial] = {}
static var _puff: GradientTexture2D
static var _prepared: Dictionary[PackedScene, bool] = {}
## Only for looks, so that the bodies don't draw from the global numbers the match itself uses.
static var _looks := RandomNumberGenerator.new()

## Drawn whatever the distance; for tests and for looking at them without a camera.
var forced := false
var _torchlit := false

var _squad: Squad
var _data: UnitData
var _team := Color.GRAY
## What they carry besides the weapon of their kind: the name of a model in [constant ARMS], or "" for none.
var _shield := ""
var _helmet := false
## What they wear of [Outfits]: the piece of armour they were given, or what their kind wears.
var _outfit := &""
## A tool of [HandTools] in the right hand instead of the weapon, or empty.
var _tool := &""
var _bodies: Array[Node3D] = []
## What the captain held when last looked at, and how long until the next look; see [method _check_captain].
var _captain_arms: Array[StringName] = []
var _captain_check := 0.0
## How each of them looks, by their place in the squad.
var _faces: Dictionary[int, Features] = {}
var _players: Array[AnimationPlayer] = []
## What each one's face shows, and until when it shows a blow.
var _moods: Array[FaceMood] = []
var _winces := PackedFloat32Array()
## Since the end of a fight, and how they came out of it.
var _after_fight := INF
var _fought := false
var _mourning := false
var _lost := 0
## Seconds until each one's single animation is over, or zero while it does what the others do.
var _busy := PackedFloat32Array()
var _flinches := PackedFloat32Array()
var _fights: Array[Fighting] = []
## Their mounts, by who has them, made once they have some; and of which kind those are.
var _steeds: Dictionary[int, BeastBody] = {}
var _steed_kind := &""
var _material: Material
## Whether each one is in the middle of a blow of their own; see [Companions].
var _striking := PackedByteArray()
## Whether each one strikes with the left hand next, for those with a weapon in each.
var _left_next := PackedByteArray()
var _turn_of := PackedByteArray()
## How much larger the rig must be drawn than the blocks, for the same height.
var _fit := 1.0
var _shown := false
var _raised := false
## Who leans to one side with the weapon, and how far; below zero for the left.
var _leans := 0
var _leaning := 0.0
var _hidden := false
var _led_ready := false
var _led_guards := false
var _last_position := Vector3.INF
var _speed := 0.0


func setup(squad: Squad, data: UnitData, material: Material) -> void:
	_squad = squad
	_data = data
	_material = material
	var team: Variant = material.get_shader_parameter(&"team_color") if material is ShaderMaterial else null
	_team = team if team is Color else Color.GRAY
	_shield = _own_shield()
	_helmet = data.has_helmet
	_outfit = data.rig_outfit
	_prepare(data.rig)


## A shield or armour they found or were given, or null to take it off; see [method Squad.show_gear]. Armour that
## [Outfits] has no outfit for leaves them in what their kind wears.
func show_gear(slot: GearData.Slot, piece: GearData) -> void:
	if slot == GearData.Slot.SHIELD:
		_shield = SHIELDS.get(piece.id, "shield") if piece else _own_shield()
	elif slot == GearData.Slot.ARMOR:
		_helmet = _data.has_helmet or (piece != null and piece.has_helmet)
		_outfit = piece.id if piece and Outfits.has(piece.id) else _data.rig_outfit
	for body in _bodies:
		_equip(body)


## See [method Squad.hold].
func hold(tool: StringName) -> void:
	if tool == _tool:
		return
	_tool = tool
	for body in _bodies:
		_equip(body)


## The first of them lights the way for the others, as the night watch does.
func carry_torch(value: bool) -> void:
	if value != _torchlit:
		_torchlit = value
		if _bodies:
			_equip(_bodies[0])


## Whose cut of helmet they wear: their own, or their folk's.
func _style() -> StringName:
	return _data.rig_style if _data.rig_style else _data.rig_folk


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
	var body := _make_body(index)
	_equip(body)
	body.scale = _bodies[index].scale
	body.rotation.y = PI
	var mood := FaceMood.new(index)
	mood.feeling = FaceMood.Feeling.DEAD
	mood.settle()
	mood.show_on(body.get_meta(&"face", []))
	var player := player_of(body)
	player.play(OTHER_DEATH if player.has_animation(OTHER_DEATH) and randf() < 0.5 else DEATH)
	var holder := Node3D.new()
	holder.add_child(body)
	holder.set_meta(&"falls_itself", true)
	return holder


## One of them swings for a blow that is about to come; see [method Squad.raise_weapons].
func raise(value: float, index: int, leaning := 0.0) -> void:
	_leans = index
	_leaning = leaning
	var raising := value > 0.0
	if raising and not _raised:
		_play_strike(index)
		var own := _squad.get_parent() as Unit
		if index < _fights.size() and not (own and own.attacker.is_raising()):
			_fights[index].begin(_weapon_of(index), false)
	_raised = raising


## How the first of them holds what is in their hands while somebody plays them, or null while nobody sees it.
func led_pose() -> LedPose:
	return _bodies[0].get_meta(&"led_pose") as LedPose if _shown and not _bodies.is_empty() else null


## The body of the first of them, in whose space [method led_pose] is.
func first() -> Node3D:
	return _bodies[0] if _shown and not _bodies.is_empty() else null


## While somebody plays the first of them: whether they are ready to fight, and hold up their shield.
func lead(ready: bool, guards: bool) -> void:
	_led_ready = ready
	_led_guards = guards


## See [method Squad.show_flinch].
func flinch(index: int, strength: float) -> void:
	if index < 0 or index >= _flinches.size():
		return
	if strength > _flinches[index] + NEW_BLOW:
		_play_once(index, FLINCHES[randi() % FLINCHES.size()])
		_winces[index] = WINCES
	_flinches[index] = strength


func show_hidden(hidden: bool) -> void:
	_hidden = hidden
	for i in _steeds:
		_steeds[i].show_hidden(hidden)
	for body in _bodies:
		for part: GeometryInstance3D in body.find_children("*", "GeometryInstance3D", true, false):
			part.transparency = 0.6 if hidden else 0.0


func _process(delta: float) -> void:
	_track_speed(delta)
	var wanted := _is_wanted()
	if wanted != _shown:
		_set_shown(wanted)
	_remember_fights(delta)
	if _shown:
		_follow(delta)
		_check_captain(delta)


## Dresses the captain again when the player changes what is in their hands, or stops playing them.
func _check_captain(delta: float) -> void:
	_captain_check -= delta
	if _captain_check > 0.0 or _bodies.is_empty():
		return
	_captain_check = CAPTAIN_CHECK
	var arms := _captains_arms()
	if arms != _captain_arms:
		_captain_arms = arms
		_equip(_bodies[0])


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
	for i in _squad.size:
		var body := _make_body(i)
		_equip(body)
		add_child(body)
		_bodies.append(body)
		var player := player_of(body)
		_players.append(player)
		_moods.append(FaceMood.new(i + _squad.get_instance_id()))
		# Not all in step.
		player.play(&"Idle")
		player.seek(_looks.randf() * player.current_animation_length, true)
	_busy.resize(_squad.size)
	_flinches.resize(_squad.size)
	while _fights.size() < _squad.size:
		_fights.append(Fighting.new())
	_winces.resize(_squad.size)
	_striking.resize(_squad.size)
	_left_next.resize(_squad.size)
	_turn_of.resize(_squad.size)
	_fit = size_of(_data).y / _data.rig_build.y
	show_hidden(_hidden)


## Gives the first of them that look and that outfit, whoever they are; for [Bystander].
func wear(look: Features, outfit: StringName) -> void:
	_faces[0] = look
	if outfit:
		_outfit = outfit


## How much larger than the mannequin somebody of that kind is, before [member UnitData.soldier_scale].
static func size_of(data: UnitData) -> Vector3:
	return data.rig_build / data.rig_build.y * data.rig_height / TALL


## A copy of the first of them as they are dressed now, standing still, for a screen to show on its own; see [LootView].
func portrait() -> Node3D:
	# Made again rather than duplicated: what is held hangs from bones by attachments that don't duplicate.
	var copy := _make_body(0)
	_equip(copy)
	return copy


## The one at [param index], in their own looks.
func _make_body(index: int) -> Node3D:
	var body := _data.rig.instantiate() as Node3D
	var look := _look_of(index)
	body.set_meta(&"look", look)
	body.set_meta(&"index", index)
	# Only its bones and its animations are needed: what one sees is put on by _equip.
	for mesh in body.find_children("*", "MeshInstance3D", true, false):
		mesh.free()
	if _data.rig_spirit:
		_add_wisps(body)
	if not is_equal_approx(_data.rig_head, 1.0):
		var skeleton := body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var head := skeleton.find_bone(HEAD)
		if head >= 0:
			skeleton.set_bone_pose_scale(head, Vector3.ONE * _data.rig_head)
	if _data.rig_stoop:
		var stoop := Stoop.new()
		stoop.angle = _data.rig_stoop
		(body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D).add_child(stoop)
	var seat := Seated.new()
	(body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D).add_child(seat)
	body.set_meta(&"seated", seat)
	var lift := ShieldUp.new()
	(body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D).add_child(lift)
	body.set_meta(&"shield_up", lift)
	var pose := LedPose.new()
	lift.add_sibling(pose)
	body.set_meta(&"led_pose", pose)
	return body


## Dresses them, and puts the weapon in the hand, the shield on the arm and the helmet on the head, instead of whatever
## was there.
func _equip(body: Node3D) -> void:
	var skeleton := body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for old in skeleton.get_children():
		if old is BoneAttachment3D or old is MeshInstance3D:
			skeleton.remove_child(old)
			old.queue_free()
	if body.has_meta(&"held"):
		body.remove_meta(&"held")
	var arms: Array[StringName] = []
	if body.get_meta(&"index", -1) == 0:
		arms = _captains_arms()
	var weapon: StringName = arms[0] if arms else _data.rig_weapon if _data.rig_weapon else _data.weapon
	body.set_meta(&"weapon", weapon)
	if _tool:
		_attach_node(skeleton, RIGHT_HAND, HandTools.FILES[_tool].instantiate(), RIGHT_GRIP)
	elif StorybookModels.exists(ARMS % weapon):
		var left := weapon in LEFT_HANDED
		body.set_meta(&"held", _attach(skeleton, LEFT_HAND if left else RIGHT_HAND, weapon, _carried(weapon)))
	var off_hand: StringName = arms[1] if arms else &""
	var shielded := false
	if arms and off_hand != Arms.SHIELD:
		if off_hand != Arms.NOTHING and not _tool and StorybookModels.exists(ARMS % off_hand):
			var part := _attach(skeleton, LEFT_HAND, String(off_hand), LEFT_GRIP)
			var arm := Arms.find(off_hand)
			if arm and arm.gives_light:
				part.add_child(_flame())
	elif (_shield or arms) and weapon not in LEFT_HANDED:
		_attach(skeleton, LEFT_FOREARM, _shield if _shield else "shield", STRAP)
		shielded = true
	elif _data.rig_off_hand and not _tool and StorybookModels.exists(ARMS % _data.rig_off_hand):
		_attach(skeleton, LEFT_HAND, String(_data.rig_off_hand), LEFT_GRIP)
	if _torchlit and not arms and not _tool and body.get_meta(&"index", -1) == 0:
		var at_left := weapon not in LEFT_HANDED
		var torch := _attach(skeleton, LEFT_HAND if at_left else RIGHT_HAND, "torch", LEFT_GRIP if at_left else RIGHT_GRIP)
		if torch:
			torch.add_child(_flame())
	body.set_meta(&"shielded", shielded)
	var look := body.get_meta(&"look") as Features
	_wear(skeleton, Outfits.body_of(_outfit, _data.rig_bare, look.furred), look)
	if CAPE in look.folk_parts + look.gear:
		_wear(skeleton, Features.PARTS % CAPE, look)
	body.set_meta(&"face", _dress_head(skeleton, look))
	if _data.rig_spirit:
		for holder in skeleton.get_children():
			if holder is BoneAttachment3D:
				for part: GeometryInstance3D in holder.find_children("*", "GeometryInstance3D", true, false):
					if part.name.begins_with("face_"):
						continue # Eyes shine as they are.
					part.material_override = _spirit_material(false)
					part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## See shaders/spirit.gdshader: for the body itself, or what it carries and wears.
static func _spirit_material(whole_body: bool) -> ShaderMaterial:
	var key := 1 if whole_body else 0
	if not _spirits.has(key):
		var spirit := ShaderMaterial.new()
		spirit.shader = SPIRIT
		spirit.set_shader_parameter(&"body", whole_body)
		_spirits[key] = spirit
	return _spirits[key]


## Mist that trails from a spirit's middle and drifts away above.
static func _add_wisps(body: Node3D) -> void:
	var wisps := GPUParticles3D.new()
	wisps.name = "Wisps"
	wisps.amount = 10
	wisps.lifetime = 1.8
	wisps.local_coords = false
	wisps.position = Vector3(0, 0.55, 0)
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	motion.emission_sphere_radius = 0.28
	motion.direction = Vector3.UP
	motion.spread = 25.0
	motion.initial_velocity_min = 0.15
	motion.initial_velocity_max = 0.4
	motion.gravity = Vector3(0, 0.25, 0)
	motion.scale_min = 0.6
	motion.scale_max = 1.3
	var fade := Gradient.new()
	fade.set_color(0, Color(WISP, 0.0))
	fade.add_point(0.25, Color(WISP, 0.14))
	fade.set_color(fade.get_point_count() - 1, Color(WISP, 0.0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	motion.color_ramp = ramp
	wisps.process_material = motion
	var puff := QuadMesh.new()
	puff.size = Vector2(0.26, 0.36)
	var look := StandardMaterial3D.new()
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.vertex_color_use_as_albedo = true
	look.albedo_texture = _soft_puff()
	look.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	puff.material = look
	wisps.draw_pass_1 = puff
	wisps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(wisps)


## A round, soft-edged blot, made once.
static func _soft_puff() -> Texture2D:
	if _puff == null:
		var fade := Gradient.new()
		fade.set_color(0, Color.WHITE)
		fade.set_color(1, Color(1, 1, 1, 0))
		_puff = GradientTexture2D.new()
		_puff.gradient = fade
		_puff.fill = GradientTexture2D.FILL_RADIAL
		_puff.fill_from = Vector2(0.5, 0.5)
		_puff.fill_to = Vector2(0.5, 0.0)
		_puff.width = 64
		_puff.height = 64
	return _puff


## What the captain has in the right hand (or both) and in the left while somebody plays them, as [LedState] says;
## and the great weapon with a name that somebody bears. Empty otherwise, when they carry what the rest do.
func _captains_arms() -> Array[StringName]:
	var unit := _squad.get_parent() as Unit if _squad else null
	var led := unit.led() if unit and unit.is_inside_tree() else null
	var arms: Array[StringName] = []
	if led:
		arms.assign([Arms.model_of(led.weapon()), led.off_hand()])
	elif unit and unit.relic.has("arm") and not unit.is_changed():
		arms.assign([Arms.model_of(unit.relic.arm), Arms.NOTHING])
	return arms


## The helmet of their own kind, or their folk's, or the pointed one with a nose guard.
func _helmet_model() -> String:
	if _data.rig_helmet:
		return String(_data.rig_helmet)
	return FOLK_HELMETS.get(_style(), "helmet")


## Lords go bareheaded, in their circlet.
func _wears_helmet() -> bool:
	return _helmet and not _data.is_lord and _data.rig_helmet != &"none"


func _look_of(index: int) -> Features:
	if not _faces.has(index):
		var unit := _squad.get_parent() as Unit
		_faces[index] = Features.roll(_data, unit.entity_id if unit else get_instance_id(), index)
	return _faces[index]


## Head, face, hair, beard, what they wear on it, and what hangs on their body; see [Features]. Returns the parts that
## show what they feel, see [FaceMood].
func _dress_head(skeleton: Skeleton3D, look: Features) -> Array[MeshInstance3D]:
	var face: Array[MeshInstance3D] = []
	var helmed := _wears_helmet()
	var hatted := look.headwear != &"" and not helmed
	var on_head: Array[StringName] = []
	if not (helmed and _helmet_model() == "helmet_great"):
		on_head.append_array([StringName("head_" + look.face), StringName("face_" + look.face)])
		if not look.furred and look.face not in [&"hollow", &"fen"]:
			on_head.append(&"mouth")
		if look.scarred:
			on_head.append(&"scar")
		if look.eyepatch:
			on_head.append(&"eyepatch")
		if look.beard:
			on_head.append(look.beard)
	if helmed:
		on_head.append(StringName(_helmet_model()))
	elif hatted:
		on_head.append(look.headwear)
	if look.hair and (not helmed and not hatted or look.hair == &"hair_braid"):
		on_head.append(look.hair)
	if look.circlet and not helmed:
		on_head.append(&"circlet")
	for part: StringName in look.folk_parts + look.gear:
		if BONED.has(part):
			_hang(skeleton, part, BONED[part], look)
		elif part != CAPE:
			on_head.append(part)
	for part in on_head:
		var shown := _hang(skeleton, part, HEAD, look)
		if shown and shown.mesh.get_blend_shape_count() > 0:
			face.append(shown)
	return face


## A part made where it is on the mannequin at rest, to move with that bone.
func _hang(skeleton: Skeleton3D, part: StringName, bone: StringName, look: Features) -> MeshInstance3D:
	var index := skeleton.find_bone(bone)
	if index < 0:
		return null
	var holder := skeleton.get_node_or_null(NodePath("On_" + bone)) as BoneAttachment3D
	if holder == null:
		holder = BoneAttachment3D.new()
		holder.name = "On_" + bone
		holder.bone_name = bone
		skeleton.add_child(holder)
	var shown := MeshInstance3D.new()
	shown.name = part
	shown.mesh = StorybookModels.mesh(Features.PARTS % part)
	shown.transform = skeleton.get_bone_global_rest(index).affine_inverse()
	_dye(shown, look)
	holder.add_child(shown)
	return shown


## A body, or something else that bends with the bones.
func _wear(skeleton: Skeleton3D, model: String, look: Features) -> void:
	var worn := MeshInstance3D.new()
	worn.name = model.get_file()
	worn.mesh = _ghost_of(model) if _data.rig_spirit else StorybookModels.mesh(model)
	_dye(worn, look)
	if _data.rig_spirit:
		worn.material_override = _spirit_material(true)
		worn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	skeleton.add_child(worn)
	worn.skeleton = NodePath("..")
	worn.skin = StorybookModels.skin(model)


func _dye(part: MeshInstance3D, look: Features) -> void:
	part.material_override = _person_material()
	part.set_instance_shader_parameter(&"skin", look.skin)
	part.set_instance_shader_parameter(&"shirt", look.shirt)
	part.set_instance_shader_parameter(&"sleeves", look.forearms)
	part.set_instance_shader_parameter(&"trousers", look.trousers)
	part.set_instance_shader_parameter(&"boots", look.boots)
	part.set_instance_shader_parameter(&"team", _team)
	part.set_instance_shader_parameter(&"hair", look.hair_color)
	part.set_instance_shader_parameter(&"eyes", look.eyes)
	part.set_instance_shader_parameter(&"shining", 1.0 if look.shining else 0.0)
	part.set_instance_shader_parameter(&"cloak", look.headwear_color if part.name == look.headwear else look.cape_color)


## A body with how high each of its points is when standing still in its second UV, for shaders/spirit.gdshader.
static func _ghost_of(model: String) -> Mesh:
	if not _ghosts.has(model):
		var made := ArrayMesh.new()
		var mesh := StorybookModels.mesh(model)
		for surface in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(surface)
			var rest := PackedVector2Array()
			for point: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
				rest.append(Vector2(point.x, point.y))
			arrays[Mesh.ARRAY_TEX_UV2] = rest
			made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, mesh.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		_ghosts[model] = made
	return _ghosts[model]


func _attach(skeleton: Skeleton3D, bone: StringName, model: String, where: Transform3D) -> Node3D:
	var part := MeshInstance3D.new()
	part.name = model
	part.mesh = StorybookModels.mesh(ARMS % model)
	part.material_override = _person_material()
	part.set_instance_shader_parameter(&"team", _team)
	return _attach_node(skeleton, bone, part, where)


## The light of a torch, for where its fire is.
static func _flame() -> OmniLight3D:
	var flame := OmniLight3D.new()
	flame.light_color = TORCHLIGHT
	flame.omni_range = 7.0
	flame.light_energy = 1.4
	flame.position = Vector3(0, 0.5, 0)
	return flame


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


func _follow(delta: float) -> void:
	var together := _looped_animation(_speed, _squad.is_walking(), _squad.is_fighting())
	var company := _squad.company()
	for i in _bodies.size():
		_lead_steed(i, delta)
		var body := _bodies[i]
		var placed := _squad.member(i)
		var size := placed.basis.get_scale().x
		body.visible = i < _squad.alive and size > 0.01
		if not body.visible:
			continue
		# The rig looks towards +z, and squads towards -z.
		var hover := Vector3.ZERO
		if _data.rig_spirit or _data.rig_floats:
			hover.y = (HOVER + sin(Time.get_ticks_msec() * 0.0015 + i * 1.7) * HOVER * 0.3) * size
		body.transform = Transform3D(placed.basis.orthonormalized() * Basis.from_scale(_data.rig_build * size * _fit) * Basis(Vector3.UP, PI), placed.origin + hover)
		var rides := _sit(i, body, size)
		if i == _leans and _leaning != 0.0:
			body.transform.basis = Basis(placed.basis.orthonormalized().z, -_leaning * LEAN) * body.transform.basis
		var looping := together
		var speed := _speed
		var one := company.mate(i) if company else null
		if one:
			speed = company.speed_of(one)
			looping = _looped_animation(speed, speed > STANDS, one.doing == Companions.Doing.FIGHT)
			if one.blow >= 0.0 and not _striking[i]:
				_strike_out(i)
			_striking[i] = int(one.blow >= 0.0)
		elif _squad.one_of(i):
			var own := _squad.one_of(i)
			speed = own.pace
			looping = _looped_animation(speed, speed > STANDS, _squad.is_fighting())
			if own.blow >= 0.0 and not _striking[i]:
				_strike_out(i)
			_striking[i] = int(own.blow >= 0.0)
		if rides:
			looping = _looped_animation(0.0, false, looping == &"Sword_Idle" or looping == &"Pistol_Idle" or _squad.is_fighting())
		if i == 0 and _led_ready and looping == &"Idle":
			looping = &"Sword_Idle"
		var player := _players[i]
		var striking := _busy[i] > 0.0 and player.current_animation == _strike()
		_lift_shield(body, i, striking, looping, delta)
		_feel(i, looping, striking, delta)
		_fight(i, body, looping, rides, delta)
		if rides:
			_ride(i, body, striking, looping, speed, delta)
		if _busy[i] > 0.0:
			_busy[i] -= delta
			if _busy[i] > 0.0:
				continue
		if player.current_animation != looping:
			player.play(looping, BLEND)
		player.speed_scale = _pace_of(looping, speed, size * _fit * _data.rig_build.y)


func steed(index: int) -> BeastBody:
	return _steeds.get(index) if _steeds.has(index) and _steeds[index].visible else null


## Takes their mount along, if they have one.
func _lead_steed(index: int, delta: float) -> void:
	var has := index < _squad.alive and _squad.has_steed(index)
	var steed_of: BeastBody = _steeds.get(index)
	if has and steed_of == null:
		if _steed_kind == &"":
			_steed_kind = BeastBones.of_mesh(_data.steed if _data.steed else Squad.HORSE)
		if _steed_kind == &"":
			return
		steed_of = BeastBody.new()
		steed_of.setup(_steed_kind, _material, int(_squad.get_instance_id()) + index * 31)
		add_child(steed_of)
		_steeds[index] = steed_of
	if steed_of == null:
		return
	steed_of.visible = has
	if not has:
		return
	steed_of.transform = _squad.steed(index)
	steed_of.size = steed_of.transform.basis.get_scale().x
	steed_of.advance(delta)


## Puts them into the saddle if they ride. Returns whether they do.
func _sit(index: int, body: Node3D, size: float) -> bool:
	var seat := body.get_meta(&"seated") as Seated
	var mount := steed(index)
	seat.rides = mount != null and _squad.is_mounted(index)
	if not seat.rides:
		return false
	var saddle := mount.transform * mount.saddle()
	var turned := saddle.basis.orthonormalized()
	var skeleton := seat.get_skeleton()
	var hips := skeleton.get_bone_global_rest(skeleton.find_bone(&"pelvis")).origin.y if skeleton else 0.95
	var grown := _data.rig_build * size * _fit
	body.transform = Transform3D(turned * Basis.from_scale(grown) * Basis(Vector3.UP, PI), saddle.origin - turned.y * hips * grown.y)
	return true


## What they do with their arms up there.
func _ride(index: int, body: Node3D, striking: bool, looping: StringName, speed: float, delta: float) -> void:
	var seat := body.get_meta(&"seated") as Seated
	var weapon: StringName = body.get_meta(&"weapon", _data.weapon)
	var thrusts := weapon in THRUSTING
	var shoots := STANCES.has(weapon) and not thrusts
	var fights := looping != &"Idle" or striking
	var led := index == 0 and _led_ready
	var wanted := 0.0 if led or (shoots and fights) or (striking and not thrusts) else 1.0
	seat.arms = move_toward(seat.arms, wanted, delta * 7.0)
	seat.holds = not shoots and body.has_meta(&"held") and body.get_meta(&"held") != null
	seat.left_busy = bool(body.get_meta(&"shielded", false)) and fights
	seat.levels = lerpf(seat.levels, 1.0 if thrusts and (fights or _squad.is_fighting()) else 0.15, 1.0 - exp(-5.0 * delta))
	# Back, and then home.
	var since := _players[index].current_animation_length / STRIKE_PACE - BLEND - _busy[index] if striking else 0.0
	var thrust := (smoothstep(0.0, 0.3, since) - 2.0 * smoothstep(0.3, 0.42, since) + smoothstep(0.55, 0.85, since)) if striking and thrusts else 0.0
	seat.draws = lerpf(seat.draws, thrust, 1.0 - exp(-20.0 * delta))
	seat.bends = lerpf(seat.bends, clampf(speed * 0.028, 0.0, 0.3) + (0.15 if striking else 0.0), 1.0 - exp(-4.0 * delta))


func _physics_process(delta: float) -> void:
	if _shown:
		for i: int in _steeds:
			if i < _squad.alive:
				_steeds[i].notice(_squad.stands_at(i), _squad.facing(i), delta)


## Whether they have just won a fight, and whom they lost in it.
func _remember_fights(delta: float) -> void:
	_after_fight += delta
	if _squad.is_fighting():
		if not _fought:
			_lost = _squad.alive
		_fought = true
		_after_fight = 0.0
	elif _fought:
		_fought = false
		_mourning = _squad.alive < _lost
		_after_fight = 0.0


## Moves somebody's face, if the camera is near enough to see it.
func _feel(index: int, looping: StringName, striking: bool, delta: float) -> void:
	_winces[index] = maxf(_winces[index] - delta, 0.0)
	var face: Array = _bodies[index].get_meta(&"face", [])
	var camera := get_viewport().get_camera_3d()
	if face.is_empty() or not (forced or camera and camera.global_position.distance_to(_bodies[index].global_position) < FACES_NEAR):
		return
	var mood := _moods[index]
	mood.feeling = _feeling_of(index, looping)
	if striking and _winces[index] <= 0.0:
		mood.shouts = maxf(mood.shouts, 0.1)
	mood.update(delta)
	mood.show_on(face)


func _feeling_of(index: int, looping: StringName) -> FaceMood.Feeling:
	if _winces[index] > 0.0:
		return FaceMood.Feeling.HURT
	var unit := _squad.get_parent() as Unit
	if unit:
		if unit.nerve.routing:
			return FaceMood.Feeling.AFRAID
		if unit.is_asleep():
			return FaceMood.Feeling.ASLEEP
	if _squad.is_fighting() or looping == &"Sword_Idle" or looping == &"Pistol_Idle":
		return FaceMood.Feeling.AFRAID if unit and unit.nerve.is_wavering() else FaceMood.Feeling.ANGRY
	if _after_fight < (MOURNS if _mourning else CHEERS):
		return FaceMood.Feeling.SAD if _mourning else FaceMood.Feeling.GLAD
	if unit and unit.health.current < unit.health.maximum * AILING * _squad.alive / _squad.size:
		return FaceMood.Feeling.SAD
	if _work():
		return FaceMood.Feeling.INTENT
	if unit and unit.mood != Unit.Mood.STEADY:
		return FaceMood.Feeling.SAD if unit.mood == Unit.Mood.SHAKEN else FaceMood.Feeling.CONTENT
	return FaceMood.Feeling.CALM


## That one says something, as long as the words take.
func speak(index: int, words: String) -> void:
	if index >= 0 and index < _moods.size():
		_moods[index].talks = SAYING.x + SAYING.y * words.length()


## What that one's face shows; for tests and for screens.
func mood_of(index: int) -> FaceMood:
	return _moods[index] if index < _moods.size() else null


## How far that one's shield is up, from 0 to 1.
func shield_lift(index: int) -> float:
	var lift := _bodies[index].get_meta(&"shield_up", null) as ShieldUp if index < _bodies.size() else null
	return lift.amount if lift else 0.0


## Shield up in a wall, and in a fight between blows; down otherwise.
func _lift_shield(body: Node3D, index: int, striking: bool, looping: StringName, delta: float) -> void:
	var lift := body.get_meta(&"shield_up", null) as ShieldUp
	if lift == null:
		return
	var up := 0.0
	if body.get_meta(&"shielded", false) and not striking and index < _squad.alive and not (index == 0 and _squad.company()):
		var fighting: bool = looping == _stance()
		up = 1.0 if _squad.braces() or fighting else 0.0
	if index == 0 and _led_guards and body.get_meta(&"shielded", false):
		up = 1.0
	lift.amount = move_toward(lift.amount, up, delta / SHIELD_LIFT)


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
		return _stance()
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


## A blow, with the left hand every other time for those with a weapon in each.
func _play_strike(index: int) -> void:
	if index < 0 or index >= _left_next.size():
		return
	var left := _data.rig_off_hand and _left_next[index] == 1 and _players[index].has_animation(LEFT_STRIKE)
	_play_once(index, LEFT_STRIKE if left else _strike(), STRIKE_PACE)
	if _data.rig_off_hand:
		_left_next[index] = 1 - _left_next[index]


func _weapon_of(index: int) -> StringName:
	return _bodies[index].get_meta(&"weapon", _data.weapon) if index < _bodies.size() else _data.weapon


## A blow by one who fights on his own.
func _strike_out(index: int) -> void:
	var with_left: bool = _data.rig_weapon == Fighting.NO_WEAPON and _turn_of[index] == 1 or _data.rig_off_hand and _left_next[index] == 1
	_turn_of[index] = 1 - _turn_of[index]
	_play_strike(index)
	_fights[index].begin(_weapon_of(index), with_left)


## What he does with his arms, over whatever the animation does with the rest of him. [Captain] sees to whoever somebody plays.
func _fight(index: int, body: Node3D, looping: StringName, rides: bool, delta: float) -> void:
	var unit := _squad.get_parent() as Unit
	if index == 0 and unit and unit.led():
		return
	var pose := body.get_meta(&"led_pose") as LedPose
	var fighting := _fights[index]
	var weapon := _weapon_of(index)
	var ward: int = Swing.ANY
	var shielded: bool = body.get_meta(&"shielded", false)
	if unit and unit.attacker.is_raising() and unit.attacker.striker == index and weapon not in [&"bow", &"crossbow"]:
		fighting.follow(unit.attacker.side, unit.attacker.raised())
	elif unit and unit.attacker.ward != Swing.ANY and unit.attacker.warder == index:
		ward = unit.attacker.ward
	fighting.advance(delta, weapon)
	if _tool or rides and weapon in THRUSTING or not StorybookModels.exists(ARMS % weapon) and weapon != Fighting.NO_WEAPON or (_winces[index] > WINCES * 0.5 and not fighting.is_busy()):
		pose.amount = move_toward(pose.amount, 0.0, delta / Fighting.LIFTS)
		return
	var stance := _stance()
	var fights := looping == stance or _squad.braces()
	var cheers := looping == &"Idle" and not fighting.is_busy() and not rides and _after_fight < CHEERS * (0.35 + 0.1 * (index % 5)) and not _mourning and _after_fight > 0.25 * (index % 4)
	fighting.show(pose, delta, weapon, _data.rig_off_hand if _data.rig_off_hand else _torch_of(weapon, index), shielded, fights, ward, cheers, body.scale.y)


## The leader's torch at night is in his other hand.
func _torch_of(weapon: StringName, index: int) -> StringName:
	return &"torch" if _torchlit and index == 0 and weapon not in LEFT_HANDED and not (_bodies[index].get_meta(&"shielded", false)) else &""


func _stance() -> StringName:
	return STANCES[_data.weapon][0] if STANCES.has(_data.weapon) else &"Sword_Idle"


## How the weapon sits in the hand when nobody thrusts with it.
func _carried(weapon := _data.weapon) -> Transform3D:
	if weapon == &"bow":
		return BOW_GRIP
	if weapon == &"crossbow":
		return STOCK_GRIP
	return LEFT_GRIP if weapon in LEFT_HANDED else RIGHT_GRIP


func _play_once(index: int, animation: StringName, pace := 1.0) -> void:
	if not _shown or index < 0 or index >= _players.size():
		return
	var player := _players[index]
	player.play(animation, BLEND * 0.5)
	player.speed_scale = pace
	_busy[index] = player.current_animation_length / pace - BLEND


func _track_speed(delta: float) -> void:
	var at := _place()
	if _last_position.is_finite() and delta > 0.0:
		_speed = lerpf(_speed, at.distance_to(_last_position) / delta, minf(delta * 8.0, 1.0))
	_last_position = at


static func player_of(body: Node) -> AnimationPlayer:
	return body.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer


## Makes the animations that should repeat repeat, once for each rig.
static func _prepare(rig: PackedScene) -> void:
	if _prepared.has(rig):
		return
	_prepared[rig] = true
	var body := rig.instantiate()
	var player := player_of(body)
	for animation in LOOPED:
		if player.has_animation(animation):
			player.get_animation(animation).loop_mode = Animation.LOOP_LINEAR
	if player.has_animation(STRIKE) and not player.has_animation(CHOP):
		var chop := player.get_animation(STRIKE).duplicate() as Animation
		chop.loop_mode = Animation.LOOP_LINEAR
		player.get_animation_library(&"").add_animation(CHOP, chop)
	var skeleton := body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	if player.has_animation(STRIKE) and not player.has_animation(LEFT_STRIKE):
		player.get_animation_library(&"").add_animation(LEFT_STRIKE, _mirrored(player.get_animation(STRIKE), skeleton))
	if player.has_animation(DEATH) and not player.has_animation(OTHER_DEATH):
		player.get_animation_library(&"").add_animation(OTHER_DEATH, _mirrored(player.get_animation(DEATH), skeleton))
	body.free()


## The animation done the other way round, left for right: every pose is mirrored across the body and given to the
## bone on the other side. Sampled into keys, since mirrored bones don't share their axes.
static func _mirrored(source: Animation, skeleton: Skeleton3D) -> Animation:
	var count := skeleton.get_bone_count()
	var other := PackedInt32Array()
	for bone in count:
		var name := skeleton.get_bone_name(bone)
		var swapped := name.left(-2) + ("_r" if name.ends_with("_l") else "_l") if name.ends_with("_l") or name.ends_with("_r") else name
		var found := skeleton.find_bone(swapped)
		other.append(found if found >= 0 else bone)
	var turns: Dictionary[int, int] = {}
	var moves: Dictionary[int, int] = {}
	var skeleton_path := ""
	for track in source.get_track_count():
		var path := source.track_get_path(track)
		var bone := skeleton.find_bone(path.get_concatenated_subnames())
		if bone < 0:
			continue
		skeleton_path = path.get_concatenated_names()
		if source.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			turns[bone] = track
		elif source.track_get_type(track) == Animation.TYPE_POSITION_3D:
			moves[bone] = track
	var mirrored := Animation.new()
	mirrored.length = source.length
	var new_turns: Dictionary[int, int] = {}
	var new_moves: Dictionary[int, int] = {}
	for bone in turns:
		new_turns[other[bone]] = mirrored.add_track(Animation.TYPE_ROTATION_3D)
		mirrored.track_set_path(new_turns[other[bone]], "%s:%s" % [skeleton_path, skeleton.get_bone_name(other[bone])])
	for bone in moves:
		new_moves[other[bone]] = mirrored.add_track(Animation.TYPE_POSITION_3D)
		mirrored.track_set_path(new_moves[other[bone]], "%s:%s" % [skeleton_path, skeleton.get_bone_name(other[bone])])
	var flip := Basis.FLIP_X
	var steps := ceili(source.length * 30.0)
	for step in steps + 1:
		var time := minf(step / 30.0, source.length)
		var posed: Array[Transform3D] = []
		posed.resize(count)
		for bone in count:
			var local := skeleton.get_bone_rest(bone)
			if turns.has(bone):
				local.basis = Basis(source.rotation_track_interpolate(turns[bone], time)) * Basis.from_scale(local.basis.get_scale())
			if moves.has(bone):
				local.origin = source.position_track_interpolate(moves[bone], time)
			var parent := skeleton.get_bone_parent(bone)
			posed[bone] = posed[parent] * local if parent >= 0 else local
		var flipped: Array[Transform3D] = []
		flipped.resize(count)
		for bone in count:
			flipped[other[bone]] = Transform3D(flip * posed[bone].basis * flip, flip * posed[bone].origin)
		for bone in count:
			var parent := skeleton.get_bone_parent(bone)
			var local := flipped[parent].affine_inverse() * flipped[bone] if parent >= 0 else flipped[bone]
			if new_turns.has(bone):
				mirrored.rotation_track_insert_key(new_turns[bone], time, local.basis.get_rotation_quaternion())
			if new_moves.has(bone):
				mirrored.position_track_insert_key(new_moves[bone], time, local.origin)
	return mirrored


## The body, the same for everyone as their colours are their own; see [method _make_body].
static func _person_material() -> ShaderMaterial:
	if _person == null:
		_person = ShaderMaterial.new()
		_person.shader = PERSON
	return _person
