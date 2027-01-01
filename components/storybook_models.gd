class_name StorybookModels
## The models of the storybook look, made by art/blender/storybook.py, storybook_people.py and storybook_folk.py. See
## shaders/storybook.gdshader and shaders/person.gdshader.

const FILES := "res://art/models/storybook/%s.glb"

static var _meshes: Dictionary[String, Mesh] = {}
static var _skins: Dictionary[String, Skin] = {}


static func exists(model: String) -> bool:
	return ResourceLoader.exists(FILES % model)


static func mesh(model: String) -> Mesh:
	if not _meshes.has(model):
		_load(model)
	return _meshes[model]


## Which bones move it, for those on the mannequin's skeleton; null for the rest.
static func skin(model: String) -> Skin:
	if not _skins.has(model):
		_load(model)
	return _skins[model]


static func _load(model: String) -> void:
	var scene := (load(FILES % model) as PackedScene).instantiate()
	var visual := scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	_meshes[model] = visual.mesh
	_skins[model] = visual.skin
	scene.free()
