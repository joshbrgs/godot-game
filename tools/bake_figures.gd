extends SceneTree
## Makes the figures of everybody with bones for when they are far away, or seen from above: each kind as [RiggedSquad]
## dresses it, standing still, with far fewer triangles, in the format of ModelKit that shaders/model.gdshader animates.
##     godot --headless --path . -s res://tools/bake_figures.gd [-- ids...]
## It writes art/models/units/<id>.res for every kind in data/units with a rig, and villager.res.

const OUT := "res://art/models/units/%s.res"
## Too small to see from there.
const LEFT_OUT: Array[StringName] = [&"mouth", &"scar", &"eyepatch", &"amulet", &"knife", &"fangs", &"pouch"]
## The share of their triangles that parts keep, and how many they keep whatever that is.
const SHARE := 0.11
const FEWEST := 16
## Folks whose skin is the one the people they belong to have; see skin_tone in shaders/model.gdshader.
const OWN_SKIN: Array[StringName] = [&"undead", &"troll", &"vampire", &"werewolf", &"wight", &"stalker", &"banshee", &"drowner"]
const SKIN := Color(0.788, 0.604, 0.471)
## The colour that everything of the wights has.
const PALE := Color("b8dcec")
const DYES: Array[StringName] = [&"", &"skin", &"shirt", &"sleeves", &"trousers", &"boots", &"team", &"hair", &"eyes", &"cloak"]
const TEAM := 6
const LEG_LEFT := 1
const LEG_RIGHT := 2
const ARM := 3


## As above, unless whoever else uses this wants more of them.
var share := SHARE


func _initialize() -> void:
	_bake.call_deferred()


func _bake() -> void:
	await process_frame
	var wanted := OS.get_cmdline_user_args()
	for file in DirAccess.get_files_at("res://data/units"):
		var id := file.get_basename()
		var data: Resource = load("res://data/units/" + file)
		if data.rig and (wanted.is_empty() or id in wanted):
			_save(_figure(data, id), id)
			if id == "worker":
				_save(_figure(data, id, 4), "villager")
	quit()


func _save(mesh: ArrayMesh, id: String) -> void:
	assert(ResourceSaver.save(mesh, OUT % id, ResourceSaver.FLAG_COMPRESS) == OK)
	print("%s: %d triangles, %.2f m" % [id, mesh.surface_get_array_len(0) / 3, mesh.get_aabb().end.y])


func _figure(data: Resource, id: String, look := 0) -> ArrayMesh:
	var maker: Node3D = load("res://components/rigged_squad.gd").new()
	maker.setup(null, data, StandardMaterial3D.new())
	maker.wear(load("res://components/features.gd").roll(data, hash(id) % 1000, look), &"")
	var body: Node3D = maker.portrait()
	maker.free()
	root.add_child(body)
	var player := body.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	player.play(&"Idle")
	player.seek(0.0, true)
	player.pause()
	var skeleton := body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	skeleton.force_update_all_bone_transforms()
	_pose(skeleton)
	var size: Vector3 = data.rig_build / data.rig_build.y * data.rig_height / 2.0
	var turned := Transform3D(Basis(Vector3.UP, PI) * Basis.from_scale(size), Vector3.ZERO)
	var hips := turned * _at(skeleton, &"thigh_l")
	var shoulder := turned * _at(skeleton, &"upperarm_r")
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for shown: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		if StringName(shown.name) in LEFT_OUT or shown.mesh == null:
			continue
		_add(tool, shown, skeleton, turned, data, hips, shoulder)
	body.queue_free()
	return tool.commit()


## For those who do something else than stand.
func _pose(_skeleton: Skeleton3D) -> void:
	pass


static func _at(skeleton: Skeleton3D, bone: StringName) -> Vector3:
	return skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin


func _add(tool: SurfaceTool, shown: MeshInstance3D, skeleton: Skeleton3D, turned: Transform3D, data: Resource, hips: Vector3, shoulder: Vector3) -> void:
	var arrays := shown.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colours: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var uv: Variant = arrays[Mesh.ARRAY_TEX_UV]
	var indices := _fewer(arrays)
	var parts := PackedInt32Array()
	parts.resize(points.size())
	if shown.skin:
		var poses: Array[Transform3D] = []
		var part_of := PackedInt32Array()
		for bind in shown.skin.get_bind_count():
			var bone := String(shown.skin.get_bind_name(bind))
			poses.append(skeleton.get_bone_global_pose(skeleton.find_bone(bone)) * shown.skin.get_bind_pose(bind))
			part_of.append(LEG_LEFT if bone in ["thigh_l", "calf_l", "foot_l", "ball_l"] else LEG_RIGHT if bone in ["thigh_r", "calf_r", "foot_r", "ball_r"] \
					else ARM if bone in ["upperarm_r", "lowerarm_r", "hand_r"] else 0)
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var per := bones.size() / points.size()
		for i in points.size():
			var at := Vector3.ZERO
			var most := 0
			for k in per:
				at += poses[bones[i * per + k]] * points[i] * weights[i * per + k]
				if weights[i * per + k] > weights[i * per + most]:
					most = k
			points[i] = at
			parts[i] = part_of[bones[i * per + most]]
	else:
		var holder := shown.get_parent() as BoneAttachment3D
		var where := shown.transform
		var step := shown.get_parent()
		while holder == null:
			where = (step as Node3D).transform * where
			step = step.get_parent()
			holder = step as BoneAttachment3D
		where = skeleton.get_bone_global_pose(skeleton.find_bone(holder.bone_name)) * where
		for i in points.size():
			points[i] = where * points[i]
		if holder.bone_name == &"hand_r":
			parts.fill(ARM)
	for t in range(0, indices.size(), 3):
		var corners: Array[Vector3] = []
		var color := Color(0, 0, 0, 0)
		for k in 3:
			corners.append(turned * points[indices[t + k]])
			color += colours[indices[t + k]] / 3.0
		var normal := (corners[2] - corners[0]).cross(corners[1] - corners[0]).normalized()
		if normal == Vector3.ZERO:
			continue
		var dye := int((uv as PackedVector2Array)[indices[t]].x * 16.0) if uv else 0
		color = _colour(shown, dye, color, data)
		for k in 3:
			var part := parts[indices[t + k]]
			var pivot := shoulder if part == ARM else hips
			tool.set_normal(normal)
			tool.set_color(color)
			tool.set_uv(Vector2(part, pivot.y))
			tool.set_uv2(Vector2(pivot.z, 0.7 if part == ARM else 0.6 if part else 0.0))
			tool.add_vertex(corners[k])


## As shaders/model.gdshader wants it: without alpha in the team's colour, and skin in the colour that it swaps.
func _colour(shown: MeshInstance3D, dye: int, painted: Color, data: Resource) -> Color:
	var light := (painted.r + painted.g + painted.b) / 3.0
	if data.rig_spirit:
		return Color(PALE * light, 1.0)
	if dye == TEAM:
		return Color(light, light, light, 0.0)
	if dye == 1 and data.rig_folk not in OWN_SKIN:
		return Color(SKIN * clampf(light * 1.05, 0.93, 1.05), 1.0)
	if dye == 0:
		return Color(painted, 1.0)
	return Color(painted * (shown.get_instance_shader_parameter(DYES[dye]) as Color), 1.0)


## The corners of its triangles once most of them are gone.
func _fewer(arrays: Array) -> PackedInt32Array:
	var all: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var wanted := maxf(all.size() / 3.0 * share, FEWEST)
	var plain := []
	plain.resize(Mesh.ARRAY_MAX)
	plain[Mesh.ARRAY_VERTEX] = arrays[Mesh.ARRAY_VERTEX]
	plain[Mesh.ARRAY_NORMAL] = arrays[Mesh.ARRAY_NORMAL]
	plain[Mesh.ARRAY_TEX_UV] = arrays[Mesh.ARRAY_TEX_UV]
	plain[Mesh.ARRAY_INDEX] = all
	var mesh := ImporterMesh.new()
	mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, plain)
	mesh.generate_lods(60.0, 25.0, [])
	var best := all
	for i in mesh.get_surface_lod_count(0):
		var fewer := mesh.get_surface_lod_indices(0, i)
		if fewer.size() / 3.0 >= wanted * 0.8:
			best = fewer
	return best
