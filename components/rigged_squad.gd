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
## The sword's blow mirrored, for the weapon in the left hand of those who carry two; see [method _mirrored].
const LEFT_STRIKE := &"Sword_Attack_Left"
## How each weapon is fought with, by [member UnitData.weapon]: the stance between blows, and the blow. The rest are
## swung like a sword. The library has no bow, but holding a pistol in both hands looks like drawing one.
const STANCES: Dictionary[StringName, Array] = {
	&"spear": [&"Sword_Idle", &"Punch_Cross"],
	&"bow": [&"Pistol_Idle", &"Pistol_Shoot"],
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
## Held like this while thrusting: along the forearm, so that the point goes where the fist goes. Carried otherwise,
## where it would drag along the ground.
const THRUSTS: Dictionary[StringName, Transform3D] = {&"spear": Transform3D(Basis(), Vector3(-0.02, 0.06, 0.0))}
## A shield on the outside of the left forearm (-x of its bone), facing away from it.
const STRAP := Transform3D(Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)), Vector3(-0.09, 0.14, 0.0))
## Helmets face -z, and heads +z.
const CAP := Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
## Where a wolf's head (art/blender/people_parts.py) has its eyes, from the mannequin's.
## Fangs and tusks come forward of a face from Blender, whose lips are fuller (in the parts' own space: forward is -z),
## and what lies on the skin is lifted out from the middle of the head to its surface.
const OUT_OF_THE_MOUTH: Array[StringName] = [&"fangs", &"tusks"]
const FORWARD := Transform3D(Basis(), Vector3(0, 0, -0.009))
const LIFTED := Transform3D(Basis(Vector3(1.07, 0, 0), Vector3(0, 1.07, 0), Vector3(0, 0, 1.08)), Vector3(0, 0.122, 0.006) * -0.07)
const WOLF_EYES := Transform3D(Basis(Vector3(1.16, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)), Vector3(0, 0.0, -0.063))
const PERSON := preload("res://shaders/person.gdshader")
const SPIRIT := preload("res://shaders/spirit.gdshader")
## How high spirits float, in metres of their own size, and the colour of the mist off them.
const HOVER := 0.22
const WISP := Color(0.75, 0.9, 1.0)
## Parts of art/models/people on the body rather than the head, by the bone each moves with. They are made in the
## skeleton's own space, in the rest pose.
const BONED: Dictionary[StringName, StringName] = {&"cape": &"spine_03", &"collar": &"spine_03", &"mane": &"spine_03",
	&"troll_lumps": &"spine_03", &"amulet": &"spine_03", &"satchel": &"spine_03", &"tail": &"pelvis", &"rags": &"pelvis",
	&"pouch": &"pelvis", &"knife": &"pelvis"}
## The last bone of each finger, which a werewolf's claws grow from.
const CLAWED: Array[StringName] = [&"index_03_l", &"middle_03_l", &"ring_03_l", &"pinky_03_l", &"index_03_r",
	&"middle_03_r", &"ring_03_r", &"pinky_03_r"]
## Parts that are fur, in shaders/fur_part.gdshader.
const FUR_PARTS: Array[StringName] = [&"wolf_head", &"mane", &"tail"]
const SKIN_PART := preload("res://shaders/skin_part.gdshader")
const FUR_PART := preload("res://shaders/fur_part.gdshader")
## Parts in the colour of the skin (or fur), and in that of the cloak.
const SKIN_PARTS: Array[StringName] = [&"ears", &"wolf_head", &"troll_brow", &"mane", &"tail"]
const CLOAK_PARTS: Array[StringName] = [&"cape", &"collar"]
const TORCHLIGHT := Color(1.0, 0.72, 0.42)
## Seconds between looks at what the captain holds.
const CAPTAIN_CHECK := 0.25
## Helmets of art/models/weapons by whose cut they wear; see [member UnitData.rig_helmet] for kinds of their own.
const FOLK_HELMETS: Dictionary[StringName, String] = {&"dwarf": "helmet_dwarf", &"orc": "helmet_orc",
	&"goblin": "helmet_goblin", &"elf": "helmet_elf", &"vikingr": "helmet_spectacle"}
## The part of the body in the team colour, and the joints that are it.
const SASH := 5
const WAIST: Array[String] = ["pelvis", "spine_01"]
## How many times the body is smoothed over.
const SMOOTHING := 6
## Weapons alone, made by tools/build_models.gd, by [member UnitData.weapon] and by the shield's gear id.
const WEAPONS := "res://art/models/weapons/%s.res"
const SHIELDS: Dictionary[StringName, String] = {&"round_shield": "shield", &"kite_shield": "kite", &"oathwall": "oathwall"}
## Held in the left hand rather than the right.
const LEFT_HANDED: Array[StringName] = [&"bow"]

## The body, in the colours of each person; see [Features] and shaders/person.gdshader.
static var _person: ShaderMaterial
## The rig's meshes, with the part of the body each point belongs to in its colour.
static var _regioned: Dictionary[Mesh, Mesh] = {}
## For hair, beards and scars, by colour, and for parts in their own colours (white).
static var _tints: Dictionary[Color, StandardMaterial3D] = {}
static var _furs: Dictionary[Color, ShaderMaterial] = {}
static var _skins: Dictionary[float, ShaderMaterial] = {}
static var _parts: Dictionary[StringName, Mesh] = {}
static var _spirits: Dictionary[int, ShaderMaterial] = {}
static var _puff: GradientTexture2D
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
var _meshes: Array[MeshInstance3D] = []
## Seconds until each one's single animation is over, or zero while it does what the others do.
var _busy := PackedFloat32Array()
var _flinches := PackedFloat32Array()
## Whether each one is in the middle of a blow of their own; see [Companions].
var _striking := PackedByteArray()
## Whether each one strikes with the left hand next, for those with a weapon in each.
var _left_next := PackedByteArray()
## How much larger the rig must be drawn than the blocks, for the same height.
var _fit := 1.0
var _shown := false
var _raised := false
## Who leans to one side with the weapon, and how far; below zero for the left.
var _leans := 0
var _leaning := 0.0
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


## Whose cut of each outfit they wear: their own, or their folk's.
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
	var player := _player_of(body)
	player.play(DEATH)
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
	var tallest := 0.0
	for i in _squad.size:
		var body := _make_body(i)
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
	_left_next.resize(_squad.size)
	# As tall as the blocks, but no taller than a man for what sticks up above them; see rig_build for the rest.
	var blocks := minf(_data.body_mesh.get_aabb().end.y, Squad.TALLEST)
	_fit = blocks / tallest if tallest > 0.0 else 1.0
	show_hidden(_hidden)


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
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		mesh.mesh = _regioned_of(mesh.mesh, mesh.skin)
		for surface in mesh.mesh.get_surface_count():
			mesh.set_surface_override_material(surface, _person_material())
		mesh.set_instance_shader_parameter(&"skin", look.skin)
		mesh.set_instance_shader_parameter(&"forearms", look.forearms)
		mesh.set_instance_shader_parameter(&"shirt", look.shirt)
		mesh.set_instance_shader_parameter(&"trousers", look.trousers)
		mesh.set_instance_shader_parameter(&"boots", look.boots)
		mesh.set_instance_shader_parameter(&"team", _team)
		mesh.set_instance_shader_parameter(&"furred", 1.0 if look.furred else 0.0)
		mesh.set_instance_shader_parameter(&"grime", look.grime)
		if _data.rig_spirit:
			mesh.material_override = _spirit_material(true)
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _data.rig_spirit:
		_add_wisps(body)
	if not is_equal_approx(_data.rig_head, 1.0):
		var skeleton := body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var head := skeleton.find_bone(HEAD)
		if head >= 0:
			skeleton.set_bone_pose_scale(head, Vector3.ONE * _data.rig_head)
	var lift := ShieldUp.new()
	(body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D).add_child(lift)
	body.set_meta(&"shield_up", lift)
	return body


## Dresses them, and puts the weapon in the hand, the shield on the arm and the helmet on the head, instead of whatever
## was there.
func _equip(body: Node3D) -> void:
	var skeleton := body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	Outfits.dress(skeleton, _outfit, _style(), _gear_material, _data.rig_cloth)
	for old in skeleton.get_children():
		if old is BoneAttachment3D:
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
	elif ResourceLoader.exists(WEAPONS % weapon):
		var left := weapon in LEFT_HANDED
		body.set_meta(&"held", _attach(skeleton, LEFT_HAND if left else RIGHT_HAND, weapon, _carried(weapon)))
	var off_hand: StringName = arms[1] if arms else &""
	var shielded := false
	if arms and off_hand != Arms.SHIELD:
		if off_hand != Arms.NOTHING and not _tool and ResourceLoader.exists(WEAPONS % off_hand):
			var part := _attach(skeleton, LEFT_HAND, String(off_hand), LEFT_GRIP)
			var arm := Arms.find(off_hand)
			if arm and arm.gives_light:
				var flame := OmniLight3D.new()
				flame.light_color = TORCHLIGHT
				flame.omni_range = 7.0
				flame.light_energy = 1.4
				flame.position = Vector3(0, 0.5, 0)
				part.add_child(flame)
	elif (_shield or arms) and weapon not in LEFT_HANDED:
		_attach(skeleton, LEFT_FOREARM, _shield if _shield else "shield", STRAP)
		shielded = true
	elif _data.rig_off_hand and not _tool and ResourceLoader.exists(WEAPONS % _data.rig_off_hand):
		_attach(skeleton, LEFT_HAND, String(_data.rig_off_hand), LEFT_GRIP)
	body.set_meta(&"shielded", shielded)
	if _wears_helmet():
		_attach(skeleton, HEAD, _helmet_model(), CAP)
	if body.has_meta(&"look"):
		_dress_head(skeleton, body.get_meta(&"look") as Features)
	if _data.rig_spirit:
		for holder in skeleton.get_children():
			if holder is BoneAttachment3D:
				for part: GeometryInstance3D in holder.find_children("*", "GeometryInstance3D", true, false):
					var own := part.material_override as BaseMaterial3D
					if own and own.emission_enabled:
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


## Their own kind's, or their folk's, or the pointed one with a nose guard.
func _helmet_model() -> String:
	if _data.rig_helmet:
		return String(_data.rig_helmet)
	return FOLK_HELMETS.get(_style(), "helmet")


## Lords go bareheaded, in their circlet.
func _wears_helmet() -> bool:
	return _helmet and not _data.is_lord and _data.rig_helmet != &"none"


## Whether something covers the hair: a helmet, or a hood or helm of their outfit.
func _head_covered() -> bool:
	return _wears_helmet() or Outfits.covers_head(_outfit, _style())


func _look_of(index: int) -> Features:
	if not _faces.has(index):
		var unit := _squad.get_parent() as Unit
		_faces[index] = Features.roll(_data, unit.entity_id if unit else get_instance_id(), index)
	return _faces[index]


## Hair, beard, scars and the rest of their face; see [Features]. Hair that hangs down behind shows below a helmet.
func _dress_head(skeleton: Skeleton3D, look: Features) -> void:
	var muzzled := &"wolf_head" in look.folk_parts
	var visor := _helmet_model() == "helmet_great" and _wears_helmet()
	var sculpted := look.face != &"" and not muzzled
	if sculpted and not visor:
		_attach_skin(skeleton, StringName("visage_" + look.face), look, CAP)
		_attach_part(skeleton, StringName("eyes_" + look.face), _glow(look.eyes_glow) if look.eyes_glow.a > 0.0 else _tint(Color.WHITE), CAP)
		_attach_part(skeleton, StringName("brows_" + look.face), _tint(look.hair_color), CAP)
	elif not muzzled and not visor:
		_attach_part(skeleton, &"face", _tint(Color.WHITE), CAP)
		_attach_part(skeleton, &"brows", _tint(look.hair_color), CAP)
		_attach_part(skeleton, &"nose", _tint(look.skin.darkened(0.06)), CAP)
	if look.eyes_glow.a > 0.0 and not sculpted:
		_attach_part(skeleton, &"glow_eyes", _glow(look.eyes_glow), CAP * WOLF_EYES if muzzled else CAP)
	var hatted := look.headwear != &"" and not _head_covered()
	if hatted:
		_attach_part(skeleton, look.headwear, _tint(look.headwear_color), CAP)
	if look.hair and (not _head_covered() and not hatted or look.hair == &"hair_braid"):
		_attach_part(skeleton, look.hair, _tint(look.hair_color), CAP)
	if look.beard:
		_attach_part(skeleton, look.beard, _tint(look.hair_color), CAP * LIFTED if sculpted else CAP)
	for part in look.folk_parts + look.gear:
		var tint := look.skin if part in SKIN_PARTS else look.cape_color if part in CLOAK_PARTS \
				else look.shirt.darkened(0.35) if part == &"rags" else Color.WHITE
		var material: Material = _fur(tint) if part in FUR_PARTS else _tint(tint)
		if part in SKIN_PARTS and part not in FUR_PARTS and not BONED.has(part):
			_attach_skin(skeleton, part, look, CAP * FORWARD if sculpted and part in OUT_OF_THE_MOUTH else CAP)
		elif part == &"claws":
			for bone in CLAWED:
				_attach_part(skeleton, &"claw", _tint(Color.WHITE), Transform3D.IDENTITY, bone)
		elif BONED.has(part):
			_attach_boned(skeleton, part, material)
		elif sculpted and part == &"fangs":
			# Fangs made for that face, over its lower lip.
			_attach_part(skeleton, StringName("fangs_" + look.face), _tint(Color.WHITE), CAP)
		elif sculpted and part in OUT_OF_THE_MOUTH:
			_attach_part(skeleton, part, material, CAP * FORWARD)
		else:
			_attach_part(skeleton, part, material, CAP)
	# A face from Blender stands further out than the mannequin's: what lies on the skin comes out with it.
	var on_skin := CAP * LIFTED * CAP.inverse() if sculpted else Transform3D.IDENTITY
	for scar in look.scars:
		_attach_part(skeleton, &"scar", _tint(look.scar_color), on_skin * scar)
	if look.eyepatch:
		_attach_part(skeleton, &"eyepatch", _tint(Color.WHITE), on_skin * CAP)
	if look.circlet and not _wears_helmet():
		# Over a hood or a coif, a little wider.
		var over := Transform3D(Basis.from_scale(Vector3.ONE * (1.14 if _head_covered() else 1.0)), Vector3.ZERO)
		_attach_part(skeleton, &"circlet", _tint(Color.WHITE), CAP * over)


## Parts made in the skeleton's own space (see [constant BONED]) are put where their bone is not, to move with it.
func _attach_boned(skeleton: Skeleton3D, part: StringName, material: Material) -> void:
	var bone := skeleton.find_bone(BONED[part])
	if bone >= 0:
		_attach_part(skeleton, part, material, skeleton.get_bone_global_rest(bone).affine_inverse(), BONED[part])


## A coat of fur in this colour.
static func _fur(color: Color) -> ShaderMaterial:
	if not _furs.has(color):
		var coat := ShaderMaterial.new()
		coat.shader = FUR_PART
		coat.set_shader_parameter(&"coat", color)
		_furs[color] = coat
	return _furs[color]


## Unlit, in a light of its own: shining eyes.
static func _glow(color: Color) -> StandardMaterial3D:
	var key := Color(color, -1.0)
	if not _tints.has(key):
		var shine := StandardMaterial3D.new()
		shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		shine.albedo_color = color
		shine.vertex_color_use_as_albedo = true
		shine.emission_enabled = true
		shine.emission = color
		shine.emission_energy_multiplier = 2.5
		_tints[key] = shine
	return _tints[key]


func _attach_part(skeleton: Skeleton3D, part: StringName, material: Material, where: Transform3D, bone := HEAD) -> MeshInstance3D:
	if not _parts.has(part):
		_parts[part] = load(Features.PARTS % part) as Mesh
	var shown := MeshInstance3D.new()
	shown.mesh = _parts[part]
	shown.material_override = material
	_attach_node(skeleton, bone, shown, where)
	return shown


## A part of skin (a face from Blender, ears, a troll's brow), lit as the skin of the body is and in the same colour,
## given the same way; see shaders/skin_part.gdshader.
func _attach_skin(skeleton: Skeleton3D, part: StringName, look: Features, where: Transform3D, bone := HEAD) -> void:
	var grime := snappedf(look.grime, 0.05)
	if not _skins.has(grime):
		var made := ShaderMaterial.new()
		made.shader = SKIN_PART
		made.set_shader_parameter(&"grime", grime)
		_skins[grime] = made
	var shown := _attach_part(skeleton, part, _skins[grime], where, bone)
	if is_instance_valid(shown):
		shown.set_instance_shader_parameter(&"skin", look.skin)


## Vertex colours times [param color]: white parts take it, coloured ones keep their own under white.
static func _tint(color: Color) -> StandardMaterial3D:
	if not _tints.has(color):
		var tint := StandardMaterial3D.new()
		tint.vertex_color_use_as_albedo = true
		tint.albedo_color = color
		tint.roughness = 0.85
		_tints[color] = tint
	return _tints[color]


## A copy of the rig's mesh, smoothed, whose colours say which part of the body each point is: skin, forearms,
## shirt, trousers, boots, or the sash at the waist in the team colour, by the bone it moves with most. The joints take
## the part they join, so that a body reads as one and not in pieces. See shaders/person.gdshader.
static func _regioned_of(mesh: Mesh, skin: Skin) -> Mesh:
	if _regioned.has(mesh):
		return _regioned[mesh]
	var made := ArrayMesh.new()
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		if skin:
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var per := bones.size() / maxi(points.size(), 1)
			var colors := PackedColorArray()
			colors.resize(points.size())
			for i in points.size():
				var most := 0
				for k in per:
					if weights[i * per + k] > weights[i * per + most]:
						most = k
				var bone := skin.get_bind_name(bones[i * per + most])
				var part := SASH if surface > 0 and bone in WAIST else _region_of(bone)
				colors[i] = Color(part / float(SASH), 0, 0)
			_mark_hems(colors, arrays[Mesh.ARRAY_INDEX], surface > 0)
			arrays[Mesh.ARRAY_COLOR] = colors
			_smooth(arrays)
			# Where each point is when standing still, for pictures that stay put on the body while it moves.
			var rest := PackedFloat32Array()
			var facing := PackedFloat32Array()
			for i in points.size():
				var at: Vector3 = arrays[Mesh.ARRAY_VERTEX][i]
				var normal: Vector3 = arrays[Mesh.ARRAY_NORMAL][i]
				rest.append_array([at.x, at.y, at.z])
				facing.append_array([normal.x, normal.y, normal.z])
			arrays[Mesh.ARRAY_CUSTOM0] = rest
			arrays[Mesh.ARRAY_CUSTOM1] = facing
		var flags: int = mesh.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		if skin:
			flags |= (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) \
					| (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		made.surface_set_name(surface, mesh.surface_get_name(surface))
	_regioned[mesh] = made
	return made


## Hems, in the green of [param colors]: where one thing they wear meets another, or the skin, and all round the
## joints (the [param joints]) where they are clothed.
static func _mark_hems(colors: PackedColorArray, indices: PackedInt32Array, joints: bool) -> void:
	for t in range(0, indices.size(), 3):
		var a := indices[t]
		var b := indices[t + 1]
		var c := indices[t + 2]
		if not (is_equal_approx(colors[a].r, colors[b].r) and is_equal_approx(colors[a].r, colors[c].r)):
			for i in [a, b, c]:
				if colors[i].r > 1.5 / SASH:
					colors[i].g = 1.0
	if joints:
		for i in colors.size():
			if colors[i].r > 1.5 / SASH:
				colors[i].g = maxf(colors[i].g, 0.6)


## Rounds off the mannequin's bumps and creases without shrinking it (Taubin's way: in a little, then out a little),
## and works out its normals again. Points in the same place are moved as one, and the open edges, where the body meets
## its joints, stay put, so that no cracks open between them.
static func _smooth(arrays: Array) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var same: Dictionary[Vector3i, int] = {}
	var welded := PackedInt32Array()
	welded.resize(points.size())
	var places := PackedVector3Array()
	for i in points.size():
		var key := Vector3i((points[i] * 10000.0).round())
		if not same.has(key):
			same[key] = places.size()
			places.append(points[i])
		welded[i] = same[key]
	var near: Array[PackedInt32Array] = []
	near.resize(places.size())
	var edges: Dictionary[Vector2i, int] = {}
	for t in range(0, indices.size(), 3):
		for k in 3:
			var a := welded[indices[t + k]]
			var b := welded[indices[t + (k + 1) % 3]]
			if a == b:
				continue
			var edge := Vector2i(mini(a, b), maxi(a, b))
			edges[edge] = edges.get(edge, 0) + 1
			if b not in near[a]:
				near[a].append(b)
				near[b].append(a)
	for edge: Vector2i in edges:
		if edges[edge] == 1:
			near[edge.x] = PackedInt32Array()
			near[edge.y] = PackedInt32Array()
	for step in SMOOTHING * 2:
		var amount := 0.5 if step % 2 == 0 else -0.53
		var moved := places.duplicate()
		for v in places.size():
			if near[v].is_empty():
				continue
			var middle := Vector3.ZERO
			for n in near[v]:
				middle += places[n]
			moved[v] = places[v] + (middle / near[v].size() - places[v]) * amount
		places = moved
	var normals := PackedVector3Array()
	normals.resize(places.size())
	for t in range(0, indices.size(), 3):
		var a := welded[indices[t]]
		var b := welded[indices[t + 1]]
		var c := welded[indices[t + 2]]
		var face := (places[b] - places[a]).cross(places[c] - places[a])
		normals[a] += face
		normals[b] += face
		normals[c] += face
	var old_normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i in points.size():
		points[i] = places[welded[i]]
		var normal := normals[welded[i]]
		if normal.length_squared() > 0.0:
			normal = normal.normalized()
			# The mesh is wound one way or the other; keep the side it had.
			old_normals[i] = normal if normal.dot(old_normals[i]) >= 0.0 else -normal
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = old_normals
	arrays[Mesh.ARRAY_TANGENT] = null


## Skin (0), forearms, shirt, trousers or boots (4), by the name of a bone of the mannequin.
static func _region_of(bone: String) -> int:
	if bone.begins_with("lowerarm"):
		return 1
	if bone.begins_with("spine") or bone.begins_with("clavicle") or bone.begins_with("upperarm"):
		return 2
	if bone == "pelvis" or bone.begins_with("thigh") or bone.begins_with("calf"):
		return 3
	if bone.begins_with("foot") or bone.begins_with("ball"):
		return 4
	return 0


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
		var hover := Vector3.ZERO
		if _data.rig_spirit:
			hover.y = (HOVER + sin(Time.get_ticks_msec() * 0.0015 + i * 1.7) * HOVER * 0.3) * size
		body.transform = Transform3D(placed.basis.orthonormalized() * Basis.from_scale(_data.rig_build * size * _fit) * Basis(Vector3.UP, PI), placed.origin + hover)
		if i == _leans and _leaning != 0.0:
			body.transform.basis = Basis(placed.basis.orthonormalized().z, -_leaning * LEAN) * body.transform.basis
		var looping := together
		var speed := _speed
		var one := company.mate(i) if company else null
		if one:
			speed = company.speed_of(one)
			looping = _looped_animation(speed, speed > STANDS, one.doing == Companions.Doing.FIGHT)
			if one.blow >= 0.0 and not _striking[i]:
				_play_strike(i)
			_striking[i] = int(one.blow >= 0.0)
		elif _squad.clash_of(i):
			var clash := _squad.clash_of(i)
			looping = _looped_animation(speed, _squad.is_walking() or clash.pace > STANDS, true)
			if clash.blow >= 0.0 and not _striking[i]:
				_play_strike(i)
			_striking[i] = int(clash.blow >= 0.0)
		var player := _players[i]
		var striking := _busy[i] > 0.0 and player.current_animation == _strike()
		_lift_shield(body, i, striking, looping, delta)
		_grip(body, striking)
		if _busy[i] > 0.0:
			_busy[i] -= delta
			if _busy[i] > 0.0:
				continue
		if player.current_animation != looping:
			player.play(looping, BLEND)
		player.speed_scale = _pace_of(looping, speed, size * _fit * _data.rig_build.y)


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
		var fighting: bool = looping == (STANCES[_data.weapon][0] if STANCES.has(_data.weapon) else &"Sword_Idle")
		up = 1.0 if _squad.braces() or fighting else 0.0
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


## A blow, with the left hand every other time for those with a weapon in each.
func _play_strike(index: int) -> void:
	if index < 0 or index >= _left_next.size():
		return
	var left := _data.rig_off_hand and _left_next[index] == 1 and _players[index].has_animation(LEFT_STRIKE)
	_play_once(index, LEFT_STRIKE if left else _strike())
	if _data.rig_off_hand:
		_left_next[index] = 1 - _left_next[index]


## Holds the weapon for a thrust, or as it is carried.
func _grip(body: Node3D, thrusting: bool) -> void:
	var held := (body.get_meta(&"held") if body.has_meta(&"held") else null) as Node3D
	var weapon: StringName = body.get_meta(&"weapon", _data.weapon)
	if held == null or not THRUSTS.has(weapon):
		return
	var where: Transform3D = THRUSTS[weapon] if thrusting else _carried(weapon)
	if not held.transform.is_equal_approx(where):
		held.transform = where


## How the weapon sits in the hand when nobody thrusts with it.
func _carried(weapon := _data.weapon) -> Transform3D:
	if weapon == &"bow":
		return BOW_GRIP
	return LEFT_GRIP if weapon in LEFT_HANDED else RIGHT_GRIP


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
	var skeleton := body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	if player.has_animation(STRIKE) and not player.has_animation(LEFT_STRIKE):
		player.get_animation_library(&"").add_animation(LEFT_STRIKE, _mirrored(player.get_animation(STRIKE), skeleton))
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
