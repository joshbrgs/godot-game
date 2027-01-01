# The castle of the storybook look: walls of warm grey blocks, round towers under cones of orange tiles with gold on
# top, arched gates with a portcullis, stairs, what is built on walls, and the keep. Run like storybook.py:
#   blender -b --python art/blender/storybook_castle.py -- <folder of the project> [names...]
# It writes art/models/storybook/castle/<name>.glb, which tools/bake_storybook.gd turns into art/models/buildings/<name>.res.
#
# They take the place of older models and have to keep their measures: people walk on ramparts at TOP and up the stairs, doors
# are hung by Building._hang_doors, and sections meet their neighbours at their edges. The game's x is x here, and its z is -y.
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
	sys.path.insert(0, HERE)

import bpy  # Before bmesh, which comes with it.
import bmesh
from mathutils import Vector, noise

from storybook_kit import TAU, Model, mix, rgb

OUT = "art/models/storybook/castle"
# As RAMPART_TOP in tools/build_models.gd and walkway in data/buildings/rampart.tres.
TOP = 3.6
# Dark and light of each kind of block.
STONE = ("83796f", "bdb09c")
PALE = ("9c9282", "d9ccb2")
FOOT = ("5f5a5c", "8b8279")
MORTAR = "5b5350"
TILES = ("b3452a", "f59040")
WOOD = ("4a3430", "86604a")
PLANK = ("6b4a3a", "a67c58")
IRON = "3a3644"
GOLD = ("c98a2c", "ffd667")
HOLLOW = "2a2430"
# These two are known to shaders/model.gdshader: window glass, and what shines at night.
PANE = "ffc85a"
FLAME = "ffb03c"
# Which way each side of a section faces, in the order of Building._joints: +x, -x, +z and -z in the game.
SIDES = [(1, 0), (-1, 0), (0, -1), (0, 1)]


# Blocks and tiles -------------------------------------------------------------------------------------------------------

def face(middle, out):
	"""Coordinates on a wall: along it, up, and out of it."""
	x, y = middle
	return lambda u, h, d: Vector((x - out[1] * u + out[0] * d, y + out[0] * u + out[1] * d, h))


def drum(x, y, r):
	"""The same around a round tower, u in metres from where it faces -y."""
	return lambda u, h, d: Vector((x + math.sin(u / r) * (r + d), y - math.cos(u / r) * (r + d), h))


def stones(m, put, across, up, paint=STONE, tall=0.46, long=0.72, deep=0.05, gap=0.022, skip=None, moss=0.0, dye="stone"):
	"""Blocks in courses on a face, each of its own colour and standing out a little differently. None behind."""
	d = m.dice
	u0, u1 = across
	h0, h1 = up
	rows = max(1, round((h1 - h0) / tall))
	dark, light = rgb(paint[0]), rgb(paint[1])
	for j in range(rows):
		low, high = h0 + (h1 - h0) * j / rows, h0 + (h1 - h0) * (j + 1) / rows
		count = max(1, round((u1 - u0) / long))
		cuts = [u0 + (u1 - u0) * i / count for i in range(count + 1)]
		if j % 2 and count > 1:
			cuts = [u0] + [(a + b) / 2 for a, b in zip(cuts, cuts[1:])] + [u1]
		cuts = [c + (d.uniform(-0.07, 0.07) * long if 0 < i < len(cuts) - 1 else 0.0) for i, c in enumerate(cuts)]
		for a, b in zip(cuts, cuts[1:]):
			if skip and skip((a + b) / 2, (low + high) / 2):
				continue
			out = deep * d.uniform(0.75, 1.25) if deep < 0.1 else deep * d.uniform(0.95, 1.05)
			edge = min(0.045, deep * 0.8)
			mesh = bmesh.new()
			ring = [(a + gap / 2, low + gap / 2), (b - gap / 2, low + gap / 2), (b - gap / 2, high - gap / 2), (a + gap / 2, high - gap / 2)]
			way = [(1, 1), (-1, 1), (-1, -1), (1, -1)]
			back = [mesh.verts.new(put(u, h, 0.0)) for u, h in ring]
			front = [mesh.verts.new(put(u + s * edge * d.uniform(0.7, 1.3), h + t * edge * d.uniform(0.7, 1.3), out)) for (u, h), (s, t) in zip(ring, way)]
			mesh.faces.new(front)
			for k in range(4):
				n = (k + 1) % 4
				mesh.faces.new((back[k], back[n], front[n], front[k]))
			colour = mix(dark, light, d.triangular(0.1, 1.0, 0.62))
			if d.random() < 0.16:
				colour = mix(colour, rgb(d.choice(("8f86a0", "c09a80", "a3a48c"))), 0.45)
			if moss and noise.noise(Vector((a * 0.9 + 3.1, low * 0.9, m.dice.random() * 0.2))) + moss > 0.55 + (low - h0) * 0.45:
				colour = mix(colour, rgb("7d9150"), d.uniform(0.25, 0.5))
			m.add(mesh, lambda at, normal, c=colour: c, jitter=0.025, dye=dye)


def tiles(m, at, rows, count, paint=TILES, thick=0.045):
	"""Clay tiles on a roof: at(u, v, lift) is a point of it, u from 0 to 1 along and v from the eaves to the ridge.
	count(v) is how many there are side by side."""
	d = m.dice
	dark, light = rgb(paint[0]), rgb(paint[1])
	for j in range(rows):
		low, high = j / rows, min((j + 1.3) / rows, 1.0)
		n = count((low + high) / 2)
		for i in range(n):
			middle = (i + (0.5 if j % 2 else 0.0) + 0.5) / n
			half = 0.5 / n * 0.95
			sag = (high - low) * 0.2
			corners = [(middle - half, low + sag), (middle - half * 0.5, low), (middle + half * 0.5, low), (middle + half, low + sag),
				(middle + half * 0.96, high), (middle - half * 0.96, high)]
			lifts = [0.05, 0.065, 0.065, 0.05, 0.008, 0.008]
			lift = d.uniform(-0.008, 0.012)
			mesh = bmesh.new()
			upper = [mesh.verts.new(at(u, v, l + thick + lift)) for (u, v), l in zip(corners, lifts)]
			under = [mesh.verts.new(at(u, v, l + lift)) for (u, v), l in zip(corners[:4], lifts)]
			mesh.faces.new(upper)
			for k in range(3):
				mesh.faces.new((upper[k + 1], upper[k], under[k], under[k + 1]))
			colour = mix(dark, light, d.triangular(0.15, 1.0, 0.6) * 0.8 + 0.2 * high)
			if d.random() < 0.07:
				colour = mix(colour, rgb("7f4a58"), 0.5)
			m.add(mesh, lambda a, normal, c=colour: c, jitter=0.03)


def block(m, size, at, paint=STONE, turn=(0, 0, 0), bevel=0.14, dye="stone", **more):
	m.box(size, at, paint, turn=turn, bevel=bevel, dye=dye, wobble=0.02, **more)


def solid(m, low, high, paint=MORTAR, dye="stone"):
	"""A plain box between two corners, for what is behind the blocks."""
	m.box([b - a for a, b in zip(low, high)], [(a + b) / 2 for a, b in zip(low, high)], paint, bevel=0, dye=dye)


# Parts ------------------------------------------------------------------------------------------------------------------

def finial(m, x, y, z, size=1.0):
	m.lathe([(0.07 * size, -0.12 * size), (0.13 * size, 0.0), (0.05 * size, 0.1 * size), (0.11 * size, 0.24 * size), (0.04 * size, 0.38 * size),
		(0.012 * size, 0.78 * size)], GOLD, sides=7, at=(x, y, z))


def pennant(m, x, y, z, long=0.9, turn=20.0):
	"""A flag in the colour of its owner that is always in the wind."""
	a = math.radians(turn)
	m.tube([(x, y, z, 0.03), (x, y, z + 1.15, 0.022)], WOOD, sides=5, rings=1)
	mesh = bmesh.new()
	rows = []
	for i in range(6):
		t = i / 5
		wave = 0.1 * math.sin(t * 5.0) * t
		half = 0.26 * (1 - t) + 0.02
		rows.append([mesh.verts.new((x + math.cos(a) * t * long - math.sin(a) * wave, y + math.sin(a) * t * long + math.cos(a) * wave,
			z + 0.84 + s * half - 0.06 * t)) for s in (-1, 1)])
	for (a0, a1), (b0, b1) in zip(rows, rows[1:]):
		for f in ((a0, b0, b1, a1), (a1, b1, b0, a0)):
			mesh.faces.new([mesh.verts.new(v.co) for v in f])
	m.add(mesh, "e8e8e8", dye="team")


def banner(m, put, u, top, wide=0.62, long=1.5, out=0.1):
	"""Hangs from a golden rod, in the colour of its owner, with two tails."""
	m.beam(put(u - wide * 0.62, top, out), put(u + wide * 0.62, top, out), 0.06, GOLD)
	mesh = bmesh.new()
	rows = []
	for j in range(5):
		t = j / 4
		rows.append([mesh.verts.new(put(u + s * wide / 2 * (1 - 0.08 * t), top - long * t - (0.0 if s else -0.24) * (t == 1), out + 0.03 * math.sin(t * 4 + s))) for s in (-1, 0, 1)])
	for a, b in zip(rows, rows[1:]):
		for k in range(2):
			mesh.faces.new((b[k], b[k + 1], a[k + 1], a[k]))
	m.add(mesh, ("c2c2c2", "f0f0f0"), dye="team")
	for h in (0.14, 0.68):
		m.beam(put(u - wide * 0.46, top - long * h, out + 0.035), put(u + wide * 0.46, top - long * h, out + 0.035), (0.025, 0.07), "ffd98a", bevel=0)
	m.ball((0.12, 0.05, 0.12), put(u, top - long * 0.41, out + 0.035), GOLD, fine=1)


def lantern(m, put, u, h, size=1.0):
	"""On a bracket."""
	s = size
	m.beam(put(u, h + 0.5 * s, 0.0), put(u, h + 0.56 * s, 0.42 * s), 0.05 * s, IRON)
	m.beam(put(u, h + 0.22 * s, 0.0), put(u, h + 0.52 * s, 0.26 * s), 0.035 * s, IRON)
	at = put(u, h, 0.38 * s)
	m.lathe([(0.05 * s, 0.56 * s), (0.02 * s, 0.4 * s), (0.17 * s, 0.27 * s), (0.15 * s, 0.22 * s)][::-1], IRON, sides=6, at=at)
	m.lathe([(0.085 * s, 0.0), (0.12 * s, 0.12 * s), (0.1 * s, 0.23 * s)], FLAME, sides=6, at=at, glow=True)
	m.lathe([(0.08 * s, -0.06 * s), (0.12 * s, 0.0), (0.1 * s, 0.02 * s)], IRON, sides=6, at=at)


def loop(m, put, u, h, tall=0.75):
	"""For arrows."""
	m.beam(put(u, h - tall / 2, 0.055), put(u, h + tall / 2, 0.055), (0.1, 0.05), HOLLOW, bevel=0)
	m.beam(put(u - 0.14, h, 0.055), put(u + 0.14, h, 0.055), (0.09, 0.05), HOLLOW, bevel=0)
	for s in (-1, 1):
		m.beam(put(u + s * 0.16, h - tall / 2 - 0.05, 0.04), put(u + s * 0.16, h + tall / 2 + 0.05, 0.04), (0.11, 0.1), PALE, dye="stone")


def window(m, put, u, h, wide=0.5, tall=1.2, lit=True):
	"""Pointed, with leaded glass and a frame of pale stone. h is its sill."""
	half = wide / 2
	outline = [(-half, 0.0), (half, 0.0), (half, tall * 0.62), (half * 0.62, tall * 0.84), (0, tall), (-half * 0.62, tall * 0.84), (-half, tall * 0.62)]
	mesh = bmesh.new()
	mesh.faces.new([mesh.verts.new(put(u + a, h + b, 0.05)) for a, b in outline])
	m.add(mesh, PANE if lit else HOLLOW, glow=lit)
	for (a, b), (c, e) in zip(outline[1:], outline[2:] + outline[:1]):
		m.beam(put(u + a * 1.14, h + b, 0.06), put(u + c * 1.14, h + e, 0.06), (0.15, 0.15), PALE, dye="stone")
	m.beam(put(u - half - 0.16, h - 0.05, 0.09), put(u + half + 0.16, h - 0.05, 0.09), (0.13, 0.24), PALE, dye="stone")
	m.beam(put(u, h, 0.065), put(u, h + tall * 0.9, 0.065), 0.045, IRON, bevel=0)


def ivy(m, put, u, low, high, wide=0.35):
	d = m.dice
	dark, light = rgb("2f6030"), rgb("93ba4a")
	for i in range(int((high - low) * 42 * wide / 0.35)):
		t = d.random() ** 1.5
		spread = wide * (1.25 - 0.95 * t) * d.uniform(-1, 1)
		a = u + 0.22 * math.sin(t * 4.0 + u) + spread
		h = low + (high - low) * t
		r = d.uniform(0.08, 0.13)
		out = d.uniform(0.06, 0.12) + 0.1 * (1 - abs(spread) / (wide * 1.3))
		tip, left, right, top = put(a + d.uniform(-0.04, 0.04), h - r * 1.5, out + 0.05), put(a - r, h, out), put(a + r, h, out), put(a, h + r, out - 0.04)
		mesh = bmesh.new()
		heart = mesh.verts.new(put(a, h, out + 0.045))
		ring = [mesh.verts.new(p) for p in (tip, right, top, left)]
		for k in range(4):
			mesh.faces.new((heart, ring[k], ring[(k + 1) % 4]))
		colour = mix(dark, light, d.uniform(0.0, 0.7) + 0.3 * t)
		m.add(mesh, lambda at, normal, c=colour: c, jitter=0.06)


def parapet(m, put, across, base, thick=(-0.25, 0.25), count=3, low=0.45, high=0.45, paint=STONE):
	"""With merlons, count of them evenly along it, so that they go on evenly in the next section."""
	u0, u1 = across
	step = (u1 - u0) / count
	deep = thick[1] - thick[0]
	out = (thick[0] + thick[1]) / 2
	turn = math.degrees(math.atan2(*reversed((put(1, 0, 0) - put(0, 0, 0)).xy)))
	for i in range(count):
		u = u0 + step * (i + 0.5)
		block(m, (step - 0.015, deep, low), put(u, base + low / 2, out), paint, turn=(0, 0, turn), bevel=0.08)
		block(m, (step * 0.56, deep * 0.94, high), put(u, base + low + high / 2 - 0.01, out), paint, turn=(0, 0, turn), bevel=0.1)
		block(m, (step * 0.62, deep * 1.12, 0.1), put(u, base + low + high + 0.03, out), PALE, turn=(0, 0, turn), bevel=0.25)


def crown(m, x, y, z, r, count=8, tall=0.34, paint=STONE):
	"""What a round tower ends in: brackets, a ring that stands out, and merlons."""
	for i in range(count + 4):
		a = TAU * i / (count + 4)
		block(m, (0.13, 0.24, 0.28), (x + math.cos(a) * (r + 0.05), y + math.sin(a) * (r + 0.05), z - 0.16), PALE, turn=(0, 0, math.degrees(a) + 90))
	m.lathe([(r + 0.16, 0.0), (r + 0.2, 0.06), (r + 0.18, 0.26), (r + 0.1, 0.3)], PALE, sides=count * 2, at=(x, y, z), rough=0.012, dye="stone")
	for i in range(count):
		a = TAU * (i + 0.5) / count
		wide = TAU * (r + 0.1) / count * 0.6
		block(m, (wide, 0.17, tall), (x + math.cos(a) * (r + 0.07), y + math.sin(a) * (r + 0.07), z + 0.26 + tall / 2), paint, turn=(0, 0, math.degrees(a) + 90))


def cone(m, x, y, z, r, high, paint=TILES, sides=12, tip=1.0):
	"""A roof of tiles that flares at its eaves, and gold on top."""
	def wide(v):
		return r * (0.84 * (1 - v) + 0.16 * (1 - v) ** 4) + 0.015
	m.lathe([(r * 0.9, -0.04)] + [(wide(v), high * v) for v in (0.0, 0.12, 0.3, 0.6, 1.0)], ("5a2a2a", "8a3a2c"), sides=sides, at=(x, y, z))

	def at(u, v, lift):
		a = TAU * u
		return Vector((x + math.cos(a) * (wide(v) + lift), y + math.sin(a) * (wide(v) + lift), z + high * v + lift * 0.5))
	tiles(m, at, max(4, round(high / 0.36)), lambda v: max(5, round(TAU * wide(v) / 0.36)), paint)
	m.lathe([(r * 0.16, 0.0), (r * 0.1, 0.12), (0.03, 0.3)], GOLD, sides=8, at=(x, y, z + high * 0.9))
	finial(m, x, y, z + high + 0.05, tip)


def tower(m, x, y, low, high, r, roof=0.0, paint=STONE, foot=True, wide=1.0, moss=0.0, skip=None, crowned=True, sides=14):
	"""Round. roof is how high the cone on it is, or 0 for none; wide how long its blocks are."""
	m.lathe([(r + 0.0, low), (r - 0.02, high)], MORTAR, sides=sides, at=(x, y, 0), dye="stone")
	around = TAU * r
	stones(m, drum(x, y, r - 0.02), (-around / 2, around / 2), (low + (0.55 if foot else 0), high - 0.05), paint, long=0.58 * wide, tall=0.46, deep=0.07, moss=moss, skip=skip)
	if foot:
		m.lathe([(r + 0.2, low - 0.3), (r + 0.17, low + 0.36), (r + 0.03, low + 0.62)], FOOT, sides=sides, at=(x, y, 0), rough=0.02, dye="stone")
	if crowned:
		crown(m, x, y, high, r, max(6, round(r * 9)), paint=paint)
	if roof:
		if crowned:
			m.lathe([(r - 0.02, 0.2), (r - 0.05, 0.72)], HOLLOW, sides=sides, at=(x, y, high))
		cone(m, x, y, high + (0.62 if crowned else 0.0), r + 0.24, roof, tip=0.8 + 0.25 * r)


def gable(m, x0, x1, half, eaves, ridge, paint=TILES, over=0.3, along_y=False, middle=0.0, boards=(True, True)):
	"""A roof of tiles whose ridge runs along x, or y."""
	def turned(u, w, z):
		return Vector((middle + w, u, z)) if along_y else Vector((u, middle + w, z))
	drop = (ridge - eaves) * over / half
	for side in (-1, 1):
		def at(u, v, lift, side=side):
			flip = side if not along_y else -side
			u = u if flip < 0 else 1 - u
			curve = 0.09 * math.sin(math.pi * v)
			return turned(x0 - over + (x1 - x0 + 2 * over) * u, side * ((half + over) * (1 - v) + lift * 0.7), eaves - drop + (ridge - eaves + drop) * v - curve + lift)
		mesh = bmesh.new()
		grid = [[mesh.verts.new(at(i, v / 3, 0.01)) for i in (0, 1)] for v in range(4)]
		under = [[mesh.verts.new(at(i, v / 3, -0.09)) for i in (0, 1)] for v in range(4)]
		for a, b, c, e in zip(grid, grid[1:], under, under[1:]):
			mesh.faces.new((a[0], a[1], b[1], b[0]))
			mesh.faces.new((c[1], c[0], e[0], e[1]))
		m.add(mesh, "6a302a")
		long = math.hypot(half + over, ridge - eaves + drop)
		tiles(m, at, max(3, round(long / 0.34)), lambda v: max(3, round((x1 - x0 + 2 * over) / 0.38)), paint)
		for end in [e for e, there in zip((x0 - over, x1 + over), boards) if there]:
			m.beam(turned(end, side * (half + over + 0.05), eaves - drop - 0.02), turned(end, 0, ridge + 0.1), (0.12, 0.2), WOOD)
	n = max(2, round((x1 - x0 + 2 * over) / 0.5))
	for i in range(n):
		a, b = (x0 - over + (x1 - x0 + 2 * over) * (i + k) / n for k in (0.02, 1.04))
		m.beam(turned(a, 0, ridge + 0.07), turned(min(b, x1 + over), 0, ridge + 0.1), (0.24, 0.24), TILES[1])


def arch(m, y, side, half, spring, apex, top, goes_on, edge, thick=0.3, paint=STONE, limit=None):
	"""A wall over a gateway along x, facing side (-1 or 1) in y, with an arch where it meets its towers. It is open to
	the next one where it goes on; edge is where a section ends."""
	closed = [not goes_on & 1, not goes_on & 2]
	reach = half if all(closed) else min(half * 2, 1.5)

	def bottom(x):
		found = apex
		for way, is_closed in zip((-1, 1), closed):
			if is_closed:
				near = half - x * way
				if near < reach:
					found = min(found, spring + (apex - spring) * math.sqrt(max(0.0, 1 - ((reach - max(near, 0.0)) / reach) ** 2)))
		return found
	x0 = -edge if not closed[0] else -(limit or half + 0.25)
	x1 = edge if not closed[1] else (limit or half + 0.25)
	out = (0, side)
	put = face((0, y), out)
	flip = 1 if side > 0 else -1  # u runs towards -x on the side that faces +y.
	mesh = bmesh.new()
	n = 20
	columns = []
	for i in range(n + 1):
		x = x0 + (x1 - x0) * i / n
		columns.append([mesh.verts.new((x, y + side * d, z)) for d, z in ((0, bottom(x)), (0, top), (-thick, top), (-thick, bottom(x)))])
	for a, b in zip(columns, columns[1:]):
		for k in range(4):
			quad = (a[k], a[(k + 1) % 4], b[(k + 1) % 4], b[k])
			mesh.faces.new(quad if side > 0 else quad[::-1])
	bmesh.ops.recalc_face_normals(mesh, faces=mesh.faces[:])
	m.add(mesh, MORTAR, dye="stone")
	stones(m, put, tuple(sorted((-flip * x0, -flip * x1))), (spring, top), paint, tall=0.4, long=0.6, skip=lambda u, h: h < bottom(-flip * u) + 0.12)
	# The stones of the arch itself, all leaning to its middle.
	path = [(x0 + (x1 - x0) * i / 240) for i in range(241)]
	path = [(x, bottom(x)) for x in path if (x > -half or not closed[0]) and (x < half or not closed[1])]
	size, last, number = 0.34, None, 0
	gone = size / 2
	for (x, z), (x2, z2) in zip(path, path[1:]):
		gone += math.hypot(x2 - x, z2 - z)
		if gone >= size:
			gone = 0.0
			turn = math.degrees(math.atan2(z2 - z, x2 - x))
			a = math.radians(turn)
			block(m, (size * 0.95, thick + 0.16, 0.34), (x - math.sin(a) * 0.14, y + side * (0.05 - thick / 2), z + math.cos(a) * 0.14), PALE, turn=(0, -turn, 0))
	if all(closed):
		block(m, (0.36, thick + 0.28, 0.56), (0, y + side * (0.06 - thick / 2), apex + 0.22), PALE)
		m.ball((0.15, 0.1, 0.15), (0, y + side * 0.22, apex + 0.26), GOLD, fine=1)
	return put


def portcullis(m, y, x0, x1, low, high):
	"""Drawn up, so that only its teeth show."""
	n = max(2, round((x1 - x0) / 0.3))
	for i in range(n + 1):
		x = x0 + (x1 - x0) * i / n
		if i in (0, n) and x1 - x0 < 3.9:
			continue
		m.beam((x, y, low + 0.16), (x, y, high), 0.075, IRON, bevel=0)
		m.lathe([(0.004, 0.0), (0.055, 0.17)], ("6a6474", "8f8a98"), sides=4, at=(x, y, low))
	m.beam((x0, y, low + 0.34), (x1, y, low + 0.34), (0.06, 0.1), IRON, bevel=0)


def slabs(m, x0, x1, y0, y1, top, size=0.8, paint=PALE):
	stones(m, lambda u, h, d: Vector((u, h, top - 0.04 + d * 0.8)), (x0, x1), (y0, y1), paint, tall=size, long=size * 1.1, deep=0.05, gap=0.03)


# Walls to walk on -------------------------------------------------------------------------------------------------------

def rampart(name, joined):
	m = Model(name, 40 + joined)
	ends = [1.95 if not joined & 1 << i else 2.0 for i in range(4)]
	solid(m, (-ends[1], -ends[2], -0.3), (ends[0], ends[3], TOP - 0.045))
	slabs(m, -2, 2, -2, 2, TOP)
	for i, out in enumerate(SIDES):
		if joined & 1 << i:
			continue
		put = face((out[0] * 1.95, out[1] * 1.95), out)
		# Further round corners, where the next side is a face too. u runs to the left of out.
		left, right = (-out[1], out[0]), (out[1], -out[0])
		far = 2.0 + (0.0 if joined & 1 << SIDES.index(left) else 0.02)
		near = -2.0 - (0.0 if joined & 1 << SIDES.index(right) else 0.02)
		stones(m, put, (near, far), (0.5, TOP - 0.5), moss=0.2)
		stones(m, put, (near * 1.03 if near < -2 else near, far * 1.03 if far > 2 else far), (-0.3, 0.5), FOOT, tall=0.4, long=0.8, deep=0.15, moss=0.5)
		# What the parapet stands out on.
		for k in range(6):
			u = -2 + 4 * (k + 0.5) / 6
			block(m, (0.2, 0.3, 0.3), put(u, TOP - 0.42, 0.12), PALE, turn=(0, 0, 90 * (i < 2)))
		stones(m, put, (near, far), (TOP - 0.28, TOP), PALE, tall=0.28, long=0.66, deep=0.25)
		parapet(m, put, (-2, 2), TOP, (-0.2, 0.24))
		for u in (-1.33, 1.33):
			loop(m, put, u, 1.95)
		banner(m, put, 0.0, TOP - 0.45, 0.7, 1.55, 0.2)
	# Round where two faces meet.
	for a, b in ((0, 2), (0, 3), (1, 2), (1, 3)):
		if joined & (1 << a | 1 << b):
			continue
		x, y = SIDES[a][0] * 1.9, SIDES[b][1] * 1.9
		m.lathe([(0.1, TOP - 1.3), (0.26, TOP - 1.0), (0.45, TOP - 0.45), (0.47, TOP + 1.0)], STONE, sides=10, at=(x, y, 0), rough=0.01, dye="stone")
		stones(m, drum(x, y, 0.45), (-TAU * 0.225, TAU * 0.225), (TOP - 0.3, TOP + 1.0), STONE, long=0.42, tall=0.4, deep=0.05)
		cone(m, x, y, TOP + 1.0, 0.62, 0.95, sides=10, tip=0.6)
	if joined in (3, 12):
		out = SIDES[2 if joined == 3 else 1]
		ivy(m, face((out[0] * 2.0, out[1] * 2.0), out), -1.4 if joined == 3 else 1.3, 0.0, 2.1)
	m.finish(FOLDER, reach=0.8, angle=35)


def stairs(name):
	"""Up along a rampart at +x, towards +y; the last quarter is level, and open to the wall."""
	m = Model(name, 61)
	steps = 16

	def high(y):
		return min(TOP, max(0.0, TOP * (y + 4.0) / 6.0))
	for i in range(steps):
		y, z = -4.0 + 6.0 * (i + 0.5) / steps, TOP * (i + 1) / steps
		solid(m, (-0.8, y - 0.19, -0.3), (1.0, y + 0.19, z - 0.06), FOOT[0])
		for k in range(2):
			block(m, (0.89, 0.42, 0.13), (-0.35 + 0.9 * k, y - 0.02, z - 0.065), PALE, bevel=0.2)
	solid(m, (-0.8, 2.0, -0.3), (1.0, 3.9, TOP - 0.05))
	slabs(m, -0.8, 1.0, 2.0, 3.9, TOP, 0.9)
	solid(m, (-0.95, 2.0, -0.3), (-0.8, 3.95, TOP))
	side = face((-0.93, 0.0), (-1, 0))
	stones(m, side, (-3.95, 4.0), (0.0, TOP), skip=lambda u, h: h > high(-u) + 0.15, moss=0.3)
	stones(m, face((0.05, 3.93), (0, 1)), (-0.98, 0.98), (0.0, TOP), moss=0.3)
	for i in range(6):
		y = -3.5 + i
		z = high(y + 0.5)
		solid(m, (-0.94, y - 0.5, -0.3), (-0.79, y + 0.5, max(z - 0.1, 0.1)))
		block(m, (0.3, 1.0, 0.72), (-0.87, y, z + 0.14), STONE, bevel=0.1)
		block(m, (0.38, 1.03, 0.1), (-0.87, y, z + 0.54), PALE, bevel=0.25)
	parapet(m, face((-0.87, 3.0), (-1, 0)), (-1.0, 1.0), TOP, (-0.15, 0.15), 2, 0.4, 0.3)
	parapet(m, face((0.05, 3.87), (0, 1)), (-0.9, 0.95), TOP, (-0.15, 0.13), 2, 0.4, 0.3)
	# A post with a light where one goes up.
	m.tube([(-0.87, -4.0, -0.2, 0.17), (-0.87, -4.0, 1.75, 0.13)], STONE, sides=7, rings=3, rough=0.04, dye="stone")
	lantern(m, face((-0.87, -4.12), (0, -1)), 0.0, 1.0)
	m.finish(FOLDER, reach=0.8, angle=35)


def gateway(name, goes_on):
	"""The way through a rampart that goes on along x."""
	m = Model(name, 70 + goes_on)
	slabs(m, -2, 2, -2, 2, 0.05, 0.62, ("6f675f", "a0937f"))
	solid(m, (-2, -1.95, TOP - 0.2), (2, 1.95, TOP - 0.045))
	slabs(m, -2, 2, -1.95, 1.95, TOP)
	for i in range(5):
		m.beam((-2, -1.6 + 0.8 * i, TOP - 0.28), (2, -1.6 + 0.8 * i, TOP - 0.28), (0.2, 0.22), WOOD)
	for side in (0, 1):
		if goes_on & 1 << side:
			continue
		way = side * 2 - 1
		solid(m, (min(way * 1.45, way * 2), -1.95, -0.3), (max(way * 1.45, way * 2), 1.95, TOP - 0.1))
		put = face((way * 1.45, 0), (-way, 0))
		stones(m, put, (-1.95, 1.95), (0.0, TOP - 0.35))
		lantern(m, put, 0.0, 1.9, 0.9)
	for y in (-1, 1):
		put = face((0, y * 1.7), (0, y))
		parapet(m, put, (-2, 2), TOP, (-0.15, 0.18))
		stones(m, face((0, y * 1.85), (0, y)), (-2, 2), (TOP - 0.35, TOP), PALE, tall=0.35, deep=0.05)
		portcullis(m, y * 1.8, -1.4 if not goes_on & 1 else -2, 1.4 if not goes_on & 2 else 2, 2.95, TOP - 0.3)
	m.finish(FOLDER, reach=0.8, angle=35)


def gatehouse(name, goes_on):
	"""Around a gateway; zero is the walkway. Towers on both sides of it, and an arch in front of its doors."""
	m = Model(name, 80 + goes_on)
	for side in (0, 1):
		if goes_on & 1 << side:
			continue
		way = side * 2 - 1
		for y in (-1, 1):
			x = way * 2.0
			tower(m, x, y * 2.1, -TOP, 2.4, 0.58, 1.9, wide=0.85, moss=0.15)
			put = face((x, y * 2.66), (0, y))
			loop(m, put, 0.0, 1.5)
			banner(m, put, 0.0, 0.75, 0.56, 1.5, 0.1)
			lantern(m, put, 0.0, -2.0, 1.1)
			pennant(m, x, y * 2.1, 5.15, turn=20 if way > 0 else 35)
	for y in (-1, 1):
		put = arch(m, y * 2.62, y, 1.42, -1.1, 0.42, 1.25, goes_on, 2.0, limit=1.9)
		x0, x1 = (-2.0 if goes_on & 1 else -1.5), (2.0 if goes_on & 2 else 1.5)
		ends = tuple(sorted((-y * x0, -y * x1)))
		stones(m, put, ends, (1.25, 1.45), PALE, tall=0.2, long=0.6, deep=0.12)
		parapet(m, put, ends, 1.45, (-0.26, 0.08), 3, 0.2, 0.4)
	m.finish(FOLDER, reach=0.8, angle=35, ground=False)


def leaf(name, tall, kind=2):
	"""One of the two doors: it hangs at the origin and reaches a metre along x, before it is stretched."""
	m = Model(name, 90 + kind)
	n = 4
	for i in range(n):
		m.box((1.0 / n - 0.008, 0.14, tall - 0.06 - 0.03 * (i % 2)), ((i + 0.5) / n, 0, tall / 2 + 0.02), PLANK if kind > 1 else WOOD, bevel=0.1)
	for z in (0.16, 0.5, 0.86) if tall > 4.4 else (0.2, 0.78):
		for y in (-1, 1):
			if kind == 1:
				m.beam((0.02, y * 0.11, tall * z), (0.98, y * 0.11, tall * z), (0.1, 0.24), PLANK)
			else:
				m.beam((0.0, y * 0.1, tall * z), (0.94, y * 0.1, tall * z), (0.05, 0.17), IRON)
				for i in range(4):
					m.box((0.07, 0.06, 0.07), (0.125 + 0.25 * i, y * 0.14, tall * z), GOLD if kind == 3 else ("6a6474", "8f8a98"), bevel=0.25)
	for y in (-1, 1):
		m.beam((0.9, y * 0.16, tall * 0.34), (0.9, y * 0.16, tall * 0.34 + 0.35), 0.06, GOLD if kind == 3 else IRON)
		if kind == 1:
			m.beam((0.06, y * 0.1, tall * 0.2), (0.94, y * 0.1, tall * 0.76), (0.08, 0.2), PLANK)
	m.finish(FOLDER, reach=0.4, angle=35)


# Walls ------------------------------------------------------------------------------------------------------------------

def log(m, x, y, tall, r=0.26, low=-0.3, paint=("5a4038", "9a7352")):
	d = m.dice
	m.lathe([(r, low), (r * 0.97, tall * 0.5), (r * 0.9, tall - 0.75)], paint, sides=7, at=(x, y, 0), rough=0.04, close=(False, False))
	m.lathe([(r * 0.9, tall - 0.75), (0.02, tall, d.uniform(-0.04, 0.04), d.uniform(-0.04, 0.04))], ("c29a6c", "e8c690"), sides=7, at=(x, y, 0))


def wall(name, kind):
	"""One cell of wall, seen from every side, since it doesn't know which way it goes on."""
	m = Model(name, 100 + kind)
	if kind == 1:
		solid(m, (-0.72, -0.72, -0.3), (0.72, 0.72, 3.6), "3a2a2a", "wood")
		for i in range(4):
			for s in (-1, 1):
				t = -0.75 + 0.5 * i
				log(m, t, 0.76 * s, 5.35 + 0.16 * ((i * 3 + s) % 4))
				if 0 < i < 3:
					log(m, 0.76 * s, t, 5.3 + 0.16 * ((i * 5 + s) % 4))
		for z in (1.3, 3.7):
			for s in (-1, 1):
				m.beam((-1.0, s * 1.02, z), (1.0, s * 1.02, z + 0.06), (0.12, 0.17), PLANK)
				m.beam((s * 1.02, -1.0, z), (s * 1.02, 1.0, z), (0.12, 0.17), PLANK)
		m.finish(FOLDER, reach=0.7, angle=35)
		return
	paint = STONE if kind == 2 else PALE
	body = 5.1 if kind == 2 else 5.9
	solid(m, (-0.95, -0.95, -0.3), (0.95, 0.95, body))
	for i, out in enumerate(SIDES):
		put = face((out[0] * 0.95, out[1] * 0.95), out)
		stones(m, put, (-1.0, 1.0), (0.6, body - 0.25), paint, tall=0.56, long=0.9, moss=0.15)
		stones(m, put, (-1.02, 1.02), (-0.3, 0.6), FOOT, tall=0.45, long=1.0, deep=0.12, moss=0.45)
		stones(m, put, (-1.0, 1.0), (body - 0.25, body), PALE, tall=0.25, long=0.66, deep=0.16)
		loop(m, put, 0.0, body * 0.62)
		if kind == 3:
			m.beam(put(-1.0, body - 0.55, 0.06), put(1.0, body - 0.55, 0.06), (0.06, 0.26), "dcdcdc", bevel=0, dye="team")
	slabs(m, -1, 1, -1, 1, body + 0.02, 1.0)
	for x in (-1, 1):
		for y in (-1, 1):
			block(m, (0.62, 0.62, 0.62), (0.72 * x, 0.72 * y, body + 0.28), paint)
			if kind == 2:
				block(m, (0.7, 0.7, 0.12), (0.72 * x, 0.72 * y, body + 0.62), PALE, bevel=0.25)
			else:
				m.lathe([(0.5, 0.0), (0.03, 0.42)], TILES, sides=4, at=(0.72 * x, 0.72 * y, body + 0.58), turn=(0, 0, 45))
	m.finish(FOLDER, reach=0.8, angle=35)


OPENING = {1: 4.64, 2: 5.28, 3: 6.08}


def wall_gate(name, kind, goes_on):
	"""In the place of a cell of wall that goes on along x."""
	m = Model(name, 110 + kind * 4 + goes_on)
	opening = OPENING[kind]
	paint = STONE if kind == 2 else PALE
	x0, x1 = (-1.0 if goes_on & 1 else -0.5), (1.0 if goes_on & 2 else 0.5)
	for side in (0, 1):
		if goes_on & 1 << side:
			continue
		way = side * 2 - 1
		x = way * 0.98
		for y in (-1, 1):
			put = face((x, y * 1.22), (0, y))
			if kind == 1:
				log(m, x - 0.2, y * 0.8, opening + 2.2, 0.27)
				log(m, x + 0.24, y * 0.8, opening + 1.9, 0.25)
				banner(m, face((x, y * 1.1), (0, y)), 0.0, opening - 0.3, 0.6, 1.7, 0.08)
				lantern(m, face((x, y * 1.08), (0, y)), 0.0, 1.9)
			else:
				tower(m, x, y * 0.74, 0.0, opening + 1.5, 0.46, 1.7 if kind == 3 else 0.0, paint, wide=0.8)
				loop(m, put, 0.0, opening + 0.9)
				banner(m, put, 0.0, opening + 0.2, 0.52, 1.8, 0.08)
				lantern(m, put, 0.0, 1.9)
				if kind == 3:
					pennant(m, x, y * 0.74, opening + 4.0, 0.7)
		if kind == 1:
			for z in (0.9, opening - 0.1, opening + 1.2):
				for s in (-1, 1):
					m.beam((x + s * 0.48, -1.1, z), (x + s * 0.48, 1.1, z), (0.13, 0.17), PLANK)
			solid(m, (x - 0.38, -0.8, -0.3), (x + 0.38, 0.8, opening), "3a2a2a", "wood")
		else:
			solid(m, (x - 0.44, -0.7, -0.3), (x + 0.44, 0.7, opening + 1.4))
			stones(m, face((x - way * 0.42, 0), (-way, 0)), (-0.4, 0.4), (0.0, opening + 1.2), paint, long=0.8)
			stones(m, face((x + way * 0.44, 0), (way, 0)), (-0.4, 0.4), (0.0, opening + 1.4), paint, long=0.8)
	if kind == 1:
		for y in (-0.62, 0.62):
			m.beam((x0, y, opening + 0.18), (x1, y, opening + 0.18), (0.34, 0.34), WOOD)
			n = round((x1 - x0) / 0.34)
			for i in range(n):
				x = x0 + (x1 - x0) * (i + 0.5) / n
				m.box(((x1 - x0) / n - 0.02, 0.1, 0.8 + 0.1 * (i % 2)), (x, y * 1.35, opening + 0.75), PLANK, bevel=0.15)
		m.box((x1 - x0, 1.7, 0.1), ((x0 + x1) / 2, 0, opening + 0.38), PLANK, bevel=0.1)
	else:
		for y in (-1, 1):
			put = arch(m, y * 0.86, y, 0.5, opening - 0.75, opening - 0.06, opening + 0.85, goes_on, 1.0, 0.3, paint, 0.7)
			ends = tuple(sorted((-y * x0, -y * x1)))
			parapet(m, put, ends, opening + 0.85, (-0.28, 0.1), max(1, round((x1 - x0) / 0.7)), 0.2, 0.38, paint)
		solid(m, (x0, -0.6, opening), (x1, 0.6, opening + 0.85))
		portcullis(m, 0.45, x0, x1, opening - 0.6, opening + 0.05)
	if kind == 1:
		for i in range(8):
			m.beam((x0 - 0.1, -0.88 + 0.25 * i, -0.02), (x1 + 0.1, -0.88 + 0.25 * i, -0.02), (0.235, 0.12), WOOD, bevel=0.15)
	else:
		slabs(m, x0 - 0.1, x1 + 0.1, -1, 1, 0.05, 0.5, ("6f675f", "a0937f"))
	m.finish(FOLDER, reach=0.8, angle=35)


# What stands on walls -----------------------------------------------------------------------------------------------------

def hoarding(name, goes_on):
	"""A roof over archers on a rampart; zero is the walkway, and they walk through between the posts."""
	m = Model(name, 130 + goes_on)
	tall = 2.5
	x0, x1 = (-2.0 if goes_on & 1 else -1.86), (2.0 if goes_on & 2 else 1.86)
	for y in (-1, 1):
		for x in (-1.84, 0.0, 1.84):
			m.beam((x, y * 1.84, 0), (x, y * 1.84, tall), 0.19, WOOD)
			for s in (-1, 1):
				if abs(x + s * 0.6) < 2:
					m.beam((x, y * 1.84, tall - 0.7), (x + s * 0.55, y * 1.84, tall - 0.05), 0.11, WOOD)
		m.beam((x0 - 0.1, y * 1.84, tall), (x1 + 0.1, y * 1.84, tall), 0.22, WOOD)
		n = 9
		for i in range(n):
			x = x0 + (x1 - x0) * (i + 0.5) / n
			m.box(((x1 - x0) / n - 0.025, 0.09, (0.98 if i % 3 == 1 else 1.42)), (x, y * 2.16, 0.55 + (0.0 if i % 3 == 1 else 0.22)), PLANK, bevel=0.15)
		m.beam((x0, y * 2.24, 0.3), (x1, y * 2.24, 0.3), (0.07, 0.15), WOOD)
		m.beam((x0, y * 2.24, 0.85), (x1, y * 2.24, 0.85), (0.07, 0.15), WOOD)
		for x in (-1.0, 1.0):
			m.lathe([(0.34, 0.0), (0.3, 0.05), (0.02, 0.09)], ("c8c8c8", "f2f2f2"), sides=10, at=(x, y * 2.28, 0.6), turn=(90 if y < 0 else -90, 0, 0), dye="team")
			m.ball((0.09, 0.06, 0.09), (x, y * 2.38, 0.6), GOLD, fine=1)
	gable(m, x0 + (0.25 if goes_on & 1 else 0), x1 - (0.25 if goes_on & 2 else 0), 2.0, tall + 0.12, tall + 2.0, over=0.25, boards=(not goes_on & 1, not goes_on & 2))
	for side in (0, 1):
		if goes_on & 1 << side:
			continue
		x = (side * 2 - 1) * 1.9
		mesh = bmesh.new()
		points = [(-1.95, tall + 0.1), (1.95, tall + 0.1), (0, tall + 1.9)]
		mesh.faces.new([mesh.verts.new((x, a, b)) for a, b in points])
		mesh.faces.new([mesh.verts.new((x - 0.03, a, b)) for a, b in points[::-1]])
		m.add(mesh, PLANK)
		m.beam((x, 0, tall), (x, 0, tall + 1.8), 0.14, WOOD)
		lantern(m, face((x, 0), (side * 2 - 1, 0)), 0.0, tall - 0.1, 0.9)
		finial(m, x + 0.2 * (side * 2 - 1), 0, tall + 2.2, 0.9)
	m.finish(FOLDER, reach=0.8, angle=35, ground=False)


def turret(name, kind):
	"""On top of a cell of wall."""
	m = Model(name, 140 + kind)
	for i in range(8):
		a = TAU * (i + 0.5) / 8
		m.beam((math.cos(a) * 0.72, math.sin(a) * 0.72, -0.1), (math.cos(a) * 1.02, math.sin(a) * 1.02, 0.28), 0.14, WOOD)
	m.lathe([(1.12, 0.22), (1.16, 0.26), (1.12, 0.36)], PLANK, sides=12)
	if kind == 1:
		for i in range(16):
			a = TAU * (i + 0.5) / 16
			if i % 4 == 1:
				continue
			m.box((0.36, 0.08, 0.72 + 0.06 * (i % 2)), (math.cos(a) * 1.02, math.sin(a) * 1.02, 0.7), PLANK, turn=(0, 0, math.degrees(a) + 90))
		for i in range(4):
			a = TAU * (i + 0.5) / 4
			m.beam((math.cos(a) * 0.92, math.sin(a) * 0.92, 0.3), (math.cos(a) * 0.92, math.sin(a) * 0.92, 2.0), 0.14, WOOD)
		m.lathe([(1.0, 1.9), (1.0, 2.02)], WOOD, sides=12)
		cone(m, 0, 0, 1.98, 1.24, 1.55, sides=12)
	else:
		m.lathe([(0.98, 0.3), (0.97, 1.75)], MORTAR, sides=14, dye="stone")
		stones(m, drum(0, 0, 0.97), (-TAU * 0.485, TAU * 0.485), (0.34, 1.75), STONE, long=0.5, tall=0.36, deep=0.07)
		for i in range(4):
			a = TAU * i / 4
			m.beam((math.cos(a) * 0.93, math.sin(a) * 0.93, 1.1), (math.cos(a) * 1.09, math.sin(a) * 1.09, 1.1), (0.56, 0.22), HOLLOW, bevel=0)
			for s in (-0.17, 0.17):
				m.beam((math.cos(a) * 0.95, math.sin(a) * 0.95, 1.1 + s), (math.cos(a) * 1.13, math.sin(a) * 1.13, 1.1 + s), (0.7, 0.1) if abs(math.sin(a)) < 0.5 else (0.7, 0.1), PALE, dye="stone")
		cone(m, 0, 0, 1.72, 1.22, 1.15, sides=12, tip=0.8)
	m.finish(FOLDER, reach=0.8, angle=35, ground=False)


# The keep -----------------------------------------------------------------------------------------------------------------

def keep(name, kind):
	"""The great hall with its door towards -y, towers around it, and a tall one behind. Each step up adds to it."""
	m = Model(name, 150 + kind)
	paint = STONE if kind < 3 else PALE
	eaves = (5.2, 5.8, 6.2)[kind - 1]
	half, front, back = 2.65, -2.85, 2.4
	slabs(m, -3.9, 3.9, -3.9, 3.9, 0.12, 0.75, ("7d746b", "ab9e8a"))
	stones(m, face((0, -3.9), (0, -1)), (-3.9, 3.9), (-0.3, 0.1), FOOT, tall=0.4)
	stones(m, face((0, 3.9), (0, 1)), (-3.9, 3.9), (-0.3, 0.1), FOOT, tall=0.4)
	for s in (-1, 1):
		stones(m, face((s * 3.9, 0), (s, 0)), (-3.9, 3.9), (-0.3, 0.1), FOOT, tall=0.4)
	solid(m, (-half + 0.05, front + 0.05, -0.3), (half - 0.05, back, eaves))
	ahead = face((0, front + 0.05), (0, -1))
	ridge = eaves + 2.9
	stones(m, ahead, (-half, half), (0.5, eaves), paint, skip=lambda u, h: abs(u) < 0.95 and h < 2.9)
	stones(m, ahead, (-half, half), (0.1, 0.5), FOOT, deep=0.14, skip=lambda u, h: abs(u) < 0.95)
	# The gable above it.
	mesh = bmesh.new()
	mesh.faces.new([mesh.verts.new(ahead(u, h, 0)) for u, h in ((-half, eaves), (half, eaves), (0, ridge))])
	m.add(mesh, MORTAR, dye="stone")
	stones(m, ahead, (-half, half), (eaves, ridge), paint, skip=lambda u, h: abs(u) > half * (ridge - h) / (ridge - eaves) - 0.1, tall=0.36, long=0.5)
	gable(m, front + 0.1, back, half, eaves, ridge, along_y=True, over=0.32)
	finial(m, 0, front - 0.2, ridge + 0.25, 1.3)
	for s in (-1, 1):
		side = face((s * (half - 0.05), 0), (s, 0))
		stones(m, side, (front, back), (0.5, eaves), paint, moss=0.15) if s < 0 else stones(m, side, (front, back), (0.5, eaves), paint)
		stones(m, side, (front, back), (0.1, 0.5), FOOT, deep=0.14, moss=0.4)
		for y in (-1.15, 0.65):
			window(m, side, s * y, 2.5, 0.62, 1.7)
		for y in (-0.25,):
			block(m, (0.55, 0.5, eaves - 1.2), (s * (half + 0.2), y, (eaves - 1.2) / 2), PALE, bevel=0.12)
			block(m, (0.5, 0.56, 0.3), (s * (half + 0.16), y, eaves - 1.1), PALE, turn=(0, s * 35, 0))
	# The door: two leaves under a round arch, with steps, lamps and the arms of the house.
	for s in (-1, 1):
		for i in range(3):
			x = s * (0.14 + 0.26 * i)
			m.box((0.245, 0.14, 2.35 + 0.34 * math.cos(x * 1.5)), (x, front + 0.0, (2.35 + 0.34 * math.cos(x * 1.5)) / 2 + 0.3), PLANK, bevel=0.1)
		for z in (0.85, 2.0):
			m.beam((s * 0.06, front - 0.09, z), (s * 0.8, front - 0.09, z), (0.05, 0.13), IRON)
		m.ball(0.07, (s * 0.14, front - 0.13, 1.4), GOLD, fine=1)
		for i in range(5):
			block(m, (0.36, 0.42, 0.42), (s * 1.0, front - 0.02, 0.5 + 0.42 * i), PALE)
		lantern(m, ahead, s * 1.5, 1.75, 1.2)
		window(m, ahead, s * 1.85, 3.1, 0.42, 1.25)
	for i in range(9):
		a = math.pi * i / 8
		block(m, (0.38, 0.44, 0.34), (math.cos(a) * 1.0, front - 0.03, 2.35 + math.sin(a) * 0.78), PALE, turn=(0, 90 - math.degrees(a), 0))
	for i in range(3):
		m.lathe([(1.5 - 0.27 * i, 0.0), (1.47 - 0.27 * i, 0.13)], PALE, sides=16, at=(0, front + 0.1, 0.02 + 0.13 * i), stretch=(1.1, 0.72), dye="stone")
	banner(m, ahead, 0.0, eaves + 0.1, 1.05, 1.75, 0.12)
	window(m, ahead, 0.0, eaves + 0.6, 0.5, 1.0)
	# Towers at the corners in front.
	rise_ = (1.0, 1.9, 2.6)[kind - 1]
	for s in (-1, 1):
		x, y = s * 2.95, front + 0.15
		high = eaves + rise_ + (0.5 if s > 0 and kind > 1 else 0.0)
		tower(m, x, y, 0.1, high, 0.82, 2.2 + 0.3 * kind, paint, moss=0.2 if s < 0 else 0.0)
		put = face((x, y - 0.8), (0, -1))
		loop(m, put, 0.0, 2.3)
		window(m, put, 0.0, eaves - 0.5, 0.36, 0.95)
		if kind > 1:
			banner(m, put, 0.0, eaves - 1.0, 0.6, 1.5, 0.1)
			pennant(m, x, y, high + 3.5 + 0.3 * kind, turn=25)
	# The great tower, behind.
	top = (9.4, 12.6, 14.6)[kind - 1]
	r = 1.55
	x, y = 0.0, 2.15
	tower(m, x, y, 0.1, top, r, (4.2, 5.4, 6.6)[kind - 1], paint, wide=1.3, sides=18)
	for h, turns in ((eaves + 2.3, (-60, 60, 180)), (top - 1.9, (-35, 35, 145, 215))):
		for a in turns:
			b = math.radians(a)
			out = (math.sin(b), -math.cos(b))
			window(m, face((x + out[0] * (r + 0.03), y + out[1] * (r + 0.03)), out), 0.0, h if h < top - 1.5 else top - 1.6, 0.46, 1.15)
	for a in (90, 180, 270):
		b = math.radians(a)
		out = (math.sin(b), -math.cos(b))
		loop(m, face((x + out[0] * (r + 0.02), y + out[1] * (r + 0.02)), out), 0.0, 2.6)
	pennant(m, x, y, top + 0.62 + (4.2, 5.4, 6.6)[kind - 1] + 0.7, 1.3, 25)
	# One of wood hangs from it, and a slim one stands beside.
	if kind > 1:
		for s in (-1, 1) if kind == 3 else (1,):
			tower(m, s * 2.55, 2.85, 0.1, top - 3.6 - (1.4 if s < 0 else 0.0), 0.72, 2.6, paint)
			pennant(m, s * 2.55, 2.85, top - 0.2 - (1.4 if s < 0 else 0.0), 0.8, 25)
	h = eaves + 1.2
	for s in (-1,) if kind < 3 else ():
		m.box((1.5, 1.5, 0.12), (s * 2.3, 2.4, h - 1.2), PLANK, bevel=0.1)
		for a, b in ((-1, -1), (-1, 1), (1, -1), (1, 1)):
			m.beam((s * 2.3 + a * 0.66, 2.4 + b * 0.66, h - 1.15), (s * 2.3 + a * 0.66, 2.4 + b * 0.66, h + 0.55), 0.13, WOOD)
			m.beam((s * 2.3 + a * 0.66, 2.4 + b * 0.66, 0.0), (s * 2.3 + a * 0.66, 2.4 + b * 0.66, h - 1.2), 0.16, WOOD)
		for out in SIDES:
			if out[0] != -s:
				p = face((s * 2.3 + out[0] * 0.7, 2.4 + out[1] * 0.7), out)
				for i in range(4):
					m.beam(p(-0.52 + 0.35 * i, h - 1.1, 0), p(-0.52 + 0.35 * i, h - 0.45, 0), (0.3, 0.07) if out[1] else (0.07, 0.3), PLANK)
		cone(m, s * 2.3, 2.4, h + 0.5, 1.15, 1.5, sides=10, tip=0.8)
	ivy(m, drum(-2.95, front + 0.15, 0.86), -0.5, 0.2, 3.6, 0.42)
	ivy(m, face((half + 0.02, 0), (1, 0)), 1.9, 0.2, 3.0, 0.45)
	m.finish(FOLDER, reach=1.1, angle=35)


MODELS = {"stairs_1": stairs}
for joined in range(16):
	MODELS["joined/rampart_%d" % joined] = lambda n, j=joined: rampart(n, j)
for goes_on in range(4):
	row = "_%d" % goes_on
	MODELS["joined/gateway" + row] = lambda n, g=goes_on: gateway(n, g)
	MODELS["joined/gatehouse" + row if goes_on else "gatehouse"] = lambda n, g=goes_on: gatehouse(n, g)
	MODELS["joined/archer_hoarding" + row if goes_on else "archer_hoarding"] = lambda n, g=goes_on: hoarding(n, g)
	for kind in (1, 2, 3):
		MODELS[("joined/palisade_gate_%d" + row if goes_on else "palisade_gate_%d") % kind] = lambda n, k=kind, g=goes_on: wall_gate(n, k, g)
for kind in (1, 2, 3):
	MODELS["wall_%d" % kind] = lambda n, k=kind: wall(n, k)
	MODELS["keep_%d" % kind] = lambda n, k=kind: keep(n, k)
	MODELS["doors/gate_leaf_%d" % kind] = lambda n, k=kind: leaf(n, OPENING[k], k)
MODELS["doors/gatehouse_leaf"] = lambda n: leaf(n, 4.2, 2)
MODELS["arrow_turret"] = lambda n: turret(n, 1)
MODELS["crossbow_turret"] = lambda n: turret(n, 2)

if __name__ == "__main__":
	args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [os.getcwd()]
	FOLDER = os.path.join(args[0], OUT)
	for folder in ("", "joined", "doors"):
		os.makedirs(os.path.join(FOLDER, folder), exist_ok=True)
	bpy.ops.wm.read_factory_settings(use_empty=True)
	for name in args[1:] or MODELS:
		MODELS[name](name)
