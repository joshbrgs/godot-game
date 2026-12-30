# A cap of hair fitted to the mannequin's head: a dense sphere projected onto the head a little way out, fuller on the
# crown and combed into faint ridges, cut along a smooth hairline (high at the brow, over the ears, low at the nape) and
# thinning to nothing at its edge, so it meets the skin cleanly. art/blender/smooth_parts.py puts it under the hair of
# tools/build_people.gd; the head comes from tools/export_head.gd. In Blender's axes: the face towards +y, up +z.
import json
import math

import bmesh
import bpy
from mathutils import Vector

## The middle of the head (the game's (0, 0.122, 0.006)).
MIDDLE = Vector((0.0, -0.006, 0.122))


def _head(path: str) -> bpy.types.Object:
	with open(path) as f:
		data = json.load(f)
	mesh = bpy.data.meshes.new("head")
	b = bmesh.new()
	verts = [b.verts.new((p[0], -p[2], p[1])) for p in data["points"]]
	tris = data["triangles"]
	for i in range(0, len(tris), 3):
		try:
			b.faces.new((verts[tris[i]], verts[tris[i + 2]], verts[tris[i + 1]]))
		except ValueError:
			pass
	loose = [v for v in b.verts if not v.link_faces]
	bmesh.ops.delete(b, geom=loose, context="VERTS")
	b.to_mesh(mesh)
	b.free()
	obj = bpy.data.objects.new("head", mesh)
	bpy.context.scene.collection.objects.link(obj)
	return obj


def _hairline(d: Vector) -> float:
	"""How high (in radians above the middle of the head) the hair starts, that way round."""
	front = d.y / max(math.hypot(d.x, d.y), 1e-6)
	turn = math.atan2(d.x, d.y)
	low = -0.12 + 0.03 * math.sin(turn * 5.0)
	if front > 0.0:
		return low + 0.5 * front ** 1.6
	return low - 0.42 * (-front) ** 1.3


def cap(head_path: str, volume: float = 1.0) -> bpy.types.Object:
	"""The cap of hair, as an object. volume makes it fuller (a little) or flatter."""
	head = _head(head_path)
	mesh = bpy.data.meshes.new("hair_cap")
	b = bmesh.new()
	# Rows from the hairline up to the crown, round the head, so its edge is the hairline itself.
	columns, rows = 60, 13
	grid = []
	for i in range(columns):
		turn = math.tau * i / columns
		d = Vector((math.sin(turn), math.cos(turn), 0.0))
		low = _hairline(d)
		column = []
		for j in range(rows):
			up = low + (math.pi / 2 - 0.06 - low) * (j / (rows - 1)) ** 0.85
			column.append(b.verts.new(Vector((math.sin(turn) * math.cos(up), math.cos(turn) * math.cos(up), math.sin(up))) * 0.2))
		grid.append(column)
	top = b.verts.new(Vector((0, 0, 0.2)))
	for i in range(columns):
		a, c = grid[i], grid[(i + 1) % columns]
		for j in range(rows - 1):
			b.faces.new((a[j], c[j], c[j + 1], a[j + 1]))
		b.faces.new((a[-1], c[-1], top))
	bmesh.ops.recalc_face_normals(b, faces=b.faces)
	# Onto the head: from each point straight in towards the middle.
	depsgraph = bpy.context.evaluated_depsgraph_get()
	lookup = head.evaluated_get(depsgraph)
	for v in b.verts:
		d = v.co.normalized()
		hit, at, normal, _ = lookup.ray_cast(MIDDLE + d * 0.3, -d)
		if not hit:
			hit, at, normal, _ = lookup.ray_cast(MIDDLE, d)
		surface = at if hit else MIDDLE + d * 0.12
		flat = Vector((d.x, d.y, 0.0)).normalized() if abs(d.z) < 0.999 else Vector((0, 1, 0))
		margin = math.asin(max(-1.0, min(1.0, d.z))) - _hairline(flat)
		edge = min(1.0, max(0.0, margin / 0.16))
		edge = edge * edge * (3.0 - 2.0 * edge)
		turn = math.atan2(d.x, d.y)
		ridges = 0.0011 * math.sin(turn * 46.0 + d.z * 6.0) * edge
		out = 0.0028 + edge * volume * (0.0045 + 0.009 * max(0.0, d.z) + 0.003 * max(0.0, -d.y)) + ridges
		v.co = surface + d * out
	b.to_mesh(mesh)
	b.free()
	obj = bpy.data.objects.new("hair_cap", mesh)
	bpy.context.scene.collection.objects.link(obj)
	sub = obj.modifiers.new("smooth", "SUBSURF")
	sub.levels = 1
	bpy.context.view_layer.objects.active = obj
	for m in list(obj.modifiers):
		bpy.ops.object.modifier_apply(modifier=m.name)
	for poly in obj.data.polygons:
		poly.use_smooth = True
	colors = obj.data.color_attributes.new("Color", "BYTE_COLOR", "POINT")
	for i in range(len(obj.data.vertices)):
		colors.data[i].color_srgb = (1.0, 1.0, 1.0, 1.0)
	bpy.data.objects.remove(head)
	return obj
