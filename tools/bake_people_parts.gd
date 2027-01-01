extends SceneTree
## Bakes the parts art/blender/people_parts.py makes in Blender into art/models/people, beside those of
## tools/build_people.gd and in the same form: one surface, vertex colours as build_people.gd writes them. Run:
##   godot --headless --path . -s res://tools/bake_people_parts.gd -- <folder of .glb files>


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
		var mesh := _baked(scene)
		scene.free()
		var path := "res://art/models/people/%s.res" % file.get_basename()
		assert(ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS) == OK)
		print("people/%s: %d triangles (from Blender)" % [file.get_basename(), mesh.surface_get_array_index_len(0) / 3])
	quit()


## Every mesh under the scene, in its place, as one surface.
func _baked(scene: Node) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for found: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var place := _placed(found)
		for surface in found.mesh.get_surface_count():
			var arrays := found.mesh.surface_get_arrays(surface)
			var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
			for i in colors.size():
				# glTF keeps colours linear; the parts of build_people.gd are written as they look.
				colors[i] = colors[i].linear_to_srgb()
			arrays[Mesh.ARRAY_COLOR] = colors if colors else null
			var single := ArrayMesh.new()
			single.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			tool.append_from(single, 0, place)
	return tool.commit()


func _placed(node: Node3D) -> Transform3D:
	var place := node.transform
	var parent := node.get_parent()
	while parent is Node3D:
		place = (parent as Node3D).transform * place
		parent = parent.get_parent()
	return place
