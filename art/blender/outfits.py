# Armour that the people with bones wear up close, one outfit for each piece of armour in data/gear. Run headless:
#   blender -b --python art/blender/outfits.py -- <folder of the project>
# It writes art/people/outfits/<gear id>.glb: the mannequin's skeleton and the outfit, weighted to it like the body, so
# that it bends as they walk and fight. tools/bake_outfit.gd then makes the mesh that the game draws.
#
# Each outfit is made from the mannequin itself: the parts it covers are copied, pushed out from the body, and given a
# thickness, so the weights come along. The mannequin stands in a T-pose, facing -y, arms along x, 1.83 m tall:
# shoulders at z 1.44, elbows at x 0.47, wrists at x 0.74, waist at z 0.93, knees at z 0.53.
import math
import os
import sys

import bmesh
import bpy

MANNEQUIN = "art/people/animations/ual/UAL1_Standard.glb"
OUT = "art/people/outfits"

PALETTE = {
	# name: (hex, surface for shaders/model.gdshader, team colour)
	"linen": ("c9b48c", "CLOTH", False),
	"quilt": ("a8875a", "CLOTH", False),
	"leather": ("5b3b23", "LEATHER", False),
	"mail": ("8a8e94", "MAIL", False),
	"plate": ("aeb2b8", "IRON", False),
	"dark_plate": ("6a6e75", "IRON", False),
	"brass": ("b08a3e", "IRON", False),
	"team": ("e6e6e6", "CLOTH", True),
}


def material(name):
	found = bpy.data.materials.get(name)
	if found:
		return found
	hex_colour, surface, team = PALETTE[name]
	m = bpy.data.materials.new(name)
	rgb = [int(hex_colour[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
	srgb = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in rgb]
	m.diffuse_color = (*srgb, 1.0)
	m.use_nodes = True
	m.node_tree.nodes.get("Principled BSDF").inputs["Base Color"].default_value = (*srgb, 1.0)
	m["skarnhold_surface"] = surface
	if team:
		m["skarnhold_team"] = True
	return m


# Where things are, in the T-pose.
def torso(top=1.5, bottom=0.93):
	return lambda co: abs(co.x) <= 0.2 and bottom <= co.z <= top


def sleeves(to=0.47, inner=0.16):
	return lambda co: co.z > 1.3 and inner < abs(co.x) <= to


def thighs(to=0.62, top=0.97):
	return lambda co: abs(co.x) < 0.22 and to <= co.z <= top


def calves(top=0.5, bottom=0.12):
	return lambda co: abs(co.x) < 0.22 and bottom <= co.z <= top


def hood(face_open=True):
	# Head and neck, with the face left open.
	def covers(co):
		if co.z < 1.47 or abs(co.x) > 0.16:
			return False
		return not (face_open and co.y < -0.05 and 1.55 < co.z < 1.72 and abs(co.x) < 0.075)
	return covers


def either(*regions):
	return lambda co: any(region(co) for region in regions)


# Metres between the points that the body is remade from, and how many faces it keeps.
VOXEL = 0.012
FACES = 1700


def _apply(obj, kind, **settings):
	bpy.context.view_layer.objects.active = obj
	modifier = obj.modifiers.new(kind.lower(), kind)
	for key, value in settings.items():
		setattr(modifier, key, value)
	bpy.ops.object.modifier_apply(modifier=modifier.name)


def _only(obj):
	for each in bpy.context.selected_objects:
		each.select_set(False)
	obj.select_set(True)
	bpy.context.view_layer.objects.active = obj


def _weigh(obj, body):
	"""Weights from the nearest part of the body, at most four bones for each point, as Godot wants."""
	_only(obj)
	obj.vertex_groups.clear()
	for group in body.vertex_groups:
		obj.vertex_groups.new(name=group.name)
	transfer = obj.modifiers.new("weights", "DATA_TRANSFER")
	transfer.object = body
	transfer.use_vert_data = True
	transfer.data_types_verts = {"VGROUP_WEIGHTS"}
	transfer.vert_mapping = "POLYINTERP_NEAREST"
	transfer.layers_vgroup_select_src = "ALL"
	transfer.layers_vgroup_select_dst = "NAME"
	bpy.ops.object.modifier_apply(modifier=transfer.name)
	bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
	bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)


def fuse(body):
	"""The mannequin as one smooth closed surface, without the gaps between its parts, for outfits to be cut from."""
	whole = body.copy()
	whole.data = body.data.copy()
	whole.modifiers.clear()
	whole.parent = None
	whole.matrix_world = body.matrix_world
	bpy.context.collection.objects.link(whole)
	_only(whole)
	_apply(whole, "REMESH", mode="VOXEL", voxel_size=VOXEL, use_smooth_shade=True)
	_apply(whole, "SMOOTH", factor=0.5, iterations=3)
	_apply(whole, "DECIMATE", ratio=min(1.0, FACES / len(whole.data.polygons)))
	_weigh(whole, body)
	return whole


def piece(base, covers, offset, thickness, colour, ridges=0.0, flare=0.0):
	"""The faces of the fused body whose middle covers(rest position) holds, pushed out by offset metres along the
	normals and given a thickness. ridges are quilted channels, as deep as that, running down; flare widens it below the
	waist. The weights come along."""
	copy = base.copy()
	copy.data = base.data.copy()
	bpy.context.collection.objects.link(copy)
	mesh = bmesh.new()
	mesh.from_mesh(copy.data)
	mesh.normal_update()
	gone = [f for f in mesh.faces if not covers(f.calc_center_median())]
	bmesh.ops.delete(mesh, geom=gone, context="FACES")
	loose = [v for v in mesh.verts if not v.link_faces]
	bmesh.ops.delete(mesh, geom=loose, context="VERTS")
	# Straight hems: the points along the cut move towards the middle of their neighbours along it, a few times.
	rim = [v for v in mesh.verts if v.is_boundary]
	for i in range(10):
		moved = {}
		for v in rim:
			along = [e.other_vert(v) for e in v.link_edges if e.is_boundary]
			if len(along) == 2:
				moved[v] = v.co * 0.4 + (along[0].co + along[1].co) * 0.3
		for v, co in moved.items():
			v.co = co
	mesh.normal_update()
	for v in mesh.verts:
		v.co += v.normal * (offset + ridges * abs(math.sin(v.co.z * 55.0)))
		if flare and v.co.z < 0.95:
			out = v.co.copy()
			out.z = 0.0
			if out.length > 0.0001:
				v.co += out.normalized() * (0.95 - v.co.z) * flare
	mesh.to_mesh(copy.data)
	mesh.free()
	copy.data.materials.clear()
	copy.data.materials.append(material(colour))
	for poly in copy.data.polygons:
		poly.material_index = 0
	_only(copy)
	_apply(copy, "SOLIDIFY", thickness=thickness, offset=1.0, use_rim=True)
	return copy


OUTFITS = {
	# Quilted cloth to the knees, with a standing collar and a belt.
	"padded": lambda body: [
		piece(body, either(torso(1.56), sleeves(0.72), thighs(0.6)), 0.014, 0.01, "quilt", ridges=0.006, flare=0.1),
		piece(body, torso(1.1, 1.02), 0.03, 0.014, "leather"),
	],
	# A hauberk of mail with sleeves to the elbows and a split skirt, a coif, and a belt.
	"mail": lambda body: [
		piece(body, either(torso(1.56), sleeves(0.5), thighs(0.6)), 0.016, 0.008, "mail", flare=0.12),
		piece(body, hood(), 0.018, 0.008, "mail"),
		piece(body, torso(1.1, 1.02), 0.032, 0.014, "leather"),
	],
	# Plate over mail: breastplate, shoulders, arms and legs.
	"plate": lambda body: [
		piece(body, either(torso(1.56), sleeves(0.5), thighs(0.62)), 0.016, 0.008, "mail", flare=0.1),
		piece(body, hood(), 0.018, 0.008, "mail"),
		piece(body, torso(1.46, 1.0), 0.034, 0.012, "plate"),
		piece(body, lambda co: co.z > 1.36 and 0.13 < abs(co.x) < 0.3, 0.04, 0.012, "plate"),
		piece(body, sleeves(0.7, 0.52), 0.026, 0.01, "plate"),
		piece(body, thighs(0.62, 0.88), 0.03, 0.01, "plate"),
		piece(body, calves(0.48, 0.14), 0.026, 0.01, "plate"),
		piece(body, torso(1.1, 1.02), 0.048, 0.014, "leather"),
	],
}


def build(root, name):
	for obj in list(bpy.data.objects):
		bpy.data.objects.remove(obj, do_unlink=True)
	bpy.ops.import_scene.gltf(filepath=os.path.join(root, MANNEQUIN))
	armature = next(o for o in bpy.data.objects if o.type == "ARMATURE")
	body = next(o for o in bpy.data.objects if o.type == "MESH" and o.find_armature() == armature)
	base = fuse(body)
	pieces = OUTFITS[name](base)
	bpy.data.objects.remove(base, do_unlink=True)
	for obj in bpy.context.selected_objects:
		obj.select_set(False)
	for each in pieces:
		each.select_set(True)
	bpy.context.view_layer.objects.active = pieces[0]
	bpy.ops.object.join()
	outfit = bpy.context.view_layer.objects.active
	outfit.name = name
	# The copies lost the body's armature while they were given a thickness; the weights came along.
	outfit.parent = armature
	bend = outfit.modifiers.new("bones", "ARMATURE")
	bend.object = armature
	bpy.data.objects.remove(body, do_unlink=True)
	outfit.select_set(True)
	armature.select_set(True)
	os.makedirs(os.path.join(root, OUT), exist_ok=True)
	bpy.ops.export_scene.gltf(filepath=os.path.join(root, OUT, name + ".glb"), export_format="GLB", use_selection=True,
		export_yup=True, export_animations=False, export_extras=True, export_skins=True)
	print("OUTFIT %s: %d triangles" % (name, sum(len(p.vertices) - 2 for p in outfit.data.polygons)))


if __name__ == "__main__":
	args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [os.getcwd()]
	for name in OUTFITS:
		build(args[0], name)
