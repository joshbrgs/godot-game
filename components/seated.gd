class_name Seated
extends SkeletonModifier3D
## Somebody in the saddle, over whatever the animation does: legs around the mount, one hand at the reins, and the weapon in the
## other, up while they ride and level as they charge. Their arms are their own again for a blow. See [RiggedSquad].

## As seen from the skeleton, which looks towards +z with its left at +x.
const LANCE := Vector3(-0.1, 0.14, 1.0)
const UPRIGHT := Vector3(-0.22, 1.0, 0.35)
const SPINE: Array[StringName] = [&"spine_01", &"spine_02"]

## Whether they ride at all.
var rides := false
## From 0 to 1: how much their arms do what riders do, how level the weapon is, and how far it is drawn back for a thrust.
var arms := 1.0
var levels := 0.0
var draws := 0.0
## Radians that they bend forward.
var bends := 0.0
## Whether the left hand has something else to do, and whether there is something in the right one that points up.
var left_busy := false
var holds := true


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	if not rides or skeleton == null:
		return
	var pelvis := skeleton.find_bone(&"pelvis")
	if pelvis < 0:
		return
	var rest := skeleton.get_bone_global_rest(pelvis)
	skeleton.set_bone_pose_position(pelvis, _into(skeleton, pelvis) * rest.origin)
	LedPose._set_global(skeleton, pelvis, rest.basis.orthonormalized())
	for bone in SPINE:
		var index := skeleton.find_bone(bone)
		var now := skeleton.get_bone_global_pose(index).basis.orthonormalized()
		LedPose._set_global(skeleton, index, Basis(Vector3.RIGHT, bends / SPINE.size()) * now)
	for side: float in [1.0, -1.0]:
		var end := "_l" if side > 0.0 else "_r"
		_point(skeleton, "thigh" + end, "calf" + end, Vector3(side * 0.62, -0.62, 0.72), 1.0)
		_point(skeleton, "calf" + end, "foot" + end, Vector3(side * 0.02, -1.0, -0.2), 1.0)
		_point(skeleton, "foot" + end, "ball" + end, Vector3(side * 0.1, -0.15, 1.0), 1.0)
	if arms <= 0.001:
		return
	if not left_busy:
		_point(skeleton, "upperarm_l", "lowerarm_l", Vector3(0.28, -0.9, 0.25), arms)
		_point(skeleton, "lowerarm_l", "hand_l", Vector3(-0.3, -0.05, 1.0), arms)
	_point(skeleton, "upperarm_r", "lowerarm_r", Vector3(-0.35, -0.9, -0.05 - 0.7 * maxf(draws, 0.0) + 1.3 * maxf(-draws, 0.0)), arms)
	_point(skeleton, "lowerarm_r", "hand_r", Vector3(0.0, 0.05, 1.0), arms)
	if holds:
		# What is held points past the thumb: +z of the hand.
		var hand := skeleton.find_bone(&"hand_r")
		var now := skeleton.get_bone_global_pose(hand).basis.orthonormalized()
		var aim := UPRIGHT.normalized().slerp(LANCE.normalized(), levels)
		var wanted := Basis(Quaternion(now.z, aim)) * now
		LedPose._set_global(skeleton, hand, Basis(now.get_rotation_quaternion().slerp(wanted.get_rotation_quaternion(), arms)))


static func _into(skeleton: Skeleton3D, bone: int) -> Transform3D:
	var parent := skeleton.get_bone_parent(bone)
	return skeleton.get_bone_global_pose(parent).affine_inverse() if parent >= 0 else Transform3D.IDENTITY


static func _point(skeleton: Skeleton3D, bone: String, next: String, way: Vector3, share: float) -> void:
	var index := skeleton.find_bone(bone)
	var child := skeleton.find_bone(next)
	if mini(index, child) < 0:
		return
	var now := skeleton.get_bone_global_pose(index)
	var along := skeleton.get_bone_global_pose(child).origin - now.origin
	var turned := Basis(Quaternion(along.normalized(), way.normalized())) * now.basis.orthonormalized()
	LedPose._set_global(skeleton, index, Basis(now.basis.orthonormalized().get_rotation_quaternion().slerp(turned.get_rotation_quaternion(), share)))
