extends "res://tools/bake_riders.gd"
## How everybody lies once they have fallen: as [RiggedSquad] dresses them, at the end of the animation, in one piece. They
## lie on battlefields for a long time, and there are many of them; see [Remains].
##     godot --headless --path . -s res://tools/bake_fallen.gd [-- ids...]
## It writes art/models/fallen/<id>.res.

const LIES := "res://art/models/fallen/%s.res"
const DEATH := &"Death01"
const DETAIL := 0.24


func _bake() -> void:
	await process_frame
	share = DETAIL
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(LIES.get_base_dir()))
	var wanted := OS.get_cmdline_user_args()
	for file in DirAccess.get_files_at("res://data/units"):
		var id := file.get_basename()
		if wanted and id not in wanted:
			continue
		var data: Resource = load("res://data/units/" + file)
		if LOOKS.has(id):
			data = data.duplicate()
			data.rig = load("res://data/units/soldier.tres").rig
			for key: String in LOOKS[id]:
				data.set(key, LOOKS[id][key])
		if data.rig == null or data.rig_spirit:
			continue # Spirits leave nothing.
		var mesh := _figure(data, id)
		var arrays := mesh.surface_get_arrays(0)
		arrays[Mesh.ARRAY_TEX_UV] = null # Nothing of them moves.
		arrays[Mesh.ARRAY_TEX_UV2] = null
		var still := ArrayMesh.new()
		still.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		assert(ResourceSaver.save(still, LIES % id, ResourceSaver.FLAG_COMPRESS) == OK)
		print("%s: %d triangles, %s" % [id, arrays[Mesh.ARRAY_VERTEX].size() / 3, still.get_aabb()])
	quit()


func _pose(skeleton: Skeleton3D) -> void:
	var body := skeleton.get_parent()
	while body.find_children("*", "AnimationPlayer", true, false).is_empty():
		body = body.get_parent()
	var player := body.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	player.play(DEATH)
	player.seek(player.get_animation(DEATH).length - 0.02, true)
	player.pause()
	skeleton.force_update_all_bone_transforms()
