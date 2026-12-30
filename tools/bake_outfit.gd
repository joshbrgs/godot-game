extends SceneTree
## Turns outfits made by art/blender/outfits.py (.glb, on the mannequin's bones) into meshes for shaders/model.gdshader
## that bend with the body: each art/people/outfits/<name>.glb becomes <name>.res beside it.
##   godot --headless --path . -s res://tools/bake_outfit.gd [-- names...]
##
## As tools/bake_blender_model.gd, each material's colour becomes the vertex colour (a shade of the owner's with
## skarnhold_team), and skarnhold_surface its texture. Where on that texture each point is gets worked out here, with
## the body at rest, and goes along with the point (ModelKit.PINNED): worked out as it moves, the cloth would slide
## through its own weave. The bones and weights stay, and the skin that binds them to the mannequin's bones is kept
## with the mesh, as its "skin" metadata. See [Outfits].

const Kit := preload("res://tools/model_kit.gd")
const FOLDER := "res://art/people/outfits/"


func _initialize() -> void:
	var names := Array(OS.get_cmdline_user_args())
	if names.is_empty():
		for file in DirAccess.get_files_at(FOLDER):
			if file.get_extension() == "glb":
				names.append(file.get_basename())
	var failed := 0
	for name: String in names:
		var root: Node = (load(FOLDER + name + ".glb") as PackedScene).instantiate()
		var mesh := bake(root)
		root.free()
		var error := ResourceSaver.save(mesh, FOLDER + name + ".res", ResourceSaver.FLAG_COMPRESS)
		var triangles := 0
		for s in mesh.get_surface_count():
			triangles += mesh.surface_get_array_index_len(s) / 3
		print("%s: %d triangles%s" % [name, triangles, "" if error == OK else ", NOT SAVED (%d)" % error])
		failed += int(error != OK)
	quit(failed)


## One surface for all the outfit's parts, with its skin as metadata.
static func bake(root: Node) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var indices := PackedInt32Array()
	var skin: Skin = null
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var instance := node as MeshInstance3D
		if instance.skin == null:
			continue
		if skin == null:
			skin = instance.skin
		for s in instance.mesh.get_surface_count():
			var material := instance.get_active_material(s)
			var color := _color(material)
			var code := float(Kit.code(_surface(material), Kit.PINNED)) if _surface(material) else 0.0
			var arrays := instance.mesh.surface_get_arrays(s)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var turned: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var start := vertices.size()
			for i in points.size():
				var point := points[i]
				var normal := turned[i].normalized()
				# As the shader faces its pictures, see there.
				var along := Vector3.RIGHT if absf(normal.y) > 0.95 else Vector3.UP.cross(normal).normalized()
				vertices.append(point)
				normals.append(normal)
				colors.append(color)
				uvs.append(Vector2(code, point.dot(along)))
				uv2s.append(Vector2(point.dot(along.cross(normal)), 0.0))
			bones.append_array(arrays[Mesh.ARRAY_BONES])
			weights.append_array(arrays[Mesh.ARRAY_WEIGHTS])
			var own: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(points.size()))
			for i in own:
				indices.append(start + i)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.set_meta(&"skin", skin.duplicate() if skin else null)
	return mesh


static func _surface(material: Material) -> int:
	if material == null:
		return Kit.Surface.PLAIN
	var name := str((material.get_meta("extras", {}) as Dictionary).get("skarnhold_surface", "PLAIN"))
	return Kit.Surface.get(name, Kit.Surface.PLAIN)


static func _color(material: Material) -> Color:
	if not material is BaseMaterial3D:
		return Color.MAGENTA
	var albedo := (material as BaseMaterial3D).albedo_color
	if (material.get_meta("extras", {}) as Dictionary).get("skarnhold_team", false):
		return Kit.team(albedo.v)
	return Color(albedo, 1.0)
