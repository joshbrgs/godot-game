# Rounds off the hair, beards, faces, hats and gear of tools/build_people.gd, which are put together from boxes, cones and
# balls: each piece is welded, its edges bevelled and the whole subdivided and shaded smooth, its colours kept. Run
# headless (see tools/export_people_parts.gd for the steps before and after):
#   blender -b -P art/blender/smooth_parts.py -- <folder of .json> <folder for the .glb files> [ids,comma,separated]
# The game's axes go in and out unchanged (the glTF exporter turns Blender's z-up back into y-up).
import json
import os
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hair  # noqa: E402

## Edges sharper than this are bevelled, by this share of the edges beside them, in this many steps.
SHARP = 0.5
BEVEL = 0.32
STEPS = 2
## Hair over a cap fitted to the head (art/blender/hair.py); the short hair is only the cap.
CAPPED = ["hair_short", "hair_long", "hair_tail", "hair_braid"]
## Pointed things keep their points: a lighter bevel.
GENTLE = {"ears": 0.1, "fangs": 0.1, "tusks": 0.12, "claw": 0.08, "mane": 0.12, "knife": 0.12, "hair_mohawk": 0.15,
	"sunken": 0.15}


def build(name: str, data: dict) -> bpy.types.Object:
	mesh = bpy.data.meshes.new(name)
	b = bmesh.new()
	# Godot is y-up: x, y, z there is x, -z, y here.
	verts = [b.verts.new((p[0], -p[2], p[1])) for p in data["points"]]
	colors = data["colors"]
	tris = data["triangles"]
	b.verts.ensure_lookup_table()
	layer = b.loops.layers.color.new("Col")
	for i in range(0, len(tris), 3):
		a, c, d = tris[i], tris[i + 2], tris[i + 1]  # Godot winds the other way round.
		try:
			face = b.faces.new((verts[a], verts[c], verts[d]))
		except ValueError:
			continue
		for loop, k in zip(face.loops, (a, c, d)):
			loop[layer] = colors[k]
	# Shapes are made of separate pieces whose seams share points: weld them, one piece at a time.
	bmesh.ops.remove_doubles(b, verts=b.verts, dist=0.00008)
	bmesh.ops.dissolve_degenerate(b, edges=b.edges, dist=0.00001)
	bmesh.ops.recalc_face_normals(b, faces=b.faces)
	b.to_mesh(mesh)
	b.free()
	obj = bpy.data.objects.new(name, mesh)
	bpy.context.scene.collection.objects.link(obj)
	return obj


def smooth(obj: bpy.types.Object, share: float) -> None:
	bevel = obj.modifiers.new("bevel", "BEVEL")
	bevel.offset_type = "PERCENT"
	bevel.width_pct = share * 100.0
	bevel.segments = STEPS
	bevel.limit_method = "ANGLE"
	bevel.angle_limit = SHARP
	bevel.harden_normals = False
	sub = obj.modifiers.new("smooth", "SUBSURF")
	sub.levels = 1
	sub.render_levels = 1
	sub.quality = 2
	bpy.context.view_layer.objects.active = obj
	obj.select_set(True)
	for m in list(obj.modifiers):
		bpy.ops.object.modifier_apply(modifier=m.name)
	for poly in obj.data.polygons:
		poly.use_smooth = True
	# Colours as point colours, as the exporter wants them, from the corners (each piece is all one colour).
	corner = obj.data.color_attributes.get("Col")
	if corner is None:
		corner = obj.data.color_attributes[0]
	point = obj.data.color_attributes.new("Color", "BYTE_COLOR", "POINT")
	for loop in obj.data.loops:
		c = corner.data[loop.index].color
		point.data[loop.vertex_index].color_srgb = (c[0], c[1], c[2], c[3])
	obj.data.color_attributes.remove(obj.data.color_attributes["Col"])
	obj.data.color_attributes.active_color = obj.data.color_attributes["Color"]


def main() -> None:
	args = sys.argv[sys.argv.index("--") + 1:]
	source, target = args[0], args[1]
	only = args[2].split(",") if len(args) > 2 else None
	os.makedirs(target, exist_ok=True)
	for file in sorted(os.listdir(source)):
		name = os.path.splitext(file)[0]
		if not file.endswith(".json") or name == "head" or (only and name not in only):
			continue
		bpy.ops.wm.read_factory_settings(use_empty=True)
		with open(os.path.join(source, file)) as f:
			obj = build(name, json.load(f))
		smooth(obj, GENTLE.get(name, BEVEL))
		bpy.ops.object.select_all(action="DESELECT")
		if name in CAPPED:
			fitted = hair.cap(os.path.join(source, "head.json"))
			if name == "hair_short":
				bpy.data.objects.remove(obj)
				obj = fitted
			else:
				fitted.select_set(True)
		obj.select_set(True)
		path = os.path.join(target, name + ".glb")
		bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_format="GLB", export_yup=True,
				export_vertex_color="ACTIVE", export_all_vertex_colors=False)
		print("smoothed", name)


main()
