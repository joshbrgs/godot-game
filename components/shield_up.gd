class_name ShieldUp
extends SkeletonModifier3D
## Lifts the left forearm across the chest, over whatever the animation does, so that the shield strapped to its outside
## faces forward: in a shield wall, and between blows. See [RiggedSquad].

const UPPER := &"upperarm_l"
const FORE := &"lowerarm_l"
const HAND := &"hand_l"
## Where the upper arm and the forearm point, seen from the skeleton, which looks towards +z with its left at +x:
## the upper arm forward and down, the forearm across the chest to the right and a little up.
const UPPER_WAY := Vector3(0.15, -0.65, 0.75)
const FORE_WAY := Vector3(-1.0, 0.25, 0.3)

## From 0, as animated, to 1, the shield up.
var amount := 0.0
var _bones := PackedInt32Array()


func _process_modification_with_delta(_delta: float) -> void:
	if amount <= 0.001:
		return
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	if _bones.is_empty():
		_bones = PackedInt32Array([skeleton.find_bone(UPPER), skeleton.find_bone(FORE), skeleton.find_bone(HAND)])
	if -1 in _bones:
		return
	_aim(skeleton, _bones[0], _bones[1], UPPER_WAY.normalized(), false)
	_aim(skeleton, _bones[1], _bones[2], FORE_WAY.normalized(), true)


## Turns the bone so that it points [param way], towards its child, as far as [member amount] says. With
## [param twist], it also turns about itself so that its outside (-x) faces forward.
func _aim(skeleton: Skeleton3D, bone: int, child: int, way: Vector3, twist: bool) -> void:
	var own := skeleton.get_bone_global_pose(bone)
	var along := skeleton.get_bone_global_pose(child).origin - own.origin
	if along.length() < 0.0001:
		return
	var turned := Basis(Quaternion(along.normalized(), way)) * own.basis.orthonormalized()
	if twist:
		var want := Vector3.BACK - way * way.dot(Vector3.BACK)
		var outside := -turned.x - way * way.dot(-turned.x)
		if want.length() > 0.01 and outside.length() > 0.01:
			turned = Basis(way, outside.normalized().signed_angle_to(want.normalized(), way)) * turned
	var wanted := own.basis.orthonormalized().get_rotation_quaternion().slerp(turned.get_rotation_quaternion(), amount)
	var parent := skeleton.get_bone_parent(bone)
	var above := skeleton.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
	skeleton.set_bone_pose_rotation(bone, (above.inverse() * Basis(wanted)).get_rotation_quaternion())
