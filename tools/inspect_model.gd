extends SceneTree
## Loads an imported model the way the game would and prints what Godot sees, as one line of JSON after INSPECT:.
## Used by the Blender MCP server (tools/blender_mcp) after an export:
##   godot --headless --path . -s res://tools/inspect_model.gd -- res://art/models/units/ram.glb


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		_report({"ok": false, "error": "give a res:// path after --"})
		return
	var path := args[0]
	if not ResourceLoader.exists(path):
		_report({"ok": false, "error": "%s does not exist or isn't imported" % path})
		return
	var resource := load(path)
	var root: Node = null
	if resource is PackedScene:
		root = (resource as PackedScene).instantiate()
	elif resource is Mesh:
		var holder := MeshInstance3D.new()
		holder.mesh = resource
		root = holder
	else:
		_report({"ok": false, "error": "%s is a %s, not a scene or mesh" % [path, resource.get_class()]})
		return
	var meshes: Array[Dictionary] = []
	var bones: Array[String] = []
	var animations: Array[String] = []
	var bounds := AABB()
	var first := true
	var triangles := 0
	for node: Node in _all(root):
		if node is MeshInstance3D and (node as MeshInstance3D).mesh:
			var instance := node as MeshInstance3D
			var count := _triangles(instance.mesh)
			triangles += count
			var box := _global(instance) * instance.mesh.get_aabb()
			bounds = box if first else bounds.merge(box)
			first = false
			var materials: Array[String] = []
			for s in instance.mesh.get_surface_count():
				var material := instance.mesh.surface_get_material(s)
				materials.append(material.resource_name if material else "")
			meshes.append({"node": str(root.get_path_to(node)), "triangles": count, "materials": materials,
					"skinned": instance.skin != null or not instance.skeleton.is_empty()})
		elif node is Skeleton3D:
			var skeleton := node as Skeleton3D
			for b in skeleton.get_bone_count():
				bones.append(skeleton.get_bone_name(b))
		elif node is AnimationPlayer:
			for animation: StringName in (node as AnimationPlayer).get_animation_list():
				animations.append(str(animation))
	_report({
		"ok": true, "path": path, "root_type": root.get_class(), "triangles": triangles, "meshes": meshes,
		"aabb_position": _list(bounds.position), "aabb_size": _list(bounds.size), "bones": bones, "animations": animations,
	})
	root.free()


func _all(node: Node) -> Array[Node]:
	var found: Array[Node] = [node]
	for child in node.get_children():
		found.append_array(_all(child))
	return found


func _global(node: Node3D) -> Transform3D:
	var frame := node.transform
	var parent := node.get_parent()
	while parent is Node3D:
		frame = (parent as Node3D).transform * frame
		parent = parent.get_parent()
	return frame


func _triangles(mesh: Mesh) -> int:
	var total := 0
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var indices: Variant = arrays[Mesh.ARRAY_INDEX]
		total += (indices as PackedInt32Array).size() / 3 if indices != null else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return total


func _list(v: Vector3) -> Array[float]:
	return [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]


func _report(data: Dictionary) -> void:
	print("INSPECT:" + JSON.stringify(data))
	quit()
