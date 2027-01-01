class_name LedPose
extends SkeletonModifier3D
## Moves the arms of whoever somebody plays, over whatever the animation does with the rest of them: each hand goes
## where it is told to hold something, the chest turns with the blow and the head looks where the player looks. So every
## stroke, guard and spell looks from outside as it does through one's own eyes; see [Captain].

const SPINE: Array[StringName] = [&"spine_02", &"spine_03"]
const HEAD := &"Head"
const ARMS: Dictionary[bool, Array] = {false: [&"upperarm_r", &"lowerarm_r", &"hand_r"], true: [&"upperarm_l", &"lowerarm_l", &"hand_l"]}
## Where elbows go, seen from the skeleton, which looks towards +z with its right at -x: down, out and a little back.
const ELBOW := Vector3(-0.55, -1.0, -0.35)
## An arm is never quite straight.
const STRAIGHTEST := 0.985

## From 0, as animated, to 1.
var amount := 0.0
## Where each hand is, in the space of the skeleton, and whether it is told at all. By whether it is the left one.
var hands: Dictionary[bool, Transform3D] = {false: Transform3D.IDENTITY, true: Transform3D.IDENTITY}
var holds: Dictionary[bool, bool] = {false: false, true: false}
## Radians that the chest turns to the left and leans back, and that the head turns to the left and up, whatever
## [member amount] is.
var twist := 0.0
var lean := 0.0
var gaze := Vector2.ZERO


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	if amount > 0.001:
		for bone in SPINE:
			_turn(skeleton, bone, Vector2(twist, lean) * amount / SPINE.size())
	# The head stays ahead while the chest turns under it.
	_turn(skeleton, HEAD, gaze - Vector2(twist, lean) * amount)
	if amount > 0.001:
		for left: bool in ARMS:
			if holds[left]:
				_reach(skeleton, left)


## Turns a bone so far to the left and up.
func _turn(skeleton: Skeleton3D, name_of_bone: StringName, by: Vector2) -> void:
	var bone := skeleton.find_bone(name_of_bone)
	if bone < 0 or by.length() < 0.001:
		return
	var pose := skeleton.get_bone_global_pose(bone).basis.orthonormalized()
	_set_global(skeleton, bone, Basis(Vector3.UP, by.x) * Basis(Vector3.RIGHT, -by.y) * pose)


func _reach(skeleton: Skeleton3D, left: bool) -> void:
	var upper := skeleton.find_bone(ARMS[left][0])
	var fore := skeleton.find_bone(ARMS[left][1])
	var hand := skeleton.find_bone(ARMS[left][2])
	if mini(upper, mini(fore, hand)) < 0:
		return
	var long := skeleton.get_bone_rest(fore).origin.length()
	var short := skeleton.get_bone_rest(hand).origin.length()
	var shoulder := skeleton.get_bone_global_pose(upper).origin
	var way := hands[left].origin - shoulder
	var far := clampf(way.length(), absf(long - short) + 0.05, (long + short) * STRAIGHTEST)
	way = way.normalized() if way.length() > 0.001 else Vector3.BACK
	var along := (far * far + long * long - short * short) / (2.0 * far)
	var out := ELBOW * Vector3(-1 if left else 1, 1, 1)
	out = (out - way * out.dot(way)).normalized()
	var elbow := shoulder + way * along + out * sqrt(maxf(long * long - along * along, 0.0))
	_point(skeleton, upper, fore, elbow - shoulder)
	_point(skeleton, fore, hand, shoulder + way * far - elbow)
	var now := skeleton.get_bone_global_pose(hand).basis.orthonormalized()
	_set_global(skeleton, hand, Basis(now.get_rotation_quaternion().slerp(hands[left].basis.get_rotation_quaternion(), amount)))


## Points a bone that way, turned as little as can be from how it is at rest, so that sleeves don't wring.
func _point(skeleton: Skeleton3D, bone: int, child: int, way: Vector3) -> void:
	var rest := skeleton.get_bone_global_rest(bone).basis.orthonormalized()
	var along := (rest * skeleton.get_bone_rest(child).origin).normalized()
	var wanted := Basis(Quaternion(along, way.normalized())) * rest
	var now := skeleton.get_bone_global_pose(bone).basis.orthonormalized()
	_set_global(skeleton, bone, Basis(now.get_rotation_quaternion().slerp(wanted.get_rotation_quaternion(), amount)))


static func _set_global(skeleton: Skeleton3D, bone: int, basis: Basis) -> void:
	var parent := skeleton.get_bone_parent(bone)
	var above := skeleton.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
	skeleton.set_bone_pose_rotation(bone, (above.inverse() * basis).get_rotation_quaternion())
