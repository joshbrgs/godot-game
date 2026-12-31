extends SceneTree
## Makes models scanned from photographs light enough to strew about: a hundred thousand triangles become a thousand or
## two, and the pictures keep the detail. They are from Poly Haven (CC0). Download the glTF of each in [constant SCANS]
## at 1k (polyhaven.com/a/<name>) into a folder of its own name, as m.gltf with what belongs to it, then run
##   godot --headless --path . -s res://tools/build_scans.gd -- <folder of those folders>
## and let Godot import the pictures again before a second run, which puts them on.

## What it becomes in art/models/woods, how many metres it is across, how many triangles it may have, and how much of
## its height is in the ground.
const SCANS: Dictionary[String, Array] = {"boulder_01": ["rock", 1.25, 1400, 0.27]}
const PICTURES := "res://art/textures/scans"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(PICTURES)
	for scan in SCANS:
		_build(OS.get_cmdline_user_args()[0].path_join(scan), scan, SCANS[scan])
	quit()


func _build(folder: String, scan: String, wanted: Array) -> void:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	assert(document.append_from_file(folder.path_join("m.gltf"), state) == OK)
	var mesh := state.meshes[0].mesh
	mesh.generate_lods(25.0, 60.0, [])
	var arrays := mesh.get_surface_arrays(0)
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in mesh.get_surface_lod_count(0):
		if indices.size() / 3 > wanted[2]:
			indices = mesh.get_surface_lod_indices(0, i)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bounds := AABB(points[indices[0]], Vector3.ZERO)
	for index in indices:
		bounds = bounds.expand(points[index])
	var size: float = wanted[1] / maxf(bounds.size.x, bounds.size.z)
	var foot := bounds.get_center()
	foot.y = bounds.position.y + bounds.size.y * wanted[3]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in indices:
		tool.set_uv(arrays[Mesh.ARRAY_TEX_UV][index])
		tool.set_normal(arrays[Mesh.ARRAY_NORMAL][index])
		tool.add_vertex((points[index] - foot) * size)
	tool.index()
	tool.generate_tangents()
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/scan.gdshader")
	for picture: Array in [["diff", &"colours"], ["nor_gl", &"bumps"]]:
		var path := "%s/%s_%s.jpg" % [PICTURES, scan, picture[0]]
		if not FileAccess.file_exists(path):
			DirAccess.copy_absolute(folder.path_join("textures/%s_%s_1k.jpg" % [scan, picture[0]]), ProjectSettings.globalize_path(path))
		if ResourceLoader.exists(path):
			material.set_shader_parameter(picture[1], load(path))
	var made := tool.commit()
	made.surface_set_material(0, material)
	assert(ResourceSaver.save(made, "res://art/models/woods/%s.res" % wanted[0], ResourceSaver.FLAG_COMPRESS) == OK)
	print("%s: %d triangles, %s" % [wanted[0], indices.size() / 3, made.get_aabb()])
