class_name Outfits
extends RefCounted
## Armour that people with bones wear, by the id of its [GearData]: art/people/outfits/<id>.res, made by
## art/blender/outfits.py and tools/bake_outfit.gd on the bones of the Universal Animation Library's mannequin, so that
## it bends with the body. Drawn with the owner's material for ModelKit models, as what they carry is.

const FOLDER := "res://art/people/outfits/%s.res"
## The node an outfit is put on the skeleton as, so that it can be found again to change it.
const WORN := &"Outfit"

static var _meshes: Dictionary[StringName, Mesh] = {}


## Whether there is an outfit for that piece of armour.
static func has(id: StringName) -> bool:
	return _mesh(id) != null


## Puts the outfit for [param id] on [param skeleton] instead of whatever it wore, or takes it off for "" or a piece that
## has none. Returns what was put on, or null.
static func dress(skeleton: Skeleton3D, id: StringName, material: Material) -> MeshInstance3D:
	var old := skeleton.get_node_or_null(NodePath(WORN))
	if old:
		skeleton.remove_child(old)
		old.queue_free()
	var mesh := _mesh(id) if id else null
	if mesh == null:
		return null
	var worn := MeshInstance3D.new()
	worn.name = WORN
	worn.mesh = mesh
	worn.material_override = material
	skeleton.add_child(worn)
	worn.skeleton = NodePath("..")
	worn.skin = mesh.get_meta(&"skin", null)
	return worn


static func _mesh(id: StringName) -> Mesh:
	if not _meshes.has(id):
		_meshes[id] = load(FOLDER % id) as Mesh if ResourceLoader.exists(FOLDER % id) else null
	return _meshes[id]
