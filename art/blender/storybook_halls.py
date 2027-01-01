# The rooms that one walks into: the great hall of a keep with what is on its tables at a feast, a tavern, and a library. Run like storybook.py:
#   blender -b --python art/blender/storybook_halls.py -- <folder of the project> [names...]
# It writes art/models/storybook/halls/, which tools/bake_storybook.gd turns into meshes.
#
# The middle of the floor is at the origin and the door towards -y (the game's +z). Where things stand has to agree with BLOCKED in
# systems/interior.gd. Most of the furniture is put in by Interior.FURNISHINGS, from storybook_things.py.
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
	sys.path.insert(0, HERE)

import bpy  # Before bmesh, which comes with it.
import bmesh

import storybook_castle as castle
import storybook_things as things
import storybook_village as village
from storybook_castle import FLAME, GOLD, IRON, PALE, PLANK, STONE, WOOD
from storybook_kit import TAU, Model, mix, rgb
from storybook_things import BRASS, BREAD, CLAY, GLASS, LINEN, STEEL, TEAM, candle, mug
from storybook_village import CREAM, TIMBER

OUT = "art/models/storybook/halls"
DARK = ("2e2228", "4e3a3a")
FLOOR = ("5e5868", "8c8694")
BOARDS = ("6e4630", "a8764e")


def floor(m, wide, deep, size, paint, gap=0.025):
	"""Slabs, some of them larger."""
	m.box((wide + 0.8, deep + 0.8, 0.1), (0, 0, -0.16), "211c26", bevel=0)
	nx, ny = round(wide / size), round(deep / size)
	w, d = wide / nx, deep / ny
	for j in range(ny):
		shift = 0.5 if j % 2 else 0.0
		for i in range(nx + (1 if shift else 0)):
			x0, x1 = max(0, i - shift) * w, min(nx, i + 1 - shift) * w
			shade = mix(rgb(paint[0]), rgb(paint[1]), m.dice.uniform(0.1, 0.9))
			m.box((x1 - x0 - gap, d - gap, 0.14), (-wide / 2 + (x0 + x1) / 2, -deep / 2 + d * (j + 0.5), -0.07 + m.dice.uniform(-0.008, 0.004)), lambda at, n, c=shade: c, bevel=0.14)


def boards(m, wide, deep, across=0.26, paint=BOARDS):
	m.box((wide + 0.8, deep + 0.8, 0.1), (0, 0, -0.16), "1c1418", bevel=0)
	n = round(wide / across)
	for i in range(n):
		y, x = -deep / 2, -wide / 2 + wide * (i + 0.5) / n
		while y < deep / 2 - 0.01:
			long = min(m.dice.uniform(1.6, 3.4), deep / 2 - y)
			if deep / 2 - y - long < 0.6:
				long = deep / 2 - y
			shade = mix(rgb(paint[0]), rgb(paint[1]), m.dice.uniform(0.0, 1.0))
			m.box((wide / n - 0.014, long - 0.014, 0.1), (x, y + long / 2, -0.05 + m.dice.uniform(-0.006, 0.004)), lambda at, c_, c=shade: c, bevel=0.1)
			y += long


def sides(wide, deep):
	"""The four walls, seen from inside: each with what puts things on it, and half of how long it is."""
	return [(castle.face((wide / 2, 0), (-1, 0)), deep / 2), (castle.face((-wide / 2, 0), (1, 0)), deep / 2),
		(castle.face((0, deep / 2), (0, -1)), wide / 2), (castle.face((0, -deep / 2), (0, 1)), wide / 2)]


def backing(m, wide, deep, high, paint="2a2430"):
	for s in (-1, 1):
		m.box((0.3, deep + 0.9, high), (s * (wide / 2 + 0.17), 0, high / 2), paint, bevel=0)
		m.box((wide + 0.9, 0.3, high), (0, s * (deep / 2 + 0.17), high / 2), paint, bevel=0)


def great_door(m, put, wide, high, paint=("5a3326", "8e5a3e")):
	"""Both wings are shut, in an arch of stone."""
	half = wide / 2
	spring = high - half * 0.75
	n = 8
	for i in range(n):
		a = -half + wide * (i + 0.5) / n
		top = spring + half * 0.75 * math.sqrt(max(0.0, 1 - (a / half) ** 2))
		m.beam(put(a, 0, 0.06), put(a, top, 0.06), village.flat(put, wide / n - 0.015, 0.14), paint, bevel=0.08)
	for h in (0.45, spring - 0.15):
		for s in (-1, 1):
			m.beam(put(s * half * 0.95, h, 0.15), put(s * half * 0.12, h, 0.15), (0.11, 0.11), IRON)
			m.ball(0.06, put(s * half * 0.12, h, 0.16), IRON, fine=1)
	for s in (-1, 1):
		m.lathe([(0.1, -0.02), (0.12, 0), (0.1, 0.02)], BRASS, sides=10, at=put(s * 0.2, high * 0.42, 0.16), turn=(90, 0, 0), close=(False, False))
		for i in range(4):
			h = spring * (i + 0.5) / 4
			m.beam(put(s * (half + 0.17), h - spring / 8 + 0.01, 0.07), put(s * (half + 0.17), h + spring / 8 - 0.01, 0.07), village.flat(put, 0.34 + 0.05 * (i % 2), 0.24), PALE if i % 2 else STONE, dye="stone")
	for i in range(9):
		a = math.pi * (i + 0.5) / 9
		c, s = math.cos(a), math.sin(a)
		m.beam(put(c * (half + 0.02), spring + s * (half * 0.75 + 0.02), 0.07), put(c * (half + 0.36), spring + s * (half * 0.75 + 0.36), 0.07), village.flat(put, 0.36 * wide / 2.4, 0.24), PALE if i == 4 else STONE, dye="stone")


def pillar(m, x, y, high, r=0.24):
	m.box((0.7, 0.7, 0.3), (x, y, 0.13), PALE, bevel=0.14, dye="stone")
	m.lathe([(r * 1.25, 0.26), (r * 1.3, 0.36), (r, 0.46)], STONE, sides=10, at=(x, y, 0), dye="stone")
	m.lathe([(r, 0.44), (r * 1.03, high * 0.35), (r * 0.9, high - 0.5)], PLANK, sides=10, at=(x, y, 0), rough=0.015)
	for z in (0.75, high - 0.75):
		m.lathe([(r * 1.02, -0.05), (r * 1.14, 0), (r * 1.02, 0.05)], BRASS, sides=10, at=(x, y, z))
	m.lathe([(r * 0.9, high - 0.5), (r * 1.5, high - 0.22), (r * 1.55, high - 0.12)], WOOD, sides=8, at=(x, y, 0))
	m.box((0.75, 0.75, 0.14), (x, y, high - 0.06), WOOD, bevel=0.2)


def torch(m, at, way):
	"""On the side of a pillar, leaning that way along x."""
	x, y, z = at
	m.beam((x, y, z - 0.1), (x + way * 0.12, y, z - 0.06), 0.06, IRON)
	m.beam((x + way * 0.1, y, z - 0.24), (x + way * 0.2, y, z + 0.16), 0.06, PLANK)
	m.lathe([(0.05, 0), (0.08, 0.08), (0.075, 0.1)], IRON, sides=8, at=(x + way * 0.2, y, z + 0.1))
	m.lathe([(0.03, 0), (0.085, 0.1), (0.05, 0.22), (0, 0.36)], FLAME, sides=7, at=(x + way * 0.205, y, z + 0.17), glow=True)


def long_table(m, x, y, long, top=0.65, wide=0.94, out=0.76):
	"""Boards on trestles, and a bench on each side. Runs along y."""
	things.planks(m, x - wide / 2, x + wide / 2, y - long / 2, y + long / 2, top, 4, along="y", thick=0.08)
	for e in (-1, 0, 1):
		ty = y + e * (long / 2 - 0.4)
		for s in (-1, 1):
			m.beam((x - s * wide * 0.4, ty, 0), (x + s * wide * 0.28, ty, top - 0.07), 0.1, WOOD)
	m.beam((x, y - long / 2 + 0.4, 0.3), (x, y + long / 2 - 0.4, 0.3), 0.09, WOOD)
	for s in (-1, 1):
		bx = x + s * out
		things.planks(m, bx - 0.15, bx + 0.15, y - long / 2 + 0.1, y + long / 2 - 0.1, 0.37, 2, along="y")
		for e in (-1, 0, 1):
			m.box((0.24, 0.08, 0.33), (bx, y + e * (long / 2 - 0.45), 0.165), WOOD, bevel=0.15)


# The great hall ---------------------------------------------------------------------------------------------------------

def great_hall(m):
	wide, deep, high = 12.96, 20.16, 4.7
	floor(m, wide, deep, 0.96, FLOOR)
	backing(m, wide, deep, high)
	walls = sides(wide, deep)
	timber = 2.9
	for i, (put, half) in enumerate(walls):
		door = (lambda u, h: abs(u) < 1.5 and h < 3.3) if i == 3 else None
		castle.stones(m, put, (-half, half), (0, timber), STONE, tall=0.48, long=0.95, deep=0.05, moss=0.0, skip=door)
		bays = 7 if half > 8 else 6
		village.frame(m, *[((-1, 0), (wide / 2, 0)), ((1, 0), (-wide / 2, 0)), ((0, -1), (0, deep / 2)), ((0, 1), (0, -deep / 2))][i], half, timber + 0.06, high, bays, holes=range(bays), plaster=CREAM, post=0.2)
		for b in range(bays): # High windows, which let the evening in.
			u = -half + 2 * half * (b + 0.5) / bays
			if i < 2 or b in (0, bays - 1) or i == 3:
				village.pane(m, put, u, timber + 0.55, 0.62, 0.8, None)
		m.beam(put(-half, timber, 0.1), put(half, timber, 0.1), 0.22, WOOD)
		m.beam(put(-half, high - 0.1, 0.12), put(half, high - 0.1, 0.12), 0.26, WOOD)
	# The roof is open: trusses over the pillars, rafters, and boards on them.
	ridge = 7.1
	for s in (-1, 1):
		n = 14
		for i in range(n):
			y0 = -deep / 2 - 0.3 + (deep + 0.6) * i / n
			m.beam((s * (wide / 2 + 0.4), y0 + (deep + 0.6) / n / 2, high - 0.06), (0, y0 + (deep + 0.6) / n / 2, ridge + 0.12), ((deep + 0.6) / n - 0.02, 0.08), DARK if i % 2 else ("382a2e", "5a4442"), bevel=0)
		for t in (0.35, 0.7):
			x, z = s * (wide / 2) * (1 - t), high + (ridge - high) * t
			m.beam((x, -deep / 2, z - 0.06), (x, deep / 2, z - 0.06), 0.16, WOOD)
	m.beam((0, -deep / 2, ridge - 0.1), (0, deep / 2, ridge - 0.1), 0.26, WOOD)
	for end in (-1, 1): # What is under the roof at both ends.
		mesh_put = castle.face((0, end * deep / 2), (0, -end))
		for i in range(12):
			u = -wide / 2 + wide * (i + 0.5) / 12
			m.beam(mesh_put(u, high - 0.1, -0.02), mesh_put(u, high + (ridge - high) * (1 - abs(u) / (wide / 2)) + 0.1, -0.02), (wide / 12 - 0.01, 0.1), DARK if i % 2 else ("382a2e", "5a4442"), bevel=0)
	for y in (-6.48, -2.16, 2.16, 6.48):
		m.beam((-wide / 2, y, high - 0.1), (wide / 2, y, high - 0.1), (0.3, 0.34), WOOD)
		m.beam((0, y, high), (0, y, ridge - 0.1), 0.2, WOOD)
		for s in (-1, 1):
			m.beam((s * wide / 2, y, high), (0, y, ridge - 0.12), 0.22, WOOD)
			m.beam((s * 2.6, y, high), (0, y, high + 1.4), 0.15, WOOD)
			pillar(m, s * 4.18, y, high - 0.2)
			m.beam((s * 4.18, y, high - 1.25), (s * 3.05, y, high - 0.25), 0.17, WOOD)
			m.beam((s * 4.18, y, high - 1.25), (s * 5.3, y, high - 0.25), 0.17, WOOD)
			torch(m, (s * 3.96, y, 1.95), -s)
			if abs(y) < 3:
				castle.banner(m, castle.face((s * 4.18, y - 0.16), (0, -1)), 0, high - 1.05, 0.6, 1.35, 0.12)
	# A carpet from the door, round the fire, and up to the high seat.
	for y0, y1 in ((-10.0, -0.9), (3.5, 7.0)):
		m.box((1.86, y1 - y0, 0.025), (0, (y0 + y1) / 2, 0.012), ("8c8c8c", "9c9c9c"), bevel=0, dye="team")
		for s in (-1, 1):
			m.box((0.1, y1 - y0, 0.03), (s * 0.78, (y0 + y1) / 2, 0.0135), ("c8983c", "e8c068"), bevel=0)
	# The high seat, in front of cloths of state.
	back, _ = walls[2]
	for s in (-1, 1):
		for k in range(7):
			u = s * (1.0 + 0.2 * k)
			m.tube([(*back(u, 4.5, 0.14), 0.12), (*back(u + s * 0.02, 2.6, 0.17), 0.125), (*back(u, 0.2, 0.15), 0.12)], TEAM, sides=6, rings=6, dye="team")
		m.ball(0.1, back(s * 2.42, 4.52, 0.2), BRASS, fine=1)
	m.beam(back(-2.4, 4.52, 0.2), back(2.4, 4.52, 0.2), 0.09, BRASS)
	for i in range(5):
		u = -0.84 + 0.42 * i
		m.beam(back(u, 0.5, 0.08), back(u, 4.4, 0.08), village.flat(back, 0.41, 0.05), ("9a7434", "c89a50") if i % 2 else ("7c5a2c", "b0843e"), bevel=0)
	m.lathe([(0.52, 0), (0.48, 0.06)], BRASS, sides=18, at=back(0, 3.62, 0.1), turn=(90, 0, 0))
	m.lathe([(0.4, 0), (0.37, 0.05)], TEAM, sides=18, at=back(0, 3.62, 0.15), turn=(90, 0, 0), dye="team")
	for i in range(5):
		a = TAU * i / 5 + TAU / 4
		m.ball((0.07, 0.03, 0.16), back(math.cos(a) * 0.17, 3.62 + math.sin(a) * 0.17, 0.21), BRASS, fine=1, turn=(0, 90 - math.degrees(a), 0))
	y = 9.2
	m.box((1.5, 1.3, 0.14), (0, y, 0.06), PALE, bevel=0.12, dye="stone")
	m.box((0.96, 0.86, 0.34), (0, y + 0.1, 0.3), WOOD, bevel=0.1)
	m.ball((0.44, 0.4, 0.1), (0, y + 0.06, 0.5), TEAM, fine=2, dye="team")
	for i in range(5):
		x = -0.4 + 0.2 * i
		top = 2.15 - 0.34 * (abs(i - 2) / 2) ** 2
		m.beam((x, y + 0.5, 0.15), (x, y + 0.58, top), (0.19, 0.1), PLANK)
	m.ball((0.3, 0.06, 0.5), (0, y + 0.47, 1.15), TEAM, fine=2, dye="team")
	for s in (-1, 1):
		m.beam((s * 0.52, y + 0.55, 0.1), (s * 0.55, y + 0.6, 2.02), 0.14, WOOD)
		m.lathe([(0.04, 0), (0.1, 0.07), (0.04, 0.14), (0, 0.32)], GOLD, sides=8, at=(s * 0.55, y + 0.6, 2.0))
		m.beam((s * 0.54, y - 0.32, 0.1), (s * 0.54, y - 0.32, 0.78), 0.12, WOOD)
		m.beam((s * 0.54, y - 0.42, 0.8), (s * 0.54, y + 0.56, 0.84), 0.13, PLANK)
		m.ball((0.1, 0.12, 0.1), (s * 0.54, y - 0.42, 0.84), GOLD, fine=1)
	m.ball((0.13, 0.05, 0.13), (0, y + 0.55, 2.28), GOLD, fine=1)
	# A long fire in the middle.
	for s in (-1, 1):
		for i in range(7):
			castle.block(m, (0.3, 0.52, 0.34 + 0.04 * (i % 2)), (s * 0.72, 1.3 - 1.62 + 0.54 * i, 0.15), PALE if i % 3 == 0 else STONE)
		for i in range(3):
			castle.block(m, (0.5, 0.3, 0.36), (-0.5 + 0.5 * i, 1.3 + s * 1.74, 0.15), STONE)
	m.box((1.3, 3.3, 0.12), (0, 1.3, 0.05), things.COAL, bevel=0)
	for i in range(34):
		a = i * 2.4
		q = math.sqrt(i / 34.0)
		lit = i % 3 != 0
		m.ball(0.09, (math.cos(a) * q * 0.5, 1.3 + math.sin(a) * q * 1.5, 0.12), ("ff7a30" if i % 2 else "ffb03c") if lit else things.COAL, fine=1, rough=0.3, glow=lit)
	for i in range(8):
		y = 1.3 - 1.25 + 0.36 * i
		m.beam((-0.42 + 0.08 * (i % 3), y, 0.16 + 0.06 * (i % 2)), (0.42 - 0.07 * (i % 2), y + 0.22 * (-1) ** i, 0.22 + 0.05 * (i % 3)), 0.13, TIMBER)
		if i % 2:
			things.fire(m, (0.05 * (-1) ** i, y - 0.1, 0.2), 1.5 + 0.2 * (i % 3))
	for s in (-1, 1):
		long_table(m, s * 2.52, -5.04, 5.3)
		for k in (-1.6, 0.1, 1.7):
			m.lathe([(0.09, 0), (0.1, 0.02)], BRASS, sides=8, at=(s * 2.52, -5.04 + k, 0.65))
			candle(m, (s * 2.52, -5.04 + k, 0.67), 0.15)
		village.barrel(m, s * 5.95, -9.32, 0, 0.33, 0.8)
		village.barrel(m, s * 5.95, -8.52, 0, 0.33, 0.8)
		village.barrel(m, s * 5.97, -8.9, 0.78, 0.26, 0.6)
		village.crate(m, s * 6.02, 7.68, 0, 0.58, 4)
		village.sack(m, s * 6.0, 8.25, 0, 0.26)
	great_door(m, walls[3][0], 2.5, 3.0)


def feast(m):
	"""What is on the tables."""
	for s in (-1, 1):
		x = s * 2.52
		m.box((0.46, 5.24, 0.012), (x, -5.04, 0.658), ("9a9a9a", "b0b0b0"), bevel=0, dye="team")
		for e in (-1, 1):
			m.box((0.46, 0.02, 0.26), (x, -5.04 + e * 2.65, 0.54), ("9a9a9a", "b0b0b0"), bevel=0, dye="team")
		for i in range(7):
			y = -7.35 + 0.765 * i
			for a in (-0.33, 0.33):
				m.lathe([(0.08, 0), (0.13, 0.02), (0.125, 0.03)], PLANK if i % 2 else STEEL, sides=10, at=(x + a, y, 0.65))
				m.ball((0.06, 0.05, 0.035), (x + a, y, 0.69), BREAD if (i + s) % 2 else ("8a3c30", "c8705a"), fine=1)
				if (i + (a > 0)) % 2:
					things.mug(m, (x + a * 0.8, y + 0.24, 0.65), PLANK if i % 3 else STEEL)
				else:
					m.lathe([(0.04, 0), (0.015, 0.03), (0.015, 0.08), (0.05, 0.12), (0.055, 0.18)], BRASS, sides=8, at=(x + a * 0.8, y + 0.24, 0.65))
			what = (i + (s > 0)) % 4
			if what == 0: # A roast, with apples around it.
				m.lathe([(0.2, 0), (0.27, 0.025)], STEEL, sides=12, at=(x, y, 0.66), stretch=(0.8, 1.15))
				m.ball((0.13, 0.19, 0.11), (x, y, 0.77), ("8a4a24", "d08a48"), fine=2, rough=0.1)
				for k in (-1, 1):
					m.ball((0.05, 0.09, 0.05), (x + k * 0.1, y - 0.1, 0.74), ("8a4a24", "d08a48"), fine=1)
					m.beam((x + k * 0.1, y - 0.16, 0.74), (x + k * 0.11, y - 0.25, 0.77), 0.025, LINEN)
				for k in range(6):
					b = TAU * k / 6
					m.ball(0.035, (x + math.cos(b) * 0.17, y + math.sin(b) * 0.25, 0.71), ("b02c34", "ec6450"), fine=1)
			elif what == 1:
				m.lathe([(0.1, 0), (0.17, 0.07), (0.16, 0.075)], ("8e6234", "d8a864"), sides=11, at=(x, y, 0.66))
				for k in range(5):
					b = k * 2.4
					m.ball((0.08, 0.055, 0.05), (x + math.cos(b) * 0.07, y + math.sin(b) * 0.07, 0.75 + 0.015 * k), BREAD, fine=1, turn=(0, 0, k * 50))
			elif what == 2:
				m.lathe([(0.08, 0), (0.03, 0.04), (0.03, 0.08), (0.17, 0.14), (0.165, 0.15)], BRASS, sides=11, at=(x, y, 0.66))
				for k in range(8):
					b = k * 2.4
					m.ball(0.05, (x + math.cos(b) * 0.09 * (k > 1), y + math.sin(b) * 0.09 * (k > 1), 0.85 if k > 1 else 0.9), (("b02c34", "ec6450"), ("6a3a78", "a46cb4"), ("7ca03c", "c8d86c"))[k % 3], fine=1)
			else:
				m.lathe([(0.15, 0), (0.15, 0.1), (0.14, 0.11)], ("b0743a", "e8b468"), sides=12, at=(x, y, 0.67))
				m.lathe([(0.13, 0.1), (0.05, 0.14)], ("c88a44", "f0c878"), sides=12, at=(x, y, 0.67))
				things.bottle(m, (x - 0.04, y + 0.3, 0.65), GLASS, 0.3)


# Taverns ----------------------------------------------------------------------------------------------------------------

def inn(m):
	wide, deep, high = 11.52, 10.08, 2.68
	boards(m, wide, deep)
	backing(m, wide, deep, high)
	walls = sides(wide, deep)
	ways = [((-1, 0), (wide / 2, 0)), ((1, 0), (-wide / 2, 0)), ((0, -1), (0, deep / 2)), ((0, 1), (0, -deep / 2))]
	for i, (put, half) in enumerate(walls):
		village.frame(m, *ways[i], half, 0.85, high, 5 if i > 1 else 4, holes=(0, 1, 2, 3, 4) if i != 2 else (), plaster=CREAM, post=0.18, gaps=((0, 0.7),) if i == 3 else ())
		n = round(half * 2 / 0.42)
		for k in range(n): # Panels below.
			u = -half + 2 * half * (k + 0.5) / n
			if i == 3 and abs(u) < 0.85:
				continue
			m.beam(put(u, 0.02, 0.04), put(u, 0.84, 0.04), village.flat(put, 2 * half / n - 0.02, 0.07), PLANK, bevel=0.12)
		for a, b in (((-half, -0.72), (0.72, half)) if i == 3 else ((-half, half),)):
			m.beam(put(a, 0.88, 0.09), put(b, 0.88, 0.09), 0.13, WOOD)
			m.beam(put(a, 0.07, 0.07), put(b, 0.07, 0.07), 0.14, WOOD)
	for s in (-1, 1):
		village.pane(m, walls[3][0], s * 2.35, 1.15, 0.95, 0.9, None, box=False)
	# Beams, and the boards of the floor above.
	n = 16
	for i in range(n):
		x = -wide / 2 + wide * (i + 0.5) / n
		m.box((wide / n - 0.015, deep + 0.4, 0.08), (x, 0, high + 0.06), ("5a3c2e", "80583e") if i % 2 else ("50342a", "745038"), bevel=0)
	for y in (-3.9, -1.3, 1.22, 3.7):
		m.beam((-wide / 2, y, high - 0.1), (wide / 2, y, high - 0.1), (0.24, 0.24), WOOD)
	m.beam((0.05, -deep / 2, high - 0.04), (0.05, deep / 2, high - 0.04), (0.2, 0.16), WOOD)
	for x in (-1.87, 2.0):
		m.box((0.34, 0.34, 0.14), (x, 1.22, 0.06), STONE, bevel=0.15, dye="stone")
		m.beam((x, 1.22, 0.1), (x, 1.22, high - 0.15), 0.22, WOOD)
		for s in (-1, 1):
			m.beam((x, 1.22, high - 0.75), (x + s * 0.5, 1.22, high - 0.2), 0.12, WOOD)
		castle.lantern(m, castle.face((x, 1.12), (0, -1)), 0, 1.5, 0.62)
	# The counter: barrels with boards on them, and what is behind it.
	x0, x1, y = -4.85, -0.05, 3.02
	things.planks(m, x0, x1, y - 0.36, y + 0.36, 0.842, 3, paint=("7c4e34", "b8845a"), thick=0.09)
	n = 11
	for i in range(n):
		x = x0 + 0.1 + (x1 - x0 - 0.2) * (i + 0.5) / n
		m.box(((x1 - x0 - 0.2) / n - 0.015, 0.07, 0.74), (x, y - 0.27, 0.38), PLANK, bevel=0.12)
	for h in (0.08, 0.7):
		m.beam((x0 + 0.05, y - 0.31, h), (x1 - 0.05, y - 0.31, h), 0.1, WOOD)
	for s in (x0 + 0.07, x1 - 0.07):
		m.box((0.1, 0.6, 0.76), (s, y, 0.38), WOOD, bevel=0.15)
	m.beam((x0, y - 0.42, 0.16), (x1, y - 0.42, 0.16), 0.045, BRASS)
	back = walls[2][0]
	for j in range(2):
		h = 1.16 + 0.55 * j
		m.beam((-4.75, 4.86, h), (-0.3, 4.86, h), (0.05, 0.3)[::-1], PLANK)
		for x in (-4.6, -3.2, -1.8, -0.45):
			m.beam((x, 4.98, h - 0.24), (x, 4.78, h - 0.02), 0.05, WOOD)
		x = -4.65
		while x < -0.4:
			k = m.dice.randrange(4)
			if k == 0:
				things.bottle(m, (x, 4.86, h + 0.025), GLASS if m.dice.random() < 0.5 else ("6a2c3a", "a85a5c"), m.dice.uniform(0.26, 0.34))
			elif k == 1:
				m.lathe([(0.05, 0), (0.085, 0.09), (0.05, 0.19), (0.065, 0.22)], CLAY, sides=8, at=(x + 0.02, 4.86, h + 0.025))
			elif k == 2:
				mug(m, (x, 4.84, h + 0.025), PLANK if m.dice.random() < 0.5 else STEEL)
			else:
				m.lathe([(0.1, -0.012), (0.12, 0.012)], ("d0d4c8", "f4f4e8"), sides=11, at=(x + 0.05, 4.93, h + 0.14), turn=(80, 0, 0))
				x += 0.1
			x += m.dice.uniform(0.15, 0.22)
	for i in range(4):
		village.barrel(m, -4.45 + 0.68 * i, 4.96, 0.1, 0.29, 0.62, lying=True)
		m.beam((-4.45 + 0.68 * i, 4.34, 0.3), (-4.45 + 0.68 * i, 4.24, 0.3), 0.04, BRASS)
	m.beam((-4.9, 4.55, 0.08), (-2.0, 4.55, 0.08), 0.1, WOOD)
	# A rug before the hearth.
	m.box((1.6, 2.2, 0.024), (3.55, 2.45, 0.012), ("909090", "a0a0a0"), bevel=0, dye="team")
	m.box((1.36, 1.96, 0.026), (3.55, 2.45, 0.0135), ("d8c090", "e8d4a4"), bevel=0)
	m.box((1.22, 1.82, 0.028), (3.55, 2.45, 0.0145), ("a8a8a8", "bcbcbc"), bevel=0, dye="team")
	for x, y, seed in ((-3.3, -1.15, 0), (3.17, -1.73, 1)):
		long_table(m, x, y, 2.44)
		for k in range(4):
			mug(m, (x + 0.27 * (-1) ** k, y - 0.85 + 0.52 * k, 0.65), PLANK if (k + seed) % 2 else STEEL)
		m.lathe([(0.09, 0), (0.1, 0.02)], BRASS, sides=8, at=(x, y + 0.1, 0.65))
		candle(m, (x, y + 0.1, 0.67), 0.15)
		m.box((0.34, 0.2, 0.022), (x - 0.05, y - 0.5, 0.66), WOOD, turn=(0, 0, 12), bevel=0.2)
		m.ball((0.11, 0.07, 0.055), (x - 0.08, y - 0.5, 0.71), BREAD, fine=1)
		m.ball((0.05, 0.05, 0.035), (x + 0.07, y - 0.47, 0.695), ("d8a03c", "f8d878"), fine=1)
		m.lathe([(0.07, 0), (0.12, 0.05)], CLAY, sides=10, at=(x + 0.05, y + 0.65, 0.65))
		m.lathe([(0.1, 0.035), (0.09, 0.045)], ("7a4a24", "c88a44"), sides=10, at=(x + 0.05, y + 0.65, 0.65))
	# A small round one in the darkest corner, with one candle.
	m.lathe([(0.52, 0.57), (0.54, 0.61), (0.52, 0.64)], PLANK, sides=12, at=(-4.54, -3.8, 0))
	m.lathe([(0.2, 0), (0.08, 0.1), (0.07, 0.4), (0.16, 0.57)], WOOD, sides=8, at=(-4.54, -3.8, 0))
	mug(m, (-4.35, -3.7, 0.64), STEEL)
	candle(m, (-4.6, -3.95, 0.64), 0.07)
	for k in range(3):
		m.box((0.1, 0.14, 0.006), (-4.66 + 0.06 * k, -3.66, 0.645 + 0.003 * k), ("e8dcb8", "fff4d8"), turn=(0, 0, 20 * k - 20), bevel=0)
	# A stair up to the beds, with a rail.
	for i in range(7):
		y = -4.78 + 0.38 * i
		h = 0.2 + 0.2 * i * 1.3
		m.box((1.1, 0.4, 0.08), (5.12, y, h), PLANK, bevel=0.15)
		m.box((1.02, 0.34, h), (5.12, y + 0.02, h / 2 - 0.03), ("50342a", "745038"), bevel=0)
		if i % 2 == 0:
			m.beam((4.6, y, h), (4.6, y, h + 0.78), 0.06, WOOD)
	m.beam((4.6, -4.85, 0.95), (4.6, -2.45, 2.55), 0.08, PLANK)
	village.door(m, walls[3][0], 0, 0.0, 1.15, 1.95, ("7c4630", "b87850"), STONE, steps=0)


# Libraries --------------------------------------------------------------------------------------------------------------

def bookcase(m, put, u0, u1, low, rows, step=0.44, deep=0.34):
	"""Full of books, from u0 to u1 along a wall."""
	top = low + rows * step
	m.beam(put(u0, (low + top) / 2, 0.03), put(u1, (low + top) / 2, 0.03), (0.04, top - low), TIMBER, bevel=0)
	for j in range(rows + 1):
		m.beam(put(u0, low + j * step, deep / 2), put(u1, low + j * step, deep / 2), (deep, 0.055), PLANK, bevel=0.15)
	n = max(1, round((u1 - u0) / 1.3))
	for i in range(n + 1):
		u = u0 + (u1 - u0) * i / n
		m.beam(put(u, low - 0.02, deep / 2), put(u, top + 0.06, deep / 2), village.flat(put, 0.08, deep + 0.04), WOOD, bevel=0.1)
	for j in range(rows):
		for i in range(n):
			u, end = u0 + (u1 - u0) * i / n + 0.06, u0 + (u1 - u0) * (i + 1) / n - 0.06
			while u < end - 0.05:
				if m.dice.random() < 0.05:
					u += m.dice.uniform(0.08, 0.2)
					continue
				w = min(m.dice.uniform(0.045, 0.1), end - u)
				h = step * m.dice.uniform(0.58, 0.84)
				d = deep * m.dice.uniform(0.62, 0.8)
				m.beam(put(u + w / 2, low + j * step + 0.028, d / 2 + 0.05), put(u + w / 2, low + j * step + 0.028 + h, d / 2 + 0.05), village.flat(put, w - 0.006, d), things._cover(m), bevel=0, wobble=0)
				if w > 0.07 and m.dice.random() < 0.6:
					a = low + j * step + 0.028 + h * 0.74
					m.beam(put(u + w / 2, a, d / 2 + 0.053), put(u + w / 2, a + 0.02, d / 2 + 0.053), village.flat(put, w - 0.004, d), BRASS, bevel=0, wobble=0)
				u += w


def library(m):
	wide, deep, high = 11.52, 14.4, 4.6
	floor(m, wide, deep, 0.9, ("6c6478", "a09aa8"))
	backing(m, wide, deep, high)
	walls = sides(wide, deep)
	ways = [((-1, 0), (wide / 2, 0)), ((1, 0), (-wide / 2, 0)), ((0, -1), (0, deep / 2)), ((0, 1), (0, -deep / 2))]
	for i, (put, half) in enumerate(walls):
		skip = (lambda u, h: abs(u) < 1.1 and h < 2.7) if i == 3 else (lambda u, h: math.hypot(u, h - 2.75) < 1.25) if i == 2 else None
		castle.stones(m, put, (-half, half), (0, high), PALE if i == 2 else STONE, tall=0.46, long=0.9, deep=0.05, skip=skip)
		m.beam(put(-half, high - 0.1, 0.12), put(half, high - 0.1, 0.12), 0.28, WOOD)
	for s in (0, 1): # Books up to the ceiling along both sides, with a window between every two cases.
		put, half = walls[s]
		for a, b in ((-6.6, -2.95), (-1.85, 1.85), (2.95, 6.6)):
			bookcase(m, put, a, b, 0.14, 8)
			m.beam(put(a - 0.06, 0.07, 0.2), put(b + 0.06, 0.07, 0.2), 0.16, WOOD)
			m.beam(put(a - 0.1, 3.75, 0.2), put(b + 0.1, 3.75, 0.2), 0.16, WOOD)
			for u in (a, b):
				m.ball(0.1, put(u, 3.9, 0.2), BRASS, fine=1)
		for u in (-2.4, 2.4):
			castle.window(m, put, u, 1.0, 0.72, 2.3)
		# A ladder that leans on them.
		u = -0.8 if s else 0.9
		for k in (-0.2, 0.2):
			m.beam(put(u + k, 0, 0.95), put(u + k, 3.3, 0.42), 0.06, PLANK)
		for j in range(9):
			t = (j + 0.7) / 9.5
			m.beam(put(u - 0.2, 3.3 * t, 0.95 - 0.53 * t), put(u + 0.2, 3.3 * t, 0.95 - 0.53 * t), 0.045, WOOD)
	# A round window of coloured glass behind the lectern.
	back = walls[2][0]
	panes = ("ffc85a", "ff8a4a", "ffd98a", "ff6a5a")
	for i in range(12):
		a = TAU * i / 12
		c, s = math.cos(a + TAU / 24), math.sin(a + TAU / 24)
		m.ball((0.24, 0.02, 0.36), back(c * 0.68, 2.75 + s * 0.68, 0.0), panes[i % 2], fine=1, glow=True, turn=(0, 90 - math.degrees(a + TAU / 24), 0))
		m.beam(back(math.cos(a) * 0.24, 2.75 + math.sin(a) * 0.24, 0.04), back(math.cos(a) * 1.05, 2.75 + math.sin(a) * 1.05, 0.04), 0.06, PALE, dye="stone")
		m.beam(back(math.cos(a) * 1.18, 2.75 + math.sin(a) * 1.18, 0.05), back(math.cos(a + TAU / 12) * 1.18, 2.75 + math.sin(a + TAU / 12) * 1.18, 0.05), (0.26, 0.26), PALE if i % 2 else STONE, dye="stone")
	m.lathe([(1.15, -0.06), (1.15, -0.04)], "4a2c1c", sides=18, at=back(0, 2.75, 0), turn=(90, 0, 0))
	m.ball((0.2, 0.03, 0.2), back(0, 2.75, 0.02), panes[3], fine=2, glow=True)
	for s in (-1, 1):
		bookcase(m, back, min(s * 1.75, s * 5.5), max(s * 1.75, s * 5.5), 0.14, 6)
		m.beam(back(s * 1.65, 2.85, 0.2), back(s * 5.6, 2.85, 0.2), 0.16, WOOD)
	# Beams like ribs under the ceiling.
	n = 13
	for i in range(n):
		y = -deep / 2 + deep * (i + 0.5) / n
		m.box((wide + 0.4, deep / n - 0.015, 0.08), (0, y, high + 0.3), ("3c3a5a", "54527a") if i % 2 else ("363452", "4c4a70"), bevel=0)
	for y in (-4.8, -1.6, 1.6, 4.8):
		m.beam((-wide / 2, y, high + 0.1), (wide / 2, y, high + 0.1), (0.26, 0.26), WOOD)
		for s in (-1, 1):
			m.tube([(s * wide / 2, y, high - 1.3, 0.11), (s * (wide / 2 - 0.5), y, high - 0.35, 0.11), (s * (wide / 2 - 1.7), y, high + 0.05, 0.1)], WOOD, sides=6, rings=7)
	for i in range(26): # Stars of gold on it.
		x, y = m.dice.uniform(-5.2, 5.2), m.dice.uniform(-6.8, 6.8)
		m.ball((0.05, 0.05, 0.015), (x, y, high + 0.25), "ffd98a", fine=1)
	# A carpet, and two tables to read at.
	m.box((1.7, 11.6, 0.024), (0, -1.0, 0.012), ("8c8c8c", "9c9c9c"), bevel=0, dye="team")
	for s in (-1, 1):
		m.box((0.09, 11.6, 0.03), (s * 0.7, -1.0, 0.013), ("c8983c", "e8c068"), bevel=0)
	for s in (-1, 1):
		x = s * 2.55
		for y in (-3.3, 1.1):
			things.planks(m, x - 0.55, x + 0.55, y - 1.1, y + 1.1, 0.72, 4, along="y", thick=0.07)
			for e in (-1, 1):
				m.box((0.8, 0.09, 0.64), (x, y + e * 0.85, 0.33), WOOD, bevel=0.15)
			m.beam((x, y - 0.85, 0.25), (x, y + 0.85, 0.25), 0.08, WOOD)
			for k, (dx, dy) in enumerate(((0.0, -0.75), (-0.18, 0.0), (0.2, 0.62))):
				if (k + (y > 0)) % 2 == 0: # One lies open.
					for f in (-1, 1):
						m.box((0.17, 0.24, 0.03), (x + dx + f * 0.085, y + dy, 0.745), ("e8dcb8", "fff4d8"), turn=(0, f * -9, 0), bevel=0.1)
					m.box((0.37, 0.26, 0.012), (x + dx, y + dy, 0.728), things._cover(m), bevel=0)
				else:
					for j in range(3):
						m.box((0.24, 0.17, 0.05), (x + dx, y + dy, 0.748 + 0.052 * j), things._cover(m), turn=(0, 0, m.dice.uniform(-20, 20)), bevel=0.12)
			m.lathe([(0.1, 0), (0.11, 0.02), (0.03, 0.04)], BRASS, sides=9, at=(x + 0.3, y - 0.2, 0.72))
			candle(m, (x + 0.3, y - 0.2, 0.75), 0.15)
			m.lathe([(0.03, 0), (0.04, 0.03), (0.02, 0.06)], ("2c3a5e", "52709a"), sides=7, at=(x - 0.34, y + 0.32, 0.72))
			m.beam((x - 0.34, y + 0.32, 0.77), (x - 0.27, y + 0.37, 0.98), 0.018, LINEN, bevel=0)
			for e in (-0.55, 0.55):
				for f in (-1, 1):
					things._stool(m, x + f * 0.82, y + e, 0.17)
	# The lectern, with the oldest book of all on it, chained.
	y = 5.35
	m.lathe([(0.9, 0), (0.88, 0.12)], PALE, sides=8, at=(0, y, 0), dye="stone")
	m.lathe([(0.3, 0.1), (0.24, 0.22), (0.1, 0.35), (0.09, 0.8), (0.16, 0.98)], WOOD, sides=8, at=(0, y, 0))
	m.box((0.78, 0.56, 0.06), (0, y, 1.1), PLANK, turn=(24, 0, 0), bevel=0.2)
	m.box((0.72, 0.46, 0.04), (0, y - 0.02, 1.16), ("54346e", "7c5494"), turn=(24, 0, 0), bevel=0.15)
	for f in (-1, 1):
		m.box((0.34, 0.42, 0.045), (f * 0.17, y - 0.03, 1.19), ("e8dcb8", "fff4d8"), turn=(24, f * -7, 0), bevel=0.12)
		m.box((0.2, 0.28, 0.004), (f * 0.18, y - 0.05, 1.222), ("8a7a5a", "a89468"), turn=(24, f * -7, 0), bevel=0)
		things_at = (f * 0.95, y + 0.25)
		m.lathe([(0.2, 0), (0.15, 0.05), (0.04, 0.1), (0.03, 0.6), (0.06, 0.66), (0.03, 0.72), (0.03, 1.3), (0.1, 1.36), (0.11, 1.38)], BRASS, sides=8, at=(*things_at, 0))
		candle(m, (*things_at, 1.38), 0.24, 0.045)
	# A globe, and scrolls in a tub.
	gx, gy = -4.4, -6.2
	for i in range(3):
		a = TAU * i / 3
		m.beam((gx + math.cos(a) * 0.3, gy + math.sin(a) * 0.3, 0), (gx + math.cos(a) * 0.12, gy + math.sin(a) * 0.12, 0.5), 0.05, WOOD)
	m.ball(0.36, (gx, gy, 0.92), ("2c6a84", "62aac0"), fine=3)
	for i in range(6):
		a = i * 2.4
		z = -0.2 + 0.08 * i
		q = math.sqrt(0.36 ** 2 - z ** 2)
		m.ball((0.13, 0.13, 0.11), (gx + math.cos(a) * (q - 0.07), gy + math.sin(a) * (q - 0.07), 0.92 + z), ("6a9450", "b0cc7c"), fine=2, rough=0.5)
	m.lathe([(0.4, -0.02), (0.44, 0), (0.4, 0.02)], BRASS, sides=18, at=(gx, gy, 0.92), turn=(20, 0, 0), close=(False, False))
	tx, ty = 4.45, -6.25
	m.lathe([(0.2, 0), (0.26, 0.45), (0.23, 0.44)], ("8e6234", "d8a864"), sides=12, at=(tx, ty, 0))
	for i in range(9):
		a, q = i * 2.4, 0.13 * math.sqrt(i / 8)
		m.beam((tx + math.cos(a) * q, ty + math.sin(a) * q, 0.3), (tx + math.cos(a) * q * 2, ty + math.sin(a) * q * 2, 0.72 + 0.05 * (i % 3)), 0.07, ("dcc492", "f8e8bc"))
	great_door(m, walls[3][0], 1.7, 2.4, ("3c4a6e", "6a80a4"))


def proving_hall(m):
	"""A ring of sand under a high roof, a rail around it with fires at the corners, and benches in steps on three sides. In front of the gap in
	the rail is where one arms oneself."""
	wide, deep, high = 17.28, 20.16, 5.2
	cy, r = 2.0, 5.75 # The middle of the ring, and half of how wide it is.
	boards(m, wide, deep, 0.32, ("5e4234", "93684a"))
	backing(m, wide, deep, high + 1.4)
	walls = sides(wide, deep)
	for i, (put, half) in enumerate(walls):
		skip = (lambda u, h: abs(u) < 1.3 and h < 3.0) if i == 3 else None
		castle.stones(m, put, (-half, half), (0, 3.0), STONE, tall=0.5, long=0.95, deep=0.05, skip=skip)
		n = round(half * 2 / 0.5)
		for k in range(n): # Boards above.
			u = -half + 2 * half * (k + 0.5) / n
			m.beam(put(u, 3.0, 0.05), put(u, high + 1.4, 0.05), village.flat(put, 2 * half / n - 0.02, 0.08), PLANK, bevel=0.1)
		m.beam(put(-half, 3.04, 0.14), put(half, 3.04, 0.14), 0.26, WOOD)
		for u in ((-5.4, 0, 5.4) if i != 3 else (-5.0, 5.0)):
			castle.banner(m, put, u, 5.3, 1.1, 2.1, 0.22)
		for u in ((-2.7, 2.7) if i < 3 else ()):
			castle.window(m, put, u, 3.5, 0.9, 1.5)
	# Sand, well trodden.
	n = 16
	w = 2 * r / n
	high_at = [[(0.0 if 0 in (i, j) or n in (i, j) else m.dice.uniform(0.0, 0.035)) for j in range(n + 1)] for i in range(n + 1)]
	shade = [[m.dice.uniform(0.0, 1.0) for j in range(n + 1)] for i in range(n + 1)]
	sand = bmesh.new()
	points = [[sand.verts.new((-r + w * i, cy - r + w * j, 0.022 + high_at[i][j])) for j in range(n + 1)] for i in range(n + 1)]
	for i in range(n):
		for j in range(n):
			sand.faces.new((points[i][j], points[i + 1][j], points[i + 1][j + 1], points[i][j + 1]))

	def sandy(at, normal):
		i, j = min(n, max(0, round((at.x + r) / w))), min(n, max(0, round((at.y - cy + r) / w)))
		return mix(rgb("d0a868"), rgb("ecd098"), shade[i][j])
	m.add(sand, sandy)
	for i in range(28): # A circle of pale stones around it.
		a = TAU * i / 28
		m.ball((0.15, 0.1, 0.05), (math.cos(a) * 4.9, cy + math.sin(a) * 4.9, 0.05), PALE, fine=1, turn=(0, 0, math.degrees(a) + 90), dye="stone")
	# The rail.
	corners = [(-r, cy - r), (-r, cy + r), (r, cy + r), (r, cy - r)]
	runs = [(corners[0], corners[1]), (corners[1], corners[2]), (corners[2], corners[3]), ((r, cy - r), (1.25, cy - r)), ((-1.25, cy - r), (-r, cy - r))]
	for (ax, ay), (bx, by) in runs:
		n = max(2, round(math.hypot(bx - ax, by - ay) / 1.9))
		for i in range(n + 1):
			t = i / n
			x, y = ax + (bx - ax) * t, ay + (by - ay) * t
			m.box((0.16, 0.16, 1.05), (x, y, 0.52), WOOD, bevel=0.15)
			m.ball(0.1, (x, y, 1.1), BRASS, fine=1)
		for h in (0.35, 0.68, 0.98):
			m.beam((ax, ay, h), (bx, by, h), (0.07, 0.1) if h < 0.9 else 0.11, PLANK)
	# Benches in steps.
	for s in (-1, 1):
		for j in range(3):
			x = s * (r + 0.65 + 0.85 * j)
			top = 0.42 + 0.5 * j
			things.planks(m, x - 0.4, x + 0.4, cy - r, cy + r, top, 3, along="y", thick=0.08)
			m.box((0.06, 2 * r, top), (x - s * 0.4, cy, top / 2), ("4a3430", "7a5844"), bevel=0)
	for j in range(2):
		y = cy + r + 0.6 + 0.85 * j
		top = 0.42 + 0.5 * j
		things.planks(m, -wide / 2, wide / 2, y - 0.4, y + 0.4, top, 3, thick=0.08)
		m.box((wide, 0.06, top), (0, y - 0.4, top / 2), ("4a3430", "7a5844"), bevel=0)
	# The roof on its trusses.
	for y in (-8.2, -4.1, 0.0, 4.1, 8.2):
		m.beam((-wide / 2, y, high), (wide / 2, y, high), 0.32, WOOD)
		for s in (-1, 1):
			m.beam((s * wide / 2, y, high + 0.1), (0, y, high + 2.3), 0.26, WOOD)
			m.beam((s * (wide / 2 - 0.1), y, high - 1.5), (s * (wide / 2 - 1.5), y, high - 0.1), 0.2, WOOD)
			m.beam((s * 3.4, y, high + 0.1), (s * 3.4, y, high + 1.35), 0.16, WOOD)
		m.beam((0, y, high), (0, y, high + 2.3), 0.2, WOOD)
	n = 20
	for s in (-1, 1):
		for i in range(n):
			y = -deep / 2 + deep * (i + 0.5) / n
			m.beam((s * (wide / 2 + 0.2), y, high + 0.15), (0, y, high + 2.5), (deep / n - 0.02, 0.07) if False else (0.07, deep / n - 0.02), ("4a322a", "6c4a38") if i % 2 else ("422c26", "624434"), bevel=0)
	# A bench to get ready on, and straw.
	for s in (-1, 1):
		things.planks(m, s * 7.6 - 0.22, s * 7.6 + 0.22, -7.6, -5.0, 0.46, 2, along="y")
		for y in (-7.3, -5.3):
			m.box((0.36, 0.1, 0.42), (s * 7.6, y, 0.21), WOOD, bevel=0.15)
	great_door(m, walls[3][0], 2.1, 2.8, ("5a3326", "8e5a3e"))


MODELS = {each.__name__: each for each in (great_hall, feast, inn, library, proving_hall)}

if __name__ == "__main__":
	args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [os.getcwd()]
	FOLDER = os.path.join(args[0], OUT)
	os.makedirs(FOLDER, exist_ok=True)
	bpy.ops.wm.read_factory_settings(use_empty=True)
	for name in args[1:] or MODELS:
		made = Model(name, 1400 + list(MODELS).index(name))
		MODELS[name](made)
		made.finish(FOLDER, reach=0.7, angle=36)
