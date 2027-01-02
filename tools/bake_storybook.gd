extends SceneTree
## Turns the buildings of the storybook look (art/blender/storybook_castle.py and storybook_village.py) into meshes for shaders/model.gdshader, in the
## place of the ones that are there:
##   godot --headless --path . -s res://tools/bake_storybook.gd [-- names...]
## What is dyed "team" takes the owner's colour, and "stone" and "wood" are tinted by who builds with them.

const Kit := preload("res://tools/model_kit.gd")
const FROM := "res://art/models/storybook/"
## Where the models of each folder go.
const TO: Dictionary[String, String] = {
	"castle": "res://art/models/buildings/", "village": "res://art/models/buildings/", "elves": "res://art/models/buildings/", "vikingr": "res://art/models/buildings/", "dwarves": "res://art/models/buildings/", "boats": "res://art/models/units/", "props": "res://art/models/props/",
	"engines": "res://art/models/units/", "fittings": "res://art/models/buildings/", "beasts": "res://art/models/units/", "mounts": "res://art/models/mounts/", "rooms": "res://art/models/interiors/", "halls": "res://art/models/interiors/",
	"gloom": "res://art/models/buildings/", "gloomprops": "res://art/models/props/", "graves": "res://art/models/nature/",
}
## As DYES in art/blender/storybook_kit.py.
const TEAM := 6
const STONE := 10
const WOOD := 11
## What is measured is the worst that happens anywhere, which hardly shows: simpler ones may come sooner than that says.
const EAGER := 0.25
const HELD: Array[String] = ["crossbow"]
const LEAST := 300


func _initialize() -> void:
	var wanted := OS.get_cmdline_user_args()
	for set_of: String in TO:
		for folder: String in ["", "joined/", "doors/", "house/"]:
			if not DirAccess.dir_exists_absolute(FROM + set_of + "/" + folder):
				continue
			for file in DirAccess.get_files_at(FROM + set_of + "/" + folder):
				var name := folder + file.get_basename()
				if not file.ends_with(".glb") or (wanted and name not in wanted):
					continue
				var mesh := bake("%s%s/%s.glb" % [FROM, set_of, name])
				var error := ResourceSaver.save(mesh, TO[set_of] + name + ".res", ResourceSaver.FLAG_COMPRESS)
				print("%s: %d triangles%s" % [name, mesh.surface_get_array_index_len(0) / 3, "" if error == OK else ", NOT SAVED (%d)" % error])
	# Seen from up close in one's own hands.
	for name: String in HELD:
		if not wanted or name in wanted:
			ResourceSaver.save(bake("%sarms/%s.glb" % [FROM, name]), "res://art/models/hands/%s.res" % name, ResourceSaver.FLAG_COMPRESS)
			print("hands/%s" % name)
	# What is built first, and shown in menus, goes on along x.
	if not wanted or "joined/rampart_3" in wanted:
		var castle := TO["castle"]
		ResourceSaver.save(load(castle + "joined/rampart_3.res").duplicate(), castle + "rampart_1.res", ResourceSaver.FLAG_COMPRESS)
	quit()


static func bake(path: String) -> ArrayMesh:
	var scene := (load(path) as PackedScene).instantiate()
	var visual := scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var found := visual.mesh.surface_get_arrays(0)
	# What moves by itself, four numbers each. See Model.moving() in art/blender/storybook_kit.py.
	var moving: Array = (visual.get_meta("extras", {}) as Dictionary).get("parts", [])
	scene.free()
	var points: PackedVector3Array = found[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = found[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = found[Mesh.ARRAY_COLOR]
	var dyes := PackedVector2Array()
	if found[Mesh.ARRAY_TEX_UV] != null:
		dyes = found[Mesh.ARRAY_TEX_UV]
	var uvs := PackedVector2Array()
	uvs.resize(points.size())
	var uv2s := PackedVector2Array()
	uv2s.resize(points.size())
	for i in points.size():
		var dye := int(dyes[i].x * 16.0) if dyes else 0
		colors[i].a = 0.0 if dye == TEAM else 1.0
		uvs[i] = Vector2(Kit.code(Kit.Surface.STONE if dye == STONE else Kit.Surface.WOOD if dye == WOOD else Kit.Surface.PLAIN, 0), 0)
		if moving:
			var part := int((1.0 - dyes[i].y) * 64.0) * 4
			uvs[i] += Vector2(moving[part], moving[part + 1])
			uv2s[i] = Vector2(moving[part + 2], moving[part + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_INDEX] = found[Mesh.ARRAY_INDEX]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], _simpler(arrays))
	return mesh


## The same with fewer triangles, by how far off it may be, for when it is small on the screen.
static func _simpler(arrays: Array) -> Dictionary:
	var importer := ImporterMesh.new()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	importer.generate_lods(25.0, 60.0, [])
	var found := {}
	for i in importer.get_surface_lod_count(0):
		var indices := importer.get_surface_lod_indices(0, i)
		if indices.size() >= LEAST * 3:
			found[importer.get_surface_lod_size(0, i) * EAGER] = indices
	return found
