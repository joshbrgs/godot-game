extends SceneTree
## Turns outfits made by art/blender/outfits.py (.glb, on the mannequin's bones) into meshes for shaders/model.gdshader
## that bend with the body: each art/people/outfits/<name>.glb becomes <name>.res beside it.
##   godot --headless --path . -s res://tools/bake_outfit.gd [-- names...]
##
## As tools/bake_blender_model.gd, each material's colour becomes the vertex colour (a shade of the owner's with
## skarnhold_team), and skarnhold_surface its texture. Where on that texture each point is comes along with the point
## (ModelKit.PINNED): worked out as it moves, the cloth would slide through its own weave. It is the outfit's UV in
## metres, unrolled round each piece in Blender, or else worked out here flat on each face as for still models. How
## weathered each point is (art/blender/outfits.py weather()) comes too, packed into what is left of UV2. The bones and weights stay, and the skin that binds them to the mannequin's bones is kept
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


## One surface for the outfit, and a second for what is dyed (skarnhold_dyed) if anything is, with its skin as
## metadata.
static func bake(root: Node) -> ArrayMesh:
	var surfaces: Array[Dictionary] = [{}, {}]
	var skin: Skin = null
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var instance := node as MeshInstance3D
		if instance.skin == null:
			continue
		if skin == null:
			skin = instance.skin
		for s in instance.mesh.get_surface_count():
			var material := instance.get_active_material(s)
			var dyed: bool = material != null and (material.get_meta("extras", {}) as Dictionary).get("skarnhold_dyed", false)
			_add(surfaces[int(dyed)], instance.mesh.surface_get_arrays(s), material)
	var mesh := ArrayMesh.new()
	for each in surfaces:
		if each.is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		for key: int in each:
			arrays[key] = each[key]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.set_meta(&"skin", skin.duplicate() if skin else null)
	return mesh


static func _add(to: Dictionary, arrays: Array, material: Material) -> void:
	if to.is_empty():
		to[Mesh.ARRAY_VERTEX] = PackedVector3Array()
		to[Mesh.ARRAY_NORMAL] = PackedVector3Array()
		to[Mesh.ARRAY_COLOR] = PackedColorArray()
		to[Mesh.ARRAY_TEX_UV] = PackedVector2Array()
		to[Mesh.ARRAY_TEX_UV2] = PackedVector2Array()
		to[Mesh.ARRAY_BONES] = PackedInt32Array()
		to[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array()
		to[Mesh.ARRAY_INDEX] = PackedInt32Array()
	var color := _color(material)
	var surface := _surface(material)
	var code := float(Kit.code(surface, Kit.PINNED)) if surface else 0.0
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var turned: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	# Unrolled in Blender, in metres: round the piece, and up it (downwards here, as down the picture).
	var unrolled: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	# How weathered each point is, from Blender too: (grime, wear), each 0 to 1.
	var weathered: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2] if arrays[Mesh.ARRAY_TEX_UV2] != null else PackedVector2Array()
	var start: int = to[Mesh.ARRAY_VERTEX].size()
	for i in points.size():
		var point := points[i]
		var normal := turned[i].normalized()
		var spot := unrolled[i] if i < unrolled.size() else Vector2.ZERO
		if spot == Vector2.ZERO:
			# Flat on the face, as the shader does for still models, for what was not unrolled.
			var along := Vector3.RIGHT if absf(normal.y) > 0.95 else Vector3.UP.cross(normal).normalized()
			spot = Vector2(point.dot(along), point.dot(along.cross(normal)))
		to[Mesh.ARRAY_VERTEX].append(point)
		to[Mesh.ARRAY_NORMAL].append(normal)
		to[Mesh.ARRAY_COLOR].append(color)
		to[Mesh.ARRAY_TEX_UV].append(Vector2(code, spot.x))
		# glTF counts the second coordinate from the other end.
		var weather := Vector2(weathered[i].x, 1.0 - weathered[i].y) if i < weathered.size() else Vector2.ZERO
		to[Mesh.ARRAY_TEX_UV2].append(Vector2(spot.y, pack_weather(weather.x, weather.y)))
	to[Mesh.ARRAY_BONES].append_array(arrays[Mesh.ARRAY_BONES])
	to[Mesh.ARRAY_WEIGHTS].append_array(arrays[Mesh.ARRAY_WEIGHTS])
	var own: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(points.size()))
	for i in own:
		to[Mesh.ARRAY_INDEX].append(start + i)


## Grime in whole steps of 1/255 and wear after the point, as model.gdshader reads them back.
static func pack_weather(grime: float, wear: float) -> float:
	return roundf(clampf(grime, 0.0, 1.0) * 255.0) + clampf(wear, 0.0, 0.999)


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
