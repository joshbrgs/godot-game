# Organic parts for people with bones (components/rigged_squad.gd): a werewolf's head and a troll's face, made of
# metaballs so that their shapes run into each other, then turned into meshes coloured per vertex (white is tinted in
# the game with the skin or the fur; greys darken it; other colours are their own). Run headless:
#   blender -b -P art/blender/people_parts.py -- <project>/art/blender/out
# and bake the .glb files into art/models/people with tools/bake_people_parts.gd.
#
# Head parts sit on the Head bone of the mannequin, as in tools/build_people.gd: the origin at the bone, the face
# towards +y here (-z in the game). The mannequin's head is an egg of radii HEAD around MIDDLE.
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HEAD = Vector((0.087, 0.116, 0.138))
MIDDLE = Vector((0.0, -0.006, 0.122))
WHITE = (1.0, 1.0, 1.0)
NOSE = (0.12, 0.1, 0.09)
MOUTH = (0.35, 0.3, 0.28)
INNER_EAR = (0.55, 0.42, 0.4)
SOCKET = (0.45, 0.42, 0.4)
TEETH = (0.9, 0.86, 0.76)


def on_face(x: float, z: float, out: float = 0.0) -> Vector:
	"""Where the face of the mannequin is at x across and z up, a little way out from it."""
	share = 1.0 - (x / HEAD.x) ** 2 - ((z - MIDDLE.z) / HEAD.z) ** 2
	return Vector((x, MIDDLE.y + HEAD.y * math.sqrt(max(share, 0.0)) + out, z))


def clear() -> None:
	bpy.ops.wm.read_factory_settings(use_empty=True)


def blob(name: str, elements: list, resolution: float = 0.006) -> bpy.types.Object:
	"""A mesh from metaball ellipsoids: each (centre, radii, stiffness, negative)."""
	ball = bpy.data.metaballs.new(name)
	ball.resolution = resolution
	ball.render_resolution = resolution
	ball.threshold = 0.6
	for at, size, stiff, negative in elements:
		element = ball.elements.new(type="ELLIPSOID")
		element.co = at
		radius = max(size)
		element.radius = radius
		element.size_x, element.size_y, element.size_z = (s / radius for s in size)
		element.stiffness = stiff
		element.use_negative = negative
	obj = bpy.data.objects.new(name, ball)
	bpy.context.scene.collection.objects.link(obj)
	bpy.context.view_layer.update()
	depsgraph = bpy.context.evaluated_depsgraph_get()
	mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(depsgraph))
	bpy.data.objects.remove(obj)
	out = bpy.data.objects.new(name, mesh)
	bpy.context.scene.collection.objects.link(out)
	return out


def cone(name: str, base: Vector, tip: Vector, radius: float, flat: float = 1.0, segments: int = 8) -> bpy.types.Object:
	"""A pointed cone from base to tip, flattened across by flat."""
	mesh = bpy.data.meshes.new(name)
	b = bmesh.new()
	bmesh.ops.create_cone(b, cap_ends=True, segments=segments, radius1=radius, radius2=0.0, depth=1.0)
	for v in b.verts:
		v.co.x *= flat
		v.co.z += 0.5
	b.to_mesh(mesh)
	b.free()
	obj = bpy.data.objects.new(name, mesh)
	bpy.context.scene.collection.objects.link(obj)
	up = tip - base
	obj.location = base
	obj.rotation_mode = "QUATERNION"
	obj.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(up.normalized())
	obj.scale = (1.0, 1.0, up.length)
	return obj


def join(objects: list, name: str) -> bpy.types.Object:
	bpy.ops.object.select_all(action="DESELECT")
	for obj in objects:
		obj.select_set(True)
	bpy.context.view_layer.objects.active = objects[0]
	bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
	bpy.ops.object.join()
	objects[0].name = name
	return objects[0]


def finish(obj: bpy.types.Object, triangles: int, paint) -> None:
	"""Smooths, thins out to about so many triangles, and colours each vertex by paint(position)."""
	bpy.ops.object.select_all(action="DESELECT")
	obj.select_set(True)
	bpy.context.view_layer.objects.active = obj
	bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
	faces = max(len(obj.data.polygons), 1)
	if faces > triangles / 2:
		decimate = obj.modifiers.new("thin", "DECIMATE")
		decimate.ratio = min(1.0, triangles / (faces * 2.0))
		bpy.ops.object.modifier_apply(modifier="thin")
	for poly in obj.data.polygons:
		poly.use_smooth = True
	colors = obj.data.color_attributes.new("Color", "BYTE_COLOR", "POINT")
	for i, v in enumerate(obj.data.vertices):
		r, g, b = paint(v.co)
		colors.data[i].color_srgb = (r, g, b, 1.0)
	obj.data.color_attributes.active_color = colors


def near(point: Vector, at: Vector, radius: float) -> float:
	"""1 at the point, falling to 0 that far off."""
	return max(0.0, 1.0 - (point - at).length / radius)


def mix(a: tuple, b: tuple, t: float) -> tuple:
	t = min(max(t, 0.0), 1.0)
	return tuple(x + (y - x) * t for x, y in zip(a, b))


def wolf_head() -> None:
	"""A wolf's head over a werewolf's own: a broad skull, a long snout with a black nose and a dark mouth line,
	tall ears with darker insides, and a thick neck of fur. Its eye hollows are where [RiggedSquad] puts shining eyes:
	the mannequin's, a little wider apart and further out (WOLF_EYES there)."""
	m = MIDDLE
	mesh = bpy.data.meshes.new("wolf_head")
	b = bmesh.new()
	bmesh.ops.create_uvsphere(b, u_segments=40, v_segments=24, radius=1.0)
	for v in b.verts:
		d = v.co.normalized()
		# The skull: an egg a little bigger than the mannequin's head, flatter on top.
		p = Vector((d.x * 0.1, d.y * 0.112, d.z * (0.108 if d.z > 0 else 0.118)))
		# The muzzle: points in front, around a line a little below the eyes, pulled forward and drawn in round it.
		front = max(d.y, 0.0)
		around = math.exp(-(((d.z + 0.3) / 0.42) ** 2) - ((d.x / 0.5) ** 2))
		pull = front ** 1.5 * around
		p.y += 0.2 * pull
		p.x *= 1.0 - 0.45 * pull
		p.z = (p.z - (-0.035)) * (1.0 - 0.38 * pull) + (-0.035)
		# Blunt at the end, not a point.
		p.y -= 0.03 * pull ** 3
		# The jaw hangs a little under the muzzle; the forehead stands up over it.
		if d.z < -0.3:
			p.y += 0.04 * front * around
		p.z += 0.025 * math.exp(-((d.z - 0.25) / 0.25) ** 2) * front * (1.0 - pull)
		# A thick neck of fur behind and below.
		p += Vector((0, -0.02, -0.03)) * max(-d.z, 0.0) * max(-d.y + 0.3, 0.0)
		v.co = m + p
	b.to_mesh(mesh)
	b.free()
	skull = bpy.data.objects.new("wolf_head", mesh)
	bpy.context.scene.collection.objects.link(skull)
	smooth = skull.modifiers.new("subdivide", "SUBSURF")
	smooth.levels = 1
	bpy.context.view_layer.objects.active = skull
	skull.select_set(True)
	bpy.ops.object.modifier_apply(modifier="subdivide")
	parts = [skull]
	for side in (-1.0, 1.0):
		base = m + Vector((0.055 * side, -0.02, 0.07))
		parts.append(cone("ear", base, base + Vector((0.026 * side, -0.03, 0.09)), 0.038, 0.45, 6))
	head = join(parts, "wolf_head")
	tip = max((v.co.copy() for v in head.data.vertices), key=lambda c: c.y)
	# Where the eyes meet the head, looking from in front at the mannequin's eye height.
	tree = BVHTree.FromObject(head, bpy.context.evaluated_depsgraph_get())
	eye_height = 0.1
	hit = tree.ray_cast(Vector((0.036, 0.6, eye_height)), Vector((0, -1, 0)))[0]
	eye = hit if hit else m + Vector((0.036, 0.1, -0.022))
	print("wolf eyes at", tuple(round(x, 4) for x in eye))
	nose = tip + Vector((0, -0.012, 0.012))

	def paint(p: Vector) -> tuple:
		color = WHITE
		color = mix(color, NOSE, near(p, nose, 0.028) * 1.6)
		# A dark line along the mouth, at the sides of the snout below its middle.
		if p.y > m.y + 0.12 and abs(p.z - (tip.z - 0.03)) < 0.007 and abs(p.x) > 0.01:
			color = mix(color, MOUTH, 0.9)
		# Insides of the ears face forward.
		if p.z > m.z + 0.1 and p.y > m.y - 0.005:
			color = mix(color, INNER_EAR, 0.8)
		for side in (-1.0, 1.0):
			color = mix(color, SOCKET, near(p, Vector((eye.x * side, eye.y, eye.z)), 0.024))
		# Lighter under the jaw and on the throat.
		if p.z < m.z - 0.08:
			color = mix(color, (1.25, 1.2, 1.15), 0.5)
		return color

	finish(head, 3200, paint)


def troll_brow() -> None:
	"""Over a troll's face, in the colour of their skin: a heavy brow ridge, a long hooked nose, cheekbones and jowls, a
	jutting jaw with two crooked lower teeth, and small ears set low; the eyes are left clear."""
	f = lambda x, z, out=0.0: on_face(x, z, out)
	face = blob("troll_brow", [
		(f(0.0, 0.122, 0.004), (0.092, 0.036, 0.034), 2.0, False),
		(f(0.0, 0.092, 0.026), (0.02, 0.026, 0.036), 2.0, False),
		(f(0.0, 0.066, 0.042), (0.024, 0.03, 0.032), 2.0, False),
		(f(0.0, 0.046, 0.046), (0.03, 0.03, 0.026), 2.0, False),
		# Cheekbones and jowls.
		(f(0.058, 0.082, -0.012), (0.034, 0.034, 0.04), 1.6, False),
		(f(-0.058, 0.082, -0.012), (0.034, 0.034, 0.04), 1.6, False),
		(f(0.056, 0.03, -0.012), (0.04, 0.04, 0.04), 1.6, False),
		(f(-0.056, 0.03, -0.012), (0.04, 0.04, 0.04), 1.6, False),
		# The jaw, out past the lip.
		(f(0.0, 0.012, 0.014), (0.074, 0.046, 0.036), 2.0, False),
		# Eyes left clear.
		(f(0.031, 0.1, 0.004), (0.02, 0.021, 0.02), 1.2, True),
		(f(-0.031, 0.1, 0.004), (0.02, 0.021, 0.02), 1.2, True),
	], 0.004)
	parts = [face]
	for side in (-1.0, 1.0):
		base = f(0.022 * side, 0.024, 0.04)
		parts.append(cone("tooth", base, base + Vector((0.004 * side, 0.006, 0.03)), 0.007, 1.0, 6))
		ear = Vector((0.088 * side, 0.01, 0.08))
		parts.append(blob("ear", [(ear, (0.012, 0.022, 0.032), 2.0, False)], 0.004))
	head = join(parts, "troll_brow")
	teeth = [f(0.022 * s, 0.04, 0.042) for s in (-1.0, 1.0)]

	def paint(p: Vector) -> tuple:
		if any((p - t).length < 0.016 for t in teeth) and p.z > f(0, 0.025).z:
			return TEETH
		color = WHITE
		for side in (-1.0, 1.0):
			color = mix(color, SOCKET, near(p, f(0.031 * side, 0.1, 0.0), 0.03) * 0.8)
		# Warts here and there.
		for at in (f(0.03, 0.06, 0.01), f(-0.05, 0.11, -0.01), f(0.012, 0.05, 0.03)):
			color = mix(color, (0.75, 0.72, 0.62), near(p, at, 0.01))
		return color

	finish(head, 2400, paint)


def export(obj: bpy.types.Object, folder: str) -> None:
	bpy.ops.object.select_all(action="DESELECT")
	obj.select_set(True)
	path = os.path.join(folder, obj.name + ".glb")
	options = dict(filepath=path, use_selection=True, export_format="GLB", export_normals=True,
			export_materials="NONE", export_yup=True)
	try:
		bpy.ops.export_scene.gltf(export_vertex_color="ACTIVE", **options)
	except TypeError:
		bpy.ops.export_scene.gltf(export_colors=True, **options)
	print("exported", path, len(obj.data.polygons), "faces")


def main() -> None:
	args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
	folder = args[0] if args else os.path.join(os.path.dirname(os.path.abspath(__file__)), "out")
	os.makedirs(folder, exist_ok=True)
	for make in (wolf_head, troll_brow):
		clear()
		make()
		export(bpy.context.scene.objects[0], folder)


main()
