class_name StorybookModels
## The models of the storybook look, made by art/blender/storybook.py and storybook_people.py. See shaders/storybook.gdshader.

const FILES := "res://art/models/storybook/%s.glb"

static var _meshes: Dictionary[String, Mesh] = {}


static func mesh(model: String) -> Mesh:
	if not _meshes.has(model):
		var scene := (load(FILES % model) as PackedScene).instantiate()
		_meshes[model] = (scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		scene.free()
	return _meshes[model]
