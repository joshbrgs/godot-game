# Builds the homes of the other peoples in Blender, for the Skarnhold Blender MCP: the Vikingr's turf-roofed halls, the
# Elves' hollow trees, the Dwarves' doors in the rock, the Orcs' hide huts and the Goblins' mounds. Run it with
# run_python, then export_all(folder). Each home has two tiers and stands alone or in a row, like the plain House
# (house.py): <people>_house_<tier>_<joined>.glb, where joined is a bit mask as in Building._goes_on(): 1 = the row goes on
# towards -x, 2 = towards +x, 0 = it stands alone. Bake each with tools/bake_blender_model.gd: one standing alone into
# art/models/buildings/<people>_house_<tier>.res, one in a row into art/models/buildings/joined/<people>_house_<tier>_<joined>.res,
# where data/factions/<people>.tres looks for them. Each people's keep has three tiers: <people>_keep_<tier>.glb, baked into
# art/models/buildings/<people>_keep_<tier>.res.
#
# On a joined side whatever runs along the row (a roof, a ridge of rock, a vault of hides or leaves) goes to the edge of the
# 4 m footprint with the same cross-section in every home of that tier, so the neighbours meet.
#
# Blender axes: x across, -y the front (the game's +z, where the door is), z up. Metres, at the size of people about 1.1 m tall.
import math
import os
import random
import sys

HERE = globals().get("HERE") or os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
	sys.path.insert(0, HERE)

import bmesh  # noqa: E402
import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import house  # noqa: E402
import props  # noqa: E402
from house import EDGE, door, window  # noqa: E402
from props import Props  # noqa: E402

house.PALETTE.update({
	"turf": ("5e6a3a", "THATCH", False),
	"dry_turf": ("7d7547", "THATCH", False),
	"dark_timber": ("3b2a1c", "WOOD", False),
	"birch": ("c9c0a8", "WOOD", False),
	"crag": ("6e6a63", "STONE", False),
	"light_crag": ("858078", "STONE", False),
	"moss_stone": ("6c7560", "STONE", False),
	"brass": ("b8913a", "IRON", False),
	"bark": ("5a4632", "WOOD", False),
	"elder_bark": ("6e5c49", "WOOD", False),
	"pale_wood": ("cdbb92", "WOOD", False),
	"leaves": ("5f8a4a", "THATCH", False),
	"dark_leaves": ("4b723c", "THATCH", False),
	"light_leaves": ("7ba45c", "THATCH", False),
	"hide": ("8a6a4a", "LEATHER", False),
	"pale_hide": ("a88a64", "LEATHER", False),
	"dark_hide": ("5e4632", "LEATHER", False),
	"fur": ("6a5848", "FUR", False),
	"bone": ("ddd3bc", "PLAIN", False),
	"daub": ("7a5e44", "PLASTER", False),
	"clay": ("8a6a4c", "PLASTER", False),
	"dark_clay": ("6a5038", "PLASTER", False),
	"moss": ("5c6b3a", "THATCH", False),
	"team_hide": ("e6e6e6", "LEATHER", True),
	"snow": ("e8ecee", "PLAIN", False),
	"team_slate": ("cfcfcf", "SHINGLES", True),
})

PEOPLES = ("vikingr", "elves", "dwarves", "orcs", "goblins")


class Kit(Props):
	def rod(self, a, b, radius, mat, segments=6, top=None, tag="rod"):
		"""A round post from point a to point b, narrowing to top at b if given."""
		a, b = Vector(a), Vector(b)
		bm = bmesh.new()
		bmesh.ops.create_cone(bm, cap_ends=True, segments=segments, radius1=radius, radius2=radius if top is None else top,
			depth=(b - a).length)
		turn = Vector((0, 0, 1)).rotation_difference((b - a).normalized()).to_matrix().to_4x4()
		bmesh.ops.transform(bm, matrix=Matrix.Translation((a + b) / 2.0) @ turn, verts=bm.verts)
		return self._object(bm, mat, tag)

	def bent(self, points, radius, mat, top=None, segments=6, tag="bent"):
		"""Rods through several points, narrowing along the way to top: tusks, horns and roots."""
		n = len(points) - 1
		for i in range(n):
			r0 = radius if top is None else radius + (top - radius) * i / n
			r1 = radius if top is None else radius + (top - radius) * (i + 1) / n
			self.rod(points[i], points[i + 1], r0, mat, segments, r1, tag)

	def rock(self, size, centre, mat, seed, turn=0.0, rough=0.2, smooth=1, tag="rock"):
		"""A faceted lump, each one different: rock, or leaves with smooth=2 and little rough."""
		rng = random.Random(seed)
		bm = bmesh.new()
		bmesh.ops.create_icosphere(bm, subdivisions=smooth, radius=0.5)
		for v in bm.verts:
			v.co *= 1.0 + rng.uniform(-rough, rough)
		frame = Matrix.Translation(Vector(centre)) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Diagonal((*size, 1.0))
		bmesh.ops.transform(bm, matrix=frame, verts=bm.verts)
		return self._object(bm, mat, tag)

	def dome(self, radius, height, centre, mat, segments=12, rings=5, rough=0.0, seed=0, tag="dome"):
		"""The top half of a ball, radius across and height up, standing on centre. rough makes it lumpy."""
		rng = random.Random(seed)
		bm = bmesh.new()
		bmesh.ops.create_uvsphere(bm, u_segments=segments, v_segments=rings * 2, radius=1.0)
		bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < -1e-4], context="VERTS")
		for v in bm.verts:
			if v.co.z > 0.05 and rough:
				v.co *= 1.0 + rng.uniform(-rough, rough)
		frame = Matrix.Translation(Vector(centre)) @ Matrix.Diagonal((radius, radius, height, 1.0))
		bmesh.ops.transform(bm, matrix=frame, verts=bm.verts)
		return self._object(bm, mat, tag)

	def vault(self, x0, x1, y, z, across, up, mat, segments=10, tag="vault"):
		"""Half of an upright ellipse, across wide each way and up high, run along x: a long roof of hides or leaves."""
		pts = [(y + across * math.cos(math.pi * i / segments), z + up * math.sin(math.pi * i / segments)) for i in range(segments + 1)]
		return self.prism(pts, x0, x1, mat, tag)

	def patch(self, centre, normal, size, mat, spin=0.0, tag="patch"):
		"""A flat lump lying on a surface with the given normal: a hide on a roof, a tuft of turf, a plate."""
		bm = bmesh.new()
		bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.5)
		turn = Vector((0, 0, 1)).rotation_difference(Vector(normal).normalized()).to_matrix().to_4x4()
		frame = Matrix.Translation(Vector(centre)) @ turn @ Matrix.Rotation(math.radians(spin), 4, "Z") @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
		bmesh.ops.transform(bm, matrix=frame, verts=bm.verts)
		return self._object(bm, mat, tag)

	def disc(self, radius, thick, centre, mat, segments=12, tag="disc"):
		"""A round plate facing -y: shields, round doors and windows."""
		return self.cylinder(radius, thick, centre, mat, "Y", segments, tag=tag)


def sides(joined, free):
	"""Where the home ends towards -x and +x: at the footprint's edge on a joined side, else at free."""
	return (-EDGE if joined & 1 else -free), (EDGE if joined & 2 else free)


def shield(k, x, y, z, radius=0.34):
	"""A round shield in the owner's colours on a wall facing -y."""
	k.disc(radius + 0.03, 0.04, (x, y + 0.01, z), "dark_iron", 14, "rim")
	k.disc(radius, 0.06, (x, y - 0.01, z), "team", 14, "shield")
	k.box((radius * 2 - 0.04, 0.07, 0.07), (x, y - 0.03, z), "dark_team", tag="band")
	k.disc(0.1, 0.12, (x, y - 0.04, z), "iron", 8, "boss")


def banner(k, x, y, base, top, drop=1.1, wide=0.5):
	k.rod((x, y, base), (x, y, top), 0.05, "timber", 6)
	k.box((wide + 0.1, 0.05, 0.05), (x, y - 0.0, top - 0.12), "timber", tag="crossbar")
	k.box((wide, 0.03, drop), (x, y - 0.03, top - 0.15 - drop / 2), "team_cloth", tag="banner")
	k.box((wide, 0.04, 0.12), (x, y - 0.04, top - 0.15 - drop * 0.82), "dark_team_cloth", tag="stripe")


# The Vikingr: a low hall of dark staves under a steep roof of turf, with carved beasts on the gables -------------------------

def keel(x, left, right, joined):
	"""0 in the middle of a hall or at an end that joins the next home, rising to 1 at a free end: where an upturned keel
	lifts, the walls draw in and the roof sweeps up."""
	u = (x - (left + right) / 2.0) / ((right - left) / 2.0)
	if (u < 0 and joined & 1) or (u > 0 and joined & 2):
		return 0.0
	return u * u


def plan_wall(k, xs, half, z0, top, mat, tag="walls"):
	"""Walls along x whose half width half(x) and top top(x) change along the way: a bowed hall."""
	bm = bmesh.new()
	rings = []
	for x in xs:
		w, t = half(x), top(x)
		rings.append([bm.verts.new(p) for p in ((x, -w, z0), (x, w, z0), (x, w, t), (x, -w, t))])
	for a, b in zip(rings, rings[1:]):
		for i in range(4):
			bm.faces.new((a[i], b[i], b[(i + 1) % 4], a[(i + 1) % 4]))
	bm.faces.new(rings[0])
	bm.faces.new(list(reversed(rings[-1])))
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	return k._object(bm, mat, tag)


def hull_roof(k, xs, run, low, ridge, thick, mat, across=6, round_=1.45, tag="roof"):
	"""A roof like an upturned hull: at each x it falls from ridge(x) to low(x) at y = +-run(x), rounded over the keel."""
	bm = bmesh.new()
	top, bot = [], []
	for x in xs:
		r, lo, hi = run(x), low(x), ridge(x)
		trow, brow = [], []
		for j in range(2 * across + 1):
			v = -1.0 + j / across
			z = lo + (hi - lo) * (1.0 - abs(v) ** round_)
			trow.append(bm.verts.new((x, r * v, z + thick)))
			brow.append(bm.verts.new((x, r * v, z)))
		top.append(trow)
		bot.append(brow)
	n = 2 * across
	for i in range(len(xs) - 1):
		for j in range(n):
			bm.faces.new((top[i][j], top[i][j + 1], top[i + 1][j + 1], top[i + 1][j]))
			bm.faces.new((bot[i][j], bot[i + 1][j], bot[i + 1][j + 1], bot[i][j + 1]))
		for j in (0, n):
			bm.faces.new((top[i][j], top[i + 1][j], bot[i + 1][j], bot[i][j]))
	for i in (0, len(xs) - 1):
		bm.faces.new(top[i] + list(reversed(bot[i])))
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	return k._object(bm, mat, tag)


def longhall(k, left, right, half_y, floor, course, eave, slope, over, bow, joined, seed):
	"""A Vikingr hall along x: bowed walls of dark staves under a roof of turf like an upturned boat, its keel rising to
	carved beasts at each free end. Returns how wide the walls are, and how high the eaves, at any x."""
	samples = max(12, int((right - left) * 5))
	xs = [left + (right - left) * i / samples for i in range(samples + 1)]
	c = lambda x: keel(x, left, right, joined)  # noqa: E731
	wall = lambda x: half_y * (1.0 - 0.13 * c(x))  # noqa: E731
	eave_at = lambda x: eave + bow * 0.3 * c(x)  # noqa: E731
	ridge = lambda x: eave + half_y * slope + bow * c(x)  # noqa: E731
	run = lambda x: wall(x) + over * (1.0 - 0.25 * c(x))  # noqa: E731
	low = lambda x: eave_at(x) - over * slope * (1.0 - 0.4 * c(x))  # noqa: E731
	thick = 0.38

	plan_wall(k, xs, lambda x: wall(x) + 0.1, 0.0, lambda x: floor, "dark_stone", "footing")
	plan_wall(k, xs, wall, floor, eave_at, "dark_timber", "walls")
	if course:
		plan_wall(k, xs, lambda x: wall(x) + 0.04, floor, lambda x: floor + course, "stone", "course")
	# Upright staves along the bowed walls, each turned to follow it.
	for i in range(samples):
		xa, xb = xs[i], xs[i + 1]
		xm = (xa + xb) / 2
		for side in (-1.0, 1.0):
			ya, yb = side * wall(xa), side * wall(xb)
			turn = math.degrees(math.atan2(yb - ya, xb - xa))
			length = ((xb - xa) ** 2 + (yb - ya) ** 2) ** 0.5
			bottom = floor + course
			hi = eave_at(xm) - 0.12
			k.box((length - 0.03, 0.05, hi - bottom), (xm, side * (wall(xm) + 0.025), (hi + bottom) / 2), "timber" if i % 2 else "wood",
				("Z", turn), tag="stave")
			k.box((length + 0.01, 0.12, 0.16), (xm, side * (wall(xm) + 0.05), eave_at(xm) - 0.08), "timber", ("Z", turn), tag="plate")
	hull_roof(k, xs, run, low, ridge, thick, "turf")
	up = thick
	# The keel along the ridge, and birch boards that hold the turf at the eaves.
	for i in range(samples):
		xa, xb = xs[i], xs[i + 1]
		k.beam((xa, 0.0, ridge(xa) + up - 0.02), (xb, 0.0, ridge(xb) + up - 0.02), 0.34, "dry_turf", 0.3)
		for side in (-1.0, 1.0):
			k.beam((xa, side * (run(xa) + 0.03), low(xa) + 0.1), (xb, side * (run(xb) + 0.03), low(xb) + 0.1), 0.06, "birch", 0.26)
	rng = random.Random(seed)
	for side in (-1.0, 1.0):
		for i in range(int((right - left) * 1.2)):
			x = left + 0.3 + (right - left - 0.6) * (i + rng.uniform(0.1, 0.9)) / int((right - left) * 1.2)
			v = rng.uniform(0.25, 0.85)
			z = low(x) + (ridge(x) - low(x)) * (1.0 - v ** 1.45) + up + 0.02
			normal = (0.0, side * (ridge(x) - low(x)) * 1.45 * v ** 0.45 / run(x), 1.0)
			k.patch((x, side * run(x) * v, z), normal, (rng.uniform(0.5, 0.9), rng.uniform(0.35, 0.55), 0.05),
				("dry_turf", "moss", "turf")[i % 3], rng.uniform(0, 180), "tuft")
	for end, s in ((2, 1.0), (1, -1.0)):
		x = right if s > 0 else left
		if joined & end:
			for t in (-1.0, 1.0):
				k.beam((s * (EDGE - 0.08), t * (run(x) - 0.05), low(x) + up + 0.02), (s * (EDGE - 0.08), 0.0, ridge(x) + up + 0.04), 0.12, "dark_timber", 0.08)
			continue
		w, e, r = wall(x), eave_at(x), ridge(x)
		k.prism([(-w, e), (w, e), (0.0, r)], min(x, x - s * 0.2), max(x, x - s * 0.2), "dark_timber", "gable")
		k.box((0.22, 0.22, e - floor), (x - s * 0.06, -w + 0.04, (e + floor) / 2), "timber", tag="cornerpost")
		k.box((0.22, 0.22, e - floor), (x - s * 0.06, w - 0.04, (e + floor) / 2), "timber", tag="cornerpost")
		fx = x + s * 0.03
		for j in range(-3, 4):
			yj = j * w * 0.26
			top = r - abs(yj) / w * (r - e) - 0.1
			if top > e + 0.1:
				k.box((0.05, w * 0.24, top - e), (fx, yj, (top + e) / 2), "timber" if j % 2 else "wood", tag="gableboard")
		window(k, fx, 0.0, e + (r - e) * 0.35, "x+" if s > 0 else "x-", 0.32 * half_y / 1.4, 0.3 * half_y / 1.4, False)
		# Barge boards that cross over the keel and end in the heads of beasts, like the prows of ships.
		bx = x + s * 0.22
		g = half_y / 1.4
		lo_end = low(x)
		for t in (-1.0, 1.0):
			start = Vector((bx, t * (run(x) + 0.02), lo_end + 0.14))
			cross = Vector((bx, -t * 0.42 * g, r + up + 0.42 * g + 0.04))
			k.beam(start, cross, 0.09 * g, "wood", 0.3 * g)
			neck = cross + Vector((s * 0.12 * g, -t * 0.2 * g, 0.42 * g))
			k.beam(cross, neck, 0.12 * g, "wood", 0.18 * g)
			k.box((0.14 * g, 0.4 * g, 0.18 * g), neck + Vector((s * 0.05 * g, -t * 0.14 * g, 0.03)), "wood", ("X", t * 18.0), tag="head")
			k.box((0.06 * g, 0.12 * g, 0.2 * g), neck + Vector((s * 0.02, t * 0.02, 0.16 * g)), "team", tag="mane")
			k.box((0.16 * g, 0.06 * g, 0.06 * g), neck + Vector((0, -t * 0.08 * g, 0.09 * g)), "gold", tag="eye")
	return wall, eave_at, ridge, up


def vikingr(k, tier, joined):
	big = tier == 2
	left, right = sides(joined, 1.85)
	mid, width = (left + right) / 2.0, right - left
	half_y = 1.55 if big else 1.4
	floor = 0.3
	eave = 2.25 if big else 1.9
	wall, eave_at, ridge, up = longhall(k, left, right, half_y, floor, 0.7 if big else 0.0, eave, 1.05 if big else 1.1, 0.4,
		0.6 if big else 0.5, joined, tier * 7 + joined)

	# The door, under a little gabled porch that comes out of the roof, and shields hung along the wall.
	door_x = mid - width * 0.18
	front = -wall(door_x) - 0.05
	door(k, door_x, front, -1, 0.72, 1.25 if not big else 1.35, floor - 0.02)
	porch_eave = 1.55 if not big else 1.75
	half_porch = 0.66
	porch_ridge, _ = gable_y(k, front - 0.44, front + 0.35, half_porch, porch_eave, 1.05, 0.12, 0.22, "turf", door_x)
	for s in (-1.0, 1.0):
		k.rod((door_x + s * 0.58, front - 0.36, 0.0), (door_x + s * 0.58, front - 0.36, porch_eave), 0.08, "wood", 8)
		k.box((0.22, 0.22, 0.12), (door_x + s * 0.58, front - 0.36, 0.06), "dark_stone", tag="padstone")
		k.beam((door_x + s * 0.58, front - 0.36, porch_eave - 0.4), (door_x + s * 0.58, front - 0.1, porch_eave), 0.08, "timber", 0.08)
	k.box((half_porch * 2 + 0.1, 0.12, 0.14), (door_x, front - 0.36, porch_eave - 0.05), "timber", tag="porchbeam")
	porch_gable(k, door_x, front - 0.4, half_porch, porch_eave, porch_ridge)
	shields = [door_x + 1.0, door_x + 1.75] if not big else [door_x + 1.0, door_x + 1.72, door_x - 1.0]
	for x in shields:
		if left + 0.35 < x < right - 0.35:
			shield(k, x, -wall(x) - 0.07, 1.3 if not big else 1.6)
	wx = mid + width * 0.38
	if left + 0.4 < wx < right - 0.4:
		window(k, wx, -wall(wx) - 0.05, 1.15 if not big else 1.4, -1, 0.34, 0.3, True)

	# Behind: a louvre for the smoke on the keel, a window and a woodpile.
	lx = mid + width * 0.18
	k.box((0.5, 0.5, 0.4), (lx, 0, ridge(lx) + up + 0.12), "dark_timber", tag="louvre")
	for s in (-1.0, 1.0):
		k.box((0.66, 0.4, 0.06), (lx, s * 0.16, ridge(lx) + up + 0.4), "wood", ("X", s * 32.0), tag="louvreroof")
	bx = mid - width * 0.2
	window(k, bx, wall(bx) + 0.05, 1.15 if not big else 1.45, 1, 0.34, 0.3, False)
	house.woodpile(k, mid + width * 0.12, wall(mid) + 0.3, min(width - 1.0, 1.6))
	if big and not joined & 1:
		banner(k, left + 0.1, -half_y - 0.3, 0.0, 3.1, 1.0, 0.45)


def gable_y(k, y0, y1, half_x, eave, slope, over_eave, thick, mat, x):
	"""A small roof with its ridge along y, centred on x. Returns its ridge and how thick it is upright."""
	run = half_x + over_eave
	ridge = eave + half_x * slope
	low = ridge - run * slope
	up = thick * (1.0 + slope * slope) ** 0.5
	for side in (-1.0, 1.0):
		pts = [(x, ridge), (x + side * run, low), (x + side * run, low + up), (x, ridge + up)]
		k.slab_y(pts, y0, y1, mat, "porchroof")
	return ridge, up


def porch_gable(k, x, y, half_x, eave, ridge):
	"""The open front of a porch: a carved board under its roof and a beast's head at the top."""
	for t in (-1.0, 1.0):
		k.beam((x + t * (half_x + 0.1), y, eave - 0.05), (x, y, ridge + 0.12), 0.08, "wood", 0.24)
	k.box((0.14, 0.34, 0.16), (x, y - 0.18, ridge + 0.22), "wood", ("X", -15.0), tag="head")
	k.box((0.16, 0.06, 0.06), (x, y - 0.24, ridge + 0.3), "gold", tag="eye")


# The Elves: a living tree, asked to grow hollow, with a door between its roots ----------------------------------------------

def tree(k, at, girth, trunk, seed, door_too=True, crown=1.0):
	"""An elder tree on at, girth thick at the foot and trunk high to where it branches, with a door at -y."""
	rng = random.Random(seed)
	ax, ay = at
	k.cylinder(girth * 1.3, 0.6, (ax, ay, 0.0), "bark", segments=10, top=girth * 0.95, tag="flare")
	k.cylinder(girth * 0.95, trunk - 0.6, (ax, ay, 0.6), "elder_bark", segments=10, top=girth * 0.72, tag="trunk")
	# Roots, all round but in front of the door.
	for i in range(7):
		a = math.tau * (i + 0.5) / 7.0 + rng.uniform(-0.15, 0.15)
		if door_too and abs(math.atan2(math.sin(a - math.pi * 1.5), math.cos(a - math.pi * 1.5))) < 0.55:
			continue
		out = Vector((math.cos(a), math.sin(a), 0.0))
		base = Vector((ax, ay, 0.0))
		k.bent([base + out * girth * 0.8 + Vector((0, 0, 0.9)), base + out * girth * 1.35 + Vector((0, 0, 0.35)),
			base + out * girth * 1.75 + Vector((0, 0, 0.02))], 0.18, "bark", 0.08, 6, "root")
	# Branches that hold up the leaves.
	top = Vector((ax, ay, trunk))
	crowns = []
	boughs = 5 if crown == 1.0 else 8
	for i in range(boughs):
		a = math.tau * i / boughs + seed
		out = Vector((math.cos(a), math.sin(a), 0.0))
		end = top + out * girth * rng.uniform(1.1, 1.5) * crown ** 0.5 + Vector((0, 0, rng.uniform(0.5, 0.9) * crown))
		k.bent([top - Vector((0, 0, 0.5)) + out * girth * 0.4, top + out * girth * 0.8 + Vector((0, 0, 0.2)), end], 0.14, "elder_bark", 0.06, 6, "branch")
		crowns.append(end)
	leaves = ("leaves", "dark_leaves", "light_leaves")
	for i, c in enumerate(crowns):
		s = rng.uniform(1.4, 1.8) * crown
		k.rock((s, s, s * 0.8), c + Vector((0, 0, 0.1)), leaves[i % 3], seed * 11 + i, rng.uniform(0, 90), 0.12, 2, "leaves")
	k.rock((2.4 * crown, 2.4 * crown, 1.7 * crown), top + Vector((0, 0, 1.0 * crown)), "light_leaves", seed * 13, 0, 0.1, 2, "crown")
	if not door_too:
		return
	# The door: pale wood under a pointed arch of living wood, with a leaf in the owner's colour above it.
	fy = ay - girth * 1.05
	k.box((0.56, 0.2, 0.86), (ax, fy, 0.1 + 0.43), "pale_wood", tag="door")
	for s in (-1.0, 1.0):
		k.box((0.34, 0.19, 0.08), (ax + s * 0.13, fy, 1.02), "pale_wood", ("Y", s * 38.0), tag="doorpoint")
		k.bent([(ax + s * 0.42, fy - 0.12, 0.0), (ax + s * 0.36, fy - 0.1, 0.95), (ax, fy - 0.06, 1.35)], 0.07, "bark", 0.05, 6, "arch")
	k.box((0.04, 0.22, 0.6), (ax, fy - 0.02, 0.55), "bark", tag="doorjoin")
	k.box((0.08, 0.24, 0.08), (ax + 0.14, fy - 0.03, 0.55), "brass", tag="handle")
	k.box((0.22, 0.04, 0.36), (ax, fy - 0.12, 1.55), "team", ("Y", 45.0), tag="leaf")
	k.box((0.7, 0.4, 0.06), (ax, fy - 0.3, 0.03), "moss_stone", tag="step")
	# Lit windows grown into the trunk.
	for s, z in ((-1.0, 1.0), (1.0, 1.5)) + (((-1.0, 2.4), (1.0, 2.7)) if trunk > 2.6 else ()):
		a = -math.pi / 2 + s * 0.85
		r = girth * (0.95 - 0.23 * (z - 0.6) / max(trunk - 0.6, 0.1)) + 0.02
		k.box((0.24, 0.1, 0.36), (ax + math.cos(a) * r, ay + math.sin(a) * r, z), "window", ("Z", math.degrees(a) + 90.0), tag="window")
		k.box((0.32, 0.08, 0.06), (ax + math.cos(a) * (r + 0.04), ay + math.sin(a) * (r + 0.04), z - 0.22), "pale_wood", ("Z", math.degrees(a) + 90.0), tag="sill")


def gallery(k, at, z, radius):
	"""A ring of pale wood round a trunk, with a rail and a band in the owner's colours, and lanterns under it."""
	ax, ay = at
	k.cylinder(radius, 0.12, (ax, ay, z), "pale_wood", segments=14, top=radius, tag="gallery")
	k.cylinder(radius * 0.7, 0.3, (ax, ay, z - 0.3), "pale_wood", segments=14, top=radius, tag="bracket")
	n = 12
	for i in range(n):
		a = math.tau * i / n
		p = Vector((ax + math.cos(a) * (radius - 0.06), ay + math.sin(a) * (radius - 0.06), z + 0.12))
		k.rod(p, p + Vector((0, 0, 0.42)), 0.03, "pale_wood", 5)
		b = Vector((ax + math.cos(a + math.tau / n) * (radius - 0.06), ay + math.sin(a + math.tau / n) * (radius - 0.06), z + 0.54))
		k.rod(p + Vector((0, 0, 0.42)), b, 0.035, "pale_wood", 5)
		k.rod(p + Vector((0, 0, 0.22)), b - Vector((0, 0, 0.2)), 0.035, "team", 4)
		if i % 3 == 1:
			lp = Vector((ax + math.cos(a) * (radius - 0.15), ay + math.sin(a) * (radius - 0.15), z - 0.05))
			k.rod(lp, lp - Vector((0, 0, 0.25)), 0.01, "brass", 4)
			k.box((0.12, 0.12, 0.16), lp - Vector((0, 0, 0.33)), "ember", tag="lantern")


def elves(k, tier, joined):
	big = tier == 2
	trunk = 3.3 if big else 2.5
	if not joined:
		k.cylinder(1.55, 0.15, (0, 0, 0), "moss_stone", segments=12, tag="ground")
		tree(k, (0.0, 0.1), 0.9, trunk, 3 + tier)
		if big:
			gallery(k, (0.0, 0.1), 2.15, 1.32)
		return
	# Trees that have grown together; what is between them is woven of living branches under one roof of leaves.
	left, right = sides(joined, 1.6)
	mid, width = (left + right) / 2.0, right - left
	high = 2.2 if big else 1.45
	k.box((width, 2.8, 0.15), (mid, 0, 0.075), "moss_stone", tag="ground")
	k.box((width, 1.5, high), (mid, 0.15, 0.15 + high / 2), "birch", tag="walls")
	for i in range(8):
		x = left + width * i / 7.0
		for y in (-0.62, 0.92):
			lean = 0.3 if i % 2 else -0.3
			k.rod((x, y, 0.15), (min(max(x + lean, left), right), y, high + 0.2), 0.06, "bark", 5)
	for y in (-0.6, 0.9):
		k.rod((left, y, high * 0.5), (right, y, high * 0.55), 0.05, "bark", 5)
	k.vault(left, right, 0.15, high + 0.1, 1.05, 0.95, "leaves", 10, "vault")
	for i in range(4):
		x = left + width * (i + 0.5) / 4
		k.rock((1.2, 1.3, 0.8), (x, 0.15 + (0.3 if i % 2 else -0.3), high + 0.75), ("dark_leaves", "light_leaves")[i % 2], 50 + i + joined * 5, 30 * i, 0.12, 2, "leaves")
	for x in (1.05, -1.45):
		if left < x < right:
			k.box((0.3, 0.1, 0.45), (x, -0.62, 0.75), "window", tag="window")
			if big:
				k.box((0.3, 0.1, 0.45), (x, -0.62, 1.6), "window", tag="window")
	tree(k, (-0.25, -0.5), 0.82, high + 0.9 + (0.3 if big else 0.0), joined + tier)
	if big:
		gallery(k, (-0.25, -0.5), high + 0.05, 1.15)


# The Dwarves: a door like a wheel in a front of cut stone, in the foot of a crag ----------------------------------------------

def crag(k, at, wide, high, seed):
	"""Rock in steps, each smaller and turned against the one below."""
	rng = random.Random(seed)
	x, y = at
	z = 0.0
	size = wide
	for i in range(4):
		h = high * (0.34, 0.28, 0.22, 0.16)[i]
		k.rock((size * 2.0, size * 1.8, h * 2.0), (x + rng.uniform(-0.12, 0.12) * i, y + rng.uniform(-0.1, 0.1) * i, z + h * 0.55),
			("crag", "light_crag")[(i + seed) % 2], seed * 5 + i, rng.uniform(0, 60), 0.18, 1, "crag")
		z += h
		size *= 0.8
	for i in range(5):
		a = math.tau * i / 5.0 + seed
		k.rock((wide * 0.7, wide * 0.6, wide * 0.5), (x + math.cos(a) * wide * 0.95, y + math.sin(a) * wide * 0.8, 0.1), "crag",
			seed * 9 + i, rng.uniform(0, 90), 0.25, 1, "boulder")


def stone_front(k, x, y, wide, high, big):
	"""Cut stone in front of the rock: pilasters, a cornice with runes of gold, and the owner's colour in a band."""
	k.box((wide + 0.2, 0.75, 0.22), (x, y, 0.11), "dark_stone", tag="plinth")
	k.box((wide, 0.55, high), (x, y + 0.05, high / 2), "stone", tag="front")
	for s in (-1.0, 1.0):
		k.box((0.36, 0.66, high + 0.06), (x + s * (wide / 2 - 0.05), y, high / 2), "pale_stone", tag="pilaster")
		k.box((0.46, 0.72, 0.16), (x + s * (wide / 2 - 0.05), y, high - 0.04), "pale_stone", tag="capital")
		k.box((0.46, 0.72, 0.2), (x + s * (wide / 2 - 0.05), y, 0.32), "pale_stone", tag="base")
	k.box((wide + 0.3, 0.8, 0.24), (x, y - 0.02, high + 0.12), "pale_stone", tag="cornice")
	k.box((wide - 0.3, 0.6, 0.12), (x, y - 0.02, high - 0.2), "team", tag="band")
	for i in range(9):
		k.box((0.08, 0.04, 0.12 if i % 2 else 0.08), (x - wide / 2 + 0.3 + (wide - 0.6) * i / 8, y - 0.43, high + 0.12), "gold", tag="rune")
	# A stepped parapet over it.
	k.box((wide * 0.75, 0.5, 0.3), (x, y + 0.08, high + 0.39), "stone", tag="parapet")
	k.box((wide * 0.35, 0.5, 0.26), (x, y + 0.08, high + 0.67), "pale_stone", tag="parapet")
	k.disc(0.16, 0.06, (x, y - 0.2, high + 0.6), "gold", 8, "sun")


def wheel_door(k, x, y, centre_z, radius):
	k.disc(radius + 0.13, 0.7, (x, y, centre_z), "pale_stone", 16, "surround")
	k.disc(radius, 0.74, (x, y, centre_z), "wood", 16, "door")
	for dz in (-0.25, 0.22):
		w = 2 * (radius * radius - dz * dz) ** 0.5
		k.box((w, 0.06, 0.07), (x, y - 0.39, centre_z + dz), "dark_iron", tag="strap")
	k.disc(0.12, 0.8, (x, y, centre_z), "dark_iron", 8, "hub")
	k.disc(0.06, 0.84, (x + radius * 0.6, y, centre_z), "gold", 8, "knob")
	k.box((radius * 2 + 0.6, 0.6, 0.12), (x, y - 0.25, 0.06), "pale_stone", tag="step")


def grille(k, x, y, z, w=0.36, h=0.42):
	k.box((w + 0.16, 0.12, h + 0.16), (x, y, z), "pale_stone", tag="frame")
	k.box((w, 0.14, h), (x, y - 0.01, z), "window", tag="glass")
	for t in (-1.0, 0.0, 1.0):
		k.box((0.03, 0.16, h), (x + t * w * 0.3, y - 0.02, z), "dark_iron", tag="bar")


def lamp(k, x, y, z):
	k.box((0.05, 0.3, 0.05), (x, y - 0.12, z + 0.2), "dark_iron", tag="bracket")
	k.box((0.16, 0.16, 0.22), (x, y - 0.28, z), "ember", tag="lamp")
	k.box((0.2, 0.2, 0.05), (x, y - 0.28, z + 0.13), "brass", tag="lampcap")


def dwarves(k, tier, joined):
	big = tier == 2
	high = 2.9 if big else 1.75
	face_y = -1.35
	if joined:
		# A ridge of rock along the row, the same in every home of the tier so that it meets the next.
		left, right = sides(joined, 1.55)
		x0 = left if joined & 1 else left + 0.3
		x1 = right if joined & 2 else right - 0.3
		top = 3.5 if big else 2.7
		k.box((right - left, 2.9, 0.2), ((left + right) / 2, 0, 0.1), "dark_stone", tag="ground")
		k.prism([(-1.2, 0.0), (1.6, 0.0), (1.55, top * 0.45), (1.0, top * 0.85), (0.2, top), (-0.6, top * 0.8), (-1.1, top * 0.4)],
			x0, x1, "crag", "ridge")
		crag(k, (-0.8, 0.35), 1.05, top + (1.6 if big else 1.2), joined + tier * 3)
		crag(k, (0.95, 0.5), 0.9, top + (0.9 if big else 0.6), joined + 7 + tier)
	else:
		k.cylinder(1.8, 0.15, (0, 0, 0), "dark_stone", segments=10, tag="ground")
		crag(k, (-0.4, 0.4), 1.35, 5.0 if big else 4.0, 2 + tier)
		crag(k, (1.0, 0.55), 0.95, 3.8 if big else 3.0, 5 + tier)
	stone_front(k, -0.1, face_y, 2.6, high, big)
	wheel_door(k, -0.45, face_y - 0.05, 0.72, 0.56)
	grille(k, 0.6, face_y - 0.3, 1.0)
	lamp(k, -1.15, face_y - 0.3, 1.25)
	lamp(k, 0.25, face_y - 0.3, 1.25)
	if big:
		for x in (-0.65, 0.45):
			grille(k, x, face_y - 0.3, 2.2, 0.4, 0.46)
		k.box((2.4, 0.12, 0.14), (-0.1, face_y - 0.34, 1.72), "pale_stone", tag="string")
		# Ore and gold by the door, and a pick.
		for i, (dx, dy) in enumerate(((0, 0), (0.25, 0.1), (-0.2, 0.15), (0.1, -0.2))):
			k.rock((0.3, 0.3, 0.24), (1.2 + dx, -1.95 + 0.25 + dy, 0.12), "gold" if i == 1 else "dark_stone", 70 + i, 0, 0.25, 1, "ore")
		k.beam((0.95, -1.75, 0.0), (0.95, -1.6, 0.8), 0.04, "wood")
		k.box((0.45, 0.06, 0.06), (0.95, -1.6, 0.8), "iron", ("Y", 15.0), tag="pickhead")
	# A chimney out of the rock with a brass cap, and the glow of the hearth in it.
	cx, cy = (0.7, 0.4)
	ctop = (4.1 if big else 3.3) if joined else (4.4 if big else 3.6)
	k.cylinder(0.24, ctop, (cx, cy, 0.0), "dark_stone", segments=7, top=0.2, tag="chimney")
	k.cylinder(0.24, 0.14, (cx, cy, ctop), "brass", segments=7, tag="chimneycap")
	k.cylinder(0.15, 0.05, (cx, cy, ctop + 0.12), "ember", segments=7, tag="glow")


# The Orcs: a squat round hut of logs and daub under a dome of hides held down with bones, and tusks round the door ----------

def hut(k, at, radius, walls, dome_h, seed, floor=0.12):
	"""A round hut of logs and daub under a dome of hides. Larger ones (a keep) get a door, hides and bones to match."""
	rng = random.Random(seed)
	ax, ay = at
	g = radius / 1.36  # How much larger than a home.
	base = Vector((ax, ay, floor))
	k.cylinder(radius * 0.94, walls, (ax, ay, floor), "daub", segments=14 + int(6 * (g - 1)), tag="walls")
	logs = int(16 * g)
	for i in range(logs):
		a = math.tau * (i + 0.5) / logs
		if abs(math.atan2(math.sin(a + math.pi / 2), math.cos(a + math.pi / 2))) < 0.36:
			continue
		out = Vector((math.cos(a), math.sin(a), 0.0)) * radius
		tall = walls + rng.uniform(0.0, 0.25) * g
		k.rod(base + out, base + out + Vector((0, 0, tall)), 0.11 * g ** 0.5, ("wood", "timber")[i % 2], 6, 0.09 * g ** 0.5, "log")
		k.rod(base + out + Vector((0, 0, tall)), base + out + Vector((0, 0, tall + 0.18 * g)), 0.09 * g ** 0.5, "timber", 6, 0.0, "point")
	top = base + Vector((0, 0, walls))
	k.dome(radius + 0.32 * g, dome_h, top, "hide", 14 + int(6 * (g - 1)), 5, 0.03, seed, "dome")
	# Hides lapped over the dome, one in the owner's colour over the door.
	rd = radius + 0.32 * g
	for i in range(9):
		a = math.tau * i / 9.0 - 0.175
		for e, size in ((0.35, (1.0, 0.85, 0.1)), (0.95, (0.8, 0.7, 0.1))):
			c = Vector((math.cos(a) * math.cos(e) * (rd + 0.02), math.sin(a) * math.cos(e) * (rd + 0.02), math.sin(e) * dome_h))
			n = Vector((c.x / rd ** 2, c.y / rd ** 2, c.z / dome_h ** 2))
			front = abs(math.atan2(math.sin(a + math.pi / 2), math.cos(a + math.pi / 2))) < 0.2 and e < 0.5
			k.patch(top + c, n, (size[0] * g, size[1] * g, 0.1), "team_hide" if front else ("pale_hide", "dark_hide", "fur", "hide")[(i + seed) % 4],
				math.degrees(a), "hide")
	# Ribs of bone over the roof keep the wind from taking it.
	for i in range(6):
		a = math.tau * (i + 0.5) / 6.0
		pts = []
		for j in range(5):
			e = math.pi / 2 * j / 4
			r = (rd + 0.1 * g) * math.cos(e)
			pts.append(top + Vector((math.cos(a) * r, math.sin(a) * r, math.sin(e) * (dome_h + 0.1 * g) - 0.05)))
		k.bent(pts, 0.05 * g, "bone", 0.04 * g, 5, "rib")
	k.cylinder(0.3 * g, 0.2 * g, (ax, ay, top.z + dome_h - 0.05), "timber", segments=8, top=0.24 * g, tag="smokehole")
	k.cylinder(0.18 * g, 0.04, (ax, ay, top.z + dome_h + 0.14 * g), "soot", segments=8, tag="soot")
	# The door: posts, a dark way in, a skull over it and tusks either side.
	fy = ay - radius - 0.05
	d = g ** 0.6
	k.box((0.95 * d, 0.55 * d, 1.05 * d), (ax, fy + 0.1, floor + 0.52 * d), "timber", tag="porch")
	k.box((0.62 * d, 0.1, 0.86 * d), (ax, fy - 0.2 * d, floor + 0.43 * d), "hollow", tag="way")
	k.box((1.15 * d, 0.7 * d, 0.16 * d), (ax, fy + 0.05, floor + 1.1 * d), "wood", tag="lintel")
	k.box((0.32 * d, 0.28 * d, 0.28 * d), (ax, fy - 0.28 * d, floor + 1.28 * d), "bone", tag="skull")
	k.box((0.2 * d, 0.2 * d, 0.1 * d), (ax, fy - 0.36 * d, floor + 1.16 * d), "bone", tag="jaw")
	for s in (-1.0, 1.0):
		k.box((0.07 * d, 0.04, 0.07 * d), (ax + s * 0.07 * d, fy - 0.43 * d, floor + 1.32 * d), "hollow", tag="eye")
		k.bent([(ax + s * 0.58 * d, fy - 0.15 * d, floor - 0.02), (ax + s * 0.66 * d, fy - 0.42 * d, floor + 0.63 * d),
			(ax + s * 0.48 * d, fy - 0.62 * d, floor + 1.18 * d)], 0.11 * d, "bone", 0.02 * d, 6, "tusk")
		a = -math.pi / 2 + s * 0.8
		k.box((0.3 * g, 0.06, 0.5 * g), (ax + math.cos(a) * radius * 0.98, ay + math.sin(a) * radius * 0.98, floor + walls * 0.5), "team",
			("Z", math.degrees(a) + 90.0), tag="paint")


def totem(k, x, y, high):
	k.rod((x, y, 0.0), (x, y, high), 0.12, "timber", 7)
	for i, z in enumerate((high * 0.45, high * 0.7)):
		k.box((0.32, 0.3, 0.34), (x, y - 0.02, z), ("wood", "dark_timber")[i], tag="face")
		k.box((0.26, 0.06, 0.06), (x, y - 0.18, z + 0.06), "team", tag="eyes")
		k.box((0.18, 0.05, 0.06), (x, y - 0.18, z - 0.08), "bone", tag="teeth")
	k.box((0.36, 0.3, 0.26), (x, y, high + 0.1), "bone", tag="skull")
	for s in (-1.0, 1.0):
		k.bent([(x + s * 0.15, y, high + 0.15), (x + s * 0.45, y, high + 0.3), (x + s * 0.55, y - 0.05, high + 0.6)], 0.07, "bone", 0.015, 5, "horn")
	k.box((0.04, 0.55, 0.75), (x + 0.16, y - 0.32, high * 0.62), "team_hide", ("X", 6.0), tag="flag")


def orcs(k, tier, joined):
	big = tier == 2
	walls = 1.4 if big else 0.95
	dome_h = 1.5 if big else 1.3
	if not joined:
		k.cylinder(1.7, 0.12, (0, 0, 0), "dark_stone", segments=12, tag="ground")
		hut(k, (0.0, 0.05), 1.36, walls, dome_h, 2 + tier)
		if big:
			totem(k, -1.5, -1.25, 2.3)
			for s in (-1.0, 1.0):
				k.bent([(s * 0.25, 0.05, 0.12 + walls + dome_h + 0.05), (s * 0.7, 0.05, 0.12 + walls + dome_h + 0.4),
					(s * 0.85, 0.0, 0.12 + walls + dome_h + 0.95)], 0.1, "bone", 0.02, 6, "horn")
		return
	# Huts grown into one: log walls along the row under one long roof of hides.
	left, right = sides(joined, 1.6)
	mid, width = (left + right) / 2.0, right - left
	k.box((width, 2.9, 0.12), (mid, 0, 0.06), "dark_stone", tag="ground")
	k.box((width, 1.9, walls + 0.1), (mid, 0.1, 0.12 + (walls + 0.1) / 2), "daub", tag="walls")
	steps = 9
	for i in range(steps):
		x = left + width * (i + 0.5) / steps
		for y in (-0.88, 1.08):
			k.rod((x, y, 0.12), (x, y, 0.12 + walls + 0.12), 0.12, ("wood", "timber")[i % 2], 6, 0.1, "log")
	k.vault(left, right, 0.1, 0.12 + walls + 0.1, 1.3, 0.95, "hide", 10, "vault")
	for i in range(4):
		for j, e in enumerate((0.5, 1.6, 2.6)):
			c = Vector((left + width * (i + 0.5) / 4, 0.1 + 1.32 * math.cos(e), 0.12 + walls + 0.1 + 0.97 * math.sin(e)))
			n = Vector((0, math.cos(e) / 1.3, math.sin(e) / 0.95))
			k.patch(c, n, (width / 4 + 0.15, 0.8, 0.08), ("pale_hide", "dark_hide", "fur", "hide")[(i + j + joined) % 4], 0, "hide")
	for i in range(4):
		x = left + width * (i + 0.5) / 4
		pts = [Vector((x, 0.1 + 1.38 * math.cos(math.pi * j / 6), 0.12 + walls + 0.1 + 1.02 * math.sin(math.pi * j / 6))) for j in range(7)]
		k.bent(pts, 0.05, "bone", None, 5, "rib")
	hut(k, (-0.35, 0.0), 1.25, walls, dome_h, joined + tier)
	if big:
		totem(k, 1.25, -1.35, 2.2)


# The Goblins: mounds of clay grown into one another, burrowed into, with rags on poles -----------------------------------

def mound(k, at, radius, high, seed, moss=True):
	ax, ay = at
	k.dome(radius, high, (ax, ay, 0.05), "clay", 12, 5, 0.08, seed, "mound")
	if moss:
		k.dome(radius * 0.62, high * 0.35, (ax + radius * 0.08, ay + radius * 0.05, high * 0.72), "moss", 10, 3, 0.12, seed + 1, "moss")


def burrow(k, x, y, radius):
	"""A round way in with a crooked door of planks, a frame of sticks and a flat stone before it."""
	k.disc(radius + 0.1, 0.5, (x, y + 0.12, radius * 0.9), "dark_clay", 12, "rim")
	k.disc(radius, 0.56, (x, y + 0.1, radius * 0.9), "hollow", 12, "hole")
	for i in range(3):
		k.box((radius * 0.5, 0.07, radius * 1.5 - 0.12 * abs(i - 1)), (x - radius * 0.45 + i * radius * 0.42, y - 0.2, radius * 0.75),
			("wood", "timber", "wood")[i], ("Y", (i - 1) * 4.0), tag="plank")
	k.box((radius * 1.5, 0.08, 0.08), (x, y - 0.25, radius * 0.95), "timber", ("Y", 7.0), tag="batten")
	k.bent([(x - radius - 0.05, y - 0.18, 0.0), (x - radius * 0.9, y - 0.2, radius * 1.3), (x, y - 0.2, radius * 1.95)], 0.05, "timber", None, 5, "stick")
	k.bent([(x + radius + 0.05, y - 0.18, 0.0), (x + radius * 0.85, y - 0.2, radius * 1.35), (x + 0.05, y - 0.22, radius * 1.9)], 0.05, "timber", None, 5, "stick")
	k.box((radius * 2.0, 0.5, 0.08), (x, y - 0.45, 0.04), "dark_stone", ("Z", 6.0), tag="step")


def rag_pole(k, x, y, high, lean=4.0):
	top = Vector((x + math.sin(math.radians(lean)) * high, y, high))
	k.rod((x, y, 0.0), top, 0.045, "timber", 5)
	k.box((0.04, 0.5, 0.55), top + Vector((0.02, -0.26, -0.38)), "team_cloth", ("X", 8.0), tag="rag")
	k.box((0.04, 0.3, 0.22), top + Vector((0.02, -0.18, -0.8)), "dark_team_cloth", ("X", -6.0), tag="rag")


def round_window(k, x, y, z, facing):
	k.disc(0.17, 0.12, (x, y, z), "timber", 8, "frame")
	k.disc(0.12, 0.16, (x, y, z), "ember", 8, "glow")


def goblins(k, tier, joined):
	big = tier == 2
	if not joined:
		k.cylinder(1.35, 0.12, (0, 0, 0), "dark_clay", segments=12, tag="ground")
		mound(k, (-0.1, 0.2), 1.25, 2.6 if big else 2.0, 3 + tier)
		mound(k, (0.9, -0.35), 0.7, 1.7 if big else 1.2, 6)
		if big:
			mound(k, (-0.8, 0.85), 0.55, 1.8, 9)
		burrow(k, -0.3, -1.0, 0.45)
		round_window(k, 0.95, -0.98, 0.6, -1)
		round_window(k, 0.3, -0.75, 1.45 if big else 1.15, -1)
		rag_pole(k, -1.15, -0.9, 1.6)
		chimney_x, chimney_y, chimney_top = 0.25, 0.55, (2.8 if big else 2.2)
	else:
		left, right = sides(joined, 1.6)
		k.box((right - left, 2.8, 0.12), ((left + right) / 2, 0, 0.06), "dark_clay", tag="ground")
		k.vault(left, right, 0.0, 0.06, 1.05, 1.1 if not big else 1.5, "clay", 10, "ridge")
		mound(k, (-0.6, 0.1), 1.2, 2.4 if big else 1.85, joined + 2)
		mound(k, (0.85, 0.15), 0.95, 1.9 if big else 1.4, joined + 6)
		burrow(k, -0.6, -1.0, 0.45)
		round_window(k, 0.75, -0.97, 0.65, -1)
		if big:
			round_window(k, 0.15, -0.9, 1.5, -1)
		rag_pole(k, 0.35, -1.25, 1.5, -5.0)
		chimney_x, chimney_y, chimney_top = 0.75, 0.4, (2.5 if big else 2.0)
	# A crooked pipe for the smoke, patched with tin.
	k.bent([(chimney_x, chimney_y, 0.6), (chimney_x + 0.06, chimney_y, chimney_top * 0.7), (chimney_x - 0.04, chimney_y + 0.05, chimney_top)],
		0.13, "dark_clay", 0.1, 7, "pipe")
	k.cylinder(0.14, 0.12, (chimney_x - 0.04, chimney_y + 0.05, chimney_top - 0.12), "iron", segments=7, tag="tin")
	k.cylinder(0.08, 0.04, (chimney_x - 0.04, chimney_y + 0.05, chimney_top), "ember", segments=7, tag="glow")
	# Junk by the door.
	jx = 0.95 if not joined else 1.35
	k.cylinder(0.2, 0.42, (jx, -1.35, 0.0), "wood", segments=8, tag="barrel")
	k.cylinder(0.21, 0.04, (jx, -1.35, 0.32), "dark_iron", segments=8, tag="hoop")
	k.cylinder(0.14, 0.2, (jx - 0.35, -1.5, 0.0), "dark_clay", segments=8, top=0.1, tag="pot")
	k.rod((jx - 0.1, -1.75, 0.03), (jx + 0.3, -1.6, 0.05), 0.035, "bone", 5)
	if big:
		# A rickety lookout on stilts, with the owner's flag.
		lx, ly = (1.05, 0.95) if not joined else (1.3, -0.1)
		deck = 2.3 if not joined else 2.6
		for dx, dy in ((-0.3, -0.3), (0.3, -0.3), (-0.3, 0.3), (0.3, 0.3)):
			k.rod((lx + dx * 1.2, ly + dy * 1.2, 0.0), (lx + dx, ly + dy, deck), 0.05, "timber", 5)
		k.box((0.8, 0.8, 0.08), (lx, ly, deck + 0.04), "wood", ("Z", 8.0), tag="deck")
		for dx in (-0.36, 0.36):
			k.box((0.05, 0.8, 0.05), (lx + dx, ly, deck + 0.4), "timber", tag="rail")
		k.rod((lx - 0.3, ly - 0.3, deck), (lx - 0.3, ly - 0.3, deck + 1.1), 0.035, "timber", 5)
		k.box((0.03, 0.45, 0.32), (lx - 0.3, ly - 0.54, deck + 0.9), "team_cloth", tag="flag")


# Keeps: the seat of each people, on the 8 m footprint of four cells, the door in the middle of the front -------------------

KEEP_EDGE = 3.9


def shield_x(k, x, y, z, s, radius=0.4):
	"""A round shield on a wall facing +x (s = 1) or -x."""
	k.cylinder(radius + 0.03, 0.04, (x - s * 0.01, y, z), "dark_iron", "X", 14, tag="rim")
	k.cylinder(radius, 0.06, (x + s * 0.01, y, z), "team", "X", 14, tag="shield")
	k.box((0.07, 0.07, radius * 2 - 0.04), (x + s * 0.03, y, z), "dark_team", tag="band")
	k.cylinder(0.11, 0.12, (x + s * 0.04, y, z), "iron", "X", 8, tag="boss")


def pyramid(k, x, y, half, base, height, mat):
	bm = bmesh.new()
	corners = [bm.verts.new((x + dx * half, y + dy * half, base)) for dx, dy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
	apex = bm.verts.new((x, y, base + height))
	bm.faces.new(list(reversed(corners)))
	for i in range(4):
		bm.faces.new((corners[i], corners[(i + 1) % 4], apex))
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	return k._object(bm, mat, "spire")


def beast_gable(k, x0, y, half_x, eave, ridge, up, slope, run, s):
	"""Crossed barge boards on a gable facing s*y, ending in carved heads that look out."""
	by = y + s * 0.25
	low = ridge - run * slope
	for t in (-1.0, 1.0):
		start = Vector((x0 + t * (run + 0.02), by, low + 0.16))
		cross = Vector((x0 - t * 0.6, by, ridge + up + 0.6 * slope + 0.06))
		k.beam(start, cross, 0.14, "wood", 0.42)
		neck = cross + Vector((-t * 0.35, s * 0.1, 0.55))
		k.beam(cross, neck, 0.18, "wood", 0.26)
		k.box((0.55, 0.22, 0.24), neck + Vector((-t * 0.2, s * 0.02, 0.04)), "wood", ("Y", -t * 18.0), tag="head")
		k.box((0.1, 0.24, 0.24), neck + Vector((-t * 0.02, s * 0.02, 0.2)), "team", tag="mane")
		k.box((0.08, 0.26, 0.08), neck + Vector((-t * 0.32, s * 0.02, 0.1)), "ember", tag="eye")


def turned(k, build, angle, at=(0.0, 0.0, 0.0)):
	"""Builds into k, then turns what was built by angle degrees about z and moves it to at."""
	before = set(k.collection.objects)
	result = build()
	frame = Matrix.Translation(Vector(at)) @ Matrix.Rotation(math.radians(angle), 4, "Z")
	for obj in k.collection.objects:
		if obj not in before:
			obj.data.transform(frame)
	return result


def vikingr_keep(k, tier):
	e = KEEP_EDGE
	k.box((e * 2, e * 2, 0.4), (0, 0, 0.2), "dark_stone", tag="plinth")
	floor = 0.4 + 0.25 * tier
	k.box((7.0, 7.0, floor - 0.4), (0, 0, 0.4 + (floor - 0.4) / 2), "stone", tag="platform")
	half_x = 1.9 + 0.15 * tier
	y0, y1 = -2.6, 3.2
	eave = floor + 2.5 + 0.3 * tier
	shift = (y0 + y1) / 2
	# The hall is built along x and turned so that its end, with the door, faces the front.
	wall, eave_at, ridge, up = turned(k, lambda: longhall(k, y0 - shift, y1 - shift, half_x, floor, 0.0, eave, 1.25, 0.55, 1.1, 0, 40 + tier),
		90.0, (0.0, shift, 0.0))
	slope = 1.25
	# Aisles under lean-to roofs on both long sides, from the second tier, with the shields of the hall's warriors.
	if tier >= 2:
		aisle = 1.05
		low_eave = floor + 1.7
		for sx in (-1.0, 1.0):
			ax = sx * (half_x + aisle / 2)
			k.box((aisle, y1 - y0 - 1.0, low_eave - floor), (ax, 0, (low_eave + floor) / 2), "dark_timber", tag="aisle")
			rise = eave - 0.35 - low_eave
			length = ((aisle + 0.4) ** 2 + rise ** 2) ** 0.5
			k.box((length, y1 - y0 - 0.7, 0.3), (sx * (half_x + (aisle - 0.4) / 2), 0, low_eave + rise / 2 + 0.15), "turf", ("Y", -sx * math.degrees(math.atan2(rise, aisle + 0.4))), tag="leanto")
			for i in range(5):
				shield_x(k, sx * (half_x + aisle + 0.02), -1.6 + i * 1.0, floor + 1.0, sx)
	else:
		for sx in (-1.0, 1.0):
			for i in range(5):
				yy = -1.9 + i * 1.1
				shield_x(k, sx * (wall(yy - shift) + 0.06), yy, floor + 1.4, sx)
	# Smoke louvres along the keel.
	for yy in (-0.9, 1.7):
		r = ridge(yy - shift) + up
		k.box((0.7, 0.7, 0.5), (0, yy, r + 0.15), "dark_timber", tag="louvre")
		for t in (-1.0, 1.0):
			k.box((0.5, 0.95, 0.07), (t * 0.22, yy, r + 0.5), "wood", ("Y", t * 32.0), tag="louvreroof")
	# Four watchtowers of timber at the corners, under roofs in the owner's colours.
	if tier == 3:
		for cx in (-1.0, 1.0):
			for cy in (-1.0, 1.0):
				tx, ty = cx * 3.1, cy * 3.05
				for dx, dy in ((-0.4, -0.4), (0.4, -0.4), (-0.4, 0.4), (0.4, 0.4)):
					k.rod((tx + dx, ty + dy, 0.4), (tx + dx * 0.8, ty + dy * 0.8, floor + 4.0), 0.1, "timber", 6)
				k.box((1.2, 1.2, 0.14), (tx, ty, floor + 4.0), "wood", tag="deck")
				k.box((1.2, 1.2, 0.7), (tx, ty, floor + 4.45), "dark_timber", tag="breastwork")
				pyramid(k, tx, ty, 0.82, floor + 4.8, 1.4, "team_slate")
				for t in (-1.0, 1.0):
					k.beam((tx + t * 0.4, ty, floor + 1.0), (tx - t * 0.4, ty, floor + 3.7), 0.08, "timber", 0.08)
	# The great door under a porch, with a carved head over it, steps and banners.
	front = y0 - 0.2
	door(k, 0.0, front, -1, 1.3, 2.0, floor - 0.02)
	pe = floor + 2.25
	pr, pu = gable_y(k, front - 0.95, front + 0.4, 1.0, pe, 1.0, 0.15, 0.25, "turf", 0.0)
	for t in (-1.0, 1.0):
		k.rod((t * 0.9, front - 0.85, floor), (t * 0.9, front - 0.85, pe), 0.11, "wood", 8)
		k.beam((t * 0.9, front - 0.85, pe - 0.5), (t * 0.9, front - 0.1, pe), 0.1, "timber", 0.1)
		k.beam((t * 1.1, front - 0.9, pe - 0.05), (0.0, front - 0.9, pr + 0.15), 0.1, "wood", 0.3)
	k.box((0.18, 0.5, 0.2), (0, front - 1.1, pr + 0.3), "wood", ("X", -15.0), tag="head")
	for i in range(3):
		k.box((2.6 - 0.3 * i, 0.4, floor / 3), (0, front - 1.0 + i * 0.3, floor / 6 + i * floor / 3), "dark_stone", tag="step")
	for t in (-1.0, 1.0):
		banner(k, t * 2.9, -3.55, 0.4, 4.2 + 0.4 * tier, 1.6, 0.7)
		k.cylinder(0.3, 0.35, (t * 1.6, front - 0.6, floor), "dark_iron", segments=8, top=0.4, tag="firebowl")
		k.cylinder(0.25, 0.08, (t * 1.6, front - 0.6, floor + 0.35), "ember", segments=8, tag="fire")


def elves_keep(k, tier):
	at = (0.0, 0.45)
	girth = 1.6 + 0.15 * tier
	trunk = 4.6 + 1.2 * tier
	k.cylinder(3.85, 0.3, (0, 0, 0), "moss_stone", segments=16, tag="ground")
	tree(k, at, girth, trunk, 11 + tier, False, 1.7 + 0.1 * tier)
	# Its bark has turned with the centuries.
	for i in range(9):
		pts = []
		for j in range(6):
			part = j / 5.0
			a = math.tau * i / 9.0 + part * 0.9
			r = girth * (1.2 - 0.3 * min(part * 1.8, 1.0)) + 0.02
			pts.append((at[0] + math.cos(a) * r, at[1] + math.sin(a) * r, 0.7 + part * (trunk - 1.4)))
		if abs(math.atan2(math.sin(math.tau * i / 9.0 + math.pi / 2), math.cos(math.tau * i / 9.0 + math.pi / 2))) > 0.6:
			k.bent(pts, 0.17, "bark", 0.12, 5, "twist")
	for floor_number in range(tier):
		gallery(k, at, 2.9 + 1.6 * floor_number, girth + 0.7 - 0.1 * floor_number)
	# White spires stand among the roots, under caps in the owner's colours.
	for i in range(1 + tier):
		a = math.pi / 2 + (i - tier / 2.0) * 1.05
		sx, sy = math.cos(a) * 3.0, math.sin(a) * 3.0 + 0.2
		high = 3.2 + 0.5 * tier + 0.6 * (i % 2)
		k.cylinder(0.42, high, (sx, sy, 0.3), "pale_stone", segments=8, top=0.32, tag="spire")
		k.cylinder(0.5, 0.15, (sx, sy, 0.3 + high), "pale_wood", segments=8, tag="ring")
		k.cylinder(0.48, 1.7, (sx, sy, 0.45 + high), "team_slate", segments=8, top=0.0, tag="cap")
		k.box((0.14, 0.1, 0.4), (sx, sy - 0.33, 0.3 + high * 0.7), "window", ("Z", math.degrees(a) - 90.0), tag="window")
	# The gate: two leaves of pale wood under a pointed arch of living wood.
	fy = at[1] - girth * 1.12
	k.box((1.5, 0.5, 2.0), (0, fy + 0.2, 0.3 + 1.0), "hollow", tag="way")
	for t in (-1.0, 1.0):
		k.box((0.7, 0.14, 1.9), (t * 0.37, fy - 0.08, 0.3 + 0.95), "pale_wood", tag="leaf")
		k.box((0.5, 0.13, 0.12), (t * 0.2, fy - 0.08, 2.35), "pale_wood", ("Y", t * 38.0), tag="point")
		k.box((0.06, 0.16, 1.6), (t * 0.35, fy - 0.12, 1.25), "brass", tag="strap")
		k.bent([(t * 1.05, fy - 0.3, 0.2), (t * 0.9, fy - 0.25, 1.9), (0.0, fy - 0.15, 2.9)], 0.2, "bark", 0.12, 6, "arch")
	k.box((0.45, 0.06, 0.7), (0, fy - 0.3, 3.2), "team", ("Y", 45.0), tag="leafsign")
	for i in range(3):
		k.box((2.4 - 0.3 * i, 0.4, 0.1), (0, fy - 1.2 + i * 0.3, 0.3 + 0.05 + i * 0.1 - 0.1), "moss_stone", tag="step")
	for t in (-1.0, 1.0):
		banner(k, t * 2.0, -3.5, 0.3, 4.0 + 0.4 * tier, 1.5, 0.6)


def guardian(k, x, y, gilded):
	"""A dwarf of stone who leans on his hammer, by the gate."""
	k.box((1.0, 0.95, 0.45), (x, y, 0.55), "dark_stone", tag="pedestal")
	k.cylinder(0.38, 1.2, (x, y, 0.78), "pale_stone", segments=8, top=0.48, tag="body")
	k.box((0.95, 0.5, 0.36), (x, y, 2.05), "pale_stone", tag="shoulders")
	k.rock((0.5, 0.5, 0.5), (x, y, 2.45), "pale_stone", 5, 0, 0.05, 1, "head")
	k.cylinder(0.26, 0.6, (x, y - 0.22, 1.75), "light_crag", segments=6, top=0.04, tag="beard")
	k.cylinder(0.2, 0.28, (x, y, 2.65), "gold" if gilded else "iron", segments=8, top=0.1, tag="helm")
	k.rod((x, y - 0.5, 0.78), (x, y - 0.5, 1.95), 0.05, "dark_iron", 6)
	k.box((0.55, 0.3, 0.3), (x, y - 0.5, 0.95), "iron", tag="hammer")


def dwarves_keep(k, tier):
	k.cylinder(3.9, 0.35, (0, 0, 0), "dark_stone", segments=11, tag="ground")
	peak = 6.6 + 1.5 * tier
	crag(k, (0.1, 0.9), 2.4, peak, 3)
	crag(k, (-2.2, 1.1), 1.4, peak * 0.62, 1)
	crag(k, (2.2, 1.3), 1.4, peak * 0.74, 4)
	crag(k, (2.75, -1.1), 0.85, peak * 0.32, 7)
	crag(k, (-2.75, -1.2), 0.85, peak * 0.28, 8)
	if tier >= 2:
		for x, y, z, r in ((0.1, 0.9, peak * 0.93, 1.0), (2.2, 1.3, peak * 0.68, 0.6), (-2.2, 1.1, peak * 0.55, 0.55)):
			k.rock((r * 1.6, r * 1.5, r * 0.8), (x, y, z), "snow", 31 + int(x * 10), 0, 0.15, 1, "snow")
	# The gate, taller than any dwarf needs, in a front of cut stone.
	gate = 3.4 + 0.2 * tier
	stone_front(k, 0.0, -2.35, 4.4, gate, tier > 1)
	k.box((2.3, 0.8, 3.0), (0, -2.45, 1.5 + 0.15), "pale_stone", tag="gateframe")
	k.box((1.8, 0.82, 2.55), (0, -2.45, 1.4), "hollow", tag="way")
	for t in (-1.0, 1.0):
		k.box((0.86, 0.12, 2.45), (t * 0.45, -2.86, 1.4), "wood", tag="leaf")
		for z in (0.6, 1.4, 2.2):
			k.box((0.86, 0.14, 0.09), (t * 0.45, -2.87, z), "dark_iron", tag="strap")
			for u in (-0.3, 0.0, 0.3):
				k.box((0.06, 0.16, 0.06), (t * 0.45 + u, -2.88, z), "gold", tag="stud")
	k.box((2.6, 0.9, 0.4), (0, -2.45, 3.05), "gold" if tier > 1 else "pale_stone", tag="lintel")
	for t in (-1.0, 1.0):
		guardian(k, t * 1.75, -3.35, tier > 1)
		lamp(k, t * 1.25, -2.68, 2.1)
		banner(k, t * 3.15, -3.45, 0.35, 4.0 + 0.3 * tier, 1.4, 0.6)
	# Halls look out of the mountain, one row above the other.
	for row in range(tier):
		up = gate + 1.0 + 1.35 * row
		out = -2.0 + 0.55 * row
		wide = 3.2 - 0.6 * row
		k.box((wide, 1.6, 1.15), (0, out + 0.6, up + 0.575), "stone", tag="hall")
		k.box((wide + 0.3, 1.8, 0.2), (0, out + 0.6, up + 1.25), "gold" if tier == 3 and row == tier - 1 else "pale_stone", tag="cornice")
		for i in range(3 - row % 2):
			x = (i - (2 - row % 2) / 2.0) * wide / 3.2
			grille(k, x, out - 0.22, up + 0.55, 0.32, 0.5)
	for i in range(tier + 1):
		cx, cy = (-1.6, 1.6, -3.0, 3.0)[i], (0.6, 0.7, -0.1, -0.2)[i]
		ctop = peak * (0.62, 0.55, 0.42, 0.38)[i]
		k.cylinder(0.36, ctop, (cx, cy, 0.0), "dark_stone", segments=7, top=0.28, tag="chimney")
		k.cylinder(0.36, 0.18, (cx, cy, ctop), "brass", segments=7, tag="chimneycap")
		k.cylinder(0.22, 0.05, (cx, cy, ctop + 0.16), "ember", segments=7, tag="glow")


def orcs_keep(k, tier):
	floor = 0.45 + 0.2 * tier
	k.cylinder(3.85, floor, (0, 0, 0), "dark_stone", segments=12, top=3.6, tag="mound")
	walls = 2.1 + 0.4 * tier
	dome = 2.0 + 0.45 * tier
	hut(k, (0.0, 0.35), 2.55, walls, dome, 4 + tier, floor)
	top = floor + walls + dome + 0.2
	# The skull of something larger than a house, with its horns, on top.
	k.box((1.0, 1.2, 0.85), (0, 0.35, top + 0.3), "bone", tag="skull")
	k.box((0.8, 0.5, 0.4), (0, -0.25, top + 0.05), "bone", tag="snout")
	for t in (-1.0, 1.0):
		k.box((0.2, 0.06, 0.18), (t * 0.25, -0.26, top + 0.45), "ember", tag="eye")
		k.bent([(t * 0.45, 0.35, top + 0.55), (t * 1.2, 0.3, top + 0.95), (t * 1.6, 0.0, top + 1.8), (t * 1.4, -0.3, top + 2.5)], 0.22, "bone", 0.03, 7, "horn")
	# Stakes that lean outwards, thicker with each tier.
	for i in range(16):
		a = math.tau * (i + 0.5) / 16
		if abs(math.atan2(math.sin(a + math.pi / 2), math.cos(a + math.pi / 2))) < 0.5:
			continue
		out = Vector((math.cos(a), math.sin(a), 0.0))
		foot = out * 3.3 + Vector((0, 0.15, 0.0))
		k.rod(foot, foot + out * 0.6 + Vector((0, 0, 2.2 + 0.4 * tier)), 0.16 + 0.03 * tier, "dark_timber", 6, 0.0, "stake")
	if tier >= 2:
		for t in (-1.0, 1.0):
			tx, ty = t * 2.75, 2.6
			for dx, dy in ((-0.45, -0.45), (0.45, -0.45), (-0.45, 0.45), (0.45, 0.45)):
				k.rod((tx + dx, ty + dy, 0.0), (tx + dx * 0.8, ty + dy * 0.8, floor + 3.6), 0.14, "timber", 6, 0.12)
			k.box((1.4, 1.4, 0.15), (tx, ty, floor + 3.6), "wood", tag="deck")
			k.cylinder(1.0, 1.5, (tx, ty, floor + 3.7), "hide", segments=8, top=0.0, tag="tentroof")
			k.box((0.05, 0.6, 0.8), (tx - t * 0.0, ty - 0.75, floor + 3.0), "team_hide", tag="flag")
	if tier == 3:
		for t in (-1.0, 1.0):
			for i in range(3):
				y = -0.7 + i * 1.1
				k.bent([(t * 2.4, y, floor + walls - 0.4), (t * 2.9, y, floor + walls + 0.6), (t * 2.6, y, floor + walls + 1.6)], 0.16, "bone", 0.03, 6, "tusk")
	# Great tusks either side of the way up, and banners.
	k.box((2.0, 1.3, floor * 0.6), (0, -2.75, floor * 0.3), "dark_stone", tag="ramp")
	for t in (-1.0, 1.0):
		k.bent([(t * 1.35, -3.2, 0.0), (t * 1.6, -3.4, 1.6), (t * 1.1, -3.55, 3.2)], 0.3, "bone", 0.04, 7, "tusk")
		banner(k, t * 2.6, -3.3, 0.0, 4.2 + 0.3 * tier, 1.5, 0.65)


def goblins_keep(k, tier):
	k.cylinder(3.75, 0.3, (0, 0, 0), "dark_clay", segments=12, tag="ground")
	mound(k, (0.0, 0.5), 2.5, 4.6 + 1.1 * tier, 1)
	spots = [(-2.2, -0.9), (2.3, -0.5), (-2.1, 2.0), (2.0, 2.1), (1.9, -2.2)]
	for i in range(tier + 2):
		mound(k, spots[i], 1.25 - 0.08 * i, 2.9 + 0.45 * tier - 0.35 * (i % 3), i + 2)
	burrow(k, -0.1, -1.7, 1.0)
	for x, z in ((1.1, 2.2), (-1.0, 3.3), (0.6, 3.9 + 0.6 * tier), (-2.2, 1.6), (2.3, 1.4)):
		round_window(k, x, -1.6 + 0.12 * abs(x) + (0.35 if z > 3 else 0.0), z, -1)
	# Bones by the way in, of whatever they had.
	for t in (-1.0, 1.0):
		for i in range(2):
			k.bent([((1.3 + i * 0.55) * t, -2.5 - 0.2 * i, 0.2), ((1.5 + i * 0.55) * t, -2.75 - 0.2 * i, 1.0 - 0.25 * i), ((1.25 + i * 0.5) * t, -2.95 - 0.2 * i, 1.7 - 0.4 * i)],
				0.13, "bone", 0.02, 5, "bone")
		banner(k, t * 3.1, -3.0, 0.3, 3.4 + 0.3 * tier, 1.2, 0.55)
	# The owner's flag on the top, and lookouts on stilts.
	flag_z = 4.6 + 1.1 * tier
	k.rod((0.2, 0.55, flag_z - 0.6), (0.25, 0.55, flag_z + 1.8), 0.06, "timber", 5)
	k.box((0.04, 0.8, 0.55), (0.27, 0.12, flag_z + 1.45), "team_cloth", tag="flag")
	for i in range(1 if tier < 3 else 2):
		lx, ly = (2.8, 0.9) if i == 0 else (-2.9, 0.4)
		deck = 3.0 + 0.4 * tier
		for dx, dy in ((-0.35, -0.35), (0.35, -0.35), (-0.35, 0.35), (0.35, 0.35)):
			k.rod((lx + dx * 1.3, ly + dy * 1.3, 0.0), (lx + dx, ly + dy, deck), 0.06, "timber", 5)
		k.box((0.9, 0.9, 0.08), (lx, ly, deck + 0.04), "wood", ("Z", 9.0), tag="deck")
		k.cylinder(0.65, 0.9, (lx, ly, deck + 0.7), "dark_hide", segments=6, top=0.0, tag="hood")
		for dx in (-0.4, 0.4):
			k.rod((lx + dx, ly - 0.4, deck), (lx + dx, ly - 0.4, deck + 0.75), 0.04, "timber", 5)
		k.box((0.03, 0.4, 0.3), (lx + 0.45, ly - 0.2, deck + 1.0), "team_cloth", tag="flag")
	rag_pole(k, -1.6, -2.6, 2.2, -4.0)


KEEPS = {"vikingr": vikingr_keep, "elves": elves_keep, "dwarves": dwarves_keep, "orcs": orcs_keep, "goblins": goblins_keep}


def build_keep(people, tier):
	name = f"{people}_keep_{tier}"
	old = bpy.data.collections.get(name)
	if old:
		for obj in list(old.objects):
			bpy.data.objects.remove(obj, do_unlink=True)
	else:
		old = bpy.data.collections.new(name)
		bpy.context.scene.collection.children.link(old)
	KEEPS[people](Kit(name, old), tier)
	return old



# Building and exporting ----------------------------------------------------------------------------------------------------------

BUILDERS = {"vikingr": vikingr, "elves": elves, "dwarves": dwarves, "orcs": orcs, "goblins": goblins}


def build(people, tier, joined):
	name = f"{people}_house_{tier}_{joined}"
	old = bpy.data.collections.get(name)
	if old:
		for obj in list(old.objects):
			bpy.data.objects.remove(obj, do_unlink=True)
	else:
		old = bpy.data.collections.new(name)
		bpy.context.scene.collection.children.link(old)
	BUILDERS[people](Kit(name, old), tier, joined)
	return old


def baked_path(name):
	"""Where the game looks for a variant: res:// path of the .res for <people>_house_<tier>_<joined> or <people>_keep_<tier>."""
	if "_keep_" in name:
		return f"res://art/models/buildings/{name}.res"
	people, _, tier, joined = name.split("_")
	if joined == "0":
		return f"res://art/models/buildings/{people}_house_{tier}.res"
	return f"res://art/models/buildings/joined/{people}_house_{tier}_{joined}.res"


def export_all(folder, peoples=PEOPLES):
	"""Builds every home and keep of each people, writes folder/<name>.glb, then lays them out to look at, a people to a row."""
	import contextlib
	import io

	for obj in list(bpy.data.objects):
		bpy.data.objects.remove(obj, do_unlink=True)
	for collection in list(bpy.data.collections):
		bpy.data.collections.remove(collection)
	for mesh in list(bpy.data.meshes):
		bpy.data.meshes.remove(mesh)
	window_ = bpy.context.window_manager.windows[0] if bpy.context.window_manager.windows else None
	os.makedirs(folder, exist_ok=True)
	made = []
	builds = [(people, row, (tier - 1) * 4 + joined, lambda p=people, t=tier, j=joined: build(p, t, j))
		for row, people in enumerate(peoples) for tier in (1, 2) for joined in range(4)]
	builds += [(people, row, 8 + tier * 2, lambda p=people, t=tier: build_keep(p, t)) for row, people in enumerate(peoples) for tier in (1, 2, 3)]
	for people, row, column, make in builds:
		collection = make()
		for obj in bpy.data.objects:
			obj.select_set(False)
		for obj in collection.objects:
			obj.select_set(True)
		with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
			with bpy.context.temp_override(window=window_) if window_ else contextlib.nullcontext():
				bpy.ops.export_scene.gltf(filepath=f"{folder}/{collection.name}.glb", export_format="GLB", use_selection=True,
					export_apply=True, export_yup=True, export_animations=False, export_extras=True)
		for obj in collection.objects:
			obj.location.x += column * 5.0
			obj.location.y += row * 10.0
		made.append(collection.name)
	for obj in bpy.data.objects:
		obj.select_set(False)
	return made
