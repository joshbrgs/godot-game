extends "res://tools/bake_figures.gd"
## Puts people into the saddle: as [RiggedSquad] dresses them, sitting, on the mount of their kind, and another time on foot.
##     godot --headless --path . -s res://tools/bake_riders.gd [-- ids...]
## It writes art/models/units/<id>.res and <id>_on_foot.res.

const Storybook := preload("res://tools/bake_storybook.gd")
## What they wear; the units themselves have no bones, for their mounts have none either.
const LOOKS: Dictionary[StringName, Dictionary] = {
	&"rider": {rig_outfit = &"mail", rig_cloth = Color("6a4a3c"), rig_helmet = &"helmet"},
	&"knight": {rig_outfit = &"plate", rig_cloth = Color("4b5157"), rig_helmet = &"helmet_great", rig_shield = &"kite", rig_build = Vector3(1.06, 1.0, 1.06)},
	&"stag_rider": {rig_outfit = &"padded", rig_cloth = Color("5f7d4a"), rig_folk = &"elf", rig_helmet = &"helmet_elf", rig_build = Vector3(0.9, 1.04, 0.9), rig_height = 1.78},
	&"wolf_rider": {rig_outfit = &"padded", rig_cloth = Color("5c4432"), rig_folk = &"goblin", rig_build = Vector3(1.0, 0.8, 1.0), rig_height = 1.25},
}
## Where they sit, in the game's axes, and where the tip of the weapon goes: lances lie level, a cleaver points up.
const SEATS: Dictionary[StringName, Vector3] = {
	&"rider": Vector3(0, 1.28, 0.06), &"knight": Vector3(0, 1.28, 0.06), &"stag_rider": Vector3(0, 1.38, 0.06), &"wolf_rider": Vector3(0, 1.05, 0.06),
}
const LANCE := Vector3(-0.1, 0.16, 1.0)
const CLEAVER := Vector3(-0.3, 1.0, 0.5)
## Close up they are all there is of a rider, and far away the mesh gets simpler by itself.
const NEAR := 0.4

var _sits := false
var _aim := LANCE


func _bake() -> void:
	await process_frame
	share = NEAR
	var wanted := OS.get_cmdline_user_args()
	for id: StringName in LOOKS:
		if wanted and String(id) not in wanted:
			continue
		var data: Resource = load("res://data/units/%s.tres" % id).duplicate()
		data.rig = load("res://data/units/soldier.tres").rig
		for key: String in LOOKS[id]:
			data.set(key, LOOKS[id][key])
		_sits = false
		_save(_figure(data, id), String(id) + "_on_foot")
		_sits = true
		_aim = CLEAVER if data.weapon == &"sword" else LANCE
		_save(_seated(_figure(data, id), data.steed, SEATS[id]), id)
	quit()


## In skeletons forward is +z, and left is +x.
func _pose(skeleton: Skeleton3D) -> void:
	if not _sits:
		return
	for side: float in [1.0, -1.0]:
		var end := "_l" if side > 0.0 else "_r"
		_point(skeleton, "thigh" + end, "calf" + end, Vector3(side * 0.62, -0.62, 0.72))
		_point(skeleton, "calf" + end, "foot" + end, Vector3(side * 0.02, -1.0, -0.2))
		_point(skeleton, "foot" + end, "ball" + end, Vector3(side * 0.1, -0.15, 1.0))
	# One hand for the reins, the other for the weapon.
	_point(skeleton, "upperarm_l", "lowerarm_l", Vector3(0.28, -0.9, 0.25))
	_point(skeleton, "lowerarm_l", "hand_l", Vector3(-0.3, -0.05, 1.0))
	_point(skeleton, "upperarm_r", "lowerarm_r", Vector3(-0.35, -0.9, -0.05))
	_point(skeleton, "lowerarm_r", "hand_r", Vector3(0.0, 0.05, 1.0))
	for holder in skeleton.get_children():
		if holder is BoneAttachment3D and holder.bone_name == "hand_r":
			var held := holder.find_children("*", "MeshInstance3D", true, false)
			if held:
				if _aim == LANCE:
					(held[0] as Node3D).transform.basis.y *= 1.6
				var hand := skeleton.find_bone("hand_r")
				var frame := skeleton.get_bone_global_pose(hand)
				var now := (frame.basis * ((held[0] as Node3D).transform.basis * Vector3.UP)).normalized()
				_turn(skeleton, hand, Basis(Quaternion(now, _aim.normalized())))
				break


func _point(skeleton: Skeleton3D, bone: String, next: String, way: Vector3) -> void:
	var index := skeleton.find_bone(bone)
	var from := skeleton.get_bone_global_pose(index).origin
	var to := skeleton.get_bone_global_pose(skeleton.find_bone(next)).origin
	_turn(skeleton, index, Basis(Quaternion((to - from).normalized(), way.normalized())))


func _turn(skeleton: Skeleton3D, index: int, by: Basis) -> void:
	var frame := skeleton.get_bone_global_pose(index)
	frame.basis = by * frame.basis
	var parent := skeleton.get_bone_parent(index)
	skeleton.set_bone_pose_rotation(index, (skeleton.get_bone_global_pose(parent).basis.orthonormalized().inverse() * frame.basis.orthonormalized()).get_rotation_quaternion())
	skeleton.force_update_all_bone_transforms()


## One mesh out of both. Legs in the stirrups don't walk; the arm with the weapon still moves.
func _seated(person: ArrayMesh, steed: Mesh, seat: Vector3) -> ArrayMesh:
	var rider := person.surface_get_arrays(0)
	var mount := steed.surface_get_arrays(0)
	var points: PackedVector3Array = rider[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = rider[Mesh.ARRAY_TEX_UV]
	var uv2s: PackedVector2Array = rider[Mesh.ARRAY_TEX_UV2]
	var hips := 0.0
	for i in points.size():
		if int(uvs[i].x + 0.5) & 3 in [LEG_LEFT, LEG_RIGHT]:
			hips = uvs[i].y
			uvs[i] = Vector2.ZERO
			uv2s[i] = Vector2.ZERO
	var up := seat - Vector3.UP * hips
	for i in points.size():
		points[i] += up
		if int(uvs[i].x + 0.5) & 3 == ARM:
			uvs[i].y += up.y
			uv2s[i] = Vector2(uv2s[i].x + up.z, -0.3 if _aim == LANCE else 0.9)
	var both := []
	both.resize(Mesh.ARRAY_MAX)
	both[Mesh.ARRAY_VERTEX] = points + (mount[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	both[Mesh.ARRAY_NORMAL] = (rider[Mesh.ARRAY_NORMAL] as PackedVector3Array) + (mount[Mesh.ARRAY_NORMAL] as PackedVector3Array)
	both[Mesh.ARRAY_COLOR] = (rider[Mesh.ARRAY_COLOR] as PackedColorArray) + (mount[Mesh.ARRAY_COLOR] as PackedColorArray)
	both[Mesh.ARRAY_TEX_UV] = uvs + (mount[Mesh.ARRAY_TEX_UV] as PackedVector2Array)
	both[Mesh.ARRAY_TEX_UV2] = uv2s + (mount[Mesh.ARRAY_TEX_UV2] as PackedVector2Array)
	var indices := PackedInt32Array(range(points.size()))
	for index: int in mount[Mesh.ARRAY_INDEX]:
		indices.append(index + points.size())
	both[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, both, [], Storybook._simpler(both))
	return mesh
