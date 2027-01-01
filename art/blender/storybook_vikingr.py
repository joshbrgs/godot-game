# The buildings of the Vikingr in the storybook look: dark staves and logs under steep roofs of thatch, turf and shingles that sag like the
# back of a horse, dragon heads on crossed boards at every gable, shields on the walls, and fish drying in the wind. Run like storybook.py:
#   blender -b --python art/blender/storybook_vikingr.py -- <folder of the project> [names...]
# It writes art/models/storybook/vikingr/<name>.glb, which tools/bake_storybook.gd turns into the meshes of art/models/buildings.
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
from storybook_castle import FLAME, GOLD, HOLLOW, IRON, SIDES, banner, face, pennant, solid, stones, tiles
from storybook_kit import TAU, Model

THATCH = ("8a6434", "e2bd72")
TURF = ("455f34", "8aa850")
SHAKES = ("4a3a3e", "8d7467")
BARGE = ("5e2420", "a04a38")
STAVE = ("4c3530", "8f6648")
PINE = ("6c4a38", "b98a5c")
LOG = ("54392f", "966a48")
BONE = ("c8b28a", "f2e4c4")
ROCK = ("5f6470", "a9adb2")
SAIL = ("c9b48c", "f4e6c4")
MADDER = ("642622", "a04538")
WOAD = ("2c4460", "5c86a4")
FISH = ("7f9fb8", "dbe8f0")
RUNE = "f6b03c"
OUT = "art/models/storybook/vikingr"


# Parts ------------------------------------------------------------------------------------------------------------------

def dragon(m, at, way, size=0.7, paint=BARGE):
	"""A head on a neck that rises from a point and looks along way."""
	way = Vector(way).normalized()
	side = Vector((-way.y, way.x, 0))
	p = lambda a, h, s=0.0: Vector(at) + way * (a * size) + Vector((0, 0, h * size)) + side * (s * size)
	neck = [(*p(-0.1, -0.12), 0.13 * size), (*p(0.12, 0.28), 0.125 * size), (*p(0.06, 0.66), 0.11 * size), (*p(0.16, 0.95), 0.12 * size)]
	m.tube(neck, paint, sides=7, rings=8)
	m.tube([(*p(0.1, 1.0), 0.17 * size), (*p(0.34, 1.02), 0.14 * size), (*p(0.62, 0.95), 0.095 * size), (*p(0.72, 0.98), 0.05 * size)], paint, sides=7, rings=6)
	m.tube([(*p(0.2, 0.88), 0.08 * size), (*p(0.42, 0.8), 0.06 * size), (*p(0.6, 0.76), 0.025 * size)], paint, sides=5, rings=4)
	m.tube([(*p(0.66, 0.93), 0.03 * size), (*p(0.84, 0.84), 0.022 * size), (*p(0.94, 0.9), 0.008 * size)], GOLD, sides=4, rings=4)
	for s in (-1, 1):
		m.ball(0.045 * size, p(0.34, 1.1, s * 0.12), GOLD, fine=1)
		m.tube([(*p(0.08, 1.1, s * 0.08), 0.05 * size), (*p(-0.1, 1.28, s * 0.13), 0.035 * size), (*p(-0.12, 1.5, s * 0.1), 0.008 * size)], BONE, sides=5, rings=4)
	for h in (0.2, 0.45, 0.7):
		q = p(-0.1, h + 0.04)
		m.lathe([(0.045 * size, -0.03 * size), (0.005, 0.16 * size)], GOLD, sides=4, at=q)


def steep(m, x0, x1, half, eaves, ridge, paint=THATCH, over=0.3, along_y=False, middle=0.0, boards=(True, True), heads=0.62, lift=0.3):
	"""A roof whose ridge runs along x, or y, low in the middle and high at its ends. Its crossed boards end in dragons."""
	def turned(u, w, h):
		return Vector((middle + w, u, h)) if along_y else Vector((u, middle + w, h))
	low, long = x0 - over, x1 - x0 + 2 * over
	drop = (ridge - eaves) * over / half * 0.6

	def over_it(u, v, side, up):
		t = u * 2 - 1
		high = lift * t * t if boards[1 if t > 0 else 0] else 0.0
		bulge = 0.1 * (ridge - eaves) * math.sin(math.pi * v)
		return turned(low + long * u, side * ((half + over) * (1 - v) + bulge * 0.5 + up * 0.75), eaves - drop + (ridge - eaves + drop) * v + bulge * 0.35 + up * 0.7 + high * (0.35 + 0.65 * v))
	straw = paint in (THATCH, TURF)
	for side in (-1, 1):
		def at(u, v, up, side=side):
			flip = side if not along_y else -side
			return over_it(u if flip < 0 else 1 - u, v, side, up * (1.9 if straw else 1.0))
		mesh = bmesh.new()
		grid = [[mesh.verts.new(at(u / 4, v / 5, 0.0)) for u in range(5)] for v in range(6)]
		under = [[mesh.verts.new(at(u / 4, v / 5, -0.07)) for u in range(5)] for v in range(6)]
		for a, b, c, e in zip(grid, grid[1:], under, under[1:]):
			for k in range(4):
				mesh.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
				mesh.faces.new((c[k + 1], c[k], e[k], e[k + 1]))
		m.add(mesh, paint[0])
		slope = math.hypot(half + over, ridge - eaves + drop)
		rows = max(3, round(slope / (0.58 if straw else 0.4)))
		tiles(m, at, rows, lambda v: max(4, round(long / (0.3 if straw else 0.27))), paint, 0.07 if straw else 0.04)
		if paint is TURF:
			for i in range(round(long * slope * 0.9)):
				u, v = m.dice.uniform(0.05, 0.95), m.dice.uniform(0.08, 0.9)
				if m.dice.random() < 0.5:
					m.ball(0.06, at(u, v, 0.1), m.dice.choice(("ffe08a", "ffffff", "f0a0c0")), fine=1)
				else:
					m.ball((0.15, 0.15, 0.13), at(u, v, 0.06), TURF, fine=1, rough=0.4)
		for end, there in ((0, boards[0]), (1, boards[1])):
			if there:
				points = [over_it(end, v, side, 0.07) for v in (0.0, 0.25, 0.5, 0.75, 1.0)]
				for a, b in zip(points, points[1:]):
					m.beam(a, b, (0.1, 0.24) if along_y else (0.1, 0.24), BARGE, bevel=0.12)
				for v in (0.15, 0.4, 0.65, 0.88):
					m.ball(0.055, over_it(end, v, side, 0.13) + (turned(1 if end else -1, 0, 0) - turned(0, 0, 0)) * 0.07, GOLD, fine=1)
				if heads > 0:
					# Boards cross at the ridge and go on.
					tip = over_it(end, 1.0, side, 0.05)
					dragon(m, tip, turned(0, -side, 0) - turned(0, 0, 0), heads)
	m.tube([(*over_it(i / 8, 1.0, 1, 0.07), 0.12 if straw else 0.09) for i in range(9)], ("6a4a30", "a88050") if straw else LOG, sides=6, rings=12)
	if straw:
		n = max(2, round(long / 0.7))
		for i in range(n):
			p = [over_it((i + 0.5) / n, 0.86, s, 0.16) for s in (-1, 1)]
			top = over_it((i + 0.5) / n, 1.0, 1, 0.16) + Vector((0, 0, 0.16))
			for q in p:
				m.beam(q, top + (top - q) * 0.12, 0.06, LOG, bevel=0)


def staves(m, put, u0, u1, h0, h1, top=None, skip=None, wide=0.27, paint=STAVE):
	"""Upright planks on a face, each a little different. top(u): how high they go at that place, under a gable."""
	n = max(2, round((u1 - u0) / wide))
	w = (u1 - u0) / n
	for i in range(n):
		u = u0 + w * (i + 0.5)
		high = top(u) if top else h1
		if high - h0 < 0.12 or (skip and skip(u)):
			continue
		m.beam(put(u, h0, 0.02), put(u, high, 0.02), village.flat(put, w - 0.02, 0.09 + 0.03 * (i % 2)), paint, bevel=0.12, dye="wood")


def walls(m, x0, x1, y0, y1, z0, z1, sides=(0, 1, 2, 3), skip=None, foot=0.35):
	"""Of staves, between carved posts, on boulders. Gives back what puts things on each side."""
	solid(m, (x0 + 0.06, y0 + 0.06, z0 - 0.1), (x1 - 0.06, y1 - 0.06, z1), STAVE[0], "")
	found = {}
	for i in sides:
		out = SIDES[i]
		middle = ((x0 + x1) / 2 if out[0] == 0 else (x1 if out[0] > 0 else x0), (y0 + y1) / 2 if out[1] == 0 else (y1 if out[1] > 0 else y0))
		half = (x1 - x0) / 2 if out[0] == 0 else (y1 - y0) / 2
		put = face(middle, out)
		staves(m, put, -half, half, z0 + foot, z1, skip=skip if i == 2 else None)
		if foot:
			for k in range(max(2, round(half * 2 / 0.42))):
				u = -half + 0.21 + 0.42 * k
				if u < half and not (skip and i == 2 and skip(u)):
					m.ball((0.24, 0.24, 0.2), put(u, z0 + foot * 0.4 + 0.03 * (k % 2), 0.02), ROCK, fine=1, rough=0.25, dye="stone")
		m.beam(put(-half, z1 - 0.07, 0.07), put(half, z1 - 0.07, 0.07), 0.16, LOG, dye="wood")
		found[i] = put
	for x, i in ((x0, 1), (x1, 0)):
		for y in (y0, y1):
			if i in sides:
				m.tube([(x, y, z0 - 0.3, 0.17), (x, y, z0 + 0.5, 0.14), (x, y, z1 + 0.05, 0.13)], LOG, sides=7, rings=4, rough=0.03, dye="wood")
				for h in (0.3, 0.75):
					m.lathe([(0.15, -0.04), (0.175, 0.0), (0.15, 0.04)], GOLD if h > 0.5 else MADDER, sides=7, at=(x, y, z0 + (z1 - z0) * h))
	return found


def end_wall(m, x, half, eaves, ridge, way, along_y=False, middle=0.0):
	put = face((middle, x) if along_y else (x, middle), (0, way) if along_y else (way, 0))
	mesh = bmesh.new()
	mesh.faces.new([mesh.verts.new(put(u, h, 0)) for u, h in ((-half, eaves), (half, eaves), (0, ridge))])
	m.add(mesh, STAVE[0])
	staves(m, put, -half, half, eaves - 0.02, ridge, top=lambda u: eaves + (ridge - eaves) * (1 - abs(u) / half) - 0.04, paint=PINE)
	m.beam(put(-half, eaves, 0.1), put(half, eaves, 0.1), 0.17, MADDER)
	return put


def hole(m, put, u, h, wide=0.46, tall=0.55):
	"""A small window in a heavy frame, lit from the fire inside."""
	half = wide / 2
	mesh = bmesh.new()
	mesh.faces.new([mesh.verts.new(put(u + a, h + b, 0.1)) for a, b in ((-half, 0), (half, 0), (half, tall * 0.7), (0, tall), (-half, tall * 0.7))])
	m.add(mesh, castle.PANE, glow=True)
	outline = [(-half, 0), (half, 0), (half, tall * 0.7), (0, tall), (-half, tall * 0.7)]
	for a, b in zip(outline, outline[1:] + outline[:1]):
		m.beam(put(u + a[0] * 1.1, h + a[1], 0.12), put(u + b[0] * 1.1, h + b[1], 0.12), 0.11, PINE)
	m.beam(put(u, h, 0.13), put(u, h + tall, 0.13), 0.05, LOG, bevel=0)


def gate(m, put, u, sill, wide=0.95, tall=1.7, paint=MADDER, steps=1):
	"""Planks with curling iron on them, between carved posts that end in dragons."""
	half = wide / 2
	n = 5
	m.beam(put(u, sill, 0.03), put(u, sill + tall, 0.03), village.flat(put, wide + 0.1, 0.1), HOLLOW, bevel=0)
	for i in range(n):
		a = -half + wide * (i + 0.5) / n
		m.beam(put(u + a, sill, 0.1), put(u + a, sill + tall, 0.1), village.flat(put, wide / n - 0.014, 0.1), paint, bevel=0.1)
	for h in (0.25, 0.75):
		m.tube([(*put(u - half * 0.9, sill + tall * h, 0.17), 0.035), (*put(u + half * 0.3, sill + tall * h, 0.17), 0.03), (*put(u + half * 0.62, sill + tall * (h + 0.07), 0.17), 0.025),
			(*put(u + half * 0.42, sill + tall * (h + 0.1), 0.17), 0.012)], GOLD, sides=4, rings=8)
	m.lathe([(0.0, -0.02), (0.08, 0.0), (0.0, 0.03)], IRON, sides=8, at=put(u + half * 0.55, sill + tall * 0.5, 0.17))
	across = put(1, 0, 0) - put(0, 0, 0)
	for s in (-1, 1):
		m.beam(put(u + s * (half + 0.11), sill - 0.1, 0.12), put(u + s * (half + 0.11), sill + tall + 0.12, 0.12), 0.2, LOG)
		for h in (0.3, 0.6):
			m.ball(0.06, put(u + s * (half + 0.11), sill + tall * h, 0.24), GOLD, fine=1)
		dragon(m, put(u + s * (half + 0.11), sill + tall + 0.12, 0.12), across * s, 0.34)
	m.beam(put(u - half - 0.25, sill + tall + 0.1, 0.14), put(u + half + 0.25, sill + tall + 0.1, 0.14), 0.18, BARGE)
	for i in range(steps):
		at = put(u, sill - 0.14 - 0.16 * i, 0.3 + 0.26 * i)
		m.box((wide + 0.3, 0.36, 0.14) if village.flat(put, 1, 0)[0] else (0.36, wide + 0.3, 0.14), at, PINE, bevel=0.1)


def shield(m, put, u, h, r=0.34, paints=None, half=False):
	"""Round, in quarters, with a boss. One side has the colour of its owner."""
	paints = paints or m.dice.choice(((None, SAIL), (MADDER, SAIL), (None, "3a3440"), (WOAD, SAIL)))
	n = 12
	for i in range(n):
		a, b = TAU * i / n, TAU * (i + 1) / n
		mesh = bmesh.new()
		mesh.faces.new([mesh.verts.new(put(u + c * r, h + s * r, d)) for c, s, d in ((0, 0, 0.2), (math.cos(a), math.sin(a), 0.15), (math.cos(b), math.sin(b), 0.15))])
		paint = paints[(i // (n // 4)) % 2]
		m.add(mesh, paint or "e8e8e8", dye="" if paint else "team")
	m.tube([(*put(u + math.cos(TAU * i / 12) * r, h + math.sin(TAU * i / 12) * r, 0.16), 0.032) for i in range(13)], PINE, sides=4, rings=12)
	m.ball(0.09, put(u, h, 0.21), IRON, fine=1)


def fire(m, x, y, z=0.0, size=1.0, pot=False):
	for i in range(8):
		a = TAU * i / 8
		m.ball((0.13 * size, 0.11 * size, 0.1 * size), (x + math.cos(a) * 0.42 * size, y + math.sin(a) * 0.42 * size, z + 0.05), ROCK, fine=1, rough=0.2, dye="stone")
	for i in range(4):
		a = TAU * i / 4 + 0.4
		m.beam((x + math.cos(a) * 0.3 * size, y + math.sin(a) * 0.3 * size, z + 0.05), (x, y, z + 0.34 * size), 0.09 * size, LOG)
	m.lathe([(0.16 * size, 0.1 * size), (0.2 * size, 0.24 * size), (0.09 * size, 0.46 * size), (0.01, 0.68 * size)], FLAME, sides=6, at=(x, y, z), glow=True)
	if pot:
		for i in range(3):
			a = TAU * i / 3 + 0.5
			m.beam((x + math.cos(a) * 0.55, y + math.sin(a) * 0.55, z), (x - math.cos(a) * 0.06, y - math.sin(a) * 0.06, z + 1.5), 0.06, LOG)
		m.beam((x, y, z + 1.42), (x, y, z + 0.98), 0.025, IRON, bevel=0)
		m.lathe([(0.02, 0.0), (0.17, 0.05), (0.2, 0.17), (0.16, 0.28), (0.19, 0.31)], IRON, sides=9, at=(x, y, z + 0.66))


def brazier(m, x, y, z, high=1.0):
	for i in range(3):
		a = TAU * i / 3
		m.beam((x + math.cos(a) * 0.2, y + math.sin(a) * 0.2, z), (x + math.cos(a) * 0.05, y + math.sin(a) * 0.05, z + high), 0.055, IRON, bevel=0)
	m.lathe([(0.05, 0), (0.2, 0.1), (0.24, 0.24), (0.2, 0.22)], IRON, sides=8, at=(x, y, z + high - 0.08))
	m.lathe([(0.15, 0.1), (0.17, 0.24), (0.08, 0.42), (0.01, 0.6)], FLAME, sides=6, at=(x, y, z + high - 0.02), glow=True)


def fish_rack(m, x0, x1, y, high=1.35):
	"""Cod in the wind."""
	for x in (x0, x1):
		for s in (-1, 1):
			m.beam((x, y + s * 0.22, 0), (x, y - s * 0.04, high + 0.12), 0.065, LOG)
	for h, n in ((high, 0), (high * 0.56, 1)):
		m.beam((x0 - 0.12, y, h), (x1 + 0.12, y, h), 0.06, PINE)
		count = round((x1 - x0) / 0.2)
		for i in range(count):
			x = x0 + (i + 0.5) * (x1 - x0) / count
			z = h - 0.24 - 0.03 * ((i + n) % 2)
			m.ball((0.065, 0.03, 0.19), (x, y, z), FISH, fine=1)
			m.lathe([(0.01, 0.0), (0.06, -0.1)], FISH, sides=3, at=(x, y, z - 0.15))


def rune_stone(m, x, y, tall=1.5, wide=0.55, turn=0.0):
	"""Carved, and the runes glimmer at night."""
	c, s = math.cos(math.radians(turn)), math.sin(math.radians(turn))
	put = lambda u, h, d=0.0: Vector((x + c * u + s * d, y + s * u - c * d, h))
	m.tube([(x, y, -0.3, wide * 0.52), (x + 0.03, y, tall * 0.5, wide * 0.5), (x - 0.02, y, tall * 0.85, wide * 0.38), (x, y, tall, wide * 0.14)], ROCK, sides=7, rings=5, rough=0.05, dye="stone")
	for i in range(4):
		h = tall * (0.24 + 0.15 * i)
		out = wide * (0.5 - 0.04 * i)
		w = wide * 0.16
		m.beam(put(0, h - 0.08, out), put(0, h + 0.1, out), 0.035, RUNE, bevel=0, glow=True)
		m.beam(put(0, h + 0.05 - 0.05 * (i % 2), out), put(w * (1 if i % 2 else -1), h + 0.1 * (i % 3) - 0.04, out), 0.03, RUNE, bevel=0, glow=True)


def heather(m, x, y, r=0.26):
	m.ball((r, r, r * 0.7), (x, y, r * 0.4), ("4a6a38", "90ac58"), fine=2, rough=0.4, grain=2.5)
	for i in range(6):
		a, b = m.dice.uniform(0, TAU), m.dice.uniform(0.3, 1.2)
		m.ball(0.06, (x + math.cos(a) * r * math.cos(b), y + math.sin(a) * r * math.cos(b), r * 0.4 + r * 0.75 * math.sin(b)), m.dice.choice(("b070b0", "d8a0d0", "f0d070")), fine=1)


def woodpile(m, x0, x1, y):
	for j in range(3):
		n = round((x1 - x0) / 0.24) - j
		for i in range(n):
			x = x0 + 0.12 + 0.12 * j + 0.24 * i
			m.tube([(x, y - 0.25, 0.12 + 0.2 * j, 0.115), (x, y + 0.25, 0.12 + 0.2 * j, 0.115)], PINE, sides=6, rings=1)


def smoke_hole(m, x, y, z, along_y=False):
	"""A little roof over an opening in the ridge."""
	for s in (-1, 1):
		for k in (-1, 1):
			a, b = (x + s * 0.22, y + k * 0.16)
			m.beam((a, b, z - 0.3), (a, b, z + 0.3), 0.06, LOG, bevel=0)
	steep(m, (y if along_y else x) - 0.24, (y if along_y else x) + 0.24, 0.2, z + 0.28, z + 0.52, SHAKES, 0.12, along_y, x if along_y else y, heads=0, lift=0.05)


# Buildings --------------------------------------------------------------------------------------------------------------

def house(name, kind, joined):
	"""A longhouse. joined: 1 if the row goes on towards -x, 2 towards +x; there its walls and roof run to the edge of its cells."""
	m = Model(name, 700 + kind * 4 + joined)
	x0, x1 = -2.0 if joined & 1 else -1.6, 2.0 if joined & 2 else 1.6
	y0, y1 = -1.2, 1.4
	middle, mid, half = (x0 + x1) / 2, (y0 + y1) / 2, (y1 - y0) / 2
	sides = [i for i in range(4) if not (i == 0 and joined & 2 or i == 1 and joined & 1)]
	eaves, ridge = (1.75, 4.1) if kind == 1 else (2.75, 5.3)
	u = -0.45
	put = walls(m, x0, x1, y0, y1, 0.0, eaves, sides, skip=lambda a: abs(a + middle - u) < 0.5)
	roof = THATCH if kind == 1 else SHAKES
	over = 0.3
	steep(m, x0 + (over if joined & 1 else 0), x1 - (over if joined & 2 else 0), half, eaves, ridge, roof, over, middle=mid, boards=(not joined & 1, not joined & 2), heads=0.5)
	for i, x, way in ((0, x1, 1), (1, x0, -1)):
		if i in sides:
			end = end_wall(m, x, half, eaves, ridge, way, middle=mid)
			hole(m, end, 0, eaves + 0.5, 0.42, 0.6)
			if kind == 2:
				hole(m, put[i], 0, 1.5)
			shield(m, put[i], -0.75, 1.15, 0.3)
			shield(m, put[i], 0.75, 1.15, 0.3)
	# A porch with a gable of its own over the door.
	porch = 1.72
	for s in (-1, 1):
		m.beam((u + s * 0.66, y0 - 0.42, 0), (u + s * 0.66, y0 - 0.42, porch + 0.15), 0.15, LOG)
		m.ball(0.07, (u + s * 0.66, y0 - 0.51, 1.1), GOLD, fine=1)
	steep(m, y0 - 0.42, y0 + 0.75, 0.72, porch, porch + 1.0, roof, 0.14, along_y=True, middle=u, boards=(True, False), heads=0.36, lift=0.1)
	end_wall(m, y0 - 0.34, 0.62, porch + 0.08, porch + 0.82, -1, along_y=True, middle=u)
	gate(m, put[2], u - middle, 0.2, 0.8, 1.35, (MADDER, WOAD)[(kind + joined) % 2], 1)
	hole(m, put[2], 0.95 - middle, 0.95 if kind == 1 else 1.75)
	shield(m, put[2], 0.38 - middle, 1.05, 0.26) if kind == 1 else None
	if kind == 2:
		for k in range(3):
			shield(m, put[2], 0.45 + 0.52 * k - middle, 1.1, 0.25)
		hole(m, put[2], 0.35 - middle, 1.75, 0.4, 0.5)
	hole(m, put[3], -0.6, 0.9)
	hole(m, put[3], 0.6, 0.9)
	smoke_hole(m, 0.5, mid, ridge + 0.1)
	if joined & 2:
		woodpile(m, 0.7, 1.7, -1.55)
	else:
		fish_rack(m, 0.55, 1.6, -1.72, 1.15)
	if not joined & 1:
		village.barrel(m, -1.62, -1.6)
		heather(m, -1.85, 1.65, 0.22)
	m.finish(FOLDER, reach=0.9, angle=35)


def mound(m, half, high=0.3):
	"""Of earth and boulders, with planks in front."""
	solid(m, (-half, -half, -0.2), (half, half, high - 0.05), ("6a5a48", "9a8460"), "")
	for out in SIDES:
		put = face((out[0] * (half - 0.1), out[1] * (half - 0.1)), out)
		n = round(half * 2 / 0.5)
		for i in range(n):
			u = -half + 0.25 + 0.5 * i
			m.ball((0.3, 0.3, 0.24 + 0.05 * (i % 2)), put(u, 0.05 + 0.05 * (i % 3), -0.1), ROCK, fine=1, rough=0.25, dye="stone")
	n = round(half * 2 / 0.3)
	for i in range(n):
		m.box((half * 2 - 0.3, 0.28, 0.08), (0, -half + 0.3 + i * (half * 2 - 0.5) / (n - 1), high), PINE, bevel=0.1, turn=(0, 0, m.dice.uniform(-0.5, 0.5)))


def keep(name, kind):
	"""The jarl's hall: roof above roof, like a ship turned over, higher with every step up."""
	m = Model(name, 720 + kind)
	mound(m, 3.9)
	base = 0.34
	half, front, back = 2.3, -2.5, 3.35
	eaves = (2.7, 3.1, 3.5)[kind - 1]
	skirt = eaves + 1.9
	put = walls(m, -half, half, front, back, base, eaves, skip=lambda u: abs(u) < 0.8)
	# The lowest roof goes up to a band of windows.
	inner = 1.3
	lean(m, half, inner, front, back, eaves, skirt, THATCH)
	z = skirt - 0.15
	band = 1.0
	solid(m, (-inner, front + 0.05, eaves), (inner, back - 0.05, z + band), STAVE[0], "")
	for s in (-1, 1):
		side = face((s * inner, (front + back) / 2), (s, 0))
		staves(m, side, -(back - front) / 2, (back - front) / 2, z - 0.1, z + band, paint=PINE)
		for k in range(5):
			hole(m, side, (k - 2) * 1.05, z + 0.25, 0.42, 0.6)
	for y, way in ((front, -1), (back, 1)):
		end = face((0, y), (0, way))
		staves(m, end, -half, half, eaves - 0.02, 0, top=lambda u: z + band if abs(u) < inner else eaves + (skirt - eaves) * (half - abs(u)) / (half - inner) - 0.05, paint=PINE)
		m.beam(end(-half, eaves, 0.1), end(half, eaves, 0.1), 0.2, MADDER)
		if way > 0:
			hole(m, end, 0, z + 0.1, 0.6, 0.8)
	top = z + band
	ridge = top + (2.5, 2.3, 2.3)[kind - 1]
	steep(m, front, back, inner, top, ridge, THATCH, 0.42, along_y=True, heads=1.05, lift=0.55)
	gable_ = end_wall(m, front, inner, top, ridge, -1, along_y=True)
	end_wall(m, back, inner, top, ridge, 1, along_y=True)
	hole(m, gable_, 0, top + 0.5, 0.6, 0.95)
	hole(m, gable_, 0, eaves + 1.0, 0.95, 1.15)
	for s in (-1, 1):
		shield(m, gable_, s * 0.95, eaves + 1.45, 0.36)
	# The porch and the great door.
	porch = base + 2.45
	py = front - 0.95
	for s in (-1, 1):
		m.tube([(s * 1.1, py, base, 0.2), (s * 1.1, py, base + 1.2, 0.15), (s * 1.1, py, porch + 0.1, 0.19)], LOG, sides=8, rings=6, rough=0.02, twist=1.2)
		for h in (0.4, 1.2, 2.0):
			m.lathe([(0.19, -0.05), (0.23, 0.0), (0.19, 0.05)], GOLD if h > 1 else MADDER, sides=8, at=(s * 1.1, py, base + h))
		brazier(m, s * 1.75, py - 0.15, base, 0.9)
	steep(m, py - 0.05, front + 0.6, 1.25, porch, porch + 1.5, SHAKES, 0.2, along_y=True, boards=(True, False), heads=0.62, lift=0.18)
	p = end_wall(m, py + 0.02, 1.1, porch + 0.05, porch + 1.3, -1, along_y=True)
	shield(m, p, 0, porch + 0.5, 0.33)
	gate(m, put[2], 0, base + 0.06, 1.35, 2.1, MADDER, 0)
	m.box((2.0, 0.4, 0.16), (0, -3.95, 0.18), PINE, bevel=0.1)
	for s in (-1, 1):
		for k in range(6):
			shield(m, put[0 if s > 0 else 1], (k - 2.5) * 0.88, base + 1.45, 0.33)
		hole(m, put[2], s * 1.55, base + 1.15, 0.5, 0.65)
	if kind > 1:
		# A wing across it, with turf on its roof.
		for s in (-1, 1):
			wx = s * 3.35
			wy = 1.35
			w = walls(m, min(s * 2.1, wx), max(s * 2.1, wx), wy - 1.15, wy + 1.15, base, 2.5, (0 if s > 0 else 1, 2, 3))
			steep(m, min(s * 1.5, wx), max(s * 1.5, wx), 1.15, 2.5, 4.35, TURF, 0.28, middle=wy, boards=(s < 0, s > 0), heads=0.6, lift=0.15)
			e = end_wall(m, wx, 1.15, 2.5, 4.35, s, middle=wy)
			hole(m, e, 0, 2.85, 0.45, 0.65)
			hole(m, w[0 if s > 0 else 1], 0, base + 0.95)
			# A watch turret in front.
			tower(m, s * 3.1, -2.0, base, (4.9, 6.2)[kind - 2] + 0.5 * (s > 0), 0.66)
	else:
		fish_rack(m, 2.75, 3.65, -2.9, 1.5)
		woodpile(m, -3.7, -2.7, -2.7)
		for s in (-1, 1):
			rune_stone(m, s * 3.3, 2.7, 1.7)
		village.barrel(m, 3.3, 0.6, base)
		village.barrel(m, 3.35, 1.2, base)
		village.crate(m, -3.3, 0.4, base, 0.6)
	# And over the ridge a turret, and another on that.
	if kind > 1:
		y = 0.9
		zz = ridge - 0.9
		sq = 0.8
		for step in range(kind - 1):
			t = walls(m, -sq, sq, y - sq, y + sq, zz, zz + 1.35, foot=0)
			for i in range(4):
				hole(m, t[i], 0, zz + 0.62, 0.42, 0.55)
			hip(m, 0, y, sq, zz + 1.3, zz + 2.2 + 0.7 * (step == kind - 2), SHAKES, peak=step == kind - 2)
			zz += 1.8
			sq = 0.52
		pennant(m, 0, y, zz + 1.2, 1.3, 25)
		dragon(m, (0, y, zz + 1.0), (0, -1, 0), 0.6, GOLD)
	else:
		smoke_hole(m, 0, 0.9, ridge + 0.15, True)
	for s in (-1, 1):
		heather(m, s * 3.5, -3.45, 0.28)
		heather(m, s * 3.45, 3.5, 0.3)
		banner(m, put[2], s * 1.55, eaves - 0.1, 0.5, 0.65, 0.2) if kind > 1 else None
	m.finish(FOLDER, reach=1.1, angle=35)


def lean(m, outer, inner, y0, y1, low, high, paint):
	"""Roofs on both sides that lean against a higher wall."""
	over = 0.38
	for s in (-1, 1):
		def at(u, v, up, s=s):
			y = (y0 - over) + (y1 - y0 + 2 * over) * (u if s > 0 else 1 - u)
			x = outer + over - (outer + over - inner) * v
			t = u * 2 - 1
			return Vector((s * (x + up * 1.3), y, low - 0.4 + (high - low + 0.4) * v + 0.12 * math.sin(math.pi * v) + up * 1.5 + 0.2 * t * t))
		mesh = bmesh.new()
		for lift, turn in ((0.0, False), (-0.07, True)):
			g = [[mesh.verts.new(at(u / 4, v, lift)) for u in range(5)] for v in (0, 1)]
			for k in range(4):
				q = (g[0][k], g[0][k + 1], g[1][k + 1], g[1][k])
				mesh.faces.new(q[::-1] if turn else q)
		m.add(mesh, paint[0])
		tiles(m, at, 4, lambda v: round((y1 - y0 + 2 * over) / 0.3), paint, 0.07)
		for end in (0, 1):
			m.beam(at(end, 0, 0.07), at(end, 1, 0.07), (0.1, 0.24), BARGE, bevel=0.1)
			q = at(end, 0, 0.05)
			dragon(m, q, (s, 0, 0), 0.5)


def hip(m, x, y, half, low, high, paint, peak=True):
	"""A roof with four sides to a point."""
	over = 0.3
	for k in range(4):
		a = TAU * k / 4
		def at(u, v, up, a=a):
			w = (half + over) * ((1 - v) * 0.8 + 0.2 * (1 - v) ** 3) + 0.02
			c, s = math.cos(a), math.sin(a)
			along = (u * 2 - 1) * w
			return Vector((x + c * (w + up) - s * along, y + s * (w + up) + c * along, low - 0.12 + (high - low) * v + up * 0.6))
		mesh = bmesh.new()
		rows = [[mesh.verts.new(at(u, v, 0)) for u in (0, 1)] for v in (0, 0.25, 0.5, 1)]
		for p, q in zip(rows, rows[1:]):
			mesh.faces.new((p[0], p[1], q[1], q[0]))
		m.add(mesh, paint[0])
		tiles(m, at, max(3, round((high - low) / 0.3)), lambda v: max(2, round(2 * (half + over) * (1 - v) / 0.26)), paint)
		m.tube([(*at(0, v, 0.05), 0.05 - 0.02 * v) for v in (0, 0.25, 0.5, 0.75, 1)], BARGE, sides=5, rings=5)
	if peak:
		m.lathe([(0.1, -0.15), (0.13, 0.0), (0.05, 0.12), (0.08, 0.3), (0.01, 0.75)], GOLD, sides=7, at=(x, y, high - 0.1))


def tower(m, x, y, low, high, half):
	"""A square turret of staves with an open top under a pointed roof."""
	w = walls(m, x - half, x + half, y - half, y + half, low, high - 1.1)
	hole(m, w[2], 0, high - 2.2, 0.36, 0.5)
	hole(m, w[0 if x > 0 else 1], 0, high - 2.2, 0.36, 0.5)
	shield(m, w[2], 0, low + 1.3, 0.34)
	lookout(m, x, y, high - 1.1, half + 0.12)


def lookout(m, x, y, z, half, roof=SHAKES, high=1.45):
	m.box((half * 2 + 0.2, half * 2 + 0.2, 0.12), (x, y, z + 0.02), PINE, bevel=0.1)
	for sx in (-1, 1):
		for sy in (-1, 1):
			m.beam((x + sx * half, y + sy * half, z), (x + sx * half, y + sy * half, z + 1.35), 0.12, LOG)
	for out in SIDES:
		put = face((x + out[0] * half, y + out[1] * half), out)
		staves(m, put, -half, half, z + 0.05, z + 0.55, wide=0.22)
		m.beam(put(-half - 0.05, z + 0.58, 0.02), put(half + 0.05, z + 0.58, 0.02), 0.1, MADDER)
	hip(m, x, y, half, z + 1.35, z + 1.35 + high, roof)


def hall(name, kind):
	"""The heart of a village: a hall under turf, fish in the wind, a pot on the fire, and somebody's old ship."""
	m = Model(name, 740 + kind)
	x0, x1, y0, y1 = -2.5, 2.3, -0.25, 2.45
	eaves, ridge = (2.0, 4.6) if kind == 1 else (2.9, 5.7)
	mid, half = (y0 + y1) / 2, (y1 - y0) / 2
	put = walls(m, x0, x1, y0, y1, 0.0, eaves, skip=lambda u: abs(u + 0.5) < 0.6)
	steep(m, x0, x1, half, eaves, ridge, TURF, 0.3, middle=mid, heads=0.75, lift=0.4)
	for x, way, i in ((x0, -1, 1), (x1, 1, 0)):
		e = end_wall(m, x, half, eaves, ridge, way, middle=mid)
		hole(m, e, 0, eaves + 0.55, 0.5, 0.75)
		for s in (-1, 1):
			shield(m, put[i], s * 0.75, 1.15, 0.32)
	u = -0.6
	porch = 1.95
	for s in (-1, 1):
		m.beam((u + s * 0.82, y0 - 0.6, 0), (u + s * 0.82, y0 - 0.6, porch + 0.15), 0.17, LOG)
	steep(m, y0 - 0.6, y0 + 0.9, 0.9, porch, porch + 1.25, SHAKES, 0.18, along_y=True, middle=u, boards=(True, False), heads=0.5, lift=0.12)
	e = end_wall(m, y0 - 0.52, 0.78, porch + 0.05, porch + 1.02, -1, along_y=True, middle=u)
	shield(m, e, 0, porch + 0.42, 0.26)
	gate(m, put[2], u + 0.1, 0.2, 0.98, 1.6, MADDER, 1)
	for a in (-1.95, 0.85, 1.75):
		hole(m, put[2], a + 0.1, 0.95 if kind == 1 else 1.8)
	if kind == 2:
		for a in (-2.0, 0.6, 1.15, 1.7, 2.2):
			shield(m, put[2], a, 1.15, 0.27)
		sq = 0.62
		t = walls(m, -sq - 0.1, sq - 0.1, mid - sq, mid + sq, ridge - 0.7, ridge + 0.7, foot=0)
		for i in range(4):
			hole(m, t[i], 0, ridge - 0.02, 0.4, 0.5)
		hip(m, -0.1, mid, sq, ridge + 0.65, ridge + 2.0, SHAKES)
		pennant(m, -0.1, mid, ridge + 2.4, 0.9)
	else:
		smoke_hole(m, 0.4, mid, ridge + 0.1)
	for a in (-1.5, 0.0, 1.5):
		hole(m, put[3], a, 0.95)
	fire(m, 0.75, -1.45, pot=True)
	fish_rack(m, 1.5, 2.75, -2.35, 1.45)
	rune_stone(m, -2.35, -1.5, 1.9, 0.62, 14)
	boat(m, -1.0, -2.3, 0.05)
	for a, b in ((2.75, 0.6), (-2.75, 2.7), (2.6, 2.65), (-2.75, -2.7)):
		heather(m, a, b)
	village.barrel(m, 2.6, -0.7)
	m.finish(FOLDER, reach=1.0, angle=35)


def boat(m, x, y, z):
	"""A rowing boat with a dragon's head, drawn up on land."""
	n = 9
	for s in (-1, 1):
		for j in range(3):
			line = []
			for i in range(n):
				t = i / (n - 1) * 2 - 1
				w = (0.16 + 0.15 * j) * (1 - abs(t) ** 2.4) + 0.02
				line.append((x + t * 1.05, y + s * w, z + 0.1 + 0.13 * j + 0.34 * abs(t) ** 3 * (0.4 + 0.3 * j)))
			for a, b in zip(line, line[1:]):
				m.beam(a, b, (0.06, 0.16), (PINE, LOG, MADDER)[j], bevel=0.1)
	for t in (-0.45, 0.0, 0.45):
		m.box((0.2, 0.72 * (1 - t * t), 0.05), (x + t, y, z + 0.33), PINE, bevel=0.1)
	solid(m, (x - 0.75, y - 0.14, z + 0.02), (x + 0.75, y + 0.14, z + 0.14), LOG[0], "")
	dragon(m, (x + 1.05, y, z + 0.5), (1, 0, 0), 0.42)


def watchtower(name, kind):
	"""kind 1: a platform on crooked posts; kind 2: a tower of staves with shields around it."""
	m = Model(name, 760 + kind)
	top = 3.7 if kind == 1 else 4.1
	if kind == 1:
		for sx in (-1, 1):
			for sy in (-1, 1):
				m.tube([(sx * 1.0, sy * 1.0, -0.3, 0.15), (sx * 0.9, sy * 0.86, top * 0.5, 0.12), (sx * 0.72, sy * 0.72, top, 0.11)], LOG, sides=7, rings=5, rough=0.04)
		for out in SIDES:
			put = face((out[0] * 0.92, out[1] * 0.92), out)
			m.beam(put(-0.9, 0.5, 0), put(0.78, 2.3, -0.1), 0.09, PINE)
			m.beam(put(0.86, 1.9, -0.05), put(-0.72, top - 0.2, -0.15), 0.09, PINE)
		for i in range(11):
			m.beam((-0.25, -1.05 + 0.02 * i, 0.3 + 0.32 * i), (0.25, -1.05 + 0.02 * i, 0.3 + 0.32 * i), 0.06, PINE, bevel=0)
		for s in (-1, 1):
			m.beam((s * 0.25, -1.1, 0), (s * 0.25, -0.86, top + 0.1), 0.07, LOG)
	else:
		w = walls(m, -0.85, 0.85, -0.85, 0.85, 0, top, skip=lambda u: abs(u) < 0.38)
		gate(m, w[2], 0, 0.12, 0.66, 1.4, WOAD, 0)
		for i in range(4):
			hole(m, w[i], 0, 2.4, 0.36, 0.5)
			for s in (-1, 1):
				shield(m, w[i], s * 0.45, 3.35, 0.26)
	lookout(m, 0, 0, top, 0.92, THATCH if kind == 1 else SHAKES, 1.6)
	brazier(m, 0, 0, top + 0.1, 0.55)
	banner(m, face((0, -0.94), (0, -1)), 0, top + 0.5, 0.5, 0.75, 0.1)
	heather(m, 0.95, -0.95, 0.18)
	m.finish(FOLDER, reach=0.8, angle=35)


def shrine(name, kind):
	"""Standing stones with runes around a carved god, and a cauldron that somebody keeps warm."""
	m = Model(name, 780 + kind)
	m.lathe([(1.85, -0.3), (1.8, 0.06), (1.68, 0.12)], ("56603c", "8a9a58"), sides=14, rough=0.04)
	for i in range(5):
		a = TAU * (i + 0.5) / 5 + math.pi / 2
		rune_stone(m, math.cos(a) * 1.35, math.sin(a) * 1.35, 1.35 + 0.25 * (i % 2), 0.5, (i - 2) * 9)
	high = 2.5 if kind == 1 else 2.2
	m.tube([(0, 0.3, 0, 0.3), (0, 0.3, high * 0.55, 0.26), (0, 0.3, high, 0.28)], LOG, sides=8, rings=6, rough=0.02)
	put = face((0, 0.3 - 0.27), (0, -1))
	for s in (-1, 1):
		m.ball(0.06, put(s * 0.1, high - 0.32, 0.02), RUNE, fine=1, glow=True)
		m.tube([(*put(0, high - 0.6, 0.02), 0.06), (*put(s * 0.16, high - 0.7, 0.02), 0.05), (*put(s * 0.2, high - 1.0, 0.0), 0.02)], BONE, sides=5, rings=4)
	m.beam(put(0, high - 0.3, 0.04), put(0, high - 0.5, 0.07), 0.08, PINE)
	m.tube([(*put(0, high - 0.6, 0.0), 0.15), (*put(0, high - 1.0, 0.02), 0.09), (*put(0, high - 1.25, 0.0), 0.02)], BONE, sides=6, rings=4)
	for h in (0.3, 0.75):
		m.lathe([(0.29, -0.05), (0.33, 0.0), (0.29, 0.05)], MADDER, sides=8, at=(0, 0.3, h))
	m.lathe([(0.3, -0.05), (0.38, 0.05), (0.18, 0.3), (0.02, 0.5)], IRON, sides=8, at=(0, 0.3, high - 0.05))
	fire(m, 0, -0.72, 0.1, 0.8, True)
	if kind == 2:
		for sx in (-1, 1):
			for y in (-0.35, 0.95):
				m.beam((sx * 0.85, y, 0), (sx * 0.85, y, 2.75), 0.17, LOG)
		steep(m, -0.5, 1.1, 0.95, 2.7, 4.5, SHAKES, 0.28, along_y=True, heads=0.7, lift=0.2)
	else:
		for s in (-1, 1):
			m.beam((s * 0.95, 0.3, 0), (s * 0.95, 0.3, 2.3), 0.13, LOG)
			dragon(m, (s * 0.95, 0.3, 2.3), (s, 0, 0), 0.5)
	heather(m, 1.5, -0.95, 0.2)
	heather(m, -1.55, -0.7, 0.2)
	m.finish(FOLDER, reach=0.9, angle=35)


def camp(name):
	"""Sails over crossed boards, around a pot."""
	m = Model(name, 790)
	for x, turn, stripe in ((-1.15, 1, MADDER), (1.15, -1, WOAD)):
		high, half, y0, y1 = 1.75, 0.95, -0.1, 1.65
		n = 6
		for s in (-1, 1):
			for i in range(n):
				a, b = y0 + (y1 - y0) * i / n, y0 + (y1 - y0) * (i + 1) / n
				mesh = bmesh.new()
				sag = lambda v: 0.1 * math.sin(math.pi * v)
				rows = [(mesh.verts.new((x + s * (half * (1 - v) - sag(v)), a, high * v)), mesh.verts.new((x + s * (half * (1 - v) - sag(v)), b, high * v))) for v in (0, 0.35, 0.7, 1.0)]
				for p, q in zip(rows, rows[1:]):
					mesh.faces.new((p[0], p[1], q[1], q[0]))
					mesh.faces.new([mesh.verts.new(c.co) for c in (q[0], q[1], p[1], p[0])])
				m.add(mesh, stripe if i % 2 else SAIL)
			for y in (y0 - 0.05, y1 + 0.05):
				m.beam((x + s * (half + 0.1), y, 0), (x - s * 0.16, y, high + 0.3), 0.09, LOG)
				dragon(m, (x - s * 0.14, y, high + 0.26), (-s, 0, 0), 0.34)
		m.beam((x, y0 - 0.2, high), (x, y1 + 0.2, high), 0.08, PINE)
		solid(m, (x - 0.45, y0 + 0.35, 0), (x + 0.45, y1 - 0.1, 0.9), "2e2430", "")
		m.box((0.75, 0.9, 0.1), (x, y0 + 0.2, 0.06), ("7a5a44", "b89068"), bevel=0.2)
	fire(m, 0, -1.05, pot=True)
	for x in (-1.15, 1.15):
		m.beam((x, -1.5, 0.2), (x, -0.65, 0.2), 0.22, PINE)
	for i, a in enumerate((-0.3, 0.3)):
		shield(m, face((a * 5.8, -0.55), (0, -1)), 0, 0.34, 0.3)
	m.finish(FOLDER, reach=0.8, angle=35)


def harbour(name, kind):
	"""A boathouse open to the water, a jetty out over it, nets, and the catch of the day."""
	m = Model(name, 800 + kind)
	for x, y in [(a, b) for a in (-2.3, 0, 2.3) for b in (-1.7, 0.4, 2.3)] + [(a, b) for a in (-2.0, -0.35) for b in (-5.3, -3.9, -2.6)]:
		tall = 1.15 if y < -2 else 0.3
		m.tube([(x, y, -3.4, 0.17), (x, y, tall, 0.14)], LOG, sides=7, rings=2, rough=0.05)
		if y < -2:
			m.lathe([(0.16, 0), (0.18, 0.06), (0.16, 0.12)], SAIL, sides=7, at=(x, y, 0.72))
	for i in range(18):
		m.box((5.1, 0.24, 0.1), (0, -2.1 + 0.26 * i, 0.3), PINE, bevel=0.1, turn=(0, 0, m.dice.uniform(-0.8, 0.8)))
	for i in range(13):
		m.box((1.85, 0.24, 0.1), (-1.17, -5.4 + 0.26 * i, 0.3), PINE, bevel=0.1, turn=(0, 0, m.dice.uniform(-2, 2)))
	x0, x1, y0, y1 = -2.3, 2.3, -0.5, 2.4
	eaves, ridge = (2.3, 4.6) if kind == 1 else (2.6, 5.2)
	put = walls(m, x0, x1, y0, y1, 0.35, eaves, (0, 1, 2, 3), skip=lambda u: abs(u - 0.7) < 1.15, foot=0)
	m.beam(put[2](0.7, 0.4, 0.05), put[2](0.7, eaves - 0.2, 0.05), (2.2, 0.08), HOLLOW, bevel=0)
	# The bow of a ship looks out.
	for s in (-1, 1):
		for j in range(3):
			m.tube([(0.7 + s * (0.5 + 0.12 * j), y0 + 0.1, 0.6 + 0.24 * j, 0.08), (0.7 + s * (0.34 + 0.1 * j), y0 - 0.5, 0.66 + 0.26 * j, 0.075), (0.7, y0 - 1.0, 0.9 + 0.28 * j, 0.06)], (LOG, PINE, MADDER)[j], sides=5, rings=6)
	dragon(m, (0.7, y0 - 1.0, 1.35), (0, -1, 0), 0.72)
	steep(m, y0 - 0.1, y1, 2.3, eaves, ridge, THATCH if kind == 1 else SHAKES, 0.26, along_y=True, heads=0.8, lift=0.3)
	e = end_wall(m, y0, 2.3, eaves, ridge, -1, along_y=True)
	end_wall(m, y1, 2.3, eaves, ridge, 1, along_y=True)
	hole(m, e, 0, eaves + 0.75, 0.55, 0.8)
	for s in (-1, 1):
		shield(m, e, s * 0.95, eaves + 0.5, 0.33)
		hole(m, put[0 if s > 0 else 1], 0, 1.25)
	for i in range(3):
		# Oars against the wall.
		m.beam((-1.95 + 0.25 * i, y0 - 0.45, 0.36), (-1.85 + 0.25 * i, y0 - 0.12, 2.2), 0.05, PINE, bevel=0)
		m.box((0.15, 0.05, 0.5), (-1.95 + 0.25 * i, y0 - 0.42, 0.62), PINE, bevel=0.2)
	z = 0.36
	for x in (-0.05, 0.05):
		pass
	for x in (1.35, 2.35):
		m.beam((x, -1.95, z), (x, -1.95, z + 1.25), 0.08, LOG)
	m.beam((1.25, -1.95, z + 1.2), (2.45, -1.95, z + 1.2), 0.07, PINE)
	for i in range(5):
		m.ball((0.07, 0.035, 0.2), (1.5 + 0.18 * i, -1.95, z + 0.92), FISH, fine=1)
	village.barrel(m, 2.3, -1.3, z)
	m.tube([(-2.0, -5.3, 1.1, 0.07), (-2.0, -5.3, 2.1, 0.06)], LOG, sides=6, rings=2)
	castle.lantern(m, face((-2.0, -5.36), (0, -1)), 0, 1.45, 0.9)
	village.crate(m, -0.75, -4.6, z, 0.5, 12, FISH)
	if kind == 2:
		pennant(m, 0, 1.0, ridge + 0.1, 1.0)
	m.finish(FOLDER, reach=1.0, angle=35, ground=False)


def in_their_way(build):
	"""What the trades need is the same for everybody: the workshop of a village, as Vikingr would build it."""
	def made(name):
		kept = {part: dict(vars(part)) for part in (castle, village)}
		gable = lambda m, x0, x1, half, eaves, ridge, paint=THATCH, over=0.3, along_y=False, middle=0.0, boards=(True, True): steep(
			m, x0, x1, half, eaves, ridge, paint, over - 0.04, along_y, middle, boards, min(0.55, half * 0.42), 0.2)
		cone, daub, tiled = castle.cone, village.daub, castle.TILES
		roofs = lambda m, x, y, z, r, high, paint=tiled, sides=12, tip=1.0: cone(m, x, y, z, r, high, SHAKES if paint in (TURF, tiled) else paint, sides, tip)
		village.daub = lambda m, mesh, out, plaster: daub(m, mesh, out, ("7c5a42", "b58c62"))
		for part in (castle, village):
			part.gable, part.cone = gable, roofs
			part.STONE, part.PALE, part.FOOT, part.WOOD = ROCK, ("7a7468", "b8b0a0"), ROCK, LOG
			part.TILES = THATCH
		village.PLUM = village.MOSSY = TURF
		village.ROSE = village.ROOFING = SHAKES
		village.TIMBER, village.PLASTER, village.CREAM, village.TEAL, village.RED = LOG, PINE, PINE, WOAD, MADDER
		village.door = lambda m, put, u, sill, wide=0.86, tall=1.75, paint=MADDER, around=None, steps=1: gate(m, put, u, sill, wide, tall * 0.92, paint, steps)
		village.pane = lambda m, put, u, h, wide=0.62, tall=0.72, shutters=None, box=False: hole(m, put, u, h, min(wide, 0.7) * 0.85, tall)
		village.VILLAGE = FOLDER
		build(name)
		for part, before in kept.items():
			vars(part).update(before)
	return made


MODELS = {"vikingr_camp_1": camp, "vikingr_lumber_yard_1": in_their_way(lambda n: village.lumber_yard(n)), "vikingr_lodge_1": in_their_way(lambda n: village.lodge(n))}
for name, build in village.MODELS.items():
	if name.rsplit("_", 1)[0] in ("tavern", "market", "mill", "barracks", "smithy", "archery_range", "stable"):
		MODELS["vikingr_" + name] = in_their_way(lambda n, b=build: b(n))
for kind in (1, 2, 3):
	MODELS["vikingr_keep_%d" % kind] = lambda n, k=kind: keep(n, k)
for kind in (1, 2):
	MODELS["vikingr_house_%d" % kind] = lambda n, k=kind: house(n, k, 0)
	for joined in (1, 2, 3):
		MODELS["joined/vikingr_house_%d_%d" % (kind, joined)] = lambda n, k=kind, j=joined: house(n, k, j)
	for name, build in (("village", hall), ("watchtower", watchtower), ("shrine", shrine), ("boathouse", harbour)):
		MODELS["vikingr_%s_%d" % (name, kind)] = lambda n, k=kind, b=build: b(n, k)
	MODELS["vikingr_mine_%d" % kind] = in_their_way(lambda n, k=kind: village.mine(n, k))

if __name__ == "__main__":
	args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [os.getcwd()]
	FOLDER = os.path.join(args[0], OUT)
	os.makedirs(os.path.join(FOLDER, "joined"), exist_ok=True)
	bpy.ops.wm.read_factory_settings(use_empty=True)
	for name in args[1:] or MODELS:
		MODELS[name](name)
