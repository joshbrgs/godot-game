# Furniture, tools and everything else that stands about in rooms, in yards and along walls. Run like storybook.py:
#   blender -b --python art/blender/storybook_things.py -- <folder of the project> [names...]
# It writes art/models/storybook/props/, which tools/bake_storybook.gd turns into meshes.
#
# Front towards -y. What hangs on a wall, or stands against one, has its back at y = 0.
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
	sys.path.insert(0, HERE)

import bpy  # Before bmesh, which comes with it.

import storybook_castle as castle
import storybook_village as village
from storybook_castle import FLAME, GOLD, IRON, PALE, PLANK, STONE, WOOD
from storybook_kit import TAU, Model
from storybook_village import TIMBER, barrel

OUT = "art/models/storybook/props"
WAX = ("d8c8a8", "fff4d8")
STEEL = ("7f8ba0", "d6deea")
BRASS = ("8a6a34", "e0b45c")
LEATHER = ("5e3626", "a0664a")
STRAW = ("b48838", "f0cc6c")
COAL = ("241c26", "4a3a44")
LINEN = ("cfc2a4", "f8f0da")
BREAD = ("a8683a", "e0a860")
TEAM = ("b8b8b8", "f4f4f4")
CLAY = ("8a4a38", "c87a58")
GLASS = ("2e5a48", "6aa884")
wall = castle.face((0, 0), (0, -1))


def ring(m, r, z, thick, paint, sides=10, x=0.0, y=0.0):
	m.lathe([(r, -thick), (r * 1.06, 0), (r, thick)], paint, sides=sides, at=(x, y, z))


def candle(m, at, high=0.14, r=0.032):
	m.lathe([(r * 1.1, 0), (r, high)], WAX, sides=6, at=at)
	m.ball((r * 0.6, r * 0.6, r * 1.5), (at[0], at[1], at[2] + high + r * 1.3), FLAME, fine=1, glow=True)


def mug(m, at, paint=PLANK):
	m.lathe([(0.055, 0), (0.06, 0.07), (0.055, 0.13)], paint, sides=8, at=at)
	m.lathe([(0.05, 0.125), (0.035, 0.155)], "fff6e0", sides=7, at=at)
	m.tube([(at[0] + 0.05, at[1], at[2] + 0.03, 0.012), (at[0] + 0.1, at[1], at[2] + 0.065, 0.012), (at[0] + 0.05, at[1], at[2] + 0.11, 0.012)], paint, sides=4, rings=4)


def bottle(m, at, paint=GLASS, high=0.3):
	m.lathe([(0.05, 0), (0.06, high * 0.15), (0.055, high * 0.5), (0.02, high * 0.7), (0.022, high)], paint, sides=8, at=at)
	m.lathe([(0.018, 0), (0.016, 0.035)], BREAD, sides=5, at=(at[0], at[1], at[2] + high))


def fire(m, at, size=1.0):
	x, y, z = at
	for i in range(5):
		a = TAU * i / 5
		q = 0.0 if i == 0 else 0.12 * size
		h = size * (0.34 if i == 0 else 0.16 + 0.05 * (i % 3))
		m.lathe([(0.02, 0), (0.1 * size, h * 0.25), (0.06 * size, h * 0.65), (0.0, h)], FLAME if i else "ffd27a", sides=6, at=(x + math.cos(a) * q, y + math.sin(a) * q * 0.7, z), glow=True)


def sword(m, tip, grip, paint=STEEL, hilt=BRASS):
	"""From its point to its pommel."""
	at = lambda t: tuple(a + (b - a) * t for a, b in zip(tip, grip))
	m.beam(at(0.05), at(0.74), (0.055, 0.02), paint, bevel=0.3, wobble=0)
	m.beam(at(0.0), at(0.06), (0.03, 0.016), paint, bevel=0.3, wobble=0)
	m.beam(at(0.78), at(0.94), 0.032, LEATHER)
	m.ball(0.036, at(0.98), hilt, fine=1)
	way = [b - a for a, b in zip(tip, grip)]
	long = math.sqrt(sum(w * w for w in way))
	side = (way[2] / long, 0, -way[0] / long) if abs(way[1]) < long * 0.9 else (1, 0, 0)
	c = at(0.765)
	m.beam(tuple(c[i] - side[i] * 0.11 for i in range(3)), tuple(c[i] + side[i] * 0.11 for i in range(3)), 0.034, hilt)


def legs(m, wide, deep, high, thick=0.08, paint=WOOD, splay=0.05):
	for x in (-1, 1):
		for y in (-1, 1):
			m.beam((x * (wide + splay), y * (deep + splay), 0), (x * wide, y * deep, high), thick, paint)


def planks(m, x0, x1, y0, y1, z, count, paint=PLANK, thick=0.06, gap=0.012, along="x"):
	"""A top of boards that run along x, or y."""
	for i in range(count):
		if along == "x":
			w = (y1 - y0) / count
			m.box((x1 - x0 + m.dice.uniform(-0.03, 0.02), w - gap, thick), ((x0 + x1) / 2, y0 + w * (i + 0.5), z - thick / 2 + m.dice.uniform(-0.006, 0.006)), paint, bevel=0.2)
		else:
			w = (x1 - x0) / count
			m.box((w - gap, y1 - y0 + m.dice.uniform(-0.03, 0.02), thick), (x0 + w * (i + 0.5), (y0 + y1) / 2, z - thick / 2 + m.dice.uniform(-0.006, 0.006)), paint, bevel=0.2)


def shield(m, at, r=0.34, out=-1):
	"""Round, looking along -y."""
	x, y, z = at
	m.lathe([(r, 0), (r * 0.98, 0.03), (r * 0.5, 0.075), (0.02, 0.09)], TEAM, sides=14, at=at, turn=(90, 0, 0), dye="team")
	m.lathe([(r * 1.04, -0.012), (r * 1.06, 0.02), (r * 0.94, 0.045)], BRASS, sides=14, at=at, turn=(90, 0, 0), close=(True, False))
	m.ball((r * 0.24, 0.06, r * 0.24), (x, y - 0.09, z), STEEL, fine=1)


# Rooms ------------------------------------------------------------------------------------------------------------------

def antlers(m):
	m.ball((0.2, 0.05, 0.27), wall(0, 2.5, 0.03), PLANK, fine=2)
	m.ball((0.1, 0.13, 0.11), wall(0, 2.52, 0.12), ("7a4c36", "b07c58"), fine=2)
	m.ball((0.07, 0.1, 0.06), wall(0, 2.45, 0.2), ("7a4c36", "c89a78"), fine=1)
	for s in (-1, 1):
		m.ball((0.07, 0.02, 0.035), wall(s * 0.14, 2.55, 0.1), ("7a4c36", "b07c58"), fine=1, turn=(0, -s * 20, 0))
		m.tube([(*wall(s * 0.05, 2.6, 0.1), 0.028), (*wall(s * 0.3, 2.7, 0.12), 0.026), (*wall(s * 0.5, 2.85, 0.14), 0.02), (*wall(s * 0.48, 3.05, 0.16), 0.006)], ("c8b48c", "f4e8cc"), sides=5, rings=8)
		for u, h, du, dh in ((0.24, 2.68, 0.0, 0.25), (0.38, 2.75, -0.02, 0.25), (0.15, 2.64, -0.02, 0.16)):
			m.tube([(*wall(s * u, h, 0.12), 0.022), (*wall(s * (u + du), h + dh, 0.17), 0.005)], ("c8b48c", "f4e8cc"), sides=5, rings=3)


def armour_stand(m):
	m.lathe([(0.27, 0), (0.25, 0.07)], WOOD, sides=9)
	m.beam((0, 0, 0.05), (0, 0, 1.2), 0.08, TIMBER)
	m.beam((-0.34, 0, 1.08), (0.34, 0, 1.08), 0.07, TIMBER)
	m.lathe([(0.2, 0.5), (0.24, 0.62), (0.2, 0.78), (0.25, 1.0), (0.17, 1.14), (0.08, 1.18)], STEEL, sides=11, stretch=(1, 0.72))
	m.lathe([(0.25, 0.36), (0.225, 0.6), (0.2, 0.74)], TEAM, sides=11, stretch=(1, 0.76), dye="team")
	m.lathe([(0.215, 0.72), (0.225, 0.755), (0.21, 0.79)], LEATHER, sides=11, stretch=(1, 0.77))
	for s in (-1, 1):
		m.ball((0.13, 0.13, 0.1), (s * 0.29, 0, 1.08), STEEL, fine=1)
		m.lathe([(0.12, -0.04), (0.14, 0), (0.12, 0.02)], BRASS, sides=8, at=(s * 0.29, 0, 1.05))
	m.lathe([(0.15, 1.24), (0.16, 1.36), (0.12, 1.48), (0.02, 1.56)], STEEL, sides=10)
	ring(m, 0.155, 1.3, 0.022, BRASS)
	m.beam((0, -0.155, 1.22), (0, -0.16, 1.38), (0.035, 0.02), BRASS)
	shield(m, (0.3, -0.28, 0.34), 0.27)


def bed(m):
	for s in (-1, 1):
		m.beam((s * 0.44, -0.06, 0), (s * 0.44, -0.06, 0.98), 0.09, WOOD)
		m.beam((s * 0.44, -2.28, 0), (s * 0.44, -2.28, 0.62), 0.09, WOOD)
		m.ball(0.065, (s * 0.44, -0.06, 1.01), BRASS, fine=1)
		m.ball(0.06, (s * 0.44, -2.28, 0.65), BRASS, fine=1)
		m.beam((s * 0.44, -0.06, 0.3), (s * 0.44, -2.28, 0.3), (0.06, 0.14), PLANK)
	for y, top in ((-0.06, 0.9), (-2.28, 0.52)):
		for i in range(5):
			x = -0.34 + 0.17 * i
			m.box((0.16, 0.05, top - 0.24 + 0.05 * (2 - abs(i - 2))), (x, y, 0.24 + (top - 0.24) / 2), PLANK, bevel=0.15)
	m.ball((0.44, 1.12, 0.17), (0, -1.17, 0.4), LINEN, fine=2, rough=0.06)
	m.ball((0.46, 0.82, 0.19), (0, -1.5, 0.43), TEAM, fine=3, rough=0.1, grain=2, dye="team")
	m.ball((0.42, 0.09, 0.05), (0, -0.74, 0.585), LINEN, fine=2, rough=0.1)
	m.ball((0.31, 0.19, 0.11), (0, -0.36, 0.58), LINEN, fine=2, rough=0.1, turn=(-12, 0, 4))


def brazier(m):
	for i in range(3):
		a = TAU * i / 3 + 0.5
		c, s = math.cos(a), math.sin(a)
		m.tube([(c * 0.32, s * 0.32, 0, 0.025), (c * 0.16, s * 0.16, 0.45, 0.025), (c * 0.25, s * 0.25, 0.95, 0.022), (c * 0.33, s * 0.33, 1.05, 0.015)], IRON, sides=5, rings=8)
	m.lathe([(0.08, 0.7), (0.22, 0.78), (0.3, 0.95), (0.32, 0.98), (0.27, 0.97)], IRON, sides=12)
	ring(m, 0.17, 0.42, 0.016, IRON)
	for i in range(8):
		a = TAU * i / 8
		m.ball(0.075, (math.cos(a) * 0.17, math.sin(a) * 0.17, 0.98), COAL if i % 2 else "ff6a2a", fine=1, rough=0.3, glow=not i % 2)
	fire(m, (0, 0, 0.98), 1.55)


def candle_stand(m):
	m.lathe([(0.19, 0), (0.15, 0.05), (0.05, 0.1), (0.03, 0.3), (0.025, 0.8), (0.055, 0.86), (0.025, 0.92), (0.025, 1.3)], IRON, sides=8)
	for s in (-1, 0, 1):
		if s:
			m.tube([(0, 0, 1.15, 0.02), (s * 0.14, 0, 1.1, 0.02), (s * 0.22, 0, 1.28, 0.018)], IRON, sides=5, rings=6)
		z = 1.42 if s == 0 else 1.3
		m.lathe([(0.02, -0.12 if s == 0 else -0.02), (0.06, 0), (0.05, 0.015)], BRASS, sides=7, at=(s * 0.22, 0, z))
		candle(m, (s * 0.22, 0, z), 0.16 + 0.04 * (s == -1))


def cauldron(m):
	for i in range(3):
		a = TAU * i / 3
		c, s = math.cos(a), math.sin(a)
		m.beam((c * 0.38, s * 0.38, 0), (c * 0.28, s * 0.28, 0.42), 0.05, IRON)
	m.lathe([(0.1, 0.24), (0.28, 0.32), (0.36, 0.52), (0.33, 0.72), (0.29, 0.79), (0.34, 0.85), (0.27, 0.84)], IRON, sides=13)
	m.lathe([(0.28, 0.75), (0.27, 0.8)], ("7a4a24", "c88a44"), sides=12)
	for i in range(7):
		a = TAU * i / 7
		m.ball(0.045, (math.cos(a) * 0.16, math.sin(a) * 0.16, 0.81), ("d86a3a", "e8d08a", "6a9a4a")[i % 3], fine=1)
	m.beam((0.05, 0, 0.78), (0.24, -0.1, 1.06), 0.03, PLANK)
	for i in range(5):
		a = TAU * i / 5
		m.beam((math.cos(a) * 0.05, math.sin(a) * 0.05, 0.1), (math.cos(a) * 0.27, math.sin(a) * 0.27, 0.05), 0.07, TIMBER)
	fire(m, (0, 0, 0.05), 0.75)


def chandelier(m):
	"""A wheel of a cart, hung from its beam at the origin."""
	m.lathe([(0.5, -0.03), (0.53, 0), (0.5, 0.03), (0.44, 0.03), (0.42, 0), (0.44, -0.03)], WOOD, sides=16, at=(0, 0, -0.72), close=(False, False))
	m.lathe([(0.43, -0.03), (0.42, 0.03)], TIMBER, sides=16, at=(0, 0, -0.72), close=(False, False))
	for i in range(3):
		a = TAU * i / 6
		m.beam((math.cos(a) * 0.46, math.sin(a) * 0.46, -0.72), (-math.cos(a) * 0.46, -math.sin(a) * 0.46, -0.72), 0.05, WOOD)
	m.ball((0.1, 0.1, 0.08), (0, 0, -0.72), IRON, fine=1)
	for i in range(4):
		a = TAU * i / 4 + 0.3
		m.beam((math.cos(a) * 0.47, math.sin(a) * 0.47, -0.7), (0, 0, -0.14), 0.016, IRON, bevel=0)
	m.beam((0, 0, -0.16), (0, 0, 0.0), 0.03, IRON)
	for i in range(8):
		a = TAU * i / 8 + 0.2
		p = (math.cos(a) * 0.475, math.sin(a) * 0.475, -0.68)
		m.lathe([(0.03, 0), (0.06, 0.02)], IRON, sides=7, at=p)
		candle(m, (p[0], p[1], p[2] + 0.02), 0.11 + 0.03 * (i % 3))


def _chest(m, wide, deep, high, opened, paint=PLANK, metal=IRON, lock=BRASS, full=False):
	"""Its lid is round, and turns about the back."""
	for i in range(3):
		h = high / 3
		for s in (-1, 1):
			m.box((wide, 0.05, h - 0.008), (0, s * (deep / 2 - 0.025), h * (i + 0.5) + 0.03), paint, bevel=0.15)
			m.box((0.05, deep - 0.06, h - 0.008), (s * (wide / 2 - 0.025), 0, h * (i + 0.5) + 0.03), paint, bevel=0.15)
	m.box((wide - 0.06, deep - 0.06, 0.05), (0, 0, 0.06), TIMBER, bevel=0)
	for x in (-1, 1):
		for y in (-1, 1):
			m.box((0.09, 0.09, high + 0.04), (x * (wide / 2 - 0.02), y * (deep / 2 - 0.02), high / 2 + 0.02), metal, bevel=0.2)
	tip = math.radians(105 if opened else 0)
	back, top = deep / 2, high + 0.05
	def lid(y, z):
		"""y from the hinge towards the front."""
		return (back - y * math.cos(tip) + z * math.sin(tip), top + y * math.sin(tip) + z * math.cos(tip))
	n = 6
	r = deep / 2
	for i in range(n):
		a, b = math.pi * i / n, math.pi * (i + 1) / n
		c = (a + b) / 2
		y, z = lid(r - r * math.cos(c), r * 0.72 * math.sin(c))
		m.box((wide, r * 0.56, 0.05), (0, y, z), paint, turn=(math.degrees(-(math.atan2(0.72 * math.cos(c), math.sin(c)) ) - tip), 0, 0), bevel=0.15)
		for x in (-wide * 0.33, wide * 0.33):
			y, z = lid(r - r * 1.06 * math.cos(c), r * 0.76 * math.sin(c) + 0.01)
			m.box((0.085, r * 0.6, 0.05), (x, y, z), metal, turn=(math.degrees(-(math.atan2(0.72 * math.cos(c), math.sin(c))) - tip), 0, 0), bevel=0.15)
	for s in (-1, 1): # The round ends of the lid.
		for i in range(4):
			c = math.pi * (i + 0.5) / 4
			y, z = lid(r - r * 0.55 * math.cos(c), r * 0.32 * math.sin(c))
			m.ball((0.03, r * 0.48, r * 0.42), (s * (wide / 2 - 0.05), y, z), paint, fine=1)
	for x in (-wide * 0.33, wide * 0.33):
		m.box((0.085, 0.05, high), (x, -deep / 2 - 0.005, high / 2 + 0.03), metal, bevel=0.15)
	y, z = lid(deep + 0.03, -0.01)
	m.box((0.15, 0.05, 0.17), (0, y, z), lock, turn=(-math.degrees(tip), 0, 0), bevel=0.25)
	if full:
		for i in range(34):
			a = i * 2.39996
			q = math.sqrt(i / 34.0)
			m.lathe([(0.045, 0), (0.045, 0.016)], BRASS, sides=7, at=(math.cos(a) * q * wide * 0.4, math.sin(a) * q * deep * 0.36, high - 0.02 + 0.09 * (1 - q)), turn=(m.dice.uniform(-35, 35), m.dice.uniform(-35, 35), 0))
		m.ball((wide * 0.42, deep * 0.38, 0.1), (0, 0, high - 0.05), ("a87c34", "e8bc58"), fine=2, rough=0.2)
		for x, c in ((-0.16, "e84a5a"), (0.2, "58c8e8"), (0.03, "8ae07a")):
			m.ball((0.045, 0.045, 0.055), (x, -0.04, high + 0.08), c, fine=1)
		m.lathe([(0.04, 0), (0.03, 0.03), (0.02, 0.1), (0.07, 0.15), (0.075, 0.22)], BRASS, sides=8, at=(wide * 0.24, 0.05, high + 0.0), turn=(14, -18, 0))


def chest(m):
	_chest(m, 0.8, 0.5, 0.32, False)


def chair(m, wide=0.44, high=1.05, paint=PLANK):
	legs(m, wide * 0.42, wide * 0.42, 0.44, 0.055, WOOD, 0.03)
	planks(m, -wide / 2, wide / 2, -wide / 2, wide / 2, 0.48, 3, paint)
	for s in (-1, 1):
		m.beam((s * wide * 0.42, wide * 0.44, 0.44), (s * wide * 0.44, wide * 0.58, high), 0.055, WOOD)
		m.ball(0.04, (s * wide * 0.44, wide * 0.58, high), WOOD, fine=1)
	for i in range(3):
		z = 0.62 + (high - 0.72) * i / 2
		m.beam((-wide * 0.44, wide * (0.48 + 0.04 * i), z), (wide * 0.44, wide * (0.48 + 0.04 * i), z), (0.1, 0.03), paint)


def fireplace(m):
	"""The fire is lit, and a pot hangs over it."""
	m.lathe([(1.0, 0), (1.0, 0.1), (0.94, 0.14)], PALE, sides=14, at=(0, -0.78, 0), stretch=(1.14, 0.46), rough=0.02, dye="stone")
	m.box((1.9, 0.8, 0.14), (0, -0.4, 0.07), PALE, bevel=0.1, dye="stone")
	m.box((1.1, 0.1, 1.15), (0, -0.05, 0.7), COAL, bevel=0)
	for s in (-1, 1):
		for i in range(4):
			w = 0.42 + 0.05 * (i % 2)
			m.box((w, 0.8 + 0.05 * (i % 2), 0.29), (s * (0.95 - w / 2), -0.41, 0.28 + 0.3 * i), STONE, bevel=0.14, wobble=0.04, dye="stone")
	for i in range(7): # An arch of stones over it.
		a = math.pi * (i + 0.5) / 7
		m.box((0.26, 0.84, 0.3), (math.cos(a) * 0.6, -0.42, 1.1 + math.sin(a) * 0.36), PALE if i == 3 else STONE, turn=(0, 90 - math.degrees(a), 0), bevel=0.14, dye="stone")
	for s in (-1, 1):
		m.box((0.5, 0.78, 0.32), (s * 0.72, -0.4, 1.46), STONE, bevel=0.12, dye="stone")
	m.box((1.1, 0.76, 0.24), (0, -0.39, 1.56), STONE, bevel=0.1, dye="stone")
	m.box((2.2, 0.98, 0.13), (0, -0.48, 1.74), WOOD, bevel=0.2)
	for s in (-1, 1):
		m.beam((s * 0.86, -0.74, 1.4), (s * 0.86, -0.92, 1.7), 0.12, TIMBER)
	for i in range(5): # The hood goes up into the ceiling.
		w = 1.62 - 0.17 * i
		for k in range(3):
			m.box((w / 3 - 0.015, 0.74 - 0.07 * i, 0.22), (-w / 2 + w / 3 * (k + 0.5), -(0.74 - 0.07 * i) / 2, 1.92 + 0.225 * i), STONE if (i + k) % 3 else PALE, bevel=0.12, wobble=0.03, dye="stone")
	for i in range(4):
		m.beam((-0.34 + 0.06 * i, -0.28 - 0.13 * (i % 3), 0.22 + 0.06 * (i % 2)), (0.34 - 0.05 * i, -0.36 - 0.1 * (i % 2), 0.25 + 0.05 * (i % 2)), 0.11, TIMBER)
	fire(m, (0, -0.38, 0.27), 1.5)
	m.tube([(-0.5, -0.5, 0.95, 0.018), (-0.1, -0.5, 1.02, 0.018), (0.06, -0.5, 0.98, 0.018)], IRON, sides=5, rings=4)
	m.lathe([(0.06, 0.68), (0.14, 0.74), (0.15, 0.86), (0.12, 0.92)], IRON, sides=9, at=(0.05, -0.5, 0))
	for x, h in ((-0.8, 0.2), (-0.66, 0.13), (0.82, 0.17)):
		candle(m, (x, -0.72, 1.805), h)
	m.lathe([(0.06, 0), (0.09, 0.1), (0.05, 0.2), (0.07, 0.24)], CLAY, sides=8, at=(0.4, -0.7, 1.805))
	shield(m, (0, -0.76, 2.25), 0.3)


def firewood(m):
	for row, count in enumerate((9, 8, 7, 5)):
		for i in range(count):
			x = (i - (count - 1) / 2) * 0.225
			m.lathe([(0.1, -0.24), (0.105, 0.0), (0.1, 0.24)], ("6a4634", "9a6e50"), sides=7, at=(x + m.dice.uniform(-0.01, 0.01), 0.02 + m.dice.uniform(-0.03, 0.03), 0.11 + row * 0.195), turn=(90, m.dice.uniform(0, 40), 0))
			m.lathe([(0.085, 0), (0.08, 0.012)], ("d8a868", "f0cc90"), sides=7, at=(x, -0.235, 0.11 + row * 0.195), turn=(90, 0, 0))
	for s in (-1, 1):
		m.beam((s * 1.03, 0, 0), (s * 1.03, 0, 0.85), 0.07, TIMBER)


def hanging_goods(m):
	"""From a beam at the origin: hams, sausages, onions, herbs and a pan."""
	m.beam((-0.68, 0, -0.05), (0.68, 0, -0.05), 0.05, WOOD)
	for i, x in enumerate((-0.56, -0.34, -0.1, 0.16, 0.38, 0.58)):
		m.beam((x, 0, -0.06), (x, 0, -0.22), 0.014, LINEN, bevel=0)
		if i in (0, 4):
			m.ball((0.1, 0.085, 0.16), (x, 0, -0.38), ("8a3c30", "c8705a"), fine=2)
			m.lathe([(0.02, 0), (0.03, 0.06)], LINEN, sides=5, at=(x, 0, -0.26))
		elif i == 1:
			for k in range(5):
				m.ball((0.035, 0.035, 0.06), (x + 0.03 * (-1) ** k, 0, -0.26 - 0.1 * k), ("8a3026", "b8543c"), fine=1)
		elif i == 2:
			m.lathe([(0.0, -0.58), (0.13, -0.42), (0.07, -0.3), (0.02, -0.22)], ("4a7038", "93b458"), sides=8, at=(x, 0, 0), rough=0.15)
		elif i == 3:
			for k in range(6):
				m.ball(0.05, (x + 0.05 * math.cos(k * 2.4), 0.05 * math.sin(k * 2.4), -0.28 - 0.065 * k), ("c87a34", "f0c070"), fine=1)
		else:
			m.lathe([(0.0, -0.04), (0.13, -0.03), (0.14, 0.02)], ("a85a34", "e89a64"), sides=11, at=(x, -0.03, -0.42), turn=(90, 0, 0))
			m.beam((x, 0, -0.29), (x, 0, -0.2), 0.03, IRON)


def keg_rack(m):
	for s in (-1, 1):
		for y in (0.2, -0.24):
			m.beam((s * 0.72, y, 0), (s * 0.72, y, 1.26), 0.08, WOOD)
	for z in (0.1, 0.7):
		for y in (0.2, -0.24):
			m.beam((-0.78, y, z), (0.78, y, z), 0.08, WOOD)
		for x in (-0.36, 0.36):
			barrel(m, x, 0.3, z + 0.02, 0.27, 0.6, lying=True)
			m.beam((x, -0.3, z + 0.14), (x, -0.42, z + 0.14), 0.04, BRASS)
			m.beam((x, -0.4, z + 0.1), (x, -0.4, z + 0.21), 0.028, BRASS)
	for i in range(3):
		mug(m, (-0.35 + 0.33 * i, 0.0, 1.22), PLANK if i % 2 else STEEL)
	planks(m, -0.78, 0.78, -0.28, 0.26, 1.24, 3)


def _books(m, x0, x1, y, z, high=0.26, gaps=0.12, back=0.16):
	"""A row of them, some leaning, some lying."""
	x = x0
	while x < x1 - 0.05:
		if m.dice.random() < gaps:
			what = m.dice.randrange(3)
			if what == 0 and x < x1 - 0.3:
				for k in range(3):
					m.box((0.25, back, 0.045), (x + 0.14, y, z + 0.025 + 0.047 * k), _cover(m), turn=(0, 0, m.dice.uniform(-8, 8)), bevel=0.15)
				x += 0.3
			elif what == 1 and x < x1 - 0.2:
				candle(m, (x + 0.09, y - 0.03, z), 0.11)
				x += 0.17
			else:
				x += 0.07
			continue
		w, h = m.dice.uniform(0.035, 0.07), high * m.dice.uniform(0.72, 1.0)
		paint = _cover(m)
		lean = m.dice.uniform(-3, 3) if m.dice.random() < 0.85 else 11
		m.box((w, back, h), (x + w / 2, y, z + h / 2), paint, turn=(0, lean, 0), bevel=0.16)
		if w > 0.05:
			for k in (0.25, 0.78):
				m.box((w * 1.03, back * 1.02, 0.014), (x + w / 2, y, z + h * k), BRASS, turn=(0, lean, 0), bevel=0)
		x += w + 0.004 + (0.03 if lean == 11 else 0)


def _cover(m):
	return m.dice.choice((("6e2634", "a8485a"), ("2c4a5e", "52829a"), ("3c5a38", "6c9458"), ("6a4a2c", "a87e50"), ("4a3460", "7c5c98"), ("8a6a34", "c89c54"), ("38343e", "64606e")))


def shelf(m):
	for s in (-1, 1):
		m.beam((s * 0.58, -0.17, 0), (s * 0.58, -0.17, 2.1), (0.07, 0.32), WOOD, bevel=0.1)
	m.box((1.2, 0.03, 2.0), (0, -0.02, 1.05), TIMBER, bevel=0)
	for i, z in enumerate((0.12, 0.66, 1.16, 1.66)):
		m.box((1.16, 0.3, 0.05), (0, -0.17, z), PLANK, bevel=0.15)
		for k in range(5):
			x = -0.42 + 0.21 * k
			if i == 0:
				if k % 2 == 0:
					m.ball((0.13, 0.11, 0.15), (x, -0.17, z + 0.16), ("a98c63", "e2c998"), fine=1, rough=0.1)
			elif (i + k) % 3 == 0:
				m.lathe([(0.05, 0), (0.085, 0.09), (0.05, 0.19), (0.065, 0.22)], CLAY, sides=8, at=(x, -0.17, z + 0.025))
			elif (i + k) % 3 == 1:
				bottle(m, (x, -0.17, z + 0.025), GLASS if k % 2 else ("6a2c3a", "a85a5c"), 0.29)
			else:
				m.lathe([(0.07, 0), (0.07, 0.13), (0.075, 0.14), (0.075, 0.17)], ("a8b0a0", "e8ecd8"), sides=8, at=(x, -0.17, z + 0.025))
	m.box((1.28, 0.36, 0.08), (0, -0.18, 2.13), WOOD, bevel=0.2)


def round_table(m):
	m.lathe([(0.56, 0.68), (0.58, 0.72), (0.56, 0.75)], PLANK, sides=14, rough=0.01)
	m.lathe([(0.1, 0.1), (0.07, 0.3), (0.09, 0.5), (0.2, 0.68)], WOOD, sides=8)
	for i in range(4):
		a = TAU * i / 4 + 0.4
		m.beam((math.cos(a) * 0.3, math.sin(a) * 0.3, 0.05), (math.cos(a) * 0.05, math.sin(a) * 0.05, 0.16), 0.08, WOOD)
	for i in range(4):
		a = TAU * i / 4 + 0.1
		_stool(m, math.cos(a) * 0.77, math.sin(a) * 0.77, 0.15)
		if i < 3:
			mug(m, (math.cos(a + 0.2) * 0.4, math.sin(a + 0.2) * 0.4, 0.75), PLANK if i else STEEL)
	candle(m, (0.03, 0.02, 0.77), 0.13)
	m.lathe([(0.08, 0), (0.1, 0.02)], BRASS, sides=8, at=(0.03, 0.02, 0.75))
	m.lathe([(0.07, 0), (0.13, 0.03)], LINEN, sides=9, at=(-0.16, -0.16, 0.75))
	m.ball((0.09, 0.06, 0.045), (-0.16, -0.16, 0.8), BREAD, fine=1)


def _stool(m, x, y, r=0.18):
	for i in range(3):
		a = TAU * i / 3 + x
		m.beam((x + math.cos(a) * r, y + math.sin(a) * r, 0), (x + math.cos(a) * r * 0.6, y + math.sin(a) * r * 0.6, 0.41), 0.045, WOOD)
	m.lathe([(r * 0.93, 0.4), (r, 0.43), (r * 0.93, 0.46)], PLANK, sides=10, at=(x, y, 0))


def stool(m):
	_stool(m, 0, 0)


def rug(m):
	"""Woven, in the owner's colours, 1.6 by 2.6."""
	m.box((1.56, 2.5, 0.022), (0, 0, 0.011), ("8e8e8e", "9a9a9a"), bevel=0, dye="team")
	m.box((1.36, 2.3, 0.024), (0, 0, 0.0125), ("d8c090", "e8d4a4"), bevel=0)
	m.box((1.24, 2.18, 0.026), (0, 0, 0.0135), ("b0b0b0", "c0c0c0"), bevel=0, dye="team")
	for y in (-0.7, 0, 0.7):
		m.lathe([(0.34, 0), (0.33, 0.002)], ("d8c090", "e8d4a4"), sides=4, at=(0, y, 0.027), stretch=(1.2, 0.95))
		m.lathe([(0.2, 0), (0.19, 0.002)], ("6e2634", "9a3c4c"), sides=4, at=(0, y, 0.0295), stretch=(1.2, 0.95))
		for s in (-1, 1):
			m.lathe([(0.1, 0), (0.095, 0.002)], ("d8c090", "e8d4a4"), sides=4, at=(s * 0.5, y + 0.35, 0.027))
	for s in (-1, 1):
		for i in range(20):
			m.beam((-0.74 + 0.078 * i, s * 1.24, 0.01), (-0.74 + 0.078 * i + m.dice.uniform(-0.015, 0.015), s * 1.32, 0.008), 0.018, LINEN, bevel=0)


def sconce(m):
	m.ball((0.07, 0.025, 0.14), wall(0, 1.74, 0.015), IRON, fine=1)
	m.tube([(*wall(0, 1.7, 0.02), 0.02), (*wall(0, 1.62, 0.13), 0.02), (*wall(0, 1.72, 0.2), 0.018)], IRON, sides=5, rings=6)
	m.lathe([(0.025, -0.02), (0.07, 0), (0.06, 0.02)], BRASS, sides=8, at=wall(0, 1.73, 0.2))
	candle(m, wall(0, 1.74, 0.2), 0.16, 0.036)


def straw(m):
	for i in range(70):
		a, q = m.dice.uniform(0, TAU), math.sqrt(m.dice.random()) * 0.78
		b = m.dice.uniform(0, TAU)
		x, y, l = math.cos(a) * q, math.sin(a) * q, m.dice.uniform(0.08, 0.17)
		m.beam((x - math.cos(b) * l, y - math.sin(b) * l, 0.01), (x + math.cos(b) * l, y + math.sin(b) * l, m.dice.uniform(0.01, 0.035)), 0.016, STRAW, bevel=0)


def sword_rack(m):
	for s in (-1, 1):
		m.beam((s * 0.58, 0.14, 0), (s * 0.58, 0.05, 0.95), 0.08, WOOD)
		m.beam((s * 0.58, -0.14, 0), (s * 0.58, 0.03, 0.5), 0.07, WOOD)
	m.beam((-0.62, -0.02, 0.1), (0.62, -0.02, 0.1), (0.22, 0.08), PLANK)
	m.beam((-0.62, 0.05, 0.62), (0.62, 0.05, 0.62), 0.08, PLANK)
	for i in range(5):
		x = -0.42 + 0.21 * i
		if i == 2:
			m.beam((x, -0.06, 0.14), (x, 0.03, 0.92), 0.04, WOOD)
			m.lathe([(0.0, -0.09), (0.15, -0.05), (0.17, 0.05), (0.0, 0.07)], STEEL, sides=8, at=(x + 0.02, 0.0, 0.86), stretch=(1, 0.16))
		else:
			sword(m, (x, -0.06, 0.12), (x, 0.02, 1.0))


def tapestry(m):
	"""Hangs from a pole, in the owner's colours, with a tree on it."""
	m.beam(wall(-0.74, 2.96, 0.08), wall(0.74, 2.96, 0.08), 0.05, WOOD)
	for s in (-1, 1):
		m.ball(0.05, wall(s * 0.75, 2.96, 0.08), BRASS, fine=1)
	for i in range(8):
		u = -0.6 + 1.2 * i / 7
		low = 0.84 - 0.2 * (1 - abs(i - 3.5) / 3.5)
		m.beam(wall(u, low, 0.07 + 0.012 * (i % 2)), wall(u, 2.94, 0.06 + 0.012 * (i % 2)), (0.178, 0.022), ("909090", "d8d8d8"), bevel=0, dye="team")
		m.beam(wall(u, low - 0.1, 0.07), wall(u, low + 0.01, 0.07), (0.12, 0.018), BRASS, bevel=0.2)
	for h in (1.04, 2.78):
		m.beam(wall(-0.68, h, 0.085), wall(0.68, h, 0.085), (0.05, 0.02)[::-1], BRASS, bevel=0)
	m.beam(wall(0, 1.3, 0.095), wall(0, 1.95, 0.095), (0.07, 0.02), BRASS, bevel=0)
	for a in range(-2, 3):
		c = math.radians(36 * a)
		m.ball((0.12, 0.012, 0.17), wall(math.sin(c) * 0.32, 2.02 + math.cos(c) * 0.32, 0.095), BRASS, fine=1, turn=(0, math.degrees(c), 0))
		m.tube([(*wall(0, 1.34, 0.095), 0.02), (*wall(math.sin(c) * 0.2, 1.24 - 0.03 * abs(a), 0.095), 0.01)], BRASS, sides=4, rings=2)


def wall_shelf(m):
	m.beam(wall(-0.45, 1.38, 0.12), wall(0.45, 1.38, 0.12), (0.22, 0.045), PLANK)
	for s in (-1, 1):
		m.beam(wall(s * 0.32, 1.22, 0.02), wall(s * 0.32, 1.36, 0.2), 0.045, WOOD)
	bottle(m, wall(-0.33, 1.405, 0.11), GLASS, 0.28)
	m.lathe([(0.05, 0), (0.085, 0.08), (0.05, 0.17), (0.06, 0.2)], CLAY, sides=8, at=wall(-0.14, 1.405, 0.11))
	mug(m, wall(0.05, 1.405, 0.11), STEEL)
	for k in range(3):
		m.box((0.2, 0.15, 0.04), wall(0.28, 1.428 + 0.042 * k, 0.12), _cover(m), turn=(0, 0, 9 * k - 8), bevel=0.15)


def wall_shield(m):
	for s in (-1, 1):
		m.beam(wall(-s * 0.52, 1.24, 0.03), wall(s * 0.5, 2.8, 0.03), 0.045, WOOD)
		m.lathe([(0.0, -0.02), (0.06, 0.05), (0.0, 0.26)], STEEL, sides=4, at=wall(s * 0.49, 2.77, 0.03), stretch=(1, 0.35), turn=(0, (1 if wall(1, 0, 0)[0] > 0 else -1) * s * 33, 0))
	shield(m, wall(0, 2.05, 0.07), 0.42)


def war_table(m):
	"""A map of the land, with what stands for armies on it."""
	planks(m, -1.1, 1.1, -0.62, 0.62, 0.8, 5)
	for s in (-1, 1):
		m.box((0.12, 0.9, 0.66), (s * 0.8, 0, 0.4), WOOD, bevel=0.15)
		m.box((0.2, 1.0, 0.1), (s * 0.8, 0, 0.05), WOOD, bevel=0.2)
	m.beam((-0.8, 0, 0.3), (0.8, 0, 0.3), 0.1, WOOD)
	m.box((1.6, 0.94, 0.012), (0, 0, 0.808), ("dcc492", "f0dcae"), turn=(0, 0, 2), bevel=0)
	for s in (-1, 1):
		m.tube([(s * 0.82, -0.46, 0.83, 0.035), (s * 0.82, 0.5, 0.83, 0.035)], ("dcc492", "f0dcae"), sides=7, rings=2)
	m.ball((0.42, 0.3, 0.02), (-0.25, 0.08, 0.81), ("6a9450", "9cc070"), fine=2, rough=0.5)
	m.ball((0.3, 0.2, 0.018), (0.45, -0.12, 0.81), ("6a9450", "9cc070"), fine=2, rough=0.5)
	for x, y, h in ((-0.4, 0.2, 0.14), (-0.3, 0.27, 0.1), (-0.48, 0.28, 0.09)):
		m.lathe([(h * 0.6, 0), (0.0, h)], ("7c7890", "f0f0f8"), sides=6, at=(x, y, 0.82))
	for x, y in ((-0.1, -0.05), (0.02, 0.02), (-0.04, -0.15), (0.4, -0.16)):
		m.box((0.05, 0.05, 0.05), (x, y, 0.85), TEAM, bevel=0.2, dye="team")
		m.lathe([(0.03, 0), (0.0, 0.07)], TEAM, sides=6, at=(x, y, 0.875), dye="team")
	for x, y in ((0.55, -0.03), (0.6, -0.12), (0.5, 0.05)):
		m.box((0.05, 0.05, 0.05), (x, y, 0.85), ("8a2430", "d8505a"), bevel=0.2)
		m.lathe([(0.03, 0), (0.0, 0.07)], ("8a2430", "d8505a"), sides=6, at=(x, y, 0.875))
	m.lathe([(0.05, 0), (0.055, 0.02)], BRASS, sides=8, at=(-0.95, -0.4, 0.8))
	candle(m, (-0.95, -0.4, 0.82), 0.2)
	m.beam((0.9, 0.3, 0.82), (1.02, 0.12, 0.84), 0.03, BRASS)
	m.lathe([(0.04, 0), (0.03, 0.03), (0.02, 0.09), (0.06, 0.14), (0.065, 0.2)], BRASS, sides=8, at=(0.95, -0.36, 0.8))


def weapon_wall(m):
	for s in (-1, 1):
		sword(m, tuple(wall(-s * 0.42, 1.5, 0.03 + 0.012 * s)), tuple(wall(s * 0.4, 2.3, 0.03 + 0.012 * s)))
	shield(m, wall(0, 1.9, 0.06), 0.27)


def bar_goods(m):
	"""What stands along four metres of counter."""
	barrel(m, -1.75, 0.12, 0.0, 0.17, 0.36, lying=True)
	m.beam((-1.75, -0.25, 0.1), (-1.75, -0.33, 0.1), 0.03, BRASS)
	for i, x in enumerate((-1.35, -1.2, -0.3, 0.9, 1.06, 1.95)):
		mug(m, (x, -0.06 + 0.1 * (i % 2), 0), PLANK if i % 3 else STEEL)
	for x, c in ((-0.9, GLASS), (-0.76, ("6a2c3a", "a85a5c")), (0.5, GLASS)):
		bottle(m, (x, 0.06, 0), c, 0.32)
	m.lathe([(0.14, 0), (0.17, 0.02)], LINEN, sides=11, at=(0.05, 0, 0))
	m.lathe([(0.12, 0.0), (0.12, 0.09), (0.11, 0.1)], ("d8a03c", "f8d878"), sides=10, at=(0.05, 0, 0.02))
	m.box((0.36, 0.2, 0.025), (1.42, 0, 0.013), WOOD, turn=(0, 0, 10), bevel=0.2)
	for k in range(3):
		m.ball((0.08, 0.06, 0.05), (1.3 + 0.12 * k, 0.01 * k, 0.065), BREAD, fine=1)
	candle(m, (0.3, -0.05, 0.02), 0.17)
	m.lathe([(0.06, 0), (0.07, 0.02)], BRASS, sides=8, at=(0.3, -0.05, 0))


def basket(m, full=True):
	m.lathe([(0.17, 0), (0.22, 0.12), (0.25, 0.27), (0.27, 0.3), (0.22, 0.28)], ("8e6234", "d8a864"), sides=13, rough=0.02)
	for z, r in ((0.09, 0.212), (0.18, 0.237)):
		ring(m, r, z, 0.018, ("b0834a", "e0b878"), 13)
	m.tube([(-0.25, 0, 0.28, 0.02), (-0.15, 0, 0.44, 0.02), (0.15, 0, 0.44, 0.02), (0.25, 0, 0.28, 0.02)], ("8e6234", "d8a864"), sides=5, rings=8)
	for i in range(8):
		a = TAU * i / 7
		q = 0 if i == 7 else 0.14
		m.ball(0.075, (math.cos(a) * q, math.sin(a) * q, 0.3 if i < 7 else 0.35), ("b02c34", "ec6450") if i % 3 else ("7ca03c", "c8d86c"), fine=1)


# Yards and streets ------------------------------------------------------------------------------------------------------

def anvil(m):
	m.lathe([(0.27, 0), (0.24, 0.1), (0.23, 0.48)], ("6a4634", "b08058"), sides=9, rough=0.03)
	ring(m, 0.235, 0.38, 0.025, IRON)
	m.box((0.3, 0.24, 0.08), (0, 0, 0.52), IRON, bevel=0.2)
	m.box((0.17, 0.16, 0.14), (0, 0, 0.62), IRON, bevel=0.15)
	m.box((0.42, 0.22, 0.13), (-0.02, 0, 0.74), ("4a4e60", "9aa2b8"), bevel=0.15)
	m.tube([(0.17, 0, 0.75, 0.085), (0.32, 0, 0.77, 0.06), (0.46, 0, 0.79, 0.012)], ("4a4e60", "9aa2b8"), sides=7, rings=5)
	m.beam((-0.3, -0.12, 0.83), (0.12, 0.05, 0.83), 0.035, PLANK)
	m.box((0.09, 0.17, 0.08), (0.12, 0.05, 0.845), IRON, turn=(0, 0, 22), bevel=0.2)
	m.lathe([(0.2, 0), (0.22, 0.2), (0.21, 0.34)], PLANK, sides=10, at=(0.52, 0.25, 0))
	ring(m, 0.222, 0.22, 0.02, IRON, 10, 0.52, 0.25)
	m.lathe([(0.19, 0.3), (0.18, 0.315)], ("3c7c98", "7cc4d4"), sides=10, at=(0.52, 0.25, 0))


def arrow_barrel(m):
	barrel(m, 0, 0, 0, 0.23, 0.56)
	for i in range(13):
		a, q = i * 2.4, 0.15 * math.sqrt(i / 12)
		x, y = math.cos(a) * q, math.sin(a) * q
		tip = (x * 1.5, y * 1.5, 0.95 + 0.03 * (i % 3))
		m.beam((x, y, 0.4), tip, 0.014, PLANK, bevel=0)
		for k in range(2):
			m.box((0.06, 0.008, 0.11), (tip[0], tip[1], tip[2] - 0.04), TEAM if i % 2 else LINEN, turn=(0, 0, 90 * k + 20 * i), bevel=0, dye="team" if i % 2 else "")


def banner_pole(m):
	m.lathe([(0.28, 0), (0.24, 0.14), (0.12, 0.24)], STONE, sides=9, rough=0.05, dye="stone")
	m.beam((0, 0, 0.1), (0.02, 0, 3.62), 0.09, WOOD)
	m.lathe([(0.03, 0), (0.08, 0.06), (0.04, 0.12), (0.0, 0.26)], BRASS, sides=8, at=(0.02, 0, 3.6))
	m.beam((0.02, 0.1, 3.38), (0.02, -0.84, 3.4), 0.05, WOOD)
	for i in range(5):
		y = -0.12 - 0.165 * i
		low = 2.0 - 0.26 * (1 - abs(i - 2) / 2)
		m.beam((0.02 + 0.03 * math.sin(i * 1.6), y, low), (0.02, y, 3.38), (0.03, 0.172), TEAM, bevel=0, dye="team")
	m.lathe([(0.19, -0.025), (0.19, 0.025)], BRASS, sides=10, at=(0.02, -0.45, 2.75), turn=(0, 90, 0))


def beehives(m):
	planks(m, -0.92, 0.92, -0.3, 0.3, 0.42, 3)
	legs(m, 0.8, 0.2, 0.38, 0.08)
	for i, x in enumerate((-0.58, 0.02, 0.6)):
		tall = 0.78 if i == 1 else 0.68
		rings = []
		for k in range(7):
			r = 0.25 * math.sqrt(max(0.02, 1 - (k / 7) ** 2.4))
			rings += [(r * 0.95, tall * k / 7), (r, tall * (k + 0.5) / 7)]
		m.lathe(rings + [(0.02, tall + 0.03)], STRAW, sides=12, at=(x, 0, 0.42))
		m.ball((0.06, 0.03, 0.05), (x, -0.235, 0.52), COAL, fine=1)
	for i in range(7):
		m.ball((0.022, 0.016, 0.016), (m.dice.uniform(-0.8, 0.8), m.dice.uniform(-0.38, -0.3), m.dice.uniform(0.5, 1.3)), "f0b428", fine=1)


def wheel(m, x, y, r=0.4, spokes=6, thick=0.07):
	m.lathe([(r * 0.86, -thick / 2), (r, -thick / 2), (r, thick / 2), (r * 0.86, thick / 2)], WOOD, sides=14, at=(x, y, r), turn=(0, 90, 0), close=(False, False))
	m.lathe([(r * 0.86, thick / 2), (r * 0.86, -thick / 2)], TIMBER, sides=14, at=(x, y, r), turn=(0, 90, 0), close=(False, False))
	m.lathe([(r, -thick / 2.4), (r * 1.04, 0), (r, thick / 2.4)], IRON, sides=14, at=(x, y, r), turn=(0, 90, 0), close=(False, False))
	for i in range(spokes):
		a = TAU * i / spokes
		m.beam((x, y, r), (x, y + math.cos(a) * r * 0.9, r + math.sin(a) * r * 0.9), 0.05, PLANK)
	m.ball((0.09, 0.08, 0.08), (x, y, r), IRON, fine=1)


def cart(m):
	for s in (-1, 1):
		wheel(m, s * 0.64, 0.1)
		m.beam((s * 0.34, 0.75, 0.62), (s * 0.3, -0.95, 0.5), 0.07, WOOD)
		for i in range(2):
			m.beam((s * 0.5, 0.72, 0.68 + 0.16 * i), (s * 0.5, -0.5, 0.66 + 0.16 * i), (0.04, 0.13), PLANK)
	planks(m, -0.5, 0.5, -0.5, 0.74, 0.62, 5, along="y")
	m.beam((-0.64, 0.1, 0.42), (0.64, 0.1, 0.42), 0.08, TIMBER)
	m.beam((-0.5, 0.73, 0.75), (0.5, 0.73, 0.75), (0.22, 0.04)[::-1], PLANK)
	m.beam((0, -0.42, 0.55), (0, -0.44, 0.02), 0.05, WOOD)
	village.sack(m, -0.2, 0.35, 0.6, 0.23)
	village.sack(m, 0.22, 0.42, 0.6, 0.21)
	village.crate(m, 0.1, -0.15, 0.6, 0.38, 14, ("b02c34", "ec6450"))


def chopping_block(m):
	m.lathe([(0.33, 0), (0.29, 0.1), (0.28, 0.48)], ("6a4634", "9a6e50"), sides=10, rough=0.04)
	m.lathe([(0.26, 0.48), (0.25, 0.492)], ("d8a868", "f0cc90"), sides=10)
	m.beam((0.05, -0.02, 0.56), (0.42, -0.18, 0.95), 0.045, PLANK)
	m.box((0.22, 0.045, 0.14), (0.05, -0.02, 0.55), STEEL, turn=(0, 40, -24), bevel=0.2)
	for i in range(8):
		a = i * 2.4
		q = 0.45 + 0.05 * (i % 4)
		m.beam((math.cos(a) * q, math.sin(a) * q, 0.06), (math.cos(a) * q + 0.2 * math.cos(a * 1.7), math.sin(a) * q + 0.2 * math.sin(a * 1.7), 0.07), (0.12, 0.09), ("a87448", "e8b87c"))


def drying_hides(m):
	for s in (-1, 1):
		m.beam((s * 0.95, 0.03, 0), (s * 0.9, 0, 1.42), 0.07, WOOD)
	m.beam((-0.98, 0, 1.38), (0.98, 0, 1.38), 0.06, WOOD)
	for x, paint in ((-0.45, LEATHER), (0.45, ("8a7460", "c8b498"))):
		m.ball((0.34, 0.02, 0.46), (x, -0.02, 0.86), paint, fine=3, rough=0.35, grain=1.6)
		for s in (-1, 1):
			for h in (0.52, 1.2):
				m.ball((0.1, 0.018, 0.08), (x + s * 0.28, -0.02, h), paint, fine=1)
			m.beam((x + s * 0.24, -0.01, 1.22), (x + s * 0.28, 0, 1.38), 0.014, LINEN, bevel=0)
	basket_at = (0.1, -0.42)
	m.lathe([(0.15, 0), (0.19, 0.2)], ("8e6234", "d8a864"), sides=10, at=(*basket_at, 0))
	m.ball((0.17, 0.17, 0.08), (*basket_at, 0.2), ("8a7460", "c8b498"), fine=1, rough=0.3)


def fire_bowl(m):
	for i in range(3):
		a = TAU * i / 3
		c, s = math.cos(a), math.sin(a)
		m.tube([(c * 0.42, s * 0.42, 0, 0.035), (c * 0.2, s * 0.2, 0.4, 0.03), (c * 0.3, s * 0.3, 0.78, 0.025)], IRON, sides=6, rings=6)
	m.lathe([(0.1, 0.5), (0.3, 0.6), (0.42, 0.78), (0.44, 0.82), (0.36, 0.8)], IRON, sides=13)
	for i in range(3):
		a = TAU * i / 3
		m.beam((math.cos(a) * 0.28, math.sin(a) * 0.28, 0.82), (-math.cos(a) * 0.18, -math.sin(a) * 0.18, 0.9), 0.08, TIMBER)
	fire(m, (0, 0, 0.8), 1.5)


def fish_rack(m):
	for s in (-1, 1):
		m.beam((s * 0.8, 0.34, 0), (s * 0.78, 0, 1.68), 0.07, WOOD)
		m.beam((s * 0.8, -0.34, 0), (s * 0.78, 0, 1.68), 0.07, WOOD)
	for y, z in ((0, 1.6), (-0.17, 0.98)):
		m.beam((-0.84, y, z), (0.84, y, z), 0.05, WOOD)
		for i in range(6):
			x = -0.6 + 0.24 * i
			paint = ("6a8aa0", "d0e4e8") if i % 3 else ("b06a5a", "f0b098")
			m.beam((x, y, z), (x, y, z - 0.08), 0.012, LINEN, bevel=0)
			m.ball((0.045, 0.03, 0.15), (x, y, z - 0.23), paint, fine=1)
			m.lathe([(0.0, 0), (0.07, -0.1)], paint, sides=4, at=(x, y, z - 0.35), stretch=(1, 0.2))
	barrel(m, 0.2, -0.5, 0, 0.2, 0.42)
	m.ball((0.17, 0.17, 0.05), (0.2, -0.5, 0.42), ("6a8aa0", "d0e4e8"), fine=1, rough=0.3)


def forge(m):
	"""A hearth with coals, a hood that goes up, and bellows."""
	for z in range(3):
		for i in range(4):
			for y, s in ((-0.42, -1), (0.54, 1)):
				m.box((0.345, 0.2, 0.235), (-0.53 + 0.353 * i + 0.05 * (z % 2), y, 0.13 + 0.245 * z), STONE, bevel=0.15, wobble=0.05, dye="stone")
		for s in (-1, 1):
			for i in range(3):
				m.box((0.2, 0.3, 0.235), (s * 0.63, -0.23 + 0.31 * i, 0.13 + 0.245 * z), STONE, bevel=0.15, wobble=0.05, dye="stone")
	m.box((1.1, 0.85, 0.1), (0, 0.06, 0.66), COAL, bevel=0)
	for i in range(26):
		a, q = i * 2.4, math.sqrt(i / 26.0)
		lit = i < 15
		m.ball(0.07, (math.cos(a) * q * 0.45, 0.06 + math.sin(a) * q * 0.34, 0.74 - 0.03 * q), ("ff7a30" if i % 2 else "ffb03c") if lit else COAL, fine=1, rough=0.3, glow=lit)
	for s in (-1, 1):
		for y in (-0.38, 0.5):
			m.beam((s * 0.6, y, 0.75), (s * 0.56, y * 0.9 + 0.01, 1.65), 0.09, TIMBER)
	m.lathe([(0.86, 1.6), (0.88, 1.68), (0.6, 2.0), (0.34, 2.3), (0.27, 2.7)], STONE, sides=8, at=(0, 0.06, 0), stretch=(1, 0.8), rough=0.03, dye="stone")
	for i in range(2):
		m.lathe([(0.27, 0), (0.3, 0.12), (0.26, 0.25)], STONE if i else PALE, sides=8, at=(0, 0.06, 2.68 + 0.26 * i), rough=0.05, dye="stone")
	m.tube([(0.7, 0.1, 0.55, 0.045), (0.9, 0.1, 0.58, 0.08)], IRON, sides=7, rings=2)
	m.lathe([(0.1, 0), (0.24, 0.1), (0.2, 0.2), (0.27, 0.28), (0.22, 0.36)], LEATHER, sides=9, at=(0.9, 0.1, 0.58), turn=(0, 70, 0), stretch=(0.6, 1))
	m.beam((1.0, 0.1, 0.8), (1.28, 0.1, 1.0), 0.05, WOOD)
	m.beam((1.08, 0.1, 0), (1.08, 0.1, 0.5), 0.08, WOOD)
	for x in (-0.35, -0.2, 0.3):
		m.beam((x, -0.54, 0.35), (x + 0.02, -0.54, 0.98), 0.026, IRON)
	m.beam((0.05, -0.05, 0.8), (0.3, -0.62, 0.86), 0.035, IRON)
	m.beam((0.0, 0.08, 0.79), (0.07, -0.1, 0.81), 0.045, "ffb03c", glow=True)


def grindstone(m):
	for s in (-1, 1):
		m.beam((s * 0.17, -0.28, 0), (s * 0.15, 0, 0.66), 0.06, WOOD)
		m.beam((s * 0.17, 0.28, 0), (s * 0.15, 0, 0.66), 0.06, WOOD)
	m.lathe([(0.28, -0.055), (0.3, 0), (0.28, 0.055)], PALE, sides=16, at=(0, 0, 0.68), turn=(0, 90, 0), rough=0.01)
	m.beam((-0.2, 0, 0.68), (0.24, 0, 0.68), 0.05, IRON)
	m.beam((0.24, 0, 0.68), (0.24, -0.02, 0.86), 0.035, IRON)
	m.beam((0.22, -0.02, 0.86), (0.33, -0.02, 0.86), 0.035, PLANK)
	m.box((0.16, 0.5, 0.1), (0, 0, 0.3), PLANK, bevel=0.2)
	m.box((0.12, 0.4, 0.02), (0, 0, 0.35), ("3c7c98", "7cc4d4"), bevel=0)


def hay(m):
	for x, y, z, turn in ((-0.36, 0.1, 0, 4), (0.38, 0.05, 0, -5), (0.0, 0.05, 0.44, 84), (0.05, -0.62, 0, 80)):
		m.box((0.72, 0.46, 0.44), (x, y, z + 0.22), STRAW, turn=(0, 0, turn), bevel=0.12, wobble=0.05)
		a = math.radians(turn)
		for t in (-0.18, 0.18):
			m.box((0.03, 0.48, 0.46), (x + math.cos(a) * t, y + math.sin(a) * t, z + 0.22), LEATHER, turn=(0, 0, turn), bevel=0.1)
	for i in range(40):
		a, q = i * 2.4, 0.5 + 0.3 * m.dice.random()
		m.beam((math.cos(a) * q, math.sin(a) * q - 0.15, 0.02), (math.cos(a) * q + m.dice.uniform(-0.12, 0.12), math.sin(a) * q - 0.15 + m.dice.uniform(-0.12, 0.12), 0.05), 0.014, STRAW, bevel=0)
	m.beam((0.62, -0.5, 0), (0.42, -0.12, 1.3), 0.035, WOOD)
	for s in (-1, 0, 1):
		m.beam((0.42 + 0.06 * s, -0.12, 1.28), (0.4 + 0.07 * s, -0.08, 1.48), 0.018, IRON)


def log_pile(m):
	for row, count in enumerate((4, 3, 2)):
		for i in range(count):
			x = (i - (count - 1) / 2) * 0.36
			z = 0.18 + row * 0.3
			m.lathe([(0.17, -0.8), (0.18, 0), (0.165, 0.8)], ("6a4634", "9a6e50"), sides=8, at=(x, 0.02 * i, z), turn=(90, 20 * i, 0), rough=0.04)
			for s in (-1, 1):
				m.lathe([(0.145, 0), (0.14, 0.012)], ("d8a868", "f0cc90"), sides=8, at=(x, 0.02 * i + s * 0.8, z), turn=(90 * (1 if s < 0 else -1), 0, 0))
	for s in (-1, 1):
		m.beam((s * 0.8, -0.3, 0), (s * 0.76, -0.3, 0.6), 0.07, TIMBER)


def paddock(m):
	for x in (-0.9, 0, 0.9):
		for y in (-0.9, 0.9):
			m.beam((x, y, 0), (x + m.dice.uniform(-0.03, 0.03), y, 0.92), 0.1, WOOD)
	for y in (-0.9, 0.9):
		for z in (0.42, 0.74):
			m.beam((-0.94, y - 0.06, z), (0.94, y - 0.06, z + m.dice.uniform(-0.05, 0.05)), 0.065, PLANK)
	for x in (-0.9, 0.9):
		for z in (0.42, 0.74):
			m.beam((x, -0.94, z), (x, 0.94, z + m.dice.uniform(-0.05, 0.05)), 0.065, PLANK)
	_trough(m, 0.2, 0.45)
	straw(m)


def _trough(m, x, y):
	for s in (-1, 1):
		m.box((1.0, 0.05, 0.26), (x, y + s * 0.18, 0.3), PLANK, turn=(s * -12, 0, 0), bevel=0.15)
		m.box((0.06, 0.4, 0.28), (x + s * 0.48, y, 0.28), WOOD, bevel=0.15)
		m.beam((x + s * 0.36, y - 0.18, 0), (x + s * 0.36, y - 0.12, 0.2), 0.07, WOOD)
		m.beam((x + s * 0.36, y + 0.18, 0), (x + s * 0.36, y + 0.12, 0.2), 0.07, WOOD)
	m.box((0.92, 0.3, 0.04), (x, y, 0.34), ("3c8ca0", "8cd4dc"), bevel=0)
	m.box((0.96, 0.26, 0.04), (x, y, 0.18), TIMBER, bevel=0)


def trough(m):
	_trough(m, -0.15, 0)
	m.lathe([(0.13, 0), (0.17, 0.26)], PLANK, sides=10, at=(0.68, -0.3, 0))
	ring(m, 0.16, 0.17, 0.016, IRON, 10, 0.68, -0.3)
	m.tube([(0.52, -0.3, 0.25, 0.012), (0.6, -0.3, 0.4, 0.012), (0.76, -0.3, 0.4, 0.012), (0.84, -0.3, 0.25, 0.012)], IRON, sides=4, rings=6)


def rune_stone(m):
	m.lathe([(0.46, -0.1), (0.44, 0.3), (0.4, 1.0), (0.36, 1.6), (0.2, 2.05), (0.05, 2.2)], STONE, sides=7, stretch=(1, 0.62), rough=0.07, dye="stone")
	glow = "8fe0ff"
	for path in (((0, 0.5), (0, 1.65)), ((0, 1.6), (0.15, 1.42)), ((0, 1.35), (0.15, 1.17)), ((0, 0.95), (-0.15, 0.78)), ((-0.14, 1.28), (0.0, 1.1))):
		(u0, h0), (u1, h1) = path
		y = lambda h: -0.285 + 0.05 * max(0, h - 0.6) + 0.02
		m.beam((u0, y(h0), h0), (u1, y(h1), h1), 0.035, glow, bevel=0, glow=True)
	for i in range(8):
		a = TAU * i / 8
		m.ball((0.15, 0.13, 0.09), (math.cos(a) * 0.45, math.sin(a) * 0.32, 0.03), STONE if i % 3 else ("3f6a38", "86ac50"), fine=1, rough=0.25)


def stall(m):
	legs(m, 0.78, 0.5, 0.0)
	for x in (-0.8, 0.8):
		m.beam((x, -0.52, 0), (x, -0.52, 1.72), 0.07, WOOD)
		m.beam((x, 0.52, 0), (x, 0.52, 1.95), 0.07, WOOD)
	planks(m, -0.82, 0.82, -0.5, 0.32, 0.76, 4)
	for x in (-0.55, 0.0, 0.55):
		m.box((0.5, 0.05, 0.6), (x, -0.44, 0.42), PLANK, bevel=0.12)
	for i in range(7):
		x = -0.84 + 0.28 * i
		dye = i % 2 == 0
		path = [(x, 0.62, 1.98), (x, 0.05, 1.9), (x, -0.5, 1.74), (x, -0.66, 1.7)]
		for a, b in zip(path, path[1:]):
			m.beam(a, b, (0.275, 0.03), TEAM if dye else LINEN, bevel=0, dye="team" if dye else "")
		m.ball((0.138, 0.018, 0.11), (x, -0.67, 1.66), TEAM if dye else LINEN, fine=1, dye="team" if dye else "")
	for k, (x, paint) in enumerate(((-0.55, ("b02c34", "ec6450")), (-0.02, ("d88a28", "f8c060")), (0.52, ("5a8a3c", "a8cc64")))):
		village.crate(m, x, -0.1, 0.74, 0.4, 3 * k - 3, paint)
	m.beam((-0.75, 0.52, 1.6), (0.75, 0.52, 1.6), 0.03, IRON)
	for x in (-0.45, 0.1, 0.5):
		m.ball((0.07, 0.06, 0.13), (x, 0.5, 1.44), ("8a3c30", "c8705a"), fine=1)


def tavern_table(m):
	planks(m, -0.64, 0.64, -0.34, 0.34, 0.7, 4)
	for s in (-1, 1):
		m.beam((s * 0.46, -0.26, 0), (s * 0.46, 0.2, 0.64), 0.08, WOOD)
		m.beam((s * 0.46, 0.26, 0), (s * 0.46, -0.2, 0.64), 0.08, WOOD)
		planks(m, -0.6, 0.6, s * 0.58 - 0.13, s * 0.58 + 0.13, 0.42, 2)
		for x in (-0.45, 0.45):
			m.beam((x, s * 0.58 - 0.1, 0), (x, s * 0.58, 0.38), 0.07, WOOD)
	mug(m, (-0.35, -0.12, 0.7))
	mug(m, (0.3, 0.14, 0.7), STEEL)
	bottle(m, (0.02, 0.05, 0.7), GLASS, 0.2)
	m.ball((0.1, 0.07, 0.05), (0.12, -0.14, 0.74), BREAD, fine=1)


def training_dummy(m):
	m.beam((-0.4, 0, 0.05), (0.4, 0, 0.05), 0.1, WOOD)
	m.beam((0, -0.34, 0.05), (0, 0.34, 0.05), 0.1, WOOD)
	m.beam((0, 0, 0.05), (0, 0, 1.4), 0.09, TIMBER)
	m.beam((-0.44, 0, 1.16), (0.44, 0, 1.2), 0.07, TIMBER)
	m.ball((0.22, 0.17, 0.33), (0, 0, 0.98), ("a98c63", "e2c998"), fine=2, rough=0.12)
	for z in (0.8, 1.12):
		ring(m, 0.205, z, 0.018, LEATHER, 11)
	m.ball((0.15, 0.15, 0.17), (0, 0, 1.5), ("a98c63", "e2c998"), fine=2, rough=0.08)
	m.lathe([(0.18, 1.56), (0.17, 1.64), (0.1, 1.74), (0.01, 1.78)], STEEL, sides=10)
	for s in (-1, 1):
		m.ball(0.022, (s * 0.055, -0.145, 1.52), COAL, fine=1)
		m.lathe([(0.02, 0), (0.07, 0.1)], STRAW, sides=6, at=(s * 0.42, 0, 1.18), turn=(0, s * 90, 0), rough=0.2)
	m.beam((-0.05, -0.15, 1.44), (0.05, -0.15, 1.45), 0.014, COAL, bevel=0)
	m.lathe([(0.13, 0), (0.12, 0.014)], ("a83440", "d8585c"), sides=10, at=(0, -0.165, 0.98), turn=(90, 0, 0))
	m.lathe([(0.06, 0), (0.055, 0.02)], LINEN, sides=9, at=(0, -0.17, 0.98), turn=(90, 0, 0))


def washing_line(m):
	for s in (-1, 1):
		m.beam((s * 0.85, 0, 0), (s * 0.85, 0, 1.58), 0.07, WOOD)
	m.tube([(-0.85, 0, 1.52, 0.01), (0, 0, 1.42, 0.01), (0.85, 0, 1.52, 0.01)], LINEN, sides=4, rings=6)
	for x, w, h, paint, dye in ((-0.55, 0.34, 0.6, TEAM, "team"), (-0.12, 0.3, 0.42, LINEN, ""), (0.26, 0.26, 0.55, ("3f6a8c", "7cb0c8"), ""), (0.6, 0.26, 0.38, ("c8743c", "f0b070"), "")):
		for i in range(3):
			m.beam((x + w * (i - 1) / 3, -0.015 * (i % 2), 1.44 - h), (x + w * (i - 1) / 3, 0, 1.455), (w / 3, 0.02), paint, bevel=0, dye=dye)
		for s in (-1, 1):
			m.beam((x + s * w * 0.4, 0, 1.43), (x + s * w * 0.4, 0, 1.5), 0.02, PLANK, bevel=0)
	m.lathe([(0.19, 0), (0.24, 0.2)], ("8e6234", "d8a864"), sides=11, at=(0.3, -0.5, 0))
	m.ball((0.2, 0.2, 0.09), (0.3, -0.5, 0.2), LINEN, fine=2, rough=0.4)


def weapon_rack(m):
	for s in (-1, 1):
		m.beam((s * 0.65, 0.16, 0), (s * 0.65, 0.05, 1.25), 0.08, WOOD)
		m.beam((s * 0.65, -0.26, 0), (s * 0.65, 0.02, 0.7), 0.07, WOOD)
	for y, z in ((0.05, 1.12), (-0.16, 0.12)):
		m.beam((-0.69, y, z), (0.69, y, z), 0.08, PLANK)
	for i in range(5):
		x = -0.44 + 0.22 * i
		m.beam((x, -0.14, 0.14), (x + 0.02, 0.02, 1.66), 0.036, WOOD)
		if i % 2 == 0:
			m.lathe([(0.0, -0.02), (0.055, 0.06), (0.0, 0.26)], STEEL, sides=4, at=(x + 0.02, 0.02, 1.66), stretch=(1, 0.35))
		else:
			m.lathe([(0.0, -0.16), (0.16, -0.1), (0.18, 0.08), (0.0, 0.12)], STEEL, sides=7, at=(x + 0.1, 0.02, 1.6), stretch=(0.8, 0.14))
	shield(m, (0.34, -0.25, 0.4), 0.25)


def wheelbarrow(m):
	m.lathe([(0.2, -0.04), (0.22, 0), (0.2, 0.04)], WOOD, sides=12, at=(0, -0.5, 0.22), turn=(0, 90, 0))
	m.beam((-0.16, -0.5, 0.22), (0.16, -0.5, 0.22), 0.045, IRON)
	for s in (-1, 1):
		m.beam((s * 0.14, -0.55, 0.22), (s * 0.28, 0.82, 0.52), 0.055, WOOD)
		m.beam((s * 0.24, 0.35, 0.42), (s * 0.27, 0.42, 0), 0.055, WOOD)
		m.box((0.045, 0.82, 0.25), (s * 0.3, 0.02, 0.52), PLANK, turn=(13, s * 16, 0), bevel=0.15)
	m.box((0.5, 0.78, 0.05), (0, 0.02, 0.4), PLANK, turn=(13, 0, 0), bevel=0.15)
	m.box((0.56, 0.045, 0.27), (0, -0.38, 0.46), PLANK, turn=(24, 0, 0), bevel=0.15)
	for i in range(9):
		a = i * 2.4
		m.ball((0.12, 0.11, 0.09), (math.cos(a) * 0.15, math.sin(a) * 0.22 + 0.02, 0.55 + 0.04 * (i % 3)), ("6e5038", "a07a54"), fine=1, rough=0.3)


THINGS = (antlers, armour_stand, bed, brazier, candle_stand, cauldron, chandelier, chest, chair, fireplace, firewood, hanging_goods, keg_rack, shelf,
	round_table, stool, rug, sconce, straw, sword_rack, tapestry, wall_shelf, wall_shield, war_table, weapon_wall, bar_goods, basket,
	anvil, arrow_barrel, banner_pole, beehives, cart, chopping_block, drying_hides, fire_bowl, fish_rack, forge, grindstone, hay, log_pile, paddock,
	trough, rune_stone, stall, tavern_table, training_dummy, washing_line, weapon_rack, wheelbarrow)
MODELS = {each.__name__: each for each in THINGS}


def make(name):
	m = Model(name, 1300 + list(MODELS).index(name))
	MODELS[name](m)
	m.finish(FOLDER, reach=0.45, angle=38)


if __name__ == "__main__":
	args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [os.getcwd()]
	FOLDER = os.path.join(args[0], OUT)
	os.makedirs(FOLDER, exist_ok=True)
	bpy.ops.wm.read_factory_settings(use_empty=True)
	for name in args[1:] or MODELS:
		make(name)
