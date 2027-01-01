extends SceneTree
## Writes the parts tools/build_people.gd makes as plain JSON (points, normals, colours as they look, triangles), for
## art/blender/smooth_parts.py to round off in Blender. tools/bake_people_parts.gd then brings them back:
##   godot --headless --path . -s res://tools/build_people.gd
##   godot --headless --path . -s res://tools/export_people_parts.gd -- <folder>
##   blender -b -P art/blender/smooth_parts.py -- <folder> <folder for the .glb files>
##   godot --headless --path . -s res://tools/bake_people_parts.gd -- <folder for the .glb files>

## Made in Blender already (art/blender/people_parts.py), or cloth that is smooth as it is.
const SKIPPED: Array[String] = ["wolf_head", "troll_brow", "cape"]


func _init() -> void:
	var folder: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(folder)
	for file in DirAccess.get_files_at("res://art/models/people"):
		var id := file.get_basename()
		if file.get_extension() != "res" or id in SKIPPED:
			continue
		var arrays := (load("res://art/models/people/" + file) as Mesh).surface_get_arrays(0)
		var points: Array = []
		for p: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			points.append([p.x, p.y, p.z])
		var colors: Array = []
		for c: Color in arrays[Mesh.ARRAY_COLOR]:
			colors.append([c.r, c.g, c.b, c.a])
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(points.size()))
		var out := FileAccess.open(folder.path_join(id + ".json"), FileAccess.WRITE)
		out.store_string(JSON.stringify({"points": points, "colors": colors, "triangles": Array(indices)}))
	OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "-s",
			"res://tools/export_head.gd", "--", folder.path_join("head.json")])
	quit()
