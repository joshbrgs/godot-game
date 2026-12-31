# Shields and helmets for the people with bones, made in Blender. Run headless:
#   blender -b --python art/blender/gear.py -- <folder for the .glb files> [names...]
# then bake them into art/models/weapons with tools/bake_gear.gd. Each stands where the one tools/build_models.gd used
# to make stood, so that they sit as before on the arm and the head (components/rigged_squad.gd):
# - Shields: the grip at the origin, the face towards +y here (-z in the game), up +z (+y in the game).
# - Helmets: on the head's bone, the face towards +y here, up +z; measured from CROWN, and narrower from side to side
#   (NARROW) than from front to back, like a head, with room under them for a mail coif (art/blender/outfits.py).
#
# Every part is its own clean shape: domes turned on a lathe, bands and strips that follow the dome, plates bent round
# the face with holes for the eyes, rolled rims, rivets. Then, as for outfits, weather() measures where dirt gathers
# and where edges are rubbed bright, for shaders/model.gdshader; that shows on metal and leather (not on bare wood),
# so the boards of a shield are faced with painted leather, as many were.
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import outfits  # noqa: E402
from outfits import _apply, _only, material, weather  # noqa: E402

outfits.PALETTE.update({
	"steel": ("a7b0b8", "STEEL", False, False),
	"pale": ("a9bcc0", "STEEL", False, False),
	"iron": ("7d858c", "IRON", False, False),
	"dark_iron": ("4b5157", "IRON", False, False),
	"gold": ("d6a53c", "STEEL", False, False),
	"wood": ("7a5735", "WOOD", False, False),
	"light_wood": ("8a6640", "WOOD", False, False),
	"dark_wood": ("4e3724", "WOOD", False, False),
	"paint": ("dcd8cc", "LEATHER", False, False),
	"hollow": ("1d1a18", "PLAIN", False, False),
	# A shade of the owner's colour: painted leather on shields, cloth on crests.
	"team": ("e8e8e8", "LEATHER", True, False),
	"team_cloth": ("e8e8e8", "CLOTH", True, False),
})

NARROW = 0.84
CROWN = Vector((0.0, -0.006, 0.0))
FRONT = Vector((0.0, 1.0, 0.0))

_parts = []


# Shapes -----------------------------------------------------------------------------------------------------------

def _object(name, mesh, colour, grain=None):
	data = bpy.data.meshes.new(name)
	mesh.to_mesh(data)
	mesh.free()
	obj = bpy.data.objects.new(name, data)
	bpy.context.collection.objects.link(obj)
	data.materials.append(material(colour))
	obj["grain"] = list(grain) if grain else []
	_parts.append(obj)
	return obj


def _outward(mesh, away):
	"""Turns every face to face away(face centre), a direction."""
	for face in mesh.faces:
		if face.normal.length > 0 and face.normal.dot(away(face.calc_center_median())) < 0:
			face.normal_flip()


def _finish(obj, thickness=0.0, bevel=0.0):
	if thickness:
		_apply(obj, "SOLIDIFY", thickness=thickness, offset=-1.0, use_even_offset=True)
	if bevel:
		_apply(obj, "BEVEL", width=bevel, segments=2, limit_method="ANGLE")
	return obj


def loft(rings, colour, away, closed=True, caps=False, grain=None, name="part"):
	"""A surface through rings of points, all the same number of them, or one point that closes it."""
	mesh = bmesh.new()
	made = [[mesh.verts.new(p) for p in ring] for ring in rings]
	for first, second in zip(made, made[1:]):
		n = max(len(first), len(second))
		for i in range(n if closed else n - 1):
			a, b = first[i % len(first)], first[(i + 1) % len(first)]
			c, d = second[(i + 1) % len(second)], second[i % len(second)]
			face = []
			for v in (a, b, c, d):
				if v not in face:
					face.append(v)
			if len(face) >= 3:
				mesh.faces.new(face)
	if caps:
		for ring in (made[0], made[-1]):
			if len(ring) > 2:
				mesh.faces.new(ring)
	mesh.normal_update()
	_outward(mesh, away)
	return _object(name, mesh, colour, grain)


def lathe(profile, colour, centre=CROWN, segments=36, narrow=NARROW, thickness=0.004, bevel=0.0015, name="dome"):
	"""Turned round the upright through centre: profile is (radius, height) from the bottom up, or (radius, height,
	narrowness) where that changes up the piece."""
	rings = []
	for point in profile:
		r, z = point[0], point[1]
		squeeze = point[2] if len(point) > 2 else narrow
		if r <= 1e-6:
			rings.append([centre + Vector((0, 0, z))])
			continue
		rings.append([centre + Vector((r * math.sin(a) * squeeze, r * math.cos(a), z))
			for a in (math.tau * i / segments for i in range(segments))])
	axis = lambda p: Vector((p.x - centre.x, p.y - centre.y, 0.0)).normalized() + Vector((0, 0, 0.001))
	return _finish(loft(rings, colour, axis, name=name), thickness, bevel)


def grid(point, colour, away, nu=24, nv=24, keep=None, thickness=0.003, bevel=0.0012, grain=None, name="plate"):
	"""A sheet through point(u, v), u and v from 0 to 1; keep(u, v) leaves out what is not wanted (holes)."""
	mesh = bmesh.new()
	verts = [[mesh.verts.new(point(i / nu, j / nv)) for j in range(nv + 1)] for i in range(nu + 1)]
	for i in range(nu):
		for j in range(nv):
			if keep and not keep((i + 0.5) / nu, (j + 0.5) / nv):
				continue
			face = []
			for v in (verts[i][j], verts[i + 1][j], verts[i + 1][j + 1], verts[i][j + 1]):
				if all((v.co - w.co).length > 1e-7 for w in face):
					face.append(v)
			if len(face) >= 3:
				mesh.faces.new(face)
	loose = [v for v in mesh.verts if not v.link_faces]
	bmesh.ops.delete(mesh, geom=loose, context="VERTS")
	mesh.normal_update()
	_outward(mesh, away)
	return _finish(_object(name, mesh, colour, grain), thickness, bevel)


def tube(path, radius, colour, closed=True, sides=8, name="rim"):
	"""Round in section along a path of points."""
	rings = []
	n = len(path)
	for i, p in enumerate(path):
		ahead = path[(i + 1) % n] if closed or i + 1 < n else p
		behind = path[(i - 1) % n] if closed or i > 0 else p
		tangent = (ahead - behind).normalized()
		side = tangent.cross(Vector((0, 0, 1)))
		if side.length < 0.1:
			side = tangent.cross(Vector((0, 1, 0)))
		side.normalize()
		up = side.cross(tangent).normalized()
		rings.append([p + (side * math.cos(a) + up * math.sin(a)) * radius for a in (math.tau * k / sides for k in range(sides))])
	if closed:
		rings.append(rings[0])
	centre_of = {}
	for i, ring in enumerate(rings):
		for q in ring:
			centre_of[q.to_tuple(6)] = path[i % n]
	away = lambda c: c - _nearest(path, c)
	obj = loft(rings, colour, away, caps=not closed, name=name)
	return _finish(obj, 0.0, 0.0)


def _nearest(path, c):
	return min(path, key=lambda p: (p - c).length)


def box(middle, size, colour, turn=None, bevel=0.3, grain=None, name="box"):
	mesh = bmesh.new()
	bmesh.ops.create_cube(mesh, size=1.0)
	frame = turn or Matrix.Identity(3)
	for v in mesh.verts:
		v.co = middle + frame @ Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
	obj = _object(name, mesh, colour, grain)
	return _finish(obj, 0.0, min(size) * bevel)


def rivet(at, normal, colour="iron", size=0.0055):
	"""A domed head, sunk a little into what it holds."""
	mesh = bmesh.new()
	bmesh.ops.create_uvsphere(mesh, u_segments=8, v_segments=5, radius=size)
	normal = normal.normalized()
	frame = normal.to_track_quat("Z", "Y").to_matrix()
	for v in mesh.verts:
		v.co = at + frame @ Vector((v.co.x, v.co.y, v.co.z * 0.55)) - normal * size * 0.15
	return _object("rivet", mesh, colour)


def cone(base, tip, radius, colour, sides=8, name="spike"):
	axis = (tip - base).normalized()
	frame = axis.to_track_quat("Z", "Y").to_matrix()
	ring = [base + frame @ Vector((math.cos(a) * radius, math.sin(a) * radius, 0)) for a in (math.tau * i / sides for i in range(sides))]
	away = lambda c: c - (base + axis * axis.dot(c - base))
	return _finish(loft([ring, [tip]], colour, away, caps=True, name=name), 0.0, 0.0)


def slab(outline, y, thickness, colour, grain=None, name="board"):
	"""A flat piece with this outline in x and z, from y to y + thickness."""
	mesh = bmesh.new()
	verts = [mesh.verts.new(Vector((x, y, z))) for x, z in outline]
	face = mesh.faces.new(verts)
	mesh.normal_update()
	if face.normal.y < 0:
		face.normal_flip()
	grown = bmesh.ops.extrude_face_region(mesh, geom=[face])
	moved = [g for g in grown["geom"] if isinstance(g, bmesh.types.BMVert)]
	bmesh.ops.translate(mesh, vec=Vector((0, thickness, 0)), verts=moved)
	bmesh.ops.recalc_face_normals(mesh, faces=mesh.faces[:])
	return _finish(_object(name, mesh, colour, grain), 0.0, min(thickness * 0.3, 0.002))


# On a helmet --------------------------------------------------------------------------------------------------------

def on_head(radius, angle, z, out=0.0):
	"""The point of a head-shaped round of this radius, angle round from the front (towards +x)."""
	return CROWN + Vector(((radius + out) * math.sin(angle) * NARROW, (radius + out) * math.cos(angle), z))


def head_normal(angle):
	return Vector((math.sin(angle) / NARROW, math.cos(angle), 0)).normalized()


def away_from_axis(c):
	return Vector((c.x - CROWN.x, c.y - CROWN.y, 0.0)) + Vector((0, 0, 1e-4))


def away_from_middle(middle):
	return lambda c: c - middle


def ogive(bottom, top, radius, sharp=1.8, full=0.6, rings=26):
	"""A pointed dome: radius at the bottom, a point at the top."""
	out = []
	for i in range(rings + 1):
		t = i / rings
		out.append((radius * max(0.0, 1 - t ** sharp) ** full, bottom + t * (top - bottom)))
	return out


def round_dome(bottom, height, radius, rings=20, lift=0.0):
	out = []
	for i in range(rings + 1):
		t = i / rings
		angle = t * math.pi / 2
		out.append((radius * math.cos(angle), bottom + height * math.sin(angle) + lift * t ** 4))
	return out


def radius_at(profile, z):
	for (r0, z0, *_), (r1, z1, *_) in zip(profile, profile[1:]):
		if z0 <= z <= z1:
			return r0 + (r1 - r0) * (z - z0) / max(z1 - z0, 1e-9)
	return profile[0][0] if z < profile[0][1] else 0.0


def band(profile, bottom, top, colour, out=0.004, thickness=0.004, segments=36, rivets_at=None, count=12, rivet_colour=None):
	"""A band round the dome, from bottom to top, standing out from it, with rivets round its middle."""
	steps = 4
	rings = [(radius_at(profile, max(z, profile[0][1])) + out, z) for z in (bottom + (top - bottom) * i / steps for i in range(steps + 1))]
	lathe(rings, colour, segments=segments, thickness=thickness, bevel=0.0012, name="band")
	if rivets_at is not None:
		r = radius_at(profile, max(rivets_at, profile[0][1])) + out
		for k in range(count):
			a = math.tau * (k + 0.5) / count
			rivet(on_head(r, a, rivets_at), head_normal(a), rivet_colour or colour)


def strip(profile, angle, bottom, top, width, colour, out=0.0045, taper=0.4, thickness=0.003, rivets=0, rivet_colour=None):
	"""A strip up the dome from bottom to top at this angle, as wide as width at the bottom."""
	def point(u, v):
		z = bottom + u * (top - bottom)
		r = max(radius_at(profile, z), 0.02) + out
		w = width * (1 - taper * u) / 2
		return on_head(r, angle + (v * 2 - 1) * w / r, z)
	grid(point, colour, away_from_axis, nu=12, nv=2, thickness=thickness, name="strip")
	for k in range(rivets):
		u = (k + 0.6) / (rivets + 0.4)
		z = bottom + u * (top - bottom)
		rivet(on_head(max(radius_at(profile, z), 0.02) + out, angle, z), head_normal(angle), rivet_colour or colour, 0.0045)


def comb(profile, colour, width=0.022, rise=0.008, thickness=0.004, low=0.14):
	"""A ridge from the brow over the top to the nape."""
	top = profile[-1][1]
	def point(u, v):
		# Over the top: u from the front band to the back band.
		s = u * 2 - 1
		side = 0.0 if s >= 0 else math.pi
		z = low + (1 - abs(s)) * (top - low)
		r = max(radius_at(profile, z), 0.0) + rise
		if r < 0.012:
			r = 0.012
		p = on_head(r, side, z if abs(s) > 0.02 else top + rise)
		return p + Vector(((v * 2 - 1) * width / 2, 0, 0))
	return grid(point, colour, lambda c: c - (CROWN + Vector((0, 0, low))), nu=28, nv=2, thickness=thickness, name="comb")


def face_plate(radius, angles, heights, colour, keep=None, thickness=0.004, nu=48, nv=28, name="guard", bevel=None):
	"""A plate bent round the face at this radius, between these angles and heights; keep makes its shape and holes,
	given the angle and the height."""
	a0, a1 = angles
	z0, z1 = heights
	def point(u, v):
		return on_head(radius, a0 + u * (a1 - a0), z0 + v * (z1 - z0))
	inside = (lambda u, v: keep(a0 + u * (a1 - a0), z0 + v * (z1 - z0))) if keep else None
	# What is cut to a shape is fine enough already; bevelled, it would be several times as heavy.
	edge = bevel if bevel is not None else (0.0 if keep else 0.0012)
	return grid(point, colour, away_from_axis, nu=nu, nv=nv, keep=inside, thickness=thickness, bevel=edge, name=name)


def rolled_edge(profile, z, colour, radius=0.0035, segments=36):
	r = radius_at(profile, z) + radius * 0.6
	tube([on_head(r, math.tau * k / segments, z) for k in range(segments)], radius, colour, name="edge")


# Helmets ----------------------------------------------------------------------------------------------------------

def helmet():
	"""The soldier's: a pointed steel cap on an iron brow band, with strips up it and a guard down the nose."""
	dome = ogive(0.086, 0.375, 0.158)
	lathe(dome, "steel")
	rolled_edge(dome, 0.087, "iron")
	band(dome, 0.088, 0.142, "iron", rivets_at=0.115, count=12)
	for angle in (0.0, math.pi / 2, math.pi, -math.pi / 2):
		strip(dome, angle, 0.142, 0.355, 0.02, "iron", rivets=3)
	nasal(0.145, 0.018, 0.034, 0.026, "iron")


def nasal(top, bottom, wide, narrow, colour, out=0.165, flare=0.0):
	def point(u, v):
		z = top + u * (bottom - top)
		w = (wide + (narrow - wide) * u + flare * u ** 3) / 2
		r = out + 0.004 * u
		return CROWN + Vector(((v * 2 - 1) * w, r - ((v * 2 - 1) * w) ** 2 * 1.5, z))
	grid(point, colour, lambda c: FRONT, nu=16, nv=4, thickness=0.006, bevel=0.0018, name="nasal")
	for z in (top - 0.012, top - 0.035):
		rivet(CROWN + Vector((0, out + 0.006, z)), FRONT, colour, 0.0045)


def helmet_kettle():
	"""Round, with a broad brim all round that turns down a little, for those who stand under arrows."""
	dome = round_dome(0.098, 0.215, 0.148)
	lathe(dome, "iron")
	band(dome, 0.095, 0.128, "dark_iron", rivets_at=0.112, count=10)
	comb(dome, "dark_iron", width=0.016, rise=0.005, thickness=0.003, low=0.13)
	# Narrow where it joins the dome, round at its edge.
	brim = [(0.149, 0.104, NARROW), (0.165, 0.099, 0.9), (0.19, 0.091, 0.96), (0.21, 0.083, 1.0), (0.222, 0.075, 1.0)]
	lathe(brim, "steel", thickness=0.003, bevel=0.001, name="brim")
	edge = [CROWN + Vector((0.2235 * math.sin(a), 0.2235 * math.cos(a), 0.0745)) for a in (math.tau * k / 64 for k in range(64))]
	tube(edge, 0.004, "steel", name="brim_edge")


def helmet_great():
	"""Shut all round: a flat-topped barrel with slits to see out of, holes to breathe, a gilded cross, and a crest in
	the owner's colour."""
	shell = [(0.150, -0.065), (0.1535, 0.0), (0.155, 0.12), (0.151, 0.236), (0.138, 0.262), (0.10, 0.281), (0.055, 0.29), (0.0, 0.292)]
	lathe(shell, "dark_iron", segments=40)
	rolled_edge(shell, -0.064, "dark_iron")
	r = 0.155
	# The slits: dark, either side of the cross, under the brow.
	for side in (-1, 1):
		face_plate(r + 0.0012, (side * 0.06, side * 0.78) if side > 0 else (side * 0.78, side * 0.06), (0.097, 0.112),
			"hollow", thickness=0.0008, nu=12, nv=2, name="slit")
	# Holes to breathe, low on the right.
	for i in range(4):
		for j in range(3):
			a = 0.38 + i * 0.09
			z = 0.0 + j * 0.022
			rivet(on_head(r, a, z, 0.0005), head_normal(a), "hollow", 0.0042)
	face_plate(r + 0.004, (-0.95, 0.95), (0.122, 0.148), "gold", thickness=0.003, nu=40, nv=3, name="brow")
	face_plate(r + 0.004, (-0.1, 0.1), (-0.06, 0.122), "gold", thickness=0.003, nu=4, nv=16, name="cross")
	for z in (-0.04, 0.0, 0.04, 0.08):
		rivet(on_head(r + 0.007, 0.0, z), FRONT, "gold", 0.004)
	for k in range(9):
		a = -0.85 + k * 0.2125
		rivet(on_head(r + 0.007, a, 0.135), head_normal(a), "gold", 0.0038)
	for k in range(16):
		a = math.tau * (k + 0.5) / 16
		rivet(on_head(0.151 + 0.001, a, 0.226), head_normal(a), "dark_iron", 0.004)
	# The crest: a fin from brow to nape.
	outline = []
	for i in range(21):
		y = -0.13 + 0.26 * i / 20
		outline.append((y, 0.288 + 0.075 * math.sqrt(max(0.0, 1 - (y / 0.132) ** 2))))
	outline += [(0.13, 0.282), (-0.13, 0.282)]
	mesh = bmesh.new()
	verts = [mesh.verts.new(CROWN + Vector((-0.011, y, z))) for y, z in outline[:-2]] + [mesh.verts.new(CROWN + Vector((-0.011, y, z))) for y, z in outline[-2:]]
	face = mesh.faces.new(verts)
	mesh.normal_update()
	grown = bmesh.ops.extrude_face_region(mesh, geom=[face])
	bmesh.ops.translate(mesh, vec=Vector((0.022, 0, 0)), verts=[g for g in grown["geom"] if isinstance(g, bmesh.types.BMVert)])
	bmesh.ops.recalc_face_normals(mesh, faces=mesh.faces[:])
	_finish(_object("crest", mesh, "team_cloth"), 0.0, 0.004)


def helmet_spectacle():
	"""Round, for the vikingr: a ridge over the top, and a guard round the eyes and down the nose."""
	dome = round_dome(0.098, 0.215, 0.149, lift=0.012)
	lathe(dome, "iron")
	band(dome, 0.095, 0.13, "dark_iron", rivets_at=0.113, count=12)
	comb(dome, "dark_iron", width=0.022, rise=0.007, thickness=0.004, low=0.13)
	eyes = ((-0.36, 0.05), (0.36, 0.05))
	def keep(a, z):
		for ea, ez in eyes:
			if ((a - ea) / 0.25) ** 2 + ((z - ez) / 0.03) ** 2 < 1:
				return False
		# Round under the eyes, and down the nose in the middle.
		return (abs(a) < 1.0 and z > 0.022 + 0.03 * abs(a) ** 2 - 0.02) or abs(a) < 0.085
	face_plate(0.1555, (-1.0, 1.0), (0.0, 0.1), "dark_iron", keep=keep, thickness=0.004, nu=80, nv=40)
	for a in (-0.82, 0.82):
		rivet(on_head(0.1555 + 0.004, a, 0.088), head_normal(a), "dark_iron", 0.0045)
	rivet(on_head(0.1555 + 0.004, 0.0, 0.088), FRONT, "dark_iron", 0.0045)


def helmet_dwarf():
	"""Broad and heavy: steel on a deep gilded band, a gilded ridge, a flared nose guard, and plates down the cheeks."""
	dome = [(0.16, 0.074)] + round_dome(0.1, 0.22, 0.16)
	lathe(dome, "steel", thickness=0.005)
	band(dome, 0.074, 0.136, "gold", out=0.005, thickness=0.005, rivets_at=0.105, count=14)
	for z in (0.079, 0.131):
		rolled_edge([(radius_at(dome, z) + 0.008, 0.0), (radius_at(dome, z) + 0.008, 1.0)], z, "gold", 0.003)
	comb(dome, "gold", width=0.03, rise=0.012, thickness=0.006, low=0.136)
	nasal(0.14, -0.01, 0.034, 0.03, "steel", out=0.168, flare=0.03)
	for side in (-1, 1):
		lo, hi = (0.95, 1.75) if side > 0 else (-1.75, -0.95)
		mid, half = (lo + hi) / 2, (hi - lo) / 2
		face_plate(0.172, (lo, hi), (-0.07, 0.085), "steel",
			keep=lambda a, z, mid=mid, half=half: z > -0.07 + 0.05 * ((a - mid) / half) ** 2, thickness=0.005, nu=36, nv=40, name="cheek")
		for a in (mid - half * 0.5, mid + half * 0.5):
			rivet(on_head(0.172 + 0.005, a, 0.07), head_normal(a), "gold", 0.0045)


def helmet_orc():
	"""Rough black iron, low on the brow, hammered out of plates and set with spikes."""
	random.seed(7)
	dome = round_dome(0.085, 0.215, 0.162, rings=10)
	shell = lathe(dome, "dark_iron", segments=11, thickness=0.006, bevel=0.0)
	for v in shell.data.vertices:
		v.co += Vector((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(-1, 1))) * 0.004
	crude = [(0.165, 0.062), (0.167, 0.112)]
	ring = lathe(crude, "iron", segments=11, thickness=0.008, bevel=0.0)
	for v in ring.data.vertices:
		v.co += Vector((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(-0.5, 0.5))) * 0.004
	for k in range(9):
		a = math.tau * (k + 0.3) / 9
		rivet(on_head(0.175, a, 0.087), head_normal(a), "iron", 0.0075)
	strip(dome, 0.0, 0.112, 0.29, 0.04, "iron", out=0.007, taper=0.6, thickness=0.005)
	base = CROWN + Vector((0, 0, 0.295))
	cone(base, base + Vector((0, 0, 0.12)), 0.026, "iron", 6)
	for side in (-1, 1):
		at = CROWN + Vector((side * 0.088, -0.02, 0.245))
		cone(at, at + Vector((side * 0.57, 0, 0.82)).normalized() * 0.11, 0.023, "iron", 6)
	at = CROWN + Vector((0, -0.1, 0.23))
	cone(at, at + Vector((0, -0.64, 0.77)).normalized() * 0.1, 0.022, "iron", 6)
	box(CROWN + Vector((0, 0.17, 0.065)), (0.034, 0.012, 0.08), "dark_iron", bevel=0.2, name="nasal")


def helmet_goblin():
	"""A small cap of leather gores, stitched, pulled down to the ears, under an iron band."""
	profile = []
	for i in range(15):
		t = i / 14
		profile.append((0.153 * (1 - t) ** 0.85 + 0.012 * t, 0.088 + t * 0.25))
	rings = []
	for r, z in profile:
		t = (z - 0.088) / 0.25
		lean = Vector((0, -0.045 * t ** 1.6, 0))
		rings.append([CROWN + lean + Vector((r * math.sin(a) * NARROW, r * math.cos(a), z)) for a in (math.tau * k / 32 for k in range(32))])
	cap = loft(rings, "leather", away_from_axis, name="cap")
	_finish(cap, 0.004, 0.0012)
	for g in range(4):
		a = math.tau * g / 4 + math.pi / 4
		path = []
		for r, z in profile[:-1]:
			t = (z - 0.088) / 0.25
			path.append(CROWN + Vector((0, -0.045 * t ** 1.6, 0)) + Vector(((r + 0.003) * math.sin(a) * NARROW, (r + 0.003) * math.cos(a), z)))
		tube(path, 0.0025, "dark_leather", closed=False, sides=5, name="seam")
	ring = [(0.157, 0.087), (0.158, 0.122)]
	lathe(ring, "iron", segments=9, thickness=0.004, bevel=0.0)
	for k in range(8):
		a = math.tau * (k + 0.5) / 8
		rivet(on_head(0.162, a, 0.105), head_normal(a), "iron", 0.006)


def helmet_elf():
	"""Smooth pale steel, pointed a little, on a gilded band cut in leaves; a swept crest and long leaf cheek guards."""
	dome = ogive(0.098, 0.335, 0.148, sharp=2.4, full=0.5)
	lathe(dome, "pale", segments=40)
	def leaf_band(u, v):
		a = math.tau * u
		top = 0.124 + 0.014 * max(0.0, math.cos(a * 8)) ** 3
		z = 0.096 + v * (top - 0.096)
		return on_head(radius_at(dome, z) + 0.003, a, z)
	grid(leaf_band, "gold", away_from_axis, nu=96, nv=3, thickness=0.003, name="leaves")
	rolled_edge(dome, 0.097, "gold", 0.0028)
	# The crest: swept back from the brow, past the nape.
	outline = [(0.07, 0.29), (0.02, 0.33), (-0.06, 0.37), (-0.15, 0.405), (-0.23, 0.43), (-0.2, 0.39), (-0.13, 0.32), (-0.06, 0.29)]
	mesh = bmesh.new()
	verts = [mesh.verts.new(CROWN + Vector((-0.006, y, z))) for y, z in outline]
	face = mesh.faces.new(verts)
	mesh.normal_update()
	grown = bmesh.ops.extrude_face_region(mesh, geom=[face])
	bmesh.ops.translate(mesh, vec=Vector((0.012, 0, 0)), verts=[g for g in grown["geom"] if isinstance(g, bmesh.types.BMVert)])
	bmesh.ops.recalc_face_normals(mesh, faces=mesh.faces[:])
	_finish(_object("crest", mesh, "gold"), 0.0, 0.003)
	for side in (-1, 1):
		lo, hi = (0.85, 1.6) if side > 0 else (-1.6, -0.85)
		mid, half = (lo + hi) / 2, (hi - lo) / 2
		def keep(a, z, mid=mid, half=half):
			# A leaf: widest near its top, to a point below.
			t = (0.11 - z) / 0.17
			return abs(a - mid) < half * max(0.0, math.sin(math.pi * min(max(t, 0.0), 1.0) ** 0.7 + 0.15))
		face_plate(0.158, (lo, hi), (-0.06, 0.11), "gold", keep=keep, thickness=0.003, nu=40, nv=60, name="cheek")


# Shields -----------------------------------------------------------------------------------------------------------

def grip(width=0.42):
	"""What the hand holds, behind the boards: an iron bar, wrapped in leather in the middle."""
	box(Vector((0, 0.03, -0.02)), (width, 0.03, 0.04), "dark_iron", bevel=0.2, name="grip_bar")
	path = [Vector((x, 0.03, -0.02)) for x in (-0.05, 0.05)]
	tube(path, 0.024, "leather", closed=False, sides=10, name="wrap")


def circle(radius, count=64, y=0.0, centre=(0.0, 0.0)):
	return [Vector((centre[0] + radius * math.sin(a), y, centre[1] + radius * math.cos(a))) for a in (math.tau * k / count for k in range(count))]


def shield():
	"""Round: boards faced with painted leather, a ring painted on it, an iron rim clamped on, and an iron boss."""
	front = 0.074
	random.seed(3)
	for i in range(6):
		x0, x1 = -0.3 + i * 0.1 + 0.0015, -0.3 + (i + 1) * 0.1 - 0.0015
		top, bottom = [], []
		for k in range(9):
			x = x0 + (x1 - x0) * k / 8
			z = math.sqrt(max(0.0, 0.297 ** 2 - x * x))
			top.append((x, z))
			bottom.append((x, -z))
		slab(top + bottom[::-1], 0.052 + random.uniform(-0.001, 0.001), 0.022, "wood" if i % 2 else "light_wood",
			grain=(0, 0, 1), name="board")
	slab([(p.x, p.z) for p in circle(0.296)], front, 0.004, "team", name="facing")
	inner, outer = circle(0.155, 64, front + 0.0058), circle(0.19, 64, front + 0.0058)
	loft([inner, outer], "paint", lambda c: FRONT, name="painted_ring")
	_finish(_parts[-1], 0.0012, 0.0)
	tube(circle(0.298, 72, 0.063), 0.0145, "iron", name="rim")
	for k in range(8):
		a = math.tau * (k + 0.5) / 8
		edge = Vector((math.sin(a), 0, math.cos(a)))
		box(edge * 0.284 + Vector((0, 0.079, 0)), (0.026, 0.004, 0.03), "iron", turn=Matrix.Rotation(-a, 3, "Y"), bevel=0.25, name="clamp")
		rivet(edge * 0.28 + Vector((0, 0.081, 0)), FRONT, "iron", 0.0045)
	boss = [(0.098, 0.0), (0.098, 0.003), (0.076, 0.005), (0.075, 0.022), (0.068, 0.04), (0.05, 0.056), (0.025, 0.064), (0.0, 0.066)]
	rings = [[Vector((r * math.sin(a), front + 0.004 + h, r * math.cos(a))) for a in (math.tau * k / 40 for k in range(40))]
		if r > 0 else [Vector((0, front + 0.004 + h, 0))] for r, h in boss]
	_finish(loft(rings, "iron", lambda c: Vector((c.x, 0.0, c.z)) + FRONT * 0.5, name="boss"), 0.003, 0.0012)
	for k in range(6):
		a = math.tau * k / 6
		rivet(Vector((0.087 * math.sin(a), front + 0.0085, 0.087 * math.cos(a))), FRONT, "iron", 0.0048)
	for x in (-0.13, 0.13):
		box(Vector((x, 0.042, -0.02)), (0.032, 0.018, 0.5), "dark_wood", bevel=0.2, grain=(0, 0, 1), name="brace")
	grip()


def _bent(outline_half, z_range, depth, colour, y, thickness, nu=18, nv=44, keep=None, grain=None, name="board", shift=0.0):
	"""A shield-shaped sheet, outline_half(z) wide either side, bent back by depth(x) at its edges."""
	z0, z1 = z_range
	def point(u, v):
		z = z0 + v * (z1 - z0)
		x = (u * 2 - 1) * outline_half(z)
		return Vector((x, y - depth(x) + shift, z))
	return grid(point, colour, lambda c: FRONT, nu=nu, nv=nv, keep=keep, thickness=thickness, bevel=0.0012, grain=grain, name=name)


def _edge(outline_half, z_range, depth, y, count=80):
	z0, z1 = z_range
	right = [z1 - (z1 - z0) * k / count for k in range(count + 1)]
	path = [Vector((outline_half(z), y - depth(outline_half(z)), z)) for z in right]
	path += [Vector((-outline_half(z), y - depth(outline_half(z)), z)) for z in right[-2:0:-1]]
	return path


def kite():
	"""Round at the top, to a point at the bottom, bent round the bearer; faced in the owner's colour with a pale
	cross, under an iron rim."""
	top, bottom, shoulder = 0.395, -0.46, 0.22
	def half(z):
		if z >= shoulder:
			return 0.235 * math.sqrt(max(0.0, 1 - ((z - shoulder) / (top - shoulder)) ** 2))
		return 0.235 * max(0.0, (z - bottom) / (shoulder - bottom)) ** 0.85
	depth = lambda x: 0.55 * x * x
	_bent(half, (bottom, top), depth, "wood", 0.076, 0.02, grain=(0, 0, 1))
	_bent(half, (bottom, top), depth, "team", 0.08, 0.004, name="facing")
	def cross(u, v, z0=-0.47, z1=0.305):
		return True
	def strip_v(u, v):
		z = -0.39 + v * (0.37 + 0.39)
		x = (u * 2 - 1) * 0.024
		return Vector((x, 0.0812 - depth(x), z))
	grid(strip_v, "paint", lambda c: FRONT, nu=2, nv=30, thickness=0.0012, bevel=0.0, name="cross")
	def strip_h(u, v):
		z = 0.17 + v * 0.045
		x = (u * 2 - 1) * min(0.19, half(z) - 0.02)
		return Vector((x, 0.0812 - depth(x), z))
	grid(strip_h, "paint", lambda c: FRONT, nu=16, nv=2, thickness=0.0012, bevel=0.0, name="cross")
	tube(_edge(half, (bottom, top), depth, 0.069), 0.011, "iron", name="rim")
	for z in (0.33, 0.12, -0.08, -0.26):
		for side in (-1, 1):
			x = side * (half(z) - 0.03)
			rivet(Vector((x, 0.082 - depth(x), z)), FRONT, "iron", 0.0045)
	for x in (-0.13, 0.13):
		box(Vector((x, 0.045 - depth(x), 0.1)), (0.03, 0.016, 0.5), "dark_wood", bevel=0.2, grain=(0, 0, 1), name="brace")
	for z in (0.2, -0.08):
		box(Vector((0, 0.05, z)), (min(0.3, 2 * half(z) - 0.06), 0.008, 0.035), "dark_leather", bevel=0.2, name="strap")
	grip(0.27)


def tower():
	"""The legionary's: as tall as a child, curved round the one behind it, gilded at its edges, across and down the
	middle, with a gilded boss."""
	half_width, top, bottom = 0.315, 0.88, -0.12
	half = lambda z: half_width
	depth = lambda x: 0.05 * (x / half_width) ** 2
	_bent(half, (bottom, top), depth, "wood", 0.11, 0.022, nu=24, nv=30, grain=(0, 0, 1))
	_bent(half, (bottom, top), depth, "team", 0.114, 0.004, nu=24, nv=30, name="facing")
	tube(_edge(half, (bottom, top), depth, 0.104, 60), 0.012, "gold", name="rim")
	def across(u, v):
		x = (u * 2 - 1) * (half_width - 0.01)
		return Vector((x, 0.1172 - depth(x), 0.36 + v * 0.045))
	grid(across, "gold", lambda c: FRONT, nu=30, nv=2, thickness=0.003, name="bar")
	def down(u, v):
		x = (u * 2 - 1) * 0.022
		return Vector((x, 0.1172 - depth(x), bottom + 0.02 + v * (top - bottom - 0.04)))
	grid(down, "gold", lambda c: FRONT, nu=2, nv=30, thickness=0.003, name="bar")
	boss = [(0.09, 0.0), (0.09, 0.003), (0.07, 0.006), (0.06, 0.03), (0.035, 0.048), (0.0, 0.054)]
	rings = [[Vector((r * math.sin(a), 0.117 + h, 0.38 + r * math.cos(a))) for a in (math.tau * k / 40 for k in range(40))]
		if r > 0 else [Vector((0, 0.117 + h, 0.38))] for r, h in boss]
	_finish(loft(rings, "gold", lambda c: Vector((c.x, 0.0, c.z - 0.38)) + FRONT * 0.5, name="boss"), 0.003, 0.0012)
	for x in (-0.24, -0.16, 0.16, 0.24):
		rivet(Vector((x, 0.12 - depth(x), 0.3825)), FRONT, "gold", 0.0045)
	for z in (0.8, 0.65, 0.15, 0.0):
		rivet(Vector((0, 0.12, z)), FRONT, "gold", 0.0045)
	for x in (-0.15, 0.15):
		box(Vector((x, 0.07 - depth(x), 0.38)), (0.03, 0.02, 0.9), "dark_wood", bevel=0.2, grain=(0, 0, 1), name="brace")
	grip()


def oathwall():
	"""Tall and rounded, faced with dark iron, rimmed and ribbed in gold, gold rivets all round."""
	middle, tall, wide = -0.17, 0.37, 0.225
	def half(z):
		t = min(abs((z - middle) / tall), 1.0)
		return wide * max(0.0, 1 - t ** 2.6) ** (1 / 2.6)
	depth = lambda x: 0.35 * x * x
	z_range = (middle - tall, middle + tall)
	_bent(half, z_range, depth, "wood", 0.076, 0.02, grain=(0, 0, 1))
	_bent(half, z_range, depth, "dark_iron", 0.08, 0.003, name="facing")
	tube(_edge(half, z_range, depth, 0.07), 0.011, "gold", name="rim")
	def rib(u, v):
		x = (u * 2 - 1) * 0.014
		return Vector((x, 0.0832 - depth(x), middle - tall + 0.03 + v * (2 * tall - 0.06)))
	grid(rib, "gold", lambda c: FRONT, nu=2, nv=30, thickness=0.004, name="rib")
	def bar(u, v):
		z = middle + 0.02 + v * 0.03
		x = (u * 2 - 1) * (half(z) - 0.012)
		return Vector((x, 0.0832 - depth(x), z))
	grid(bar, "gold", lambda c: FRONT, nu=20, nv=2, thickness=0.004, name="bar")
	for k in range(28):
		a = math.tau * (k + 0.5) / 28
		z = middle + (tall - 0.035) * math.cos(a)
		x = math.copysign(max(half(z) - 0.035, 0.0), math.sin(a))
		rivet(Vector((x, 0.084 - depth(x), z)), FRONT, "gold", 0.0042)
	for x in (-0.12, 0.12):
		box(Vector((x, 0.045, -0.17)), (0.03, 0.016, 0.6), "dark_wood", bevel=0.2, grain=(0, 0, 1), name="brace")
	grip(0.36)


GEAR = {
	"helmet": helmet, "helmet_kettle": helmet_kettle, "helmet_great": helmet_great, "helmet_spectacle": helmet_spectacle,
	"helmet_dwarf": helmet_dwarf, "helmet_orc": helmet_orc, "helmet_goblin": helmet_goblin, "helmet_elf": helmet_elf,
	"shield": shield, "kite": kite, "tower": tower, "oathwall": oathwall,
}


# Making each -------------------------------------------------------------------------------------------------------

def _project(obj):
	"""Where on the texture each point is, in metres: flat on each face, with the grain along the piece where it has
	one; tools/bake_gear.gd hands it on as ModelKit.PINNED."""
	data = obj.data
	layer = data.uv_layers.new(name="UVMap")
	grain = Vector(obj["grain"]) if len(obj["grain"]) else None
	for poly in data.polygons:
		n = poly.normal
		if grain and abs(n.dot(grain)) < 0.7:
			a = grain
			b = n.cross(grain).normalized()
		else:
			biggest = max(range(3), key=lambda i: abs(n[i]))
			a, b = [Vector(axis) for i, axis in enumerate(((1, 0, 0), (0, 1, 0), (0, 0, 1))) if i != biggest]
		for index in poly.loop_indices:
			co = data.vertices[data.loops[index].vertex_index].co
			layer.data[index].uv = (5.0 + co.dot(a), 5.0 + co.dot(b))


def build(folder, name):
	for obj in list(bpy.data.objects):
		bpy.data.objects.remove(obj, do_unlink=True)
	for data in list(bpy.data.meshes):
		bpy.data.meshes.remove(data)
	_parts.clear()
	GEAR[name]()
	for obj in _parts:
		_project(obj)
	_only(_parts[0])
	for obj in _parts:
		obj.select_set(True)
	bpy.context.view_layer.objects.active = _parts[0]
	bpy.ops.object.join()
	gear = bpy.context.view_layer.objects.active
	gear.name = name
	bpy.ops.object.shade_smooth_by_angle(angle=math.radians(38))
	weather(gear, None, reach=0.05, splash=False)
	_only(gear)
	os.makedirs(folder, exist_ok=True)
	bpy.ops.export_scene.gltf(filepath=os.path.join(folder, name + ".glb"), export_format="GLB", use_selection=True,
		export_yup=True, export_animations=False, export_extras=True, export_skins=False)
	print("GEAR %s: %d triangles" % (name, sum(len(p.vertices) - 2 for p in gear.data.polygons)))


if __name__ == "__main__":
	args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [os.path.join(os.getcwd(), "gear_out")]
	for name in args[1:] or GEAR:
		build(args[0], name)
