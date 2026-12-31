extends SceneTree
## Bakes the shields and helmets art/blender/gear.py makes in Blender into art/models/weapons/<name>.res, for
## shaders/model.gdshader, weathered as outfits are: where on its texture each point is comes from Blender in metres
## (ModelKit.PINNED), and how dirty and how rubbed each point is in what is left of UV2, both through
## tools/bake_outfit.gd. They stand still on their bone, so they have no weights. Run:
##   godot --headless --path . -s res://tools/bake_gear.gd -- <folder of the .glb files> [names...]

const BakeOutfit := preload("res://tools/bake_outfit.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("give the folder of the .glb files, after --")
		quit(1)
		return
	var folder: String = args[0]
	var names: Array = args.slice(1)
	if names.is_empty():
		for file in DirAccess.get_files_at(folder):
			if file.get_extension() == "glb":
				names.append(file.get_basename())
	var failed := 0
	for name: String in names:
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		if document.append_from_file(folder.path_join(name + ".glb"), state) != OK:
			push_error("cannot read %s.glb" % name)
			failed += 1
			continue
		var scene := document.generate_scene(state)
		var mesh := bake(scene)
		scene.free()
		var path := "res://art/models/weapons/%s.res" % name
		var error := ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
		print("weapons/%s: %d triangles%s" % [name, mesh.surface_get_array_index_len(0) / 3, "" if error == OK else ", NOT SAVED"])
		failed += int(error != OK)
	quit(failed)


## Everything in one surface, where it stands in the scene.
static func bake(root: Node) -> ArrayMesh:
	var into := {}
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var instance := node as MeshInstance3D
		var frame := instance.global_transform if instance.is_inside_tree() else _global(instance)
		for s in instance.mesh.get_surface_count():
			var arrays := instance.mesh.surface_get_arrays(s)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			for i in points.size():
				points[i] = frame * points[i]
				normals[i] = frame.basis * normals[i]
			arrays[Mesh.ARRAY_VERTEX] = points
			arrays[Mesh.ARRAY_NORMAL] = normals
			arrays[Mesh.ARRAY_BONES] = PackedInt32Array()
			arrays[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array()
			BakeOutfit._add(into, arrays, instance.get_active_material(s))
	into.erase(Mesh.ARRAY_BONES)
	into.erase(Mesh.ARRAY_WEIGHTS)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	for key: int in into:
		arrays[key] = into[key]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _global(node: Node3D) -> Transform3D:
	var frame := node.transform
	var parent := node.get_parent()
	while parent is Node3D:
		frame = (parent as Node3D).transform * frame
		parent = parent.get_parent()
	return frame
