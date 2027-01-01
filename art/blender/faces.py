# Faces for people up close, sculpted onto the mannequin's head: a grid laid over the front of the head (see
# tools/export_head.gd), pushed out and in by smooth bumps and hollows: a brow ridge, deep sockets, a nose with a bridge,
# a tip and nostrils, cheekbones, the folds beside the mouth, lips with a line between them, a chin and the angle of the
# jaw; thinning to the skin at its edges. Each build of face comes with its own eyes, set into its sockets, and brows on
# its brow ridge. Run headless:
#   blender -b -P art/blender/faces.py -- <head.json> <folder for the .glb files>
# then bake with tools/bake_people_parts.gd. In Blender's axes the face is towards +y and up is +z; heights here are the
# game's, up from the Head bone.
import json
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

## How far out the face sits from the mannequin's at most, so that sockets can be cut into it without the head
## showing through, and at its edges.
DEPTH = 0.0068
EDGE = 0.0026
## Round the head from straight ahead (radians) and how high (metres) the face reaches.
WIDE = 2.4
LOW, HIGH = -0.018, 0.158
AXIS_Y = -0.006

## Each build: how big each feature is, against the plain one.
BUILDS = {
	"plain": {},
	"sharp": {"nose": 1.25, "nose_wide": 0.8, "cheek": 1.5, "gaunt": 1.0, "chin": 0.8, "chin_low": 0.006,
		"jaw": 0.6, "brow": 0.9, "lips": 0.8},
	"broad": {"nose": 0.9, "nose_wide": 1.45, "cheek": 1.1, "chin": 1.3, "jaw": 1.7, "brow": 1.5, "lips": 1.2,
		"eyes_apart": 0.002},
	"old": {"nose": 1.1, "gaunt": 1.4, "brow": 1.2, "lines": 1.0, "lips": 0.7, "sag": 1.0, "cheek": 0.8},
}
SKIN = (1.0, 1.0, 1.0)


def g(x: float, z: float, at_x: float, at_z: float, wide: float, high: float) -> float:
	return math.exp(-(((x - at_x) / wide) ** 2 + ((z - at_z) / high) ** 2) / 2.0)


def both(x: float, z: float, at_x: float, at_z: float, wide: float, high: float) -> float:
	return g(x, z, at_x, at_z, wide, high) + g(x, z, -at_x, at_z, wide, high)


def line(x: float, z: float, a: tuple, b: tuple, wide: float) -> float:
	"""Near the segment a-b (in x, z), as a soft groove or ridge."""
	ax, az = a
	bx, bz = b
	dx, dz = bx - ax, bz - az
	t = max(0.0, min(1.0, ((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz)))
	px, pz = ax + dx * t, az + dz * t
	return math.exp(-((x - px) ** 2 + (z - pz) ** 2) / (2.0 * wide * wide))


def sculpt(x: float, z: float, k: dict) -> tuple:
	"""How far out (metres) and how dark (a share) the face is at x across and z up."""
	p = lambda name, default=1.0: k.get(name, default)  # noqa: E731
	ax = abs(x)
	apart = 0.031 + p("eyes_apart", 0.0)
	out = 0.0
	# The brow ridge, heavier over the outer eye, and between the brows.
	out += 0.0042 * p("brow") * both(x, z, 0.03, 0.119, 0.02, 0.0055)
	out += 0.0022 * p("brow") * g(x, z, 0.0, 0.113, 0.009, 0.006)
	# Sockets, deepest above the eye, under the ridge.
	out -= 0.0074 * both(x, z, apart, 0.1015, 0.0145, 0.0095)
	# The nose: a bridge rising from between the eyes to the tip, the tip, the wings beside it and the nostrils.
	nose = p("nose")
	wide = p("nose_wide")
	tip_z = 0.071 - 0.004 * (nose - 1.0)
	if tip_z - 0.004 < z < 0.114:
		share = (0.114 - z) / (0.114 - tip_z)
		out += (0.004 + 0.0125 * nose * min(share, 1.0) ** 1.3) * math.exp(-(x / (0.0052 * (0.8 + 0.4 * share) * wide)) ** 2 / 2.0)
	out += 0.0045 * nose * g(x, z, 0.0, tip_z, 0.0068 * wide, 0.0065)
	out += 0.0052 * both(x, z, 0.0105 * wide, tip_z - 0.004, 0.0052 * wide, 0.0048)
	out -= 0.0026 * both(x, z, 0.0056 * wide, tip_z - 0.0085, 0.0028, 0.0022)
	# Below the nose, the dip down to the lip.
	out -= 0.0016 * g(x, z, 0.0, tip_z - 0.012, 0.004, 0.004)
	# Cheekbones, and the hollow below them in the gaunt.
	out += 0.0048 * p("cheek") * both(x, z, 0.047, 0.087, 0.015, 0.0095)
	out -= 0.0042 * p("gaunt", 0.0) * both(x, z, 0.045, 0.06, 0.014, 0.012)
	# The folds from the nose down past the mouth.
	fold = line(ax, z, (0.016 * wide, tip_z - 0.004), (0.027, 0.04), 0.0022)
	out -= (0.0018 + 0.0014 * p("lines", 0.0)) * fold
	out += 0.0016 * line(ax, z, (0.02 * wide, tip_z - 0.002), (0.031, 0.044), 0.004)
	# Lips: the upper, the lower, fuller in the middle, and the line between.
	lips = p("lips")
	mouth = 0.049 - 0.002 * p("sag", 0.0)
	upper = 0.0042 * lips * g(x, z, 0.0, mouth + 0.0045, 0.0135, 0.0036)
	lower = 0.0050 * lips * g(x, z, 0.0, mouth - 0.0045, 0.0115, 0.0042)
	out += upper + lower
	out -= 0.0034 * math.exp(-((z - mouth - 0.0004 * (ax / 0.015) ** 2) / 0.0011) ** 2 / 2.0) * math.exp(-(x / 0.0145) ** 4)
	# The chin, the groove above it, and the angle of the jaw.
	chin_z = 0.027 - p("chin_low", 0.0)
	out += 0.0062 * p("chin") * g(x, z, 0.0, chin_z, 0.013, 0.0095)
	out -= 0.0018 * g(x, z, 0.0, mouth - 0.012, 0.011, 0.003)
	out += 0.0040 * p("jaw") * both(x, z, 0.052, 0.03, 0.012, 0.014)
	# Lines across the brow and at the corners of the eyes, with age.
	if p("lines", 0.0) > 0.0:
		for i in range(3):
			out -= 0.0007 * p("lines") * math.exp(-((z - 0.13 - i * 0.0075) / 0.0011) ** 2 / 2.0) * math.exp(-(x / 0.035) ** 4)
		for i in range(3):
			out -= 0.0006 * p("lines") * line(ax, z, (apart + 0.017, 0.101 + (i - 1) * 0.004), (apart + 0.027, 0.098 + (i - 1) * 0.007), 0.0009)
		out -= 0.0012 * p("lines") * both(x, z, apart, 0.091, 0.012, 0.0035)  # Bags under the eyes.
	# Darker in the sockets, reddish on the lips, and the nostrils.
	dark = 0.18 * both(x, z, apart, 0.104, 0.013, 0.007) + 0.35 * both(x, z, 0.0056 * wide, tip_z - 0.0085, 0.0024, 0.0018)
	red = min(1.0, (upper + lower) / (0.004 * lips) * 1.1)
	return out, dark, red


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
	bmesh.ops.delete(b, geom=[v for v in b.verts if not v.link_faces], context="VERTS")
	b.to_mesh(mesh)
	b.free()
	obj = bpy.data.objects.new("head", mesh)
	bpy.context.scene.collection.objects.link(obj)
	return obj


def smoothstep(a: float, b: float, t: float) -> float:
	t = max(0.0, min(1.0, (t - a) / (b - a)))
	return t * t * (3.0 - 2.0 * t)


class Surface:
	"""Where the mannequin's head is, round from straight ahead and at a height."""

	def __init__(self, head: bpy.types.Object):
		self.head = head
		self.last = 0.11

	def at(self, turn: float, z: float) -> tuple:
		d = Vector((math.sin(turn), math.cos(turn), 0.0))
		axis = Vector((0.0, AXIS_Y, z))
		hit, point, normal, _ = self.head.ray_cast(axis + d * 0.3, -d)
		if hit:
			self.last = (point - axis).length
			return point, normal
		return axis + d * self.last, d


def face(head: bpy.types.Object, name: str, k: dict) -> tuple:
	"""The face (skin), and where its eyes are."""
	surface = Surface(head)
	columns, rows = 100, 84
	mesh = bpy.data.meshes.new("visage_" + name)
	b = bmesh.new()
	color = b.verts.layers.float_color.new("Color")
	grid = [None] * rows
	reach = [0.11] * columns
	# From the brow down, so that where the jaw ends each column keeps to the reach it had above.
	for j in reversed(range(rows)):
		z = LOW + (HIGH - LOW) * j / (rows - 1)
		row = []
		for i in range(columns):
			turn = -WIDE + 2.0 * WIDE * i / (columns - 1)
			surface.last = reach[i]
			point, normal = surface.at(turn, z)
			reach[i] = surface.last
			edge = smoothstep(0.55, 1.1, WIDE - abs(turn)) * smoothstep(LOW + 0.008, LOW + 0.03, z) * smoothstep(HIGH, HIGH - 0.02, z)
			out, dark, red = sculpt(point.x, z, k)
			d = Vector((math.sin(turn), math.cos(turn), 0.0))
			push = (d * 0.7 + normal * 0.3).normalized()
			v = b.verts.new(point + push * (EDGE + edge * (DEPTH + out)))
			shade = 1.0 - dark * edge
			v[color] = (shade * (1.0 - 0.1 * red), shade * (1.0 - 0.3 * red), shade * (1.0 - 0.26 * red), 1.0)
			row.append(v)
		grid[j] = row
	for j in range(rows - 1):
		for i in range(columns - 1):
			b.faces.new((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]))
	# Lids over each eye: shells a little bigger than the eyeball, the upper over its top third, the lower its bottom.
	for centre in _eye_places(surface, k):
		for low, high, droop in ((0.3, 1.0, 0.0), (-1.0, -0.62, 0.0)):
			made = bmesh.ops.create_uvsphere(b, u_segments=20, v_segments=16, radius=0.0118)
			gone = [v for v in made["verts"] if not (low <= v.co.z / 0.0118 <= high) or v.co.y < -0.004]
			bmesh.ops.delete(b, geom=gone, context="VERTS")
			for v in made["verts"]:
				if v.is_valid:
					v.co = Vector(centre) + v.co
					v[color] = (0.93, 0.9, 0.9, 1.0)
	bmesh.ops.recalc_face_normals(b, faces=b.faces)
	b.to_mesh(mesh)
	b.free()
	obj = bpy.data.objects.new("visage_" + name, mesh)
	bpy.context.scene.collection.objects.link(obj)
	for poly in obj.data.polygons:
		poly.use_smooth = True
	_point_colors(obj)
	return obj, _eye_places(surface, k)


def _eye_places(surface: "Surface", k: dict) -> list:
	"""Where the eyes go: in each socket, a little behind the face there."""
	apart = 0.031 + k.get("eyes_apart", 0.0)
	eyes = []
	for side in (-1.0, 1.0):
		best = min((abs(surface.at(t, 0.1)[0].x - side * apart), t) for t in [side * i * 0.01 for i in range(80)])[1]
		point, normal = surface.at(best, 0.1)
		out = sculpt(point.x, 0.1, k)[0]
		d = Vector((math.sin(best), math.cos(best), 0.0))
		eyes.append(point + d * (EDGE + DEPTH + out - 0.0072))
	return eyes


def _point_colors(obj: bpy.types.Object) -> None:
	"""The exporter wants byte colours on points."""
	floats = obj.data.color_attributes["Color"]
	values = [tuple(floats.data[i].color) for i in range(len(obj.data.vertices))]
	obj.data.color_attributes.remove(floats)
	colors = obj.data.color_attributes.new("Color", "BYTE_COLOR", "POINT")
	for i, c in enumerate(values):
		colors.data[i].color_srgb = c
	obj.data.color_attributes.active_color = colors


def eyes(name: str, where: list) -> bpy.types.Object:
	"""Eyeballs: white, with a brown ring round a black middle, looking ahead."""
	mesh = bpy.data.meshes.new("eyes_" + name)
	b = bmesh.new()
	color = b.verts.layers.float_color.new("Color")
	for centre in where:
		made = bmesh.ops.create_uvsphere(b, u_segments=20, v_segments=14, radius=0.0108)
		for v in made["verts"]:
			ahead = v.co.normalized().y
			c = (0.84, 0.81, 0.76)
			if ahead > 0.74:
				c = (0.3, 0.21, 0.13)
			if ahead > 0.77:
				c = (0.36, 0.25, 0.15) if ahead < 0.9 else (0.22, 0.15, 0.1)
			if ahead > 0.95:
				c = (0.03, 0.025, 0.025)
			v[color] = (*c, 1.0)
			v.co = Vector(centre) + v.co
	b.to_mesh(mesh)
	b.free()
	obj = bpy.data.objects.new("eyes_" + name, mesh)
	bpy.context.scene.collection.objects.link(obj)
	for poly in obj.data.polygons:
		poly.use_smooth = True
	_point_colors(obj)
	return obj


def brows(name: str, k: dict, visage: bpy.types.Object) -> bpy.types.Object:
	"""Brows of hair along the brow ridge: thick on the inside, thinning outwards, just off the skin."""
	tree_owner = visage
	apart = 0.031 + k.get("eyes_apart", 0.0)
	mesh = bpy.data.meshes.new("brows_" + name)
	b = bmesh.new()
	color = b.verts.layers.float_color.new("Color")
	depsgraph = bpy.context.evaluated_depsgraph_get()
	lookup = tree_owner.evaluated_get(depsgraph)
	for side in (-1.0, 1.0):
		rings = []
		steps = 10
		for i in range(steps + 1):
			t = i / steps
			x = side * (apart - 0.017 + 0.036 * t)
			z = 0.1185 + 0.004 * math.sin(math.pi * t * 0.9) - 0.003 * t * t
			hit, point, normal, _ = lookup.ray_cast(Vector((x, 0.3, z)), Vector((0, -1, 0)))
			if not hit:
				continue
			thick = 0.0032 * (1.0 - 0.6 * t) * k.get("brow", 1.0) ** 0.5
			high = 0.0028 * (1.0 - 0.45 * t)
			up = Vector((0, 0, 1))
			across = up.cross(normal).normalized()
			ring = []
			for a in range(6):
				angle = math.tau * a / 6
				ring.append(b.verts.new(point + normal * (0.0006 + thick * 0.5 * (1 + math.cos(angle)))
						+ up * high * math.sin(angle) * 0.9))
			rings.append(ring)
		for r0, r1 in zip(rings, rings[1:]):
			for a in range(6):
				b.faces.new((r0[a], r0[(a + 1) % 6], r1[(a + 1) % 6], r1[a]))
		for v in b.verts:
			v[color] = (1.0, 1.0, 1.0, 1.0)
	bmesh.ops.recalc_face_normals(b, faces=b.faces)
	b.to_mesh(mesh)
	b.free()
	obj = bpy.data.objects.new("brows_" + name, mesh)
	bpy.context.scene.collection.objects.link(obj)
	sub = obj.modifiers.new("smooth", "SUBSURF")
	sub.levels = 1
	bpy.context.view_layer.objects.active = obj
	bpy.ops.object.modifier_apply(modifier="smooth")
	for poly in obj.data.polygons:
		poly.use_smooth = True
	_point_colors(obj)
	return obj


def fangs(name: str, k: dict, visage: bpy.types.Object) -> bpy.types.Object:
	"""Two long eye teeth from under the upper lip, hanging down over the lower one: curved, ivory, darker at the root."""
	mouth = 0.049 - 0.002 * k.get("sag", 0.0)
	mesh = bpy.data.meshes.new("fangs_" + name)
	b = bmesh.new()
	color = b.verts.layers.float_color.new("Color")
	lookup = visage.evaluated_get(bpy.context.evaluated_depsgraph_get())
	for side in (-1.0, 1.0):
		x = side * 0.0095
		# The root just inside the upper lip; the tip below the line of the mouth, in front of the lower lip.
		hit, root, normal, _ = lookup.ray_cast(Vector((x, 0.3, mouth + 0.0035)), Vector((0, -1, 0)))
		hit2, low, _, _ = lookup.ray_cast(Vector((x, 0.3, mouth - 0.009)), Vector((0, -1, 0)))
		if not (hit and hit2):
			continue
		top = root - Vector((0, 0.0012, 0))
		tip = Vector((x * 0.92, max(low.y, root.y - 0.002) + 0.0014, mouth - 0.0105))
		rings = []
		steps = 6
		for i in range(steps + 1):
			t = i / steps
			# Bowed forward a little at the middle, as teeth over a lip are.
			at = top.lerp(tip, t) + Vector((0, 0.0012 * math.sin(math.pi * t), 0))
			radius = 0.0019 * (1.0 - t) ** 0.75 + 0.0001
			ring = [b.verts.new(at + Vector((math.cos(math.tau * a / 8) * radius, math.sin(math.tau * a / 8) * radius * 0.8, 0)))
					for a in range(8)]
			for v in ring:
				v[color] = (0.93, 0.9, 0.82, 1.0) if t > 0.25 else (0.8, 0.74, 0.66, 1.0)
			rings.append(ring)
		for r0, r1 in zip(rings, rings[1:]):
			for a in range(8):
				b.faces.new((r0[a], r0[(a + 1) % 8], r1[(a + 1) % 8], r1[a]))
		b.faces.new(list(reversed(rings[0])))
		b.faces.new(rings[-1])
	bmesh.ops.recalc_face_normals(b, faces=b.faces)
	b.to_mesh(mesh)
	b.free()
	obj = bpy.data.objects.new("fangs_" + name, mesh)
	bpy.context.scene.collection.objects.link(obj)
	for poly in obj.data.polygons:
		poly.use_smooth = True
	_point_colors(obj)
	return obj


def export(obj: bpy.types.Object, folder: str) -> None:
	bpy.ops.object.select_all(action="DESELECT")
	obj.select_set(True)
	bpy.ops.export_scene.gltf(filepath=os.path.join(folder, obj.name + ".glb"), use_selection=True,
			export_format="GLB", export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False)
	print("exported", obj.name, len(obj.data.polygons), "faces")


def main() -> None:
	args = sys.argv[sys.argv.index("--") + 1:]
	head_path, folder = args[0], args[1]
	os.makedirs(folder, exist_ok=True)
	for name, k in BUILDS.items():
		bpy.ops.wm.read_factory_settings(use_empty=True)
		head = _head(head_path)
		visage, where = face(head, name, k)
		export(visage, folder)
		export(eyes(name, where), folder)
		export(brows(name, k, visage), folder)
		export(fangs(name, k, visage), folder)


main()
