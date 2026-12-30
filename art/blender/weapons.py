# Weapons held by people with bones and in first person, made in Blender: run headless,
#   blender -b -P art/blender/weapons.py -- <folder for the .glb files>
# then bake them into art/models/weapons with tools/bake_weapons.gd (and tools/build_models.gd puts each in a hand for
# art/models/hands). Each stands where the one tools/build_models.gd used to make stood: the grip at the origin and the
# weapon pointing up (+z here, +y in the game); what has a head or an edge has it towards +y here (-z in the game).
# Materials carry skarnhold_surface for the textures of shaders/model.gdshader, as tools/bake_blender_model.gd reads.
#
# Most parts are lofts: rings of points strung along the weapon, so blades have a lens-shaped section with a fuller down
# the middle, grips are wrapped, hafts are many-sided and taper, and axe heads thin out to their edge.
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

# Colours as tools/build_models.gd has them, and what each is made of.
PALETTE = {
	"steel": ("a7b0b8", "STEEL"),
	"bright": ("c4ccd2", "STEEL"),
	"iron": ("7d858c", "IRON"),
	"dark_iron": ("4b5157", "IRON"),
	"gold": ("d6a53c", "PLAIN"),
	"brass": ("b08a3a", "PLAIN"),
	"wood": ("7a5735", "WOOD"),
	"dark_wood": ("4e3724", "WOOD"),
	"light_wood": ("a07a4c", "WOOD"),
	"leather": ("6b4a33", "LEATHER"),
	"dark_leather": ("3d2a1e", "LEATHER"),
	"rope": ("a8956c", "ROPE"),
	"linen": ("b9ad92", "CLOTH"),
	"stone": ("85878a", "STONE"),
	"frost": ("9fd8ff", "PLAIN"),
	"ember": ("e0862a", "PLAIN"),
	"soot": ("2a2420", "PLAIN"),
}
_materials = {}


def material(name: str) -> bpy.types.Material:
	if name not in _materials:
		m = bpy.data.materials.new(name)
		if name == "team":
			m.diffuse_color = (0.8, 0.8, 0.8, 1.0)
			m["skarnhold_team"] = True
		else:
			hex_color, surface = PALETTE[name]
			rgb = [int(hex_color[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
			linear = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in rgb]
			m.diffuse_color = (*linear, 1.0)
			m.use_nodes = True
			m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*linear, 1.0)
			if surface != "PLAIN":
				m["skarnhold_surface"] = surface
		_materials[name] = m
	return _materials[name]


class Weapon:
	"""The parts of one weapon, each an object of its own (so wood grain runs along each)."""

	def __init__(self, name: str):
		self.name = name
		self.objects = []

	def loft(self, rings: list, mat: str, smooth: bool = True, cap: bool = True, tag: str = "part") -> bpy.types.Object:
		"""A surface through rings of points, each ring the same number of them; a ring of one point closes it."""
		mesh = bpy.data.meshes.new(tag)
		b = bmesh.new()
		made = [[b.verts.new(p) for p in ring] for ring in rings]
		for first, second in zip(made, made[1:]):
			n = max(len(first), len(second))
			if n == 2:
				n = 1  # A strip, not a loop.
			for i in range(n):
				a, c = first[i % len(first)], first[(i + 1) % len(first)]
				d, e = second[i % len(second)], second[(i + 1) % len(second)]
				face = [a, c, e, d]
				unique = []
				for v in face:
					if v not in unique:
						unique.append(v)
				if len(unique) >= 3:
					b.faces.new(unique)
		if cap:
			for ring, flip in ((made[0], True), (made[-1], False)):
				if len(ring) > 2:
					b.faces.new(list(reversed(ring)) if flip else ring)
		bmesh.ops.recalc_face_normals(b, faces=b.faces)
		b.to_mesh(mesh)
		b.free()
		for poly in mesh.polygons:
			poly.use_smooth = smooth
		obj = bpy.data.objects.new(tag, mesh)
		obj.data.materials.append(material(mat))
		bpy.context.scene.collection.objects.link(obj)
		self.objects.append(obj)
		return obj

	def round(self, profile: list, mat: str, sides: int = 12, smooth: bool = True, axis: str = "z",
			at: Vector = Vector(), squash: tuple = (1.0, 1.0), tag: str = "round") -> bpy.types.Object:
		"""Turned round an axis: profile is (along, radius) pairs."""
		rings = []
		for along, radius in profile:
			ring = []
			for i in range(sides if radius > 0 else 1):
				t = math.tau * i / sides
				a, b = math.cos(t) * radius * squash[0], math.sin(t) * radius * squash[1]
				p = {"z": Vector((a, b, along)), "y": Vector((a, along, b)), "x": Vector((along, a, b))}[axis]
				ring.append(at + p)
			rings.append(ring)
		return self.loft(rings, mat, smooth, tag=tag)

	def box(self, size: tuple, centre: tuple, mat: str, bevel: float = 0.0, tag: str = "box") -> bpy.types.Object:
		mesh = bpy.data.meshes.new(tag)
		b = bmesh.new()
		bmesh.ops.create_cube(b, size=1.0)
		for v in b.verts:
			v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2])) + Vector(centre)
		if bevel > 0:
			bmesh.ops.bevel(b, geom=list(b.edges), offset=bevel, segments=2, affect="EDGES")
		b.to_mesh(mesh)
		b.free()
		obj = bpy.data.objects.new(tag, mesh)
		obj.data.materials.append(material(mat))
		bpy.context.scene.collection.objects.link(obj)
		self.objects.append(obj)
		return obj

	def ball(self, radius: float, centre: tuple, mat: str, scale: tuple = (1, 1, 1), tag: str = "ball") -> bpy.types.Object:
		mesh = bpy.data.meshes.new(tag)
		b = bmesh.new()
		bmesh.ops.create_uvsphere(b, u_segments=12, v_segments=8, radius=radius)
		for v in b.verts:
			v.co = Vector((v.co.x * scale[0], v.co.y * scale[1], v.co.z * scale[2])) + Vector(centre)
		b.to_mesh(mesh)
		b.free()
		for poly in mesh.polygons:
			poly.use_smooth = True
		obj = bpy.data.objects.new(tag, mesh)
		obj.data.materials.append(material(mat))
		bpy.context.scene.collection.objects.link(obj)
		self.objects.append(obj)
		return obj

	def export(self, folder: str) -> None:
		bpy.ops.object.select_all(action="DESELECT")
		for obj in self.objects:
			obj.select_set(True)
		path = os.path.join(folder, self.name + ".glb")
		bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_format="GLB", export_extras=True,
				export_yup=True, export_apply=True)
		faces = sum(len(o.data.polygons) for o in self.objects)
		print("exported", path, faces, "faces")


# Shapes ---------------------------------------------------------------------------------------------------------------

def blade_ring(z: float, wide: float, thick: float, fuller: float = 0.0, y_shift: float = 0.0) -> list:
	"""A section across a blade at height z: lens-shaped, wide along y and thick along x, with a fuller (a groove down
	the middle) as deep as the share given."""
	points = []
	# From one edge round the flat and back along the other side.
	across = [1.0, 0.75, 0.42, 0.18, 0.0, -0.18, -0.42, -0.75]
	for side in (1.0, -1.0):
		for a in (across if side > 0 else list(reversed(across))):
			t = 1.0 - abs(a)
			depth = thick * (t ** 0.6)
			if abs(a) < 0.3:
				depth *= 1.0 - fuller
			points.append(Vector((side * depth, y_shift + a * wide, z)))
	return points


def blade(w: Weapon, bottom: float, top: float, wide: float, thick: float, point: float, fuller_to: float,
		mat: str = "steel", taper: float = 0.8) -> None:
	"""A straight two-edged blade from bottom to top, narrowing by taper, the last point of it drawn to a point, with a
	fuller up to fuller_to of its length."""
	rings = []
	steps = 10
	for i in range(steps + 1):
		share = i / steps
		z = bottom + (top - point - bottom) * share
		rings.append(blade_ring(z, wide * (1.0 - (1.0 - taper) * share), thick, 0.55 if share < fuller_to else 0.0))
	for share in (0.35, 0.7, 0.92):
		z = top - point + point * share
		narrow = wide * taper * (1.0 - share ** 1.3)
		rings.append(blade_ring(z, max(narrow, 0.002), thick * (1.0 - share * 0.8)))
	rings.append([Vector((0, 0, top))])
	w.loft(rings, mat, smooth=False, tag="blade")


def wrapped(w: Weapon, bottom: float, top: float, radius: float, mat: str = "leather", turns: int = 9) -> None:
	"""A grip wrapped in strips: ridges all the way up."""
	profile = []
	steps = turns * 2
	for i in range(steps + 1):
		z = bottom + (top - bottom) * i / steps
		profile.append((z, radius * (1.08 if i % 2 else 0.96)))
	w.round(profile, mat, 10, tag="grip")


def haft(w: Weapon, bottom: float, top: float, low: float, high: float, mat: str = "dark_wood", bend: float = 0.0,
		sides: int = 8) -> None:
	"""A wooden haft, many-sided and tapering, bowed forward (towards +y) by bend at its middle."""
	rings = []
	steps = 12
	for i in range(steps + 1):
		share = i / steps
		z = bottom + (top - bottom) * share
		r = low + (high - low) * share
		y = bend * math.sin(math.pi * share)
		rings.append([Vector((math.cos(math.tau * k / sides) * r, y + math.sin(math.tau * k / sides) * r, z))
				for k in range(sides)])
	w.loft(rings, mat, smooth=True, tag="haft")


def pommel(w: Weapon, z: float, radius: float, mat: str = "gold") -> None:
	"""A wheel pommel: a thick disc with a raised boss on each face, and a button below."""
	profile = [(z - radius * 1.25, 0.0), (z - radius * 1.2, radius * 0.4), (z - radius * 0.9, radius * 0.75),
		(z - radius * 0.5, radius), (z + radius * 0.5, radius), (z + radius * 0.9, radius * 0.6), (z + radius, 0.0)]
	w.round(profile, mat, 12, axis="z", squash=(0.55, 1.0), tag="pommel")


def guard(w: Weapon, z: float, half: float, thick: float, high: float, droop: float, mat: str = "gold",
		ends: str = "") -> None:
	"""A crossguard across y, its arms drooping towards the blade's ends by droop, with knobs on the ends if asked."""
	rings = []
	steps = 10
	for i in range(steps + 1):
		y = -half + 2.0 * half * i / steps
		share = abs(y) / half
		lift = droop * share ** 2
		t = thick * (1.0 - 0.3 * share)
		h = high * (1.0 - 0.35 * share)
		rings.append([Vector((-t, y, z + lift - h / 2)), Vector((t, y, z + lift - h / 2)),
			Vector((t * 0.7, y, z + lift + h / 2)), Vector((-t * 0.7, y, z + lift + h / 2))])
	w.loft(rings, mat, smooth=False, tag="guard")
	if ends:
		for side in (-1.0, 1.0):
			w.ball(high * 0.75, (0, side * half, z + droop), ends, tag="knob")


def axe_head(w: Weapon, z: float, reach: float, high: float, beard: float, thick: float, side: float = 1.0,
		mat: str = "steel") -> None:
	"""An axe's blade out from the haft towards +y (or -y), thinning to the edge, its lower corner drawn down into a
	beard and the edge curved."""
	rings = []
	steps = 9
	for i in range(steps + 1):
		share = i / steps
		y = side * (0.022 + reach * share)
		t = thick * (1.0 - share) ** 0.9 + 0.0012
		up = high * 0.5 * (1.0 + 0.5 * share ** 2)
		down = high * 0.5 + beard * share ** 2.2
		# The edge bows out at its middle.
		y += side * 0.012 * math.sin(math.pi * 0.5 * share) * share
		rings.append([Vector((-t, y, z - down)), Vector((t, y, z - down)), Vector((t, y, z + up)), Vector((-t, y, z + up))])
	w.loft(rings, mat, smooth=False, tag="axe")


def socket(w: Weapon, z: float, high: float, radius: float, mat: str = "dark_iron") -> None:
	"""The iron round the haft where a head sits."""
	w.round([(z - high / 2, radius * 0.9), (z - high / 2 + 0.006, radius), (z + high / 2 - 0.006, radius),
		(z + high / 2, radius * 0.9), (z + high / 2, 0.0)], mat, 8, smooth=False, tag="socket")


# Weapons --------------------------------------------------------------------------------------------------------------

def sword() -> Weapon:
	w = Weapon("sword")
	wrapped(w, -0.085, 0.07, 0.017)
	pommel(w, -0.11, 0.028)
	guard(w, 0.08, 0.105, 0.013, 0.022, 0.018)
	w.round([(0.085, 0.016), (0.11, 0.012)], "dark_iron", 8, tag="ricasso")
	blade(w, 0.09, 0.78, 0.027, 0.0065, 0.13, 0.75)
	return w


def dagger() -> Weapon:
	w = Weapon("dagger")
	wrapped(w, -0.07, 0.05, 0.015, "dark_leather", 6)
	w.ball(0.02, (0, 0, -0.082), "iron", (1.0, 1.0, 0.8), tag="pommel")
	guard(w, 0.057, 0.055, 0.01, 0.016, 0.006, "iron")
	blade(w, 0.064, 0.36, 0.02, 0.0055, 0.09, 0.6)
	return w


def greatsword() -> Weapon:
	w = Weapon("greatsword")
	wrapped(w, -0.29, 0.06, 0.019, "leather", 16)
	pommel(w, -0.315, 0.034)
	guard(w, 0.08, 0.16, 0.016, 0.03, 0.03, "dark_iron", ends="gold")
	# Leather round the blunt foot of the blade, where a second grip goes.
	w.round([(0.1, 0.0), (0.1, 0.024), (0.2, 0.024), (0.2, 0.0)], "dark_leather", 8, squash=(0.6, 1.4), tag="ricasso")
	for z in (0.1, 0.2):
		w.round([(z - 0.008, 0.0), (z - 0.008, 0.028), (z + 0.008, 0.028), (z + 0.008, 0.0)], "gold", 8,
				squash=(0.6, 1.4), tag="band")
	blade(w, 0.09, 1.24, 0.036, 0.0075, 0.16, 0.7, taper=0.75)
	return w


def axe() -> Weapon:
	w = Weapon("axe")
	haft(w, -0.16, 0.6, 0.021, 0.017, bend=0.012)
	for z in (-0.1, -0.03, 0.04):
		w.round([(z - 0.006, 0.0), (z - 0.006, 0.023), (z + 0.006, 0.023), (z + 0.006, 0.0)], "dark_leather", 8, tag="wrap")
	socket(w, 0.46, 0.1, 0.03)
	axe_head(w, 0.46, 0.13, 0.05, 0.07, 0.013)
	# A short spike behind.
	w.loft([[Vector((-0.01, -0.03, 0.44)), Vector((0.01, -0.03, 0.44)), Vector((0.01, -0.03, 0.48)),
		Vector((-0.01, -0.03, 0.48))], [Vector((0, -0.075, 0.46))]], "dark_iron", smooth=False, tag="spike")
	return w


def great_axe() -> Weapon:
	w = Weapon("great_axe")
	haft(w, -0.38, 0.8, 0.023, 0.019)
	w.round([(-0.4, 0.0), (-0.4, 0.024), (-0.36, 0.027), (-0.33, 0.023), (-0.33, 0.0)], "iron", 8, tag="butt")
	wrapped(w, -0.32, -0.08, 0.025, "dark_leather", 10)
	socket(w, 0.66, 0.17, 0.034)
	for side in (1.0, -1.0):
		axe_head(w, 0.66, 0.17, 0.08, 0.06, 0.016, side)
	w.loft([[Vector((-0.012, -0.012, 0.75)), Vector((0.012, -0.012, 0.75)), Vector((0.012, 0.012, 0.75)),
		Vector((-0.012, 0.012, 0.75))], [Vector((0, 0, 0.9))]], "steel", smooth=False, tag="spike")
	return w


def hammer() -> Weapon:
	w = Weapon("hammer")
	haft(w, -0.18, 0.6, 0.023, 0.02)
	wrapped(w, -0.17, 0.02, 0.025, "leather", 7)
	# The head: a waisted block, a broad striking face towards +y and a beak behind.
	w.box((0.09, 0.13, 0.1), (0, 0.0, 0.47), "iron", bevel=0.008, tag="head")
	w.round([(0.065, 0.045), (0.12, 0.05), (0.13, 0.047)], "steel", 8, axis="y", at=Vector((0, 0, 0.47)), smooth=False,
			tag="face")
	w.loft([[Vector((-0.025, -0.065, 0.45)), Vector((0.025, -0.065, 0.45)), Vector((0.025, -0.065, 0.495)),
		Vector((-0.025, -0.065, 0.495))], [Vector((-0.004, -0.15, 0.43)), Vector((0.004, -0.15, 0.43)),
		Vector((0.004, -0.15, 0.44)), Vector((-0.004, -0.15, 0.44))]], "steel", smooth=False, tag="beak")
	w.box((0.1, 0.06, 0.02), (0, 0.0, 0.53), "gold", bevel=0.004, tag="band")
	return w


def maul() -> Weapon:
	w = Weapon("maul")
	haft(w, -0.36, 0.62, 0.025, 0.021)
	wrapped(w, -0.34, -0.06, 0.027, "dark_leather", 10)
	w.box((0.15, 0.3, 0.17), (0, 0.0, 0.64), "iron", bevel=0.018, tag="head")
	for side in (-1.0, 1.0):
		w.box((0.17, 0.035, 0.19), (0, side * 0.165, 0.64), "steel", bevel=0.01, tag="face")
		for dx in (-0.05, 0.05):
			for dz in (-0.055, 0.055):
				w.ball(0.008, (dx, side * 0.15, 0.64 + dz), "dark_iron", tag="rivet")
	w.box((0.16, 0.08, 0.04), (0, 0.0, 0.73), "gold", bevel=0.005, tag="band")
	w.loft([[Vector((-0.02, -0.02, 0.725)), Vector((0.02, -0.02, 0.725)), Vector((0.02, 0.02, 0.725)),
		Vector((-0.02, 0.02, 0.725))], [Vector((0, 0, 0.82))]], "dark_iron", smooth=False, tag="spike")
	return w


def spear() -> Weapon:
	w = Weapon("spear")
	haft(w, -0.75, 0.98, 0.017, 0.014, "wood")
	w.round([(-0.77, 0.0), (-0.77, 0.014), (-0.72, 0.018), (-0.72, 0.0)], "iron", 8, tag="butt")
	w.round([(0.94, 0.0), (0.94, 0.02), (1.03, 0.02), (1.03, 0.0)], "team", 8, tag="band")
	socket(w, 1.05, 0.08, 0.019)
	# A leaf-shaped head with a ridge down the middle.
	rings = []
	for share, wide in ((0.0, 0.012), (0.1, 0.03), (0.3, 0.038), (0.55, 0.03), (0.8, 0.016), (0.95, 0.005)):
		rings.append(blade_ring(1.09 + 0.24 * share, wide, 0.009 * (1.0 - share * 0.6)))
	rings.append([Vector((0, 0, 1.34))])
	w.loft(rings, "steel", smooth=False, tag="head")
	return w


def staff() -> Weapon:
	w = Weapon("staff")
	# Gnarled: the haft wanders a little and swells at knots.
	rings = []
	for i in range(25):
		share = i / 24
		z = -0.6 + 1.2 * share
		r = 0.02 + 0.004 * math.sin(share * 23.0) + (0.006 if i in (7, 15) else 0.0)
		off = Vector((0.006 * math.sin(share * 9.0), 0.006 * math.cos(share * 7.0), z))
		rings.append([off + Vector((math.cos(math.tau * k / 8) * r, math.sin(math.tau * k / 8) * r, 0)) for k in range(8)])
	w.loft(rings, "dark_wood", tag="haft")
	# Prongs of gold holding a stone of frost.
	for k in range(3):
		t = math.tau * k / 3
		base = Vector((math.cos(t) * 0.02, math.sin(t) * 0.02, 0.58))
		mid = Vector((math.cos(t) * 0.055, math.sin(t) * 0.055, 0.66))
		tip = Vector((math.cos(t) * 0.025, math.sin(t) * 0.025, 0.76))
		for a, b in ((base, mid), (mid, tip)):
			rings = [[a + Vector((math.cos(math.tau * j / 5) * 0.006, math.sin(math.tau * j / 5) * 0.006, 0)) for j in range(5)],
				[b + Vector((math.cos(math.tau * j / 5) * 0.005, math.sin(math.tau * j / 5) * 0.005, 0)) for j in range(5)]]
			w.loft(rings, "gold", tag="prong")
	w.loft([[Vector((0, 0, 0.6))], [Vector((math.cos(math.tau * k / 6) * 0.04, math.sin(math.tau * k / 6) * 0.04, 0.68)) for k in range(6)],
		[Vector((math.cos(math.tau * k / 6) * 0.03, math.sin(math.tau * k / 6) * 0.03, 0.74)) for k in range(6)],
		[Vector((0, 0, 0.8))]], "frost", smooth=False, tag="stone")
	return w


def club() -> Weapon:
	w = Weapon("club")
	rings = []
	for i in range(17):
		share = i / 16
		z = -0.1 + 1.3 * share
		r = 0.032 + 0.065 * share ** 1.4 + (0.012 if i in (9, 13) else 0.0)
		off = Vector((0.01 * math.sin(share * 6.0), 0.015 * math.sin(share * 4.0), z))
		rings.append([off + Vector((math.cos(math.tau * k / 9) * r, math.sin(math.tau * k / 9) * r * 0.92, 0)) for k in range(9)])
	rings.append([Vector((0.0, 0.0, 1.24))])
	w.loft(rings, "wood", tag="trunk")
	w.ball(0.065, (0.04, 0.06, 0.95), "stone", (1.0, 0.9, 1.1), tag="stone")
	for z in (0.9, 1.0):
		w.round([(z - 0.012, 0.0), (z - 0.012, 0.1), (z + 0.012, 0.1), (z + 0.012, 0.0)], "rope", 10, tag="rope")
	wrapped(w, -0.08, 0.2, 0.036, "dark_leather", 5)
	return w


def torch() -> Weapon:
	w = Weapon("torch")
	haft(w, -0.14, 0.33, 0.016, 0.022, "wood", sides=7)
	# Rags wound round the head, bound with cord, burnt at the top.
	w.round([(0.3, 0.024), (0.33, 0.04), (0.42, 0.042), (0.46, 0.036), (0.48, 0.0)], "linen", 9, tag="rags")
	for z in (0.335, 0.4):
		w.round([(z - 0.006, 0.0), (z - 0.006, 0.043), (z + 0.006, 0.043), (z + 0.006, 0.0)], "rope", 9, tag="cord")
	w.round([(0.44, 0.039), (0.47, 0.034), (0.49, 0.0)], "soot", 9, tag="char")
	for k in range(5):
		t = math.tau * k / 5
		w.ball(0.016, (math.cos(t) * 0.02, math.sin(t) * 0.02, 0.48 + 0.01 * (k % 2)), "ember", tag="ember")
	return w


def bow() -> Weapon:
	w = Weapon("bow")
	# A recurve: the limbs curve back towards -y and out again at the tips, thinning towards them.
	for side in (1.0, -1.0):
		rings = []
		for i in range(13):
			share = i / 12
			z = side * (0.05 + 0.5 * share)
			# Towards the archer (-y here, +z in the game), as the bow the hands hold.
			y = -(0.07 * share ** 1.5 - 0.06 * max(0.0, share - 0.8) * 5.0)
			t = 0.014 * (1.0 - share * 0.55)
			h = 0.017 * (1.0 - share * 0.5)
			rings.append([Vector((-h, y - t, z)), Vector((h, y - t, z)), Vector((h, y + t, z)), Vector((-h, y + t, z))])
		w.loft(rings, "dark_wood", tag="limb")
	w.round([(-0.07, 0.0), (-0.07, 0.019), (0.07, 0.019), (0.07, 0.0)], "leather", 8, squash=(1.0, 1.25), tag="grip")
	tip_y = -(0.07 - 0.06)
	w.loft([[Vector((-0.002, tip_y + 0.003, -0.55)), Vector((0.002, tip_y + 0.003, -0.55))],
		[Vector((-0.002, tip_y + 0.003, 0.55)), Vector((0.002, tip_y + 0.003, 0.55))]], "linen", cap=False, tag="string")
	return w


def main() -> None:
	args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
	folder = args[0] if args else os.path.join(os.path.dirname(os.path.abspath(__file__)), "out")
	only = args[1].split(",") if len(args) > 1 else None
	os.makedirs(folder, exist_ok=True)
	for make in (sword, dagger, greatsword, axe, great_axe, hammer, maul, spear, staff, club, torch, bow):
		if only and make.__name__ not in only:
			continue
		bpy.ops.wm.read_factory_settings(use_empty=True)
		_materials.clear()
		make().export(folder)


main()
