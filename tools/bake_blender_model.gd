extends SceneTree
## Turns a model exported from Blender (.glb) into the kind of mesh ModelKit makes, for shaders/model.gdshader:
##   godot --headless --path . -s res://tools/bake_blender_model.gd -- res://art/models/units/war_galley.glb res://art/models/units/war_galley.res
##
## What it reads from the glTF, which tools/blender_mcp writes (custom properties in Blender are "extras" there):
## - Each material's colour becomes the vertex colour. A material with skarnhold_team = true becomes a shade of the
##   owner's colour instead (alpha 0), as bright as its grey.
## - A material with skarnhold_surface = "WOOD", "STONE", "THATCH", "SHINGLES", "PLASTER", "CANVAS", "IRON", "LEATHER",
##   "ROPE", "CLOTH", "MAIL", "FUR" or "STEEL" gets that texture, as ModelKit.cover() gives buildings. Wood grain runs along the longest side of
##   each object, so keep beams apart. Iron is metal: steel, bands, nails and chains too.
## - An object with skarnhold_part = "LEG_A", "LEG_B" or "ARM" moves like ModelKit.moving(): about the point
##   skarnhold_pivot_y up and skarnhold_pivot_z along (Godot axes), by skarnhold_swing.
## Everything else stands still. The .blend stays the source; run this again after each export.

const Kit := preload("res://tools/model_kit.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2:
		push_error("give the .glb and the .res to write, after --")
		quit(1)
		return
	var root: Node = (load(args[0]) as PackedScene).instantiate()
	var mesh := bake(root)
	root.free()
	var error := ResourceSaver.save(mesh, args[1], ResourceSaver.FLAG_COMPRESS)
	print("%s: %d triangles%s" % [args[1], mesh.surface_get_array_len(0) / 3, "" if error == OK else ", NOT SAVED (%d)" % error])
	quit(0 if error == OK else 1)


static func bake(root: Node) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var instance := node as MeshInstance3D
		var frame := _global(instance)
		var extras: Dictionary = instance.get_meta("extras", {})
		var part: int = Kit.Part.get(str(extras.get("skarnhold_part", "STILL")), Kit.Part.STILL)
		var uv := Vector2(part, float(extras.get("skarnhold_pivot_y", 0.0)))
		var uv2 := Vector2(float(extras.get("skarnhold_pivot_z", 0.0)), float(extras.get("skarnhold_swing", 0.0)))
		var grain := _grain(instance.mesh, frame)
		for s in instance.mesh.get_surface_count():
			var material := instance.get_active_material(s)
			var color := _color(material)
			var surface := _surface(material)
			var coded := uv + Vector2(Kit.code(surface, grain), 0) if surface else uv
			var arrays := instance.mesh.surface_get_arrays(s)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var turned: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(points.size()))
			for i in indices:
				vertices.append(frame * points[i])
				normals.append((frame.basis * turned[i]).normalized())
				colors.append(color)
				uvs.append(coded)
				uv2s.append(uv2)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Which [enum ModelKit.Surface] the material asks for; PLAIN when it doesn't.
static func _surface(material: Material) -> int:
	if material == null:
		return Kit.Surface.PLAIN
	var name := str((material.get_meta("extras", {}) as Dictionary).get("skarnhold_surface", "PLAIN"))
	return Kit.Surface.get(name, Kit.Surface.PLAIN)


## Which way the object is longest, in the model's axes: 0 to 2, as ModelKit gives each shape.
static func _grain(mesh: Mesh, frame: Transform3D) -> int:
	var box := frame * mesh.get_aabb()
	var size := box.size
	return 0 if size.x >= size.y and size.x >= size.z else (1 if size.y >= size.z else 2)


static func _color(material: Material) -> Color:
	if not material is BaseMaterial3D:
		return Color.MAGENTA
	var albedo := (material as BaseMaterial3D).albedo_color
	if (material.get_meta("extras", {}) as Dictionary).get("skarnhold_team", false):
		return Kit.team(albedo.v)
	return Color(albedo, 1.0)


static func _global(node: Node3D) -> Transform3D:
	var frame := node.transform
	var parent := node.get_parent()
	while parent is Node3D:
		frame = (parent as Node3D).transform * frame
		parent = parent.get_parent()
	return frame
