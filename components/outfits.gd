class_name Outfits
extends RefCounted
## What people with bones wear, by name: the id of a piece of armour ([GearData]), or what a kind of them wears
## without ([member UnitData.rig_outfit]). Each is art/people/outfits/<name>.res, made by art/blender/outfits.py and
## tools/bake_outfit.gd on the bones of the Universal Animation Library's mannequin, so that it bends with the body.
## A people may have their own cut of one, <name>_<style>.res ([member UnitData.rig_style]).
##
## Drawn with the owner's material for ModelKit models, as what they carry is; the second surface, where there is one,
## is what is dyed, in the colour of their clothes.

const FOLDER := "res://art/people/outfits/%s.res"
## The node an outfit is put on the skeleton as, so that it can be found again to change it.
const WORN := &"Outfit"
## Metres up that only outfits with a hood reach, on the mannequin at rest: its brow is at 1.7 and its crown at 1.83.
const HOODED := 1.72

static var _meshes: Dictionary[StringName, Mesh] = {}
## The owner's material in the colour of some clothes, by both.
static var _dyed: Dictionary[String, Material] = {}


## Whether there is an outfit by that name, in anyone's cut.
static func has(id: StringName) -> bool:
	return id != &"" and _mesh(id) != null


## Whether that outfit covers the head, as a coif does, so that hair would show through it.
static func covers_head(id: StringName, style: StringName) -> bool:
	var mesh := mesh_for(id, style)
	return mesh != null and mesh.get_aabb().end.y > HOODED


## The outfit [param id] in the cut of [param style], or else the plain one; null if there is neither.
static func mesh_for(id: StringName, style: StringName) -> Mesh:
	if not has(id):
		return null
	if style:
		var own := _mesh(StringName("%s_%s" % [id, style]))
		if own:
			return own
	return _mesh(id)


## Puts the outfit on [param skeleton] instead of whatever it wore, or takes it off for one there is none of. Returns
## what was put on, or null.
static func dress(skeleton: Skeleton3D, id: StringName, style: StringName, material: Material, clothes: Color) -> MeshInstance3D:
	var old := skeleton.get_node_or_null(NodePath(WORN))
	if old:
		skeleton.remove_child(old)
		old.queue_free()
	var mesh := mesh_for(id, style)
	if mesh == null:
		return null
	var worn := MeshInstance3D.new()
	worn.name = WORN
	worn.mesh = mesh
	worn.set_surface_override_material(0, material)
	if mesh.get_surface_count() > 1:
		worn.set_surface_override_material(1, _dyed_like(material, clothes))
	skeleton.add_child(worn)
	worn.skeleton = NodePath("..")
	worn.skin = mesh.get_meta(&"skin", null)
	return worn


static func _dyed_like(material: Material, clothes: Color) -> Material:
	var key := "%d %s" % [material.get_instance_id(), clothes.to_html()]
	if not _dyed.has(key):
		var dyed := material.duplicate() as Material
		if dyed is ShaderMaterial:
			(dyed as ShaderMaterial).set_shader_parameter(&"tint", clothes)
		_dyed[key] = dyed
	return _dyed[key]


static func _mesh(id: StringName) -> Mesh:
	if not _meshes.has(id):
		_meshes[id] = load(FOLDER % id) as Mesh if ResourceLoader.exists(FOLDER % id) else null
	return _meshes[id]
