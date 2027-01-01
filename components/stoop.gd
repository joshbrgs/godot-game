class_name Stoop
extends SkeletonModifier3D
## Bends the back forward, and the head up again so that it looks ahead.

const SPINE: Array[StringName] = [&"spine_01", &"spine_02", &"spine_03"]

var angle := 0.0


func _process_modification() -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	for bone in SPINE:
		_bend(skeleton, bone, angle / SPINE.size())
	_bend(skeleton, &"Head", -angle * 0.85)


## About the axis across the body, whichever way the bone itself lies.
func _bend(skeleton: Skeleton3D, bone: StringName, by: float) -> void:
	var index := skeleton.find_bone(bone)
	if index < 0:
		return
	var pose := skeleton.get_bone_global_pose(index)
	pose.basis = Basis(Vector3.RIGHT, by) * pose.basis
	skeleton.set_bone_global_pose(index, pose)
