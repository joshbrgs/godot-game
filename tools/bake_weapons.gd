extends SceneTree
## Bakes the weapons art/blender/weapons.py makes in Blender into art/models/weapons, for shaders/model.gdshader, the
## way tools/bake_blender_model.gd bakes other models. tools/build_models.gd then puts each in a hand for
## art/models/hands, and no longer makes these itself (FROM_BLENDER there). Run:
##   godot --headless --path . -s res://tools/bake_weapons.gd -- <folder of .glb files>

const Baker := preload("res://tools/bake_blender_model.gd")


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var folder: String = args[0] if args else ProjectSettings.globalize_path("res://art/blender/out")
	for file in DirAccess.get_files_at(folder):
		if file.get_extension() != "glb":
			continue
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		assert(document.append_from_file(folder.path_join(file), state) == OK, file)
		var scene := document.generate_scene(state)
		var mesh := Baker.bake(scene)
		scene.free()
		var path := "res://art/models/weapons/%s.res" % file.get_basename()
		assert(ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS) == OK)
		print("weapons/%s: %d triangles (from Blender)" % [file.get_basename(), mesh.surface_get_array_len(0) / 3])
	quit()
