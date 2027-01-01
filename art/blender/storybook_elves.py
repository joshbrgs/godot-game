# The buildings of the elves in the storybook look: ivory stone under sweeping roofs of turquoise scales, with golden ridges that
# end in curls, pointed windows, balconies, and flowers and toadstools at their feet. Run like storybook.py:
#   blender -b --python art/blender/storybook_elves.py -- <folder of the project> [names...]
# It writes art/models/storybook/elves/<name>.glb, which tools/bake_storybook.gd turns into the meshes of art/models/buildings.
#
# Doors are towards -y (the game's +z). A cell is two metres, and nothing may reach much beyond the cells a building has.
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
	sys.path.insert(0, HERE)

import bpy  # Before bmesh, which comes with it.
import bmesh
from mathutils import Vector

import storybook_castle as castle
import storybook_village as village
from storybook_castle import FLAME, GOLD, HOLLOW, SIDES, banner, block, drum, face, ivy, lantern, pennant, solid, stones, tiles
from storybook_kit import TAU, Model

SCALES = ("17687c", "6fe0cc")
FERN = ("2a6444", "93d086")
IVORY = ("cdb890", "fff2d2")
SHELL = ("dccba8", "fff8e6")
ROOTS = ("a4906f", "d8c6a0")
SILVERWOOD = ("8d7a68", "cdb99c")
BARK = ("6a5048", "a5856a")
VIOLET = ("4a3c7c", "8a78c8")
LEAVES = ("2c6e48", "9ad878")
BLOSSOM = ("c0709c", "ffc4dc")
MOSS = ("3c7040", "98c864")
LIVING = ("6a5446", "b49c78")
BLOOMS = ("ff8fc0", "ffe08a", "c9a0ff", "ffffff", "8fe8ff")
OUT = "art/models/storybook/elves"


# Parts ------------------------------------------------------------------------------------------------------------------

def curl(m, at, way, size=0.4, thick=0.05, up=1.0):
	"""A golden scroll that starts at a point, goes on along way and rolls up."""
	way = Vector(way).normalized()
	path = []
	for i in range(13):
		t = i / 12
		a = -math.pi / 2 + t * TAU * 1.15
		r = size * 0.5 * (1 - 0.72 * t)
		p = Vector(at) + way * (size * 0.35 + math.cos(a) * r) + Vector((0, 0, up * (size * 0.5 + math.sin(a) * r)))
		path.append((p.x, p.y, p.z, thick * (1 - 0.45 * t)))
	m.tube([(at[0], at[1], at[2], thick)] + path[::2], GOLD, sides=4, rings=12)
	m.ball(thick * 1.5, path[-1][:3], GOLD, fine=1)


def crown(m, balls, paint=LEAVES, thick=1.0):
	"""Of leaves: a mass, and tufts all over it, lighter towards the top."""
	m.clump([(*b[:3], b[3] * 0.9) for b in balls], paint, max(40, round(sum(b[3] ** 2 for b in balls) * 90 * thick)), rough=0.3)
	for x, y, z, r in balls:
		for i in range(round((5 + 15 * r) * thick)):
			a, h = m.dice.uniform(0, TAU), m.dice.uniform(-0.55, 1.0)
			w = math.sqrt(max(0.0, 1 - h * h))
			size = r * m.dice.uniform(0.22, 0.36)
			m.ball((size, size, size * 0.72), (x + math.cos(a) * w * r * 0.88, y + math.sin(a) * w * r * 0.88, z + h * r * 0.86), paint, fine=1, rough=0.5)


def trunk(m, x, y, low, high, r, roots=7, spread=1.7, twist=0.8):
	"""Alive: with roots that hold on to the ground, and ridges that wind up it."""
	m.tube([(x, y, low - 0.3, r * 1.45), (x, y, low + r * 0.7, r * 1.08), (x + r * 0.06, y, (low + high) / 2, r * 0.96), (x, y, high, r * 1.06)], LIVING, sides=14, rings=12, rough=0.045, twist=twist)
	for i in range(roots):
		a = TAU * (i + 0.3) / roots
		c, s = math.cos(a), math.sin(a)
		m.tube([(x + c * r * 0.75, y + s * r * 0.75, low + r * 1.5, r * 0.26), (x + c * r * 1.15, y + s * r * 1.15, low + r * 0.45, r * 0.3), (x + math.cos(a + 0.2) * r * spread, y + math.sin(a + 0.2) * r * spread, low + 0.02, r * 0.2),
			(x + math.cos(a + 0.35) * r * spread * 1.35, y + math.sin(a + 0.35) * r * spread * 1.35, low - 0.15, r * 0.07)], LIVING, sides=7, rings=7)
		b = a + 0.5
		m.tube([(x + math.cos(b + k * 0.28) * r * 1.0, y + math.sin(b + k * 0.28) * r * 1.0, low + 0.2 + (high - low - 0.3) * k / 5, r * 0.13) for k in range(6)], LIVING, sides=5, rings=10)


def bough(m, start, end, r, ball, paint=LEAVES):
	"""A branch that ends in a crown of leaves."""
	s, e = Vector(start), Vector(end)
	mid = s.lerp(e, 0.55) + Vector((0, 0, -0.12 * (e - s).length))
	m.tube([(*s, r), (*mid, r * 0.72), (*e, r * 0.4)], LIVING, sides=7, rings=6)
	crown(m, [(e.x, e.y, e.z + ball * 0.3, ball), (e.x + ball * 0.62, e.y + ball * 0.2, e.z + ball * 0.05, ball * 0.68), (e.x - ball * 0.6, e.y - ball * 0.15, e.z + ball * 0.12, ball * 0.7),
		(e.x + ball * 0.05, e.y - ball * 0.6, e.z - ball * 0.02, ball * 0.62), (e.x, e.y + ball * 0.55, e.z + ball * 0.1, ball * 0.64)], paint)
	# Something that shines hangs from it.
	m.beam((e.x, e.y, e.z - ball * 0.3), (e.x, e.y, e.z - ball * 0.75), 0.02, GOLD, bevel=0)
	m.lathe([(0.02, 0.0), (0.085, 0.1), (0.07, 0.2), (0.01, 0.3)], FLAME, sides=6, at=(e.x, e.y, e.z - ball * 0.75 - 0.28), glow=True)


def spear(m, x, y, z, size=1.0):
	"""On top of a spire: a golden bud with leaves."""
	m.lathe([(0.1 * size, -0.1 * size), (0.15 * size, 0.0), (0.05 * size, 0.12 * size), (0.14 * size, 0.34 * size), (0.1 * size, 0.5 * size), (0.03 * size, 0.72 * size),
		(0.01 * size, 1.25 * size)], GOLD, sides=7, at=(x, y, z))
	for i in range(3):
		a = TAU * i / 3
		curl(m, (x, y, z + 0.1 * size), (math.cos(a), math.sin(a), 0), 0.24 * size, 0.022 * size)


def spire(m, x, y, z, r, high, paint=SCALES, sides=12, tip=1.0, ribs=6):
	"""A roof like a bluebell: steep above, and sweeping out and up again at its edge."""
	def wide(v):
		return r * (0.72 * (1 - v) ** 1.25 + 0.28 * (1 - v) ** 7) + 0.02

	def tall(v):
		return z + high * v + r * 0.16 * (1 - v) ** 16
	m.lathe([(r * 0.86, -0.02)] + [(wide(v) - 0.01, tall(v) - z) for v in (0.0, 0.06, 0.14, 0.3, 0.6, 1.0)], ("143f52", "1d5a68"), sides=sides, at=(x, y, z))

	def at(u, v, lift):
		a = TAU * u
		return Vector((x + math.cos(a) * (wide(v) + lift), y + math.sin(a) * (wide(v) + lift), tall(v) + lift * 0.5))
	tiles(m, at, max(5, round(high / 0.37)), lambda v: max(5, round(TAU * wide(v) / 0.34)), paint)
	for i in range(ribs):
		a = TAU * (i + 0.5) / ribs
		path = [(*at((i + 0.5) / ribs, v, 0.06), 0.045 - 0.02 * v) for v in (0.0, 0.06, 0.15, 0.35, 0.65, 0.95)]
		m.tube(path[::-1], GOLD, sides=5, rings=9)
		curl(m, path[0][:3], (math.cos(a), math.sin(a), 0), 0.2 + 0.07 * r, 0.04)
	spear(m, x, y, z + high * 0.97, tip)


def sweep(m, x0, x1, half, eaves, ridge, paint=SCALES, over=0.3, along_y=False, middle=0.0, boards=(True, True)):
	"""A roof of scales whose ridge runs along x, or y: it hangs in, flares at the eaves, and rises towards its open ends."""

	def turned(u, w, h):
		return Vector((middle + w, u, h)) if along_y else Vector((u, middle + w, h))
	low = x0 - over
	long = x1 - x0 + 2 * over
	drop = (ridge - eaves) * over / half * 0.55

	def lifted(u):
		t = u * 2 - 1
		return 0.34 * abs(t) ** 4 if boards[1 if t > 0 else 0] else 0.0

	def over_it(u, v, side, lift):
		"""u from x0 to x1."""
		hang = 0.17 * (ridge - eaves) * math.sin(math.pi * v) * (1 - 0.35 * v)
		return turned(low + long * u, side * ((half + over) * (1 - v) + lift * 0.7), eaves - drop + (ridge - eaves + drop) * v - hang + lift + lifted(u) * v + 0.12 * (1 - v) ** 8)
	for side in (-1, 1):
		def at(u, v, lift, side=side):
			flip = side if not along_y else -side
			return over_it(u if flip < 0 else 1 - u, v, side, lift)
		mesh = bmesh.new()
		grid = [[mesh.verts.new(at(u / 4, v / 5, 0.0)) for u in range(5)] for v in range(6)]
		under = [[mesh.verts.new(at(u / 4, v / 5, -0.09)) for u in range(5)] for v in range(6)]
		for a, b, c, e in zip(grid, grid[1:], under, under[1:]):
			for k in range(4):
				mesh.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
				mesh.faces.new((c[k + 1], c[k], e[k], e[k + 1]))
		m.add(mesh, "174c5c")
		slope = math.hypot(half + over, ridge - eaves + drop)
		tiles(m, at, max(4, round(slope / 0.35)), lambda v: max(4, round(long / 0.37)), paint)
		for end, there in ((0, boards[0]), (1, boards[1])):
			if there:
				path = [(*over_it(end, v, side, 0.06), 0.06) for v in (0.0, 0.1, 0.25, 0.5, 0.75, 1.0)]
				m.tube(path[::-1], GOLD, sides=5, rings=10)
				curl(m, path[0][:3], turned(0, side, 0) - turned(0, 0, 0), 0.3, 0.05)
	# Moss in patches, and a vine that has climbed over the eaves at one end.
	for i in range(round(long * half * 1.3)):
		u, v, s = m.dice.random(), m.dice.triangular(0.02, 0.9, 0.1), m.dice.choice((-1, 1))
		m.ball((m.dice.uniform(0.12, 0.3), m.dice.uniform(0.12, 0.26), 0.09), over_it(u, v, s, 0.08), MOSS, fine=1, rough=0.4)
	if half > 0.8:
		k = m.dice.choice((0.06, 0.94))
		for i in range(7):
			p = over_it(k + 0.05 * math.sin(i * 1.7), i * 0.12, -1, 0.1)
			m.ball((0.24 - 0.018 * i, 0.22 - 0.018 * i, 0.16), p, LEAVES, fine=1, rough=0.45)
			if i % 2:
				m.ball(0.06, p + Vector((0.05, -0.1, 0.13)), m.dice.choice(BLOOMS), fine=1)
	m.tube([(*over_it(i / 6, 1.0, 1, 0.07), 0.085) for i in range(7)], GOLD, sides=6, rings=12)
	for i in range(1, max(3, round(long / 0.5))):
		p = over_it(i / max(3, round(long / 0.5)), 1.0, 1, 0.16)
		m.lathe([(0.05, -0.05), (0.07, 0.03), (0.01, 0.2)], GOLD, sides=5, at=p)
	for end, there in ((0, boards[0]), (1, boards[1])):
		if there:
			p = over_it(end, 1.0, 1, 0.08)
			curl(m, p, turned(1 if end else -1, 0, 0) - turned(0, 0, 0), 0.52, 0.075)


def eye(m, put, u, h, wide=0.55, tall=1.3, balcony=False):
	"""A window like a drawn bow: amber glass between slim ribs, and a golden leaf over its point."""
	half = wide / 2
	n = 5
	outline = [(-half, 0.0), (half, 0.0)]
	outline += [(half * math.cos(math.pi / 2 * i / n) ** 0.8 if i < n else 0.0, tall * (0.5 + 0.5 * math.sin(math.pi / 2 * i / n) ** 1.25)) for i in range(n + 1)]
	outline += [(-a, b) for a, b in outline[2:-1][::-1]]
	mesh = bmesh.new()
	mesh.faces.new([mesh.verts.new(put(u + a, h + b, 0.06)) for a, b in outline])
	m.add(mesh, castle.PANE, glow=True)
	for (a, b), (c, e) in zip(outline[1:], outline[2:] + outline[:1]):
		m.beam(put(u + a * 1.12, h + b, 0.07), put(u + c * 1.12, h + e, 0.07), 0.12, SHELL, dye="stone")
	m.beam(put(u, h, 0.09), put(u, h + tall * 0.94, 0.09), 0.035, GOLD, bevel=0)
	for s in (-1, 1):
		m.beam(put(u, h + tall * 0.42, 0.09), put(u + s * half * 0.8, h + tall * 0.68, 0.09), 0.03, GOLD, bevel=0)
	m.beam(put(u - half - 0.12, h - 0.05, 0.1), put(u + half + 0.12, h - 0.05, 0.1), 0.13, SHELL, dye="stone")
	m.ball((0.07, 0.07, 0.13), put(u, h + tall + 0.12, 0.09), GOLD, fine=1)
	if balcony:
		loggia(m, put, u, h - 0.12, half + 0.3)


def loggia(m, put, u, h, half):
	"""A balcony: half a round of stone with a rail of golden arches."""
	across = put(1, 0, 0) - put(0, 0, 0)
	out = put(0, 0, 1) - put(0, 0, 0)
	flat_ = abs(out.y) > abs(out.x)
	at = put(u, h, 0.0)
	m.lathe([(0.3, -0.42), (0.75, -0.14), (1.0, -0.06), (1.0, 0.04)], SHELL, sides=14, at=at, stretch=(half, half * 0.8) if flat_ else (half * 0.8, half), dye="stone")
	rail = []
	for i in range(8):
		a = math.pi * i / 7
		p = at + across * math.cos(a) * half * 0.93 + out * math.sin(a) * half * 0.74
		rail.append((p.x, p.y, p.z + 0.44, 0.035))
		m.tube([(p.x, p.y, p.z, 0.03), (p.x, p.y, p.z + 0.2, 0.018), (p.x, p.y, p.z + 0.44, 0.03)], SHELL, sides=5, rings=3)
	m.tube(rail, GOLD, sides=5, rings=14)
	for i in range(0, 8, 2):
		p = rail[i]
		m.ball(0.1, (p[0], p[1], p[2] - 0.34), ("3c7c44", "9ccc5c"), fine=1, rough=0.3)
		m.ball(0.06, (p[0], p[1], p[2] - 0.24), m.dice.choice(BLOOMS), fine=1)


def portal(m, put, u, sill, wide=1.0, tall=2.1, paint=VIOLET, steps=3, lamps=True):
	"""A pointed door of two leaves with golden branches on it, and round steps down from it."""
	half = wide / 2
	n = 6
	top = lambda a: tall * (0.66 + 0.34 * (1 - abs(a) ** 1.5))
	for i in range(n):
		a = -1 + 2 * (i + 0.5) / n
		m.beam(put(u + a * half, sill, 0.08), put(u + a * half, sill + top(a), 0.08), village.flat(put, wide / n - 0.012, 0.1), paint, bevel=0.1)
	for s in (-1, 1):
		path = [(*put(u + s * half * c, sill + tall * h, 0.15), 0.022) for c, h in ((0.12, 0.08), (0.3, 0.3), (0.16, 0.5), (0.5, 0.62))]
		m.tube(path, GOLD, sides=4, rings=8)
		m.ball(0.05, put(u + s * 0.08, sill + tall * 0.42, 0.17), GOLD, fine=1)
		m.tube([(*put(u + s * (half + 0.1), sill - 0.05, 0.06), 0.13), (*put(u + s * (half + 0.12), sill + tall * 0.45, 0.08), 0.1), (*put(u + s * (half * 0.86 + 0.08), sill + tall * 0.78, 0.08), 0.09),
			(*put(u, sill + tall + 0.14, 0.08), 0.08)], SHELL, sides=6, rings=9, dye="stone")
		if lamps:
			lantern(m, put, u + s * (half + 0.42), sill + tall * 0.66, 0.85)
	m.ball((0.1, 0.1, 0.17), put(u, sill + tall + 0.28, 0.1), GOLD, fine=1)
	for i in range(steps):
		at = put(u, sill - 0.1 - 0.15 * i, 0.06)
		r = half + 0.22 + 0.2 * i
		m.lathe([(1.0, -0.2), (1.02, 0.05), (0.97, 0.09)], SHELL, sides=16, at=at, stretch=(r, r * 0.85), dye="stone")


def keepsafe(m, x, y, low, high, r, roof, paint=SCALES, windows=(), tip=1.0, wide=1.0, ribs=6, foot=True, living=False):
	"""A slim round tower that widens under its roof. windows: (height, degrees from the front)."""
	if living:
		foot = False
		trunk(m, x, y, low, high - 0.1, r, 7 if low < 1 else 0)
	else:
		m.lathe([(r, low), (r - 0.03, high - 0.5), (r + 0.16, high - 0.1), (r + 0.18, high + 0.02)], ROOTS[1], sides=14, at=(x, y, 0), dye="stone")
		stones(m, drum(x, y, r - 0.02), (-math.pi * r, math.pi * r), (low + (0.4 if foot else 0), high - 0.55), IVORY, long=0.62 * wide, tall=0.42, deep=0.05, moss=0.12 if low < 1 else 0)
	if foot:
		m.lathe([(r + 0.22, low - 0.3), (r + 0.14, low + 0.26), (r + 0.02, low + 0.5)], ROOTS, sides=14, at=(x, y, 0), rough=0.03, dye="stone")
	for h, k in ((high - 0.56, 0.05), (high - 0.06, 0.2)):
		m.lathe([(r + k, -0.05), (r + k + 0.06, 0.0), (r + k, 0.06)], GOLD, sides=14, at=(x, y, h))
	n = max(6, round(r * 9))
	for i in range(n):
		a = TAU * i / n
		c, s = math.cos(a), math.sin(a)
		m.tube([(x + c * (r + 0.0), y + s * (r + 0.0), high - 0.62, 0.05), (x + c * (r + 0.07), y + s * (r + 0.07), high - 0.3, 0.045), (x + c * (r + 0.2), y + s * (r + 0.2), high - 0.1, 0.05)], SHELL, sides=5, rings=3, dye="stone")
	spire(m, x, y, high, r + 0.42, roof, paint, tip=tip, ribs=ribs)
	for h, a in windows:
		b = math.radians(a)
		out = (math.sin(b), -math.cos(b))
		eye(m, face((x + out[0] * r, y + out[1] * r), out), 0, h, min(0.5, r * 0.62), 1.05)


def walls(m, x0, x1, y0, y1, z0, z1, sides=(0, 1, 2, 3), moss=0.12, skip=None):
	"""Of ivory, with slim ribs at the corners. Gives back what puts things on each side."""
	solid(m, (x0 + 0.05, y0 + 0.05, z0 - 0.1), (x1 - 0.05, y1 - 0.05, z1), ROOTS[1])
	found = {}
	for i in sides:
		out = SIDES[i]
		middle = ((x0 + x1) / 2 if out[0] == 0 else (x1 if out[0] > 0 else x0), (y0 + y1) / 2 if out[1] == 0 else (y1 if out[1] > 0 else y0))
		half = (x1 - x0) / 2 if out[0] == 0 else (y1 - y0) / 2
		put = face(middle, out)
		stones(m, put, (-half, half), (z0, z1), IVORY, tall=0.4, long=0.66, deep=0.05, moss=moss, skip=skip if i == 2 else None)
		m.beam(put(-half, z1 - 0.08, 0.06), put(half, z1 - 0.08, 0.06), 0.12, GOLD)
		found[i] = put
	for x, i in ((x0, 1), (x1, 0)):
		for y in (y0, y1):
			if i in sides:
				m.tube([(x, y - 0.06, z0 - 0.3, 0.26), (x, y, z0 + 0.5, 0.15), (x, y, z0 + (z1 - z0) * 0.6, 0.11), (x, y, z1, 0.14)], LIVING, sides=7, rings=6, rough=0.03, twist=0.6)
	return found


def end_wall(m, x, half, eaves, ridge, way, along_y=False, middle=0.0):
	"""Under the open end of a roof."""
	put = face((middle, x) if along_y else (x, middle), (0, way) if along_y else (way, 0))
	edge = lambda h: half * (1 - ((h - eaves) / (ridge - eaves)) ** 0.8)
	mesh = bmesh.new()
	hs = [eaves + (ridge - eaves) * k / 5 for k in range(6)]
	mesh.faces.new([mesh.verts.new(put(u, h, 0)) for u, h in [(-edge(h) + 0.02, h) for h in hs[:-1]][::-1] + [(edge(h) - 0.02, h) for h in hs[:-1]] + [(0, ridge)]])
	m.add(mesh, ROOTS[1], dye="stone")
	stones(m, put, (-half, half), (eaves, ridge), IVORY, tall=0.34, long=0.5, deep=0.04, skip=lambda u, h: abs(u) > edge(h) - 0.16)
	return put


def toadstools(m, x, y, size=0.3, paint=("c83848", "ff8068")):
	for dx, dy, s in ((0, 0, 1.0), (0.3, 0.12, 0.62), (-0.18, 0.24, 0.48)):
		a, b, r = x + dx * size * 3, y + dy * size * 3, size * s
		m.tube([(a, b, -0.05, r * 0.3), (a + 0.05 * s, b, r * 0.7, r * 0.2), (a + 0.03, b, r * 1.3, r * 0.22)], SHELL, sides=6, rings=4)
		m.lathe([(r * 0.3, 0.0), (r * 1.0, -r * 0.06), (r * 0.94, r * 0.25), (r * 0.5, r * 0.62), (0.01, r * 0.72)], paint, sides=9, at=(a + 0.03, b, r * 1.25))
		for i in range(5):
			c = TAU * i / 5 + s
			m.ball(r * 0.12, (a + 0.03 + math.cos(c) * r * 0.62, b + math.sin(c) * r * 0.62, r * 1.25 + r * 0.52), "fff8e8", fine=1)


def bed(m, x, y, r=0.3, count=5):
	m.ball((r, r, r * 0.75), (x, y, r * 0.5), ("2f7a5c", "8fd070"), fine=2, rough=0.35, grain=2.5)
	for i in range(count):
		a, b = m.dice.uniform(0, TAU), m.dice.uniform(0.3, 1.2)
		m.ball(0.065, (x + math.cos(a) * r * math.cos(b), y + math.sin(a) * r * math.cos(b), r * 0.5 + r * 0.78 * math.sin(b)), m.dice.choice(BLOOMS), fine=1)


def silver_tree(m, x, y, tall=2.4, r=0.8, leaves=("3fa090", "b4f0c8")):
	"""Small and slender, as they plant them in their courts."""
	m.tube([(x, y, -0.1, 0.16), (x + 0.1, y, tall * 0.3, 0.1), (x - 0.06, y + 0.04, tall * 0.6, 0.07), (x, y, tall * 0.9, 0.04)], ("b8b0a8", "f0e8dc"), sides=6, rings=6)
	m.clump([(x, y, tall, r * 0.7), (x + r * 0.5, y + 0.1, tall * 0.84, r * 0.5), (x - r * 0.5, y - 0.1, tall * 0.88, r * 0.52), (x, y - r * 0.4, tall * 0.8, r * 0.45)], leaves, 260)


def court(m, half, high=0.12):
	castle.slabs(m, -half, half, -half, half, high, 0.7, ROOTS)
	for out in SIDES:
		stones(m, face((out[0] * half, out[1] * half), out), (-half, half), (-0.3, high - 0.02), ROOTS, tall=0.4, long=0.7)


# Buildings --------------------------------------------------------------------------------------------------------------

def house(name, kind, joined):
	"""joined: 1 if the row goes on towards -x, 2 towards +x; there its walls and roof run to the edge of its cells."""
	m = Model(name, 500 + kind * 4 + joined)
	x0, x1 = -2.0 if joined & 1 else -1.6, 2.0 if joined & 2 else 1.6
	y0, y1 = -1.3, 1.45
	middle, mid, half = (x0 + x1) / 2, (y0 + y1) / 2, (y1 - y0) / 2
	sides = [i for i in range(4) if not (i == 0 and joined & 2 or i == 1 and joined & 1)]
	eaves, ridge = (2.35, 4.7) if kind == 1 else (3.9, 6.3)
	put = walls(m, x0, x1, y0, y1, 0.0, eaves, sides, skip=lambda u, h: abs(u + middle + 0.55) < 0.5 and 0.2 < h < 2.0)
	portal(m, put[2], -0.55 - middle, 0.34, 0.86, 1.6, VIOLET if joined % 2 else ("1d5a78", "3fa0b4"), steps=2, lamps=False)
	lantern(m, put[2], 0.16 - middle, 1.35, 0.8)
	eye(m, put[3], -0.7, 0.9, 0.5, 1.05)
	eye(m, put[3], 0.7, 0.9, 0.5, 1.05)
	roof = SCALES if kind == 1 else FERN  # The same for a whole row.
	over = 0.22
	sweep(m, x0 + (over if joined & 1 else 0), x1 - (over if joined & 2 else 0), half, eaves, ridge, roof, over, middle=mid, boards=(not joined & 1, not joined & 2))
	for i, x, way in ((0, x1, 1), (1, x0, -1)):
		if i in sides:
			end_wall(m, x, half, eaves, ridge, way, middle=mid)
			eye(m, put[i], 0, 0.85, 0.52, 1.15)
			eye(m, face((x, mid), (way, 0)), 0, eaves + 0.2, 0.36, 0.95)
			if kind == 2:
				eye(m, put[i], 0, 2.45, 0.52, 1.0)
	# A turret at the corner, or a gable over the door further along the row.
	if joined != 3:
		x = 1.28 if joined != 2 else -1.28
		keepsafe(m, x, -1.2, 0.0, eaves + 0.75, 0.56, 1.9, FERN if roof is SCALES else SCALES, ((1.0, 0), (eaves - 0.75, 0)), 0.75, 0.8, 5, living=True)
		s = 1 if x > 0 else -1
		bough(m, (x, -1.0, eaves * 0.8), (x + s * 0.85, -0.75, eaves + 0.35), 0.13, 0.52)
	else:
		eye(m, put[2], 0.95 - middle, 0.9, 0.55, 1.15)
	# The tree that it was built against.
	back = -0.9 if not joined & 1 else 0.3
	trunk(m, back, y1 + 0.35, 0, ridge - 0.5, 0.3, 5)
	paint = BLOSSOM if (kind * 2 + joined) % 3 == 0 else LEAVES
	bough(m, (back, y1 + 0.35, ridge - 0.9), (back + 0.3, y1 + 0.1, ridge + 0.7), 0.2, 0.85, paint)
	bough(m, (back, y1 + 0.35, ridge - 1.3), (back - 0.7, y1 + 0.6, ridge - 0.1), 0.15, 0.62, paint)
	if kind == 2:
		eye(m, put[2], -0.45 - middle, 2.55, 0.62, 1.1, balcony=True)
		if joined == 3:
			eye(m, put[2], 0.95 - middle, 2.5, 0.5, 1.0)
	z = eaves + 0.25
	x = -0.5
	solid(m, (x - 0.42, y0 + 0.1, z - 0.2), (x + 0.42, mid, z + 0.75), IVORY[1])
	front = face((x, y0 + 0.1), (0, -1))
	eye(m, front, 0, z - 0.02, 0.42, 0.82)
	sweep(m, y0 + 0.2, mid, 0.46, z + 0.62, z + 1.35, roof, 0.18, along_y=True, middle=x, boards=(True, False))
	if not joined & 2:
		bed(m, 1.72, 0.4, 0.26)
	if not joined & 1:
		bed(m, -1.55, -1.62, 0.3)
		toadstools(m, -1.78, -0.9, 0.16)
		ivy(m, put[2], -1.35 - middle, 0.1, eaves - 0.3, 0.2)
	bed(m, 0.35, -1.68, 0.2, 4)
	m.finish(FOLDER, reach=0.9, angle=35)


def keep(name, kind):
	"""A tall hall between slim towers, and behind it the spire that one sees from far away. Each step up adds to it."""
	m = Model(name, 520 + kind)
	court(m, 3.9)
	eaves = (4.6, 5.3, 5.9)[kind - 1]
	half, front, back = 2.15, -2.35, 2.2
	ridge = eaves + 3.3
	put = walls(m, -half, half, front, back, 0.1, eaves, skip=lambda u, h: abs(u) < 0.75 and h < 2.9)
	ahead = end_wall(m, front, half, eaves, ridge, -1, along_y=True)
	sweep(m, front + 0.05, back, half, eaves, ridge, along_y=True, over=0.34, boards=(True, False))
	portal(m, put[2], 0, 0.5, 1.35, 2.5, VIOLET, 3)
	# A great window over the door, with its balcony.
	eye(m, put[2], 0, eaves - 1.25, 1.0, 2.3, balcony=True)
	for s in (-1, 1):
		eye(m, put[2], s * 1.42, 2.9, 0.44, 1.35)
		side = put[0 if s > 0 else 1]
		for y in (-1.45, 0.0, 1.45):
			eye(m, side, y, 1.7, 0.56, 1.9)
		for y in (-0.72, 0.72):
			# Buttresses that bow out like roots.
			m.tube([(*side(y, -0.1, 0.62), 0.24), (*side(y, 1.3, 0.34), 0.17), (*side(y, eaves - 0.7, 0.04), 0.12)], LIVING, sides=7, rings=7, rough=0.03)
			p = side(y, 1.5, 0.45)
			m.lathe([(0.11, 0), (0.13, 0.08), (0.01, 0.5)], GOLD, sides=6, at=p)
	# Towers in front, never quite the same.
	for s in (-1, 1):
		high = eaves + (0.7, 1.5, 2.2)[kind - 1] + (0.7 if s > 0 else 0.0)
		keepsafe(m, s * 2.85, front + 0.2, 0.1, high, 0.74, 2.7 + 0.35 * kind, FERN if s > 0 else SCALES, ((1.1, 0), (high - 2.0, 0), (high - 2.0, s * 90)), 1.0, ribs=6, living=True)
		bough(m, (s * 3.3, front + 0.5, high - 2.4), (s * 3.55, front + 1.5, high - 0.9), 0.2, 0.72, BLOSSOM if s < 0 else LEAVES)
		if kind > 1:
			banner(m, face((s * 2.85, front + 0.2 - 0.76), (0, -1)), 0.0, high - 2.3, 0.56, 1.5, 0.1)
			pennant(m, s * 2.85, front + 0.2, high + 3.7 + 0.35 * kind, 0.8, 25)
	# The spire.
	top = (8.6, 11.4, 13.4)[kind - 1]
	roof = (4.6, 5.8, 7.0)[kind - 1]
	r = 1.3
	x, y = 0.0, 2.3
	keepsafe(m, x, y, 0.1, top, r, roof, SCALES, [(top - 1.9, a) for a in (0, 60, 120, 180, 240, 300)] + [(h, a) for h in ((2.2, 4.6) if kind == 1 else (2.2, 4.6, 7.4)) for a in (180, 130, 230)], 1.5, 1.2, 8, living=True)
	# It is the Elder Tree: its boughs hold up the sky.
	for i, (a, h, far, ball) in enumerate(((95, -1.3, 3.1, 1.6), (-95, -1.7, 3.2, 1.65), (150, -0.7, 2.7, 1.55), (-150, -1.2, 2.9, 1.6), (55, -2.6, 2.6, 1.15), (-58, -3.0, 2.7, 1.15), (180, -2.9, 2.7, 1.5), (112, -3.9, 3.0, 1.2), (-116, -4.3, 3.1, 1.25))[:5 + 2 * kind - (kind == 3) * 2]):
		b = math.radians(a)
		c, s = math.sin(b), -math.cos(b)
		bough(m, (x + c * r * 0.8, y + s * r * 0.8, top + h - 0.9), (x + c * far, y + s * far, top + h + 0.5), 0.42, ball * (1 + 0.1 * kind))
	if kind > 1:
		out = (0, -1)
		eye(m, face((x, y - r), out), 0, top - 3.9, 0.7, 1.3, balcony=True)
	pennant(m, x, y, top + roof + 1.2, 1.3, 25)
	# Turrets that grow out of it, more with each step.
	for i, (a, h) in enumerate(((115, top - 2.6), (-105, top - 4.2), (165, top - 5.6))[:kind]):
		b = math.radians(a)
		tx, ty = x + math.sin(b) * (r + 0.35), y - math.cos(b) * (r + 0.35)
		m.lathe([(0.04, -1.3), (0.2, -0.95), (0.52, -0.1), (0.54, 0.0)], SHELL, sides=10, at=(tx, ty, h - 1.2), dye="stone")
		keepsafe(m, tx, ty, h - 1.2, h + 0.5, 0.48, 1.9, FERN, ((h - 0.9, a),), 0.7, 0.7, 5, foot=False)
	if kind == 3:
		for s in (-1, 1):
			keepsafe(m, s * 2.75, 2.75, 0.1, eaves + 1.6 + 0.6 * s, 0.7, 2.9, FERN if s < 0 else SCALES, ((2.2, 180), (eaves - 0.2, 180), (2.2, s * 90)), 0.9)
	else:
		silver_tree(m, -3.05, 2.9, 2.6, 0.8)
		if kind == 1:
			silver_tree(m, 3.05, 2.8, 2.2, 0.7, ("c070a0", "ffc8e0"))
	for s in (-1, 1):
		for dy in (-3.5, 0.6, 1.5):
			bed(m, s * 3.45, dy, 0.3)
		bed(m, s * 1.5, -3.3, 0.34, 7)
		toadstools(m, s * 3.5, -0.4, 0.24, ("c83848", "ff8068") if s > 0 else ("2f6fa0", "8fe0f0"))
		ivy(m, put[2], s * 1.75, 0.2, 3.0, 0.3)
	m.finish(FOLDER, reach=1.1, angle=35)


def heart(name, kind):
	"""The middle of a village: a round hall around a living tree, with a well-kept garden."""
	m = Model(name, 540 + kind)
	r = 1.75
	x, y = -0.35, 0.35
	eaves = 2.7
	m.lathe([(r, -0.3), (r - 0.03, eaves)], ROOTS[1], sides=18, at=(x, y, 0), dye="stone")
	stones(m, drum(x, y, r - 0.02), (-math.pi * r, math.pi * r), (0.3, eaves), IVORY, tall=0.42, long=0.7, moss=0.15, skip=lambda u, h: abs(u) < 0.5 and h < 2.1)
	m.lathe([(r + 0.25, -0.3), (r + 0.16, 0.26), (r + 0.02, 0.4)], ROOTS, sides=18, at=(x, y, 0), rough=0.03, dye="stone")
	m.lathe([(r + 0.04, -0.06), (r + 0.11, 0.0), (r + 0.04, 0.06)], GOLD, sides=18, at=(x, y, eaves - 0.1))
	portal(m, face((x, y - r), (0, -1)), 0, 0.34, 0.95, 1.95, VIOLET, 2)
	for a in (55, 100, 145, 190, 235, 280, 320):
		b = math.radians(a)
		out = (math.sin(b), -math.cos(b))
		eye(m, face((x + out[0] * r, y + out[1] * r), out), 0, 0.95, 0.52, 1.25)
	up = 0.0 if kind == 1 else 1.5
	# The first roof, a ring of windows, and the second.
	spire(m, x, y, eaves, r + 0.55, 2.5, SCALES, 18, 0.01, 9)
	trunk(m, x, y, eaves + 0.5, eaves + 2.25 + up, 0.88, 0)
	for i in range(5):
		a = TAU * (i + 0.15) / 5
		c, s = math.cos(a), math.sin(a)
		bough(m, (x + c * 0.7, y + s * 0.7, eaves + 1.4 + up * 0.6), (x + c * 1.85, y + s * 1.85, eaves + 1.9 + up + 0.25 * (i % 2)), 0.2, 0.72 + 0.1 * kind)
	for a in range(0, 360, 60):
		b = math.radians(a)
		out = (math.sin(b), -math.cos(b))
		eye(m, face((x + out[0] * 0.92, y + out[1] * 0.92), out), 0, eaves + 1.2 + up, 0.4, 0.9)
	spire(m, x, y, eaves + 2.2 + up, 1.35, 2.5 + 0.3 * kind, FERN, 12, 1.0, 6)
	pennant(m, x, y, eaves + 5.9 + up * 1.2, 0.8)
	keepsafe(m, 1.75, -0.35, 0.0, 3.5 + up, 0.58, 2.0, FERN, ((1.2, 20), (2.4 + up, 20)), 0.8, 0.8, 5)
	silver_tree(m, 2.3, 2.1, 2.5, 0.72, ("c070a0", "ffc8e0"))
	silver_tree(m, -2.5, -1.6, 1.9, 0.5)
	# A little pool.
	m.lathe([(0.6, -0.2), (0.62, 0.24), (0.48, 0.26), (0.46, 0.14)], SHELL, sides=12, at=(1.7, -2.15, 0), close=(False, False), dye="stone")
	m.lathe([(0.47, 0.17), (0.01, 0.18)], "5fd8dc", sides=12, at=(1.7, -2.15, 0))
	m.lathe([(0.12, 0.1), (0.07, 0.5), (0.2, 0.62), (0.16, 0.66)], SHELL, sides=8, at=(1.7, -2.15, 0), dye="stone")
	spear(m, 1.7, -2.15, 0.7, 0.4)
	for a, b in ((-2.6, 0.2), (-2.5, 1.7), (-1.3, 2.6), (0.4, 2.65), (-1.75, -2.3), (0.65, -2.5), (2.6, 0.8)):
		bed(m, a, b, 0.3)
	toadstools(m, -2.55, 0.95, 0.24)
	toadstools(m, 1.3, 2.5, 0.2, ("2f6fa0", "8fe0f0"))
	if kind == 2:
		banner(m, face((1.75, -0.35 - 0.6), (0, -1)), 0, 3.3, 0.5, 1.2, 0.1)
	m.finish(FOLDER, reach=1.0, angle=35)


def watchtower(name, kind):
	"""kind 1: a platform in a living tree; kind 2: a slim tower of stone."""
	m = Model(name, 560 + kind)
	if kind == 1:
		m.tube([(0, 0, -0.3, 0.52), (0.08, 0, 0.6, 0.34), (-0.1, 0.05, 2.4, 0.27), (0.05, 0, 4.1, 0.3), (0, 0, 5.0, 0.16)], BARK, sides=9, rings=12, rough=0.05, twist=0.6)
		for i in range(5):
			a = TAU * i / 5 + 0.3
			c, s = math.cos(a), math.sin(a)
			m.tube([(c * 0.2, s * 0.2, 0.7, 0.14), (c * 0.55, s * 0.55, 0.18, 0.13), (c * 0.95, s * 0.95, -0.15, 0.07)], BARK, sides=6, rings=5)
			m.tube([(c * 0.15, s * 0.15, 3.1, 0.12), (c * 0.55, s * 0.55, 3.7, 0.08), (c * 0.95, s * 0.95, 4.08, 0.06)], BARK, sides=6, rings=5)
		for i in range(22):
			# Steps around the trunk.
			a = i * 0.62
			m.box((0.42, 0.16, 0.06), (math.cos(a) * 0.5, math.sin(a) * 0.5, 0.25 + i * 0.172), SILVERWOOD, turn=(0, 0, math.degrees(a)), bevel=0.15)
		floor = 4.1
		m.lathe([(0.9, -0.1), (1.08, 0.0), (1.06, 0.1)], SILVERWOOD, sides=12, at=(0, 0, floor))
	else:
		floor = 4.1
		r = 0.72
		m.lathe([(r, 0), (r - 0.06, floor - 0.5), (r + 0.24, floor - 0.06), (r + 0.3, floor + 0.08)], ROOTS[1], sides=14, dye="stone")
		stones(m, drum(0, 0, r - 0.03), (-math.pi * r, math.pi * r), (0.4, floor - 0.55), IVORY, tall=0.42, long=0.55, moss=0.2, skip=lambda u, h: abs(u) < 0.34 and h < 1.75)
		m.lathe([(r + 0.25, -0.3), (r + 0.15, 0.3), (r, 0.5)], ROOTS, sides=14, rough=0.03, dye="stone")
		portal(m, face((0, -r + 0.03), (0, -1)), 0, 0.2, 0.6, 1.5, VIOLET, 1, False)
		for h, a in ((2.3, 0), (2.6, 120), (2.0, 240)):
			b = math.radians(a)
			out = (math.sin(b), -math.cos(b))
			eye(m, face((out[0] * (r - 0.03), out[1] * (r - 0.03)), out), 0, h, 0.34, 0.9)
		m.lathe([(r + 0.28, -0.04), (r + 0.34, 0.02), (r + 0.28, 0.08)], GOLD, sides=14, at=(0, 0, floor))
		banner(m, face((-0.0, -r + 0.02), (0, -1)), 0, floor - 0.1, 0.46, 0.75, 0.32)
	for i in range(8):
		a = TAU * (i + 0.5) / 8
		c, s = math.cos(a), math.sin(a)
		m.tube([(c * 0.96, s * 0.96, floor, 0.05), (c * 1.0, s * 1.0, floor + 0.35, 0.03), (c * 0.96, s * 0.96, floor + 0.72, 0.045)], SHELL, sides=5, rings=3)
		if i % 2:
			m.tube([(c * 0.94, s * 0.94, floor + 0.7, 0.05), (c * 0.98, s * 0.98, floor + 1.3, 0.045), (c * 0.86, s * 0.86, floor + 1.95, 0.06)], SHELL, sides=6, rings=5)
	m.tube([(math.cos(TAU * i / 16) * 0.98, math.sin(TAU * i / 16) * 0.98, floor + 0.74, 0.045) for i in range(17)], GOLD, sides=5, rings=24)
	spire(m, 0, 0, floor + 1.9, 0.98, 2.0, SCALES if kind == 1 else FERN, 12, 0.7, 6)
	m.lathe([(0.1, 0.0), (0.14, 0.14), (0.1, 0.28)], FLAME, sides=6, at=(0, 0, floor + 1.35), glow=True)
	m.beam((0, 0, floor + 1.6), (0, 0, floor + 2.3), 0.03, GOLD, bevel=0)
	bed(m, 0.8, -0.65, 0.2, 4)
	toadstools(m, -0.8, -0.7, 0.14)
	if kind == 1:
		m.clump([(0.75, 0.35, 3.3, 0.36), (0.95, 0.1, 3.5, 0.28)], ("3fa090", "b4f0c8"), 120)
		m.clump([(-0.75, 0.3, 3.1, 0.38), (-0.9, 0.0, 3.35, 0.26)], ("3fa090", "b4f0c8"), 120)
	m.finish(FOLDER, reach=0.8, angle=35)


def shrine(name, kind):
	"""Slender pillars that meet like branches around a crystal that shines."""
	m = Model(name, 580 + kind)
	for i, r in enumerate((1.85, 1.6, 1.35)):
		m.lathe([(r, -0.3 if i == 0 else 0), (r + 0.02, 0.14), (r - 0.05, 0.18)], SHELL if i % 2 else ROOTS, sides=20, at=(0, 0, i * 0.17), dye="stone")
	high = 2.3 if kind == 1 else 2.9
	n = 6
	for i in range(n):
		a = TAU * (i + 0.5) / n
		c, s = math.cos(a), math.sin(a)
		m.tube([(c * 1.2, s * 1.2, 0.4, 0.17), (c * 1.12, s * 1.12, 0.9, 0.09), (c * 1.14, s * 1.14, high - 0.5, 0.09), (c * 1.0, s * 1.0, high + 0.1, 0.13)], LIVING, sides=7, rings=8, twist=0.8)
		m.lathe([(0.12, -0.05), (0.16, 0.0), (0.12, 0.05)], GOLD, sides=8, at=(c * 1.12, s * 1.12, 0.95))
		b = a + TAU / n
		arch_ = []
		for k in range(7):
			t = k / 6
			e = a + (b - a) * t
			arch_.append((math.cos(e) * 1.12, math.sin(e) * 1.12, high - 0.55 + 0.62 * (1 - abs(2 * t - 1) ** 1.6), 0.05))
		m.tube(arch_, SHELL, sides=5, rings=10, dye="stone")
	m.lathe([(1.2, 0.0), (1.28, 0.08), (1.2, 0.16)], GOLD, sides=18, at=(0, 0, high))
	spire(m, 0, 0, high + 0.12, 1.6, 2.1 if kind == 1 else 2.8, SCALES if kind == 1 else FERN, 16, 0.9, 6)
	for i in range(n):
		a = TAU * (i + 0.5) / n
		crown(m, [(math.cos(a) * 1.3, math.sin(a) * 1.3, high + 0.32, 0.36), (math.cos(a + 0.35) * 1.36, math.sin(a + 0.35) * 1.36, high + 0.22, 0.26)], BLOSSOM if i % 3 == 0 else LEAVES, 1.6)
	m.lathe([(0.42, 0.4), (0.3, 0.62), (0.24, 0.9), (0.36, 1.0)], SHELL, sides=10, dye="stone")
	m.lathe([(0.02, 1.02), (0.24, 1.38), (0.2, 1.7), (0.01, 2.05)], "f6c83c", sides=6, glow=True)
	for i in range(5):
		a = TAU * i / 5
		m.lathe([(0.02, 0), (0.07, 0.12), (0.01, 0.42)], "f6c83c", sides=5, at=(math.cos(a) * 0.3, math.sin(a) * 0.3, 1.0), glow=True)
	for i in range(8):
		a = TAU * i / 8 + 0.2
		if abs(math.cos(a - math.pi * 1.5)) < 0.9:
			bed(m, math.cos(a) * 1.72, math.sin(a) * 1.66, 0.2, 4)
	toadstools(m, 1.4, -1.35, 0.17, ("2f6fa0", "8fe0f0"))
	m.finish(FOLDER, reach=0.9, angle=35)


def camp(name):
	"""Tents like upturned flowers around a fire."""
	m = Model(name, 590)
	for x, y, r, paint in ((-1.1, 0.75, 1.0, SCALES), (1.15, 0.85, 0.9, FERN)):
		n = 8
		mesh = bmesh.new()
		rings = []
		for j in range(6):
			v = j / 5
			w = r * (0.8 * (1 - v) ** 0.8 + 0.2 * (1 - v) ** 5)
			rings.append([mesh.verts.new((x + math.cos(TAU * i / (n * 2)) * w * (1.0 if i % 2 else 0.93), y + math.sin(TAU * i / (n * 2)) * w * (1.0 if i % 2 else 0.93), 1.75 * r * v ** 0.9)) for i in range(n * 2)])
		for a, b in zip(rings, rings[1:]):
			for i in range(n * 2):
				if a is rings[0] or a is rings[1] or a is rings[2]:
					if i in (11, 12):
						continue
				mesh.faces.new((a[i], a[(i + 1) % (n * 2)], b[(i + 1) % (n * 2)], b[i]))
		m.add(mesh, paint)
		m.lathe([(r * 0.72, 0.02), (r * 0.3, 1.1 * r)], "3a2c44", sides=10, at=(x, y, 0))
		for i in range(n):
			a = TAU * (i + 0.5) / n
			curl(m, (x + math.cos(a) * r * 0.95, y + math.sin(a) * r * 0.95, 0.05), (math.cos(a), math.sin(a), 0), 0.16, 0.022)
		spear(m, x, y, 1.75 * r, 0.5)
	for i in range(8):
		a = TAU * i / 8
		m.ball((0.13, 0.11, 0.1), (math.cos(a) * 0.42, -1.05 + math.sin(a) * 0.42, 0.05), ROOTS, fine=1, rough=0.2, dye="stone")
	for i in range(4):
		a = TAU * i / 4 + 0.4
		m.beam((math.cos(a) * 0.3, -1.05 + math.sin(a) * 0.3, 0.05), (0, -1.05, 0.36), 0.09, BARK)
	m.lathe([(0.17, 0.1), (0.2, 0.25), (0.09, 0.5), (0.01, 0.72)], FLAME, sides=6, at=(0, -1.05, 0), glow=True)
	for x in (-1.15, 1.15):
		m.beam((x, -1.5, 0.22), (x, -0.65, 0.22), 0.22, SILVERWOOD)
	m.tube([(-1.85, -0.8, 0, 0.05), (-1.9, -0.8, 1.2, 0.035), (-1.6, -0.8, 1.6, 0.03)], GOLD, sides=5, rings=8)
	m.lathe([(0.06, 0.0), (0.11, 0.12), (0.06, 0.24)], FLAME, sides=6, at=(-1.58, -0.8, 1.28), glow=True)
	bed(m, 1.9, -0.5, 0.2, 4)
	toadstools(m, 0.1, 1.5, 0.2)
	m.finish(FOLDER, reach=0.8, angle=35)


def in_their_way(build):
	"""What the trades need is the same for everybody: the workshop of a village, as elves would build it."""
	def made(name):
		kept = {part: dict(vars(part)) for part in (castle, village)}
		for part in (castle, village):
			part.gable = lambda *them, over=0.3, **more: sweep(*them, over=over - 0.16, **more)
			part.cone = lambda m, x, y, z, r, *them, **more: spire(m, x, y, z, r - 0.12, *them, **more)
			part.STONE, part.PALE, part.FOOT, part.WOOD = IVORY, SHELL, ROOTS, SILVERWOOD
		village.TIMBER, village.PLASTER, village.CREAM, village.TEAL, village.RED = SILVERWOOD, IVORY, IVORY, ("1d5a78", "3fa0b4"), VIOLET
		village.TILES = village.ROSE = castle.TILES = SCALES
		village.PLUM = village.MOSSY = FERN
		village.door = lambda m, put, u, sill, wide=0.86, tall=1.75, paint=VIOLET, around=None, steps=1: portal(m, put, u, sill, wide, tall, paint, steps, False)
		village.pane = lambda m, put, u, h, wide=0.62, tall=0.72, shutters=None, box=False: eye(m, put, u, h - 0.04, min(wide, 0.8) * 0.85, tall * 1.12)
		village.VILLAGE = FOLDER
		village.BLOOMS, village.ROOFING = BLOOMS, SCALES
		build(name)
		for part, before in kept.items():
			vars(part).update(before)
	return made


MODELS = {
	"elves_camp_1": camp, "elves_lumber_yard_1": in_their_way(lambda n: village.lumber_yard(n)), "elves_lodge_1": in_their_way(lambda n: village.lodge(n)),
}
for name, build in village.MODELS.items():
	if name.rsplit("_", 1)[0] in ("tavern", "market", "mill", "barracks", "smithy", "archery_range", "stable"):
		MODELS["elves_" + name] = in_their_way(lambda n, b=build: b(n))
for kind in (1, 2, 3):
	MODELS["elves_keep_%d" % kind] = lambda n, k=kind: keep(n, k)
for kind in (1, 2):
	MODELS["elves_house_%d" % kind] = lambda n, k=kind: house(n, k, 0)
	for joined in (1, 2, 3):
		MODELS["joined/elves_house_%d_%d" % (kind, joined)] = lambda n, k=kind, j=joined: house(n, k, j)
	MODELS["elves_village_%d" % kind] = lambda n, k=kind: heart(n, k)
	MODELS["elves_watchtower_%d" % kind] = lambda n, k=kind: watchtower(n, k)
	MODELS["elves_shrine_%d" % kind] = lambda n, k=kind: shrine(n, k)
	MODELS["elves_mine_%d" % kind] = in_their_way(lambda n, k=kind: village.mine(n, k))
	MODELS["elves_boathouse_%d" % kind] = in_their_way(lambda n, k=kind: village.boathouse(n, k))

if __name__ == "__main__":
	args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [os.getcwd()]
	FOLDER = os.path.join(args[0], OUT)
	os.makedirs(os.path.join(FOLDER, "joined"), exist_ok=True)
	bpy.ops.wm.read_factory_settings(use_empty=True)
	for name in args[1:] or MODELS:
		MODELS[name](name)
