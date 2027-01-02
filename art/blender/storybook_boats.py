# The boats in the storybook look: round bellies of overlapping planks, bows that rise high, and sails with the wind in them. Run like storybook.py:
#   blender -b --python art/blender/storybook_boats.py -- <folder of the project> [names...]
# It writes art/models/storybook/boats/<name>.glb, which tools/bake_storybook.gd turns into the meshes of art/models/units.
#
# The waterline is at z = 0 and the bow towards +y (the game's -z). Oars turn about the gunwale.
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
	sys.path.insert(0, HERE)

import bpy  # Before bmesh, which comes with it.
import bmesh
from mathutils import Vector

import storybook_village as village
from storybook_engines import CANVAS, DARK, GOLD, IRON, OAK, PALE, ROPE, SKIN, STEEL, TEAM, cloth, log, pennant, rope
from storybook_kit import TAU, Model, mix, rgb

RED = ("7c2a2a", "c8523e")
TEAL = ("23505c", "4f98a0")
FISH = ("7f9fb8", "dbe8f0")
NET = ("6a7a58", "b4b884")
FLAME = "ffb03c"
OUT = "art/models/storybook/boats"


class Hull:
	"""t runs from the stern (-1) to the bow (1), s from the keel (0) to the gunwale (1)."""

	def __init__(self, long, wide, top, deep, bow=0.5, stern=0.35, point=2.2, blunt=0.0):
		self.long, self.wide, self.top, self.deep, self.bow, self.stern, self.sharp, self.blunt = long, wide, top, deep, bow, stern, point, blunt

	def at(self, t, s):
		full = max(1 - abs(t) ** self.sharp, 0.0) ** 0.62
		if t < 0:
			full = self.blunt + (1 - self.blunt) * full
		high = self.top + (self.bow if t > 0 else self.stern) * abs(t) ** 2.6
		keel = -self.deep * (1 - 0.75 * abs(t) ** 3)
		return Vector((self.wide / 2 * full * (1 - (1 - s) ** 2.3), t * self.long / 2, keel + (high - keel) * s ** 1.2))

	def side(self, y, s=1.0):
		return self.at(y / (self.long / 2), s)

	def inside(self, t, z):
		for k in range(61):
			p = self.at(t, k / 60)
			if p.z >= z:
				return p.x
		return self.at(t, 1.0).x


def hull(m, h, paints, strakes=6, n=16, thick=0.08, rail=TEAM):
	"""Planks that lie over one another like tiles. paints: one for each from the keel up, the last ones for the rest."""
	for side in (-1, 1):
		for j in range(strakes):
			paint = paints[min(j, len(paints) - 1)] if j < strakes - 1 else paints[-1]
			low, high = j / strakes - (0.03 if j else 0), (j + 1) / strakes
			mesh = bmesh.new()
			rows = []
			for i in range(n + 1):
				t = -1 + 2 * i / n
				a, b = h.at(t, max(low, 0)), h.at(t, high)
				a.x += 0.045 if j else 0.0
				inner = [Vector((max(p.x - thick, 0.0), p.y * 0.985, p.z + (0.05 if k == 0 and j == 0 else 0))) for k, p in enumerate((a, b))]
				rows.append([mesh.verts.new((p.x * side, p.y, p.z)) for p in (a, b, inner[1], inner[0])])
			for a, b in zip(rows, rows[1:]):
				for k in range(4):
					q = (a[k], b[k], b[(k + 1) % 4], a[(k + 1) % 4])
					mesh.faces.new(q if side > 0 else q[::-1])
			dark, light = rgb(paint[0]), rgb(paint[1])
			joints = [m.dice.random() for _ in range(5)]
			def wood(at, normal, dark=dark, light=light, joints=joints):
				k = int((at.y / h.long + 0.5) * 4 + joints[4]) % 4
				return mix(dark, light, 0.35 + 0.4 * joints[k])
			m.add(mesh, wood, jitter=0.03)
		# The rail, in the colour of its owner.
		line = [h.at(-1 + 2 * i / 14, 1.0) for i in range(15)]
		m.tube([(p.x * side, p.y, p.z + 0.03, 0.075) for p in line], rail, sides=6, rings=18, dye="team" if rail is TEAM else "")
	if h.blunt:
		points = [h.at(-1, s / 6) for s in range(7)]
		for k, (a, b) in enumerate(zip(points, points[1:])):
			mesh = bmesh.new()
			mesh.faces.new([mesh.verts.new(p) for p in ((-a.x, a.y - 0.03, a.z), (a.x, a.y - 0.03, a.z), (b.x, b.y - 0.03, b.z), (-b.x, b.y - 0.03, b.z))])
			mesh.faces.new([mesh.verts.new(p) for p in ((-b.x, b.y + 0.05, b.z), (b.x, b.y + 0.05, b.z), (a.x, a.y + 0.05, a.z), (-a.x, a.y + 0.05, a.z))])
			m.add(mesh, paints[min(k, len(paints) - 1)])
		top = points[-1]
		m.beam((-top.x, top.y, top.z + 0.03), (top.x, top.y, top.z + 0.03), 0.15, TEAM, dye="team")
	# The keel comes up in front, and behind.
	for way in ((1,) if h.blunt else (1, -1)):
		line = [h.at(way * (0.55 + 0.45 * i / 5), 0.0) for i in range(6)] + [h.at(way, s) for s in (0.35, 0.7, 1.0)]
		m.tube([(0, p.y + way * 0.04, p.z, 0.09) for p in line], DARK, sides=6, rings=14)
	m.beam(h.at(-0.6, 0) * 1.0, h.at(0.6, 0), 0.14, DARK)


def deck(m, h, z, span=0.84, n=12, paint=PALE):
	for i in range(n):
		t0, t1 = -span + 2 * span * i / n, -span + 2 * span * (i + 1) / n
		half = min(h.inside(t0, z), h.inside(t1, z)) - 0.1
		if half > 0.1:
			m.box((half * 2, (t1 - t0) * h.long / 2 - 0.025, 0.07), (0, (t0 + t1) / 2 * h.long / 2, z), paint, bevel=0.15, wobble=0.01)


def sail(m, y, top, wide, tall, belly=0.5, stripes=5, emblem=True, colours=(CANVAS, TEAM)):
	"""Square, and full of wind from behind."""
	def point(u, v):
		full = math.sin(math.pi * (0.06 + 0.88 * u)) * math.sin(math.pi * (0.12 + 0.76 * v))
		return Vector(((u - 0.5) * wide * (1 + 0.1 * v), y + 0.14 + belly * full, top - v * tall + 0.16 * math.sin(math.pi * u) * v))
	for i in range(stripes):
		a, b = i / stripes, (i + 1) / stripes
		paint = colours[i % 2]
		cloth(m, lambda u, v, a=a, b=b: point(a + (b - a) * u, v), 2, 7, paint, "team" if paint is TEAM else "", 0.035)
	log(m, (-wide / 2 - 0.3, y + 0.06, top + 0.06), (wide / 2 + 0.3, y + 0.06, top + 0.06), 0.075, DARK)
	for s in (-1, 1):
		m.ball(0.1, (s * (wide / 2 + 0.3), y + 0.06, top + 0.06), GOLD, fine=1)
	for i in range(6):
		u = (i + 0.5) / 6
		p = point(u, 0.0)
		m.tube([(p.x, y + 0.0, top + 0.13, 0.03), (p.x, y + 0.16, top + 0.03, 0.03), (p.x, y + 0.03, top - 0.06, 0.03)], ROPE, sides=4, rings=4)
	if emblem:
		# A golden sun, sewn on both sides.
		middle = point(0.5, 0.46)
		for d in (0.05, -0.05):
			for k in range(8):
				a = TAU * k / 8
				m.beam(middle + Vector((math.cos(a) * 0.22, d, math.sin(a) * 0.22)), middle + Vector((math.cos(a) * 0.4, d - 0.02, math.sin(a) * 0.4)), (0.07, 0.03), GOLD, bevel=0)
			m.lathe([(0.19, -0.02), (0.19, 0.02)], GOLD, sides=10, at=middle + Vector((0, d, 0)), turn=(90, 0, 0))
	return point


def rigging(m, h, y, low, high, top, wide, tall, fore, aft):
	"""The mast, its ropes, and a flag on it."""
	m.tube([(0, y, low, 0.13), (0, y, (low + high) / 2, 0.11), (0, y, high, 0.075)], DARK, sides=8, rings=5, rough=0.02)
	for z in (low + 0.5, top - 0.35):
		m.lathe([(0.13, -0.05), (0.16, 0.0), (0.13, 0.05)], GOLD, sides=8, at=(0, y, z))
	rope(m, [(0, y, high - 0.1), (0, fore, h.side(fore).z + 0.05)], 0.022)
	rope(m, [(0, y, high - 0.1), (0, aft, h.side(aft).z + 0.05)], 0.022)
	for s in (-1, 1):
		for k in (-0.7, -0.35):
			p = h.side(y + k)
			rope(m, [(s * 0.05, y, high - 0.3), (s * p.x, y + k, p.z + 0.05)], 0.018)
		p = h.side(y - 1.5)
		rope(m, [(s * wide * 0.54, y + 0.2, top - tall), (s * p.x, y - 1.5, p.z + 0.05)], 0.018)
	# Flying forward, with the wind.
	m.ball(0.09, (0, y, high + 0.04), GOLD, fine=1)
	cloth(m, lambda u, v: (0.07 * math.sin(u * 5), y + 0.05 + 0.75 * u, high - 0.05 - 0.34 * v * (1 - 0.75 * u) - 0.1 * u), 5, 2)


def oar(m, h, side, y, long, blade=0.5):
	p = h.side(y)
	lock = Vector((side * p.x, y, p.z + 0.06))
	m.moving("LEG_A" if side < 0 else "LEG_B", lock.z, y, 0.45 if side < 0 else -0.45)
	handle = lock + Vector((-side * 0.5, 0, 0.14))
	tip = lock + Vector((side * long * 0.8, 0, -lock.z - 0.16))
	m.tube([(*handle, 0.05), (*lock, 0.045), (*tip, 0.035)], PALE, sides=6, rings=3)
	way = (tip - lock).normalized()
	m.beam(tip - way * blade * 0.7, tip + way * blade * 0.3, (0.05, 0.2), TEAM, bevel=0.2, dye="team")
	m.moving()
	m.box((0.16, 0.2, 0.14), lock + Vector((0, 0, -0.02)), DARK, bevel=0.2)


def shield(m, h, side, y, r=0.3, team=True):
	p = h.side(y, 0.94)
	at = (side * (p.x + 0.07), y, p.z)
	turn = (0, 90 * side, 0)
	m.lathe([(r, 0.0), (r * 0.98, 0.05), (r * 0.5, 0.1), (0.001, 0.11)], TEAM if team else CANVAS, sides=12, at=at, turn=turn, dye="team" if team else "")
	m.lathe([(r * 1.1, -0.02), (r * 1.13, 0.03), (r * 0.95, 0.07)], DARK, sides=12, at=at, turn=turn, close=(True, False))
	m.ball(r * 0.28, Vector(at) + Vector((side * 0.11, 0, 0)), GOLD, fine=1)
	for k in range(4):
		a = TAU * k / 4 + 0.78
		m.ball(0.03, Vector(at) + Vector((side * 0.07, math.cos(a) * r * 0.72, math.sin(a) * r * 0.72)), IRON, fine=1)


def eye(m, h, side, y, s=0.72, size=0.17):
	"""So that it finds its way."""
	p = h.side(y, s)
	q = h.side(y + 0.1, s)
	slant = math.degrees(math.atan2(p.x - q.x, 0.1))
	m.ball((0.05, size, size * 0.72), (side * (p.x + 0.05), y, p.z), ("e8dcc0", "fffaf0"), fine=2, turn=(0, 0, side * slant))
	m.ball((0.05, size * 0.5, size * 0.5), (side * (p.x + 0.075), y + 0.03, p.z), TEAL, fine=1, turn=(0, 0, side * slant))
	m.ball((0.05, size * 0.24, size * 0.24), (side * (p.x + 0.1), y + 0.04, p.z), "1e1a24", fine=1)


def lantern(m, x, y, z):
	m.beam((x, y, z - 0.5), (x, y, z + 0.1), 0.06, DARK)
	m.lathe([(0.07, 0.0), (0.12, 0.05), (0.1, 0.08)], IRON, sides=6, at=(x, y, z + 0.1))
	m.lathe([(0.09, 0.0), (0.12, 0.12), (0.08, 0.22)], FLAME, sides=6, at=(x, y, z + 0.17), glow=True)
	m.lathe([(0.15, 0.0), (0.05, 0.13), (0.02, 0.2)], IRON, sides=6, at=(x, y, z + 0.37))


# Boats ------------------------------------------------------------------------------------------------------------------

def drakkar(name):
	"""The longship: low in the middle, high at both ends, a dragon in front and its tail behind."""
	import storybook_vikingr as vikingr
	m = Model(name, 1900)
	h = Hull(7.4, 2.15, 0.62, 0.5, 0.95, 0.85, 1.8)
	hull(m, h, (DARK, OAK, OAK, DARK, OAK, RED), 6, 18)
	deck(m, h, 0.14, 0.82, 14)
	for y in (1.5, 0.75, -0.75, -1.5):
		half = h.inside(y / (h.long / 2), 0.4) - 0.06
		m.box((half * 2, 0.24, 0.09), (0, y, 0.42), OAK, bevel=0.15)
	bow, stern = h.at(1, 1), h.at(-1, 1)
	m.tube([(0, bow.y, bow.z - 0.35, 0.15), (0, bow.y + 0.1, bow.z + 0.15, 0.14), (0, bow.y + 0.06, bow.z + 0.6, 0.13)], RED, sides=8, rings=6)
	vikingr.dragon(m, (0, bow.y + 0.03, bow.z + 0.62), (0, 1, 0), 0.92, RED)
	m.tube([(0, stern.y, stern.z - 0.35, 0.15), (0, stern.y - 0.2, stern.z + 0.4, 0.13), (0, stern.y - 0.05, stern.z + 1.0, 0.11), (0, stern.y + 0.35, stern.z + 1.2, 0.09), (0, stern.y + 0.55, stern.z + 0.95, 0.07),
		(0, stern.y + 0.35, stern.z + 0.8, 0.04)], RED, sides=8, rings=14)
	for k in range(4):
		m.lathe([(0.05, 0), (0.005, 0.2)], GOLD, sides=4, at=(0, stern.y - 0.22 + 0.04 * k, stern.z + 0.15 + 0.25 * k), turn=(70, 0, 0))
	sail(m, -0.05, 4.5, 3.3, 2.85, 0.62, 6)
	rigging(m, h, -0.05, 0.1, 5.0, 4.5, 3.3, 2.85, 3.3, -3.3)
	for k, y in enumerate((1.95, 1.2, 0.45, -0.3, -1.05, -1.8)):
		for s in (-1, 1):
			shield(m, h, s, y, 0.3, k % 2 == 0)
	for y in (1.57, 0.82, 0.07, -0.68, -1.43):
		for s in (-1, 1):
			oar(m, h, s, y, 2.5)
	village.barrel(m, 0.3, 2.3, 0.16, 0.2, 0.45)
	m.ball((0.3, 0.25, 0.2), (-0.25, 2.3, 0.32), CANVAS, fine=1, rough=0.2)
	lantern(m, 0.0, -2.75, 1.25)
	m.finish(FOLDER, reach=1.0, angle=38, ground=False)


def war_galley(name):
	"""A ram at the waterline, a ballista over the bow, and a castle behind."""
	m = Model(name, 1910)
	h = Hull(7.4, 2.65, 0.98, 0.62, 0.55, 0.45, 2.3, 0.6)
	hull(m, h, (DARK, DARK, OAK, DARK, TEAL, DARK), 6, 18)
	deck(m, h, 0.32, 0.86, 14)
	m.tube([(0, 2.9, 0.0, 0.3), (0, 3.5, -0.03, 0.27), (0, 3.95, 0.0, 0.16), (0, 4.2, 0.07, 0.03)], ("9a5c2c", "e8a65a"), sides=8, rings=6)
	for y, r in ((3.15, 0.33), (3.5, 0.3)):
		m.lathe([(r * 0.95, -0.06), (r * 1.05, 0.0), (r * 0.95, 0.06)], GOLD, sides=8, at=(0, y, -0.02), turn=(90, 0, 0))
	for s in (-1, 1):
		eye(m, h, s, 2.75, 0.68, 0.2)
	# The castle, where one steers.
	floor = h.top + 0.72
	wide = h.side(-2.7).x
	m.box((wide * 2 + 0.16, 1.75, 0.14), (0, -2.75, floor), OAK, bevel=0.15)
	for s in (-1, 1):
		for k in range(5):
			m.beam((s * (wide + 0.02), -3.5 + 0.38 * k, h.top), (s * (wide + 0.05), -3.5 + 0.38 * k, floor), (0.1, 0.3), OAK if k % 2 else DARK, bevel=0.12)
	for k in range(6):
		x = -wide + 2 * wide * (k + 0.5) / 6
		if abs(x) > 0.3:
			m.beam((x, -1.95, 0.35), (x, -1.95, floor), (2 * wide / 6 - 0.02, 0.1), OAK if k % 2 else DARK, bevel=0.12)
	m.box((0.62, 0.08, 1.15), (0, -1.94, 0.95), RED, bevel=0.1)
	m.ball(0.05, (0.2, -1.88, 0.9), GOLD, fine=1)
	for s in (-1, 1):
		for k in range(4):
			m.box((0.16, 0.3, 0.42), (s * (wide + 0.02), -3.47 + 0.48 * k, floor + 0.27), OAK, bevel=0.2)
		m.beam((s * (wide + 0.06), -3.6, floor + 0.1), (s * (wide + 0.06), -1.9, floor + 0.1), 0.1, TEAM, dye="team")
		lantern(m, s * (wide - 0.1), -3.62, floor + 0.72)
		cloth(m, lambda u, v, s=s: (s * (wide + 0.13), -3.1 + 0.62 * u, floor - 0.02 - 0.62 * v * (1 - 0.25 * abs(u - 0.5))), 3, 3)
	for k in range(4):
		m.box((0.3, 0.16, 0.42), (-0.75 + 0.5 * k, -3.6, floor + 0.27), OAK, bevel=0.2)
	# The ballista on its platform.
	z, y = h.top + 0.3, 2.05
	m.box((1.5, 1.35, 0.13), (0, y, z), PALE, bevel=0.15)
	for sx in (-1, 1):
		for sy in (-1, 1):
			m.beam((sx * 0.6, y + sy * 0.5, 0.35), (sx * 0.6, y + sy * 0.5, z), 0.12, DARK)
	m.lathe([(0.26, 0.0), (0.15, 0.12), (0.13, 0.5)], DARK, sides=8, at=(0, y - 0.05, z + 0.05))
	m.box((0.26, 1.6, 0.2), (0, y + 0.1, z + 0.66), OAK, bevel=0.15)
	for s in (-1, 1):
		m.lathe([(0.11, -0.2), (0.13, 0.0), (0.11, 0.2)], ROPE, sides=8, at=(s * 0.22, y + 0.62, z + 0.68))
		m.tube([(s * 0.2, y + 0.62, z + 0.7, 0.07), (s * 0.65, y + 0.58, z + 0.72, 0.06), (s * 0.95, y + 0.25, z + 0.74, 0.04)], IRON, sides=6, rings=5)
		rope(m, [(s * 0.95, y + 0.25, z + 0.74), (0, y - 0.4, z + 0.8)], 0.02)
	m.tube([(0, y - 0.4, z + 0.82, 0.045), (0, y + 1.0, z + 0.82, 0.045)], PALE, sides=6, rings=1)
	m.lathe([(0.11, 0), (0.0, 0.3)], STEEL, sides=4, at=(0, y + 1.0, z + 0.82), turn=(-90, 0, 0))
	for s in (-1, 1):
		m.box((0.03, 0.3, 0.16), (s * 0.06, y - 0.25, z + 0.86), TEAM, bevel=0, dye="team")
	sail(m, -0.35, 5.35, 3.5, 3.1, 0.66, 5, True, (TEAM, CANVAS))
	rigging(m, h, -0.35, 0.3, 5.9, 5.35, 3.5, 3.1, 3.2, -1.85)
	for k, y in enumerate((1.05, 0.3, -0.45, -1.2)):
		for s in (-1, 1):
			shield(m, h, s, y, 0.31, k % 2 == 0)
	for y in (0.68, -0.08, -0.82, -1.58):
		for s in (-1, 1):
			oar(m, h, s, y, 2.9)
	m.finish(FOLDER, reach=1.0, angle=38, ground=False)


def river_ferry(name):
	"""Broad and friendly, with benches, a ramp in front, and somebody's luggage."""
	m = Model(name, 1920)
	h = Hull(6.0, 2.8, 0.64, 0.42, 0.28, 0.25, 3.2, 0.8)
	hull(m, h, (DARK, OAK, OAK, PALE, TEAL), 5, 16)
	deck(m, h, 0.1, 0.9, 13)
	for s in (-1, 1):
		x = h.side(0, 0.9).x - 0.35
		m.box((0.42, 2.7, 0.09), (s * x, -0.1, 0.46), OAK, bevel=0.15)
		for y in (-1.3, -0.1, 1.1):
			m.box((0.3, 0.14, 0.34), (s * x, y, 0.27), DARK, bevel=0.15)
	# The ramp, drawn up.
	a, b = Vector((0, 2.5, 0.78)), Vector((0, 3.05, 2.05))
	for i in range(5):
		x = -0.56 + 0.28 * i
		m.beam(a + Vector((x, 0, 0)), b + Vector((x, 0, 0)), (0.26, 0.09), PALE if i % 2 else OAK, bevel=0.12)
	for t in (0.2, 0.55, 0.9):
		p = a.lerp(b, t) + Vector((0, 0.07, 0))
		m.beam(p - Vector((0.7, 0, 0)), p + Vector((0.7, 0, 0)), 0.09, DARK)
	for s in (-1, 1):
		rope(m, [b + Vector((s * 0.6, -0.05, 0)), (s * 0.1, -0.2, 3.4)], 0.022)
		m.ball(0.1, a + Vector((s * 0.68, 0, 0)), IRON, fine=1)
	village.crate(m, -0.62, -2.05, 0.13, 0.58, 12)
	village.crate(m, -0.55, -2.1, 0.6, 0.42, -14, ("c83c48", "f08a6a"))
	village.barrel(m, 0.15, -2.15, 0.13, 0.26, 0.62)
	m.ball((0.3, 0.26, 0.24), (0.78, -1.95, 0.32), CANVAS, fine=2, rough=0.15)
	m.ball((0.25, 0.25, 0.2), (0.75, -1.5, 0.28), ("a88a54", "e4cc90"), fine=2, rough=0.15)
	m.lathe([(0.24, 0.0), (0.26, 0.26), (0.14, 0.34)], ("8a6434", "e2bd72"), sides=10, at=(0.25, -1.55, 0.13))
	# It is steered from behind.
	m.tube([(0.55, -2.45, 1.25, 0.05), (0.8, -3.0, 0.72, 0.055), (1.05, -3.55, -0.1, 0.05)], PALE, sides=6, rings=4)
	m.beam((0.98, -3.4, 0.12), (1.14, -3.75, -0.42), (0.06, 0.3), OAK, bevel=0.2)
	sail(m, -0.2, 4.0, 3.0, 2.4, 0.55, 5)
	rigging(m, h, -0.2, 0.1, 4.5, 4.0, 3.0, 2.4, 2.4, -2.7)
	lantern(m, -1.0, -2.75, 1.25)
	for y in (0.75, -0.15, -1.05):
		for s in (-1, 1):
			oar(m, h, s, y, 2.4)
	for s in (-1, 1):
		for y in (1.2, -1.6):
			p = h.side(y, 0.8)
			m.lathe([(0.1, -0.1), (0.17, -0.06), (0.19, 0.0), (0.17, 0.06), (0.1, 0.1)], ROPE, sides=10, at=(s * (p.x + 0.1), y, p.z), turn=(0, 90, 0))
	m.finish(FOLDER, reach=1.0, angle=38, ground=False)


def fishing_skiff(name):
	"""One sail with patches on it, one patient fisher, and supper in a basket."""
	m = Model(name, 1930)
	h = Hull(3.5, 1.5, 0.46, 0.34, 0.34, 0.16, 2.0, 0.55)
	hull(m, h, (DARK, OAK, TEAL, CANVAS), 4, 12, 0.06)
	deck(m, h, 0.05, 0.82, 8)
	for y in (0.72, -0.62):
		half = h.inside(y / (h.long / 2), 0.32) - 0.05
		m.box((half * 2, 0.24, 0.07), (0, y, 0.33), PALE, bevel=0.15)
	point = sail(m, 0.3, 2.55, 1.5, 1.5, 0.34, 3, False, (CANVAS, ("c8a878", "ead0a0")))
	for u, v, paint in ((0.72, 0.62, RED), (0.3, 0.3, TEAL)):
		p = point(u, v)
		for d in (0.035, -0.035):
			m.box((0.3, 0.02, 0.27), p + Vector((0, d, 0)), paint, bevel=0, turn=(0, 9, 0))
	m.tube([(0, 0.3, 0.05, 0.075), (0, 0.3, 2.8, 0.05)], DARK, sides=7, rings=3)
	m.ball(0.06, (0, 0.3, 2.84), GOLD, fine=1)
	rope(m, [(0, 0.3, 2.7), (0, 1.66, 0.8)], 0.015)
	rope(m, [(0.8, 0.45, 1.05), (0.62, -0.8, 0.55)], 0.013)
	# The fisher sits and waits. There is no hurry.
	y = -0.62
	m.lathe([(0.25, 0.36), (0.27, 0.5), (0.22, 0.8), (0.12, 0.95)], TEAM, sides=10, at=(0, y, 0), dye="team")
	m.ball((0.16, 0.16, 0.17), (0, y + 0.02, 1.08), SKIN, fine=2)
	m.ball((0.15, 0.11, 0.13), (0, y + 0.08, 1.0), ("b8b0a8", "f0ece4"), fine=1, rough=0.2)
	m.ball(0.035, (0, y + 0.18, 1.1), SKIN, fine=1)
	for s in (-1, 1):
		m.ball(0.02, (s * 0.06, y + 0.165, 1.13), "1e1a24", fine=1)
		m.tube([(s * 0.1, y + 0.1, 0.42, 0.1), (s * 0.14, y + 0.42, 0.42, 0.09), (s * 0.14, y + 0.48, 0.12, 0.08)], ("4a5468", "76849c"), sides=6, rings=5)
		m.tube([(s * 0.2, y, 0.8, 0.08), (s * 0.3, y + 0.2, 0.64, 0.07), (0.25 + 0.03 * s, y + 0.38 + 0.06 * s, 0.68, 0.06)], TEAM, sides=6, rings=5, dye="team")
		m.ball(0.06, (0.25 + 0.03 * s, y + 0.4 + 0.06 * s, 0.68), SKIN, fine=1)
	m.lathe([(0.34, 0.0), (0.33, 0.03), (0.17, 0.09), (0.13, 0.22), (0.02, 0.25)], ("8a6434", "e2bd72"), sides=12, at=(0, y, 1.17))
	m.lathe([(0.175, 0.07), (0.16, 0.12)], RED, sides=12, at=(0, y, 1.17))
	m.tube([(0.2, y + 0.15, 0.58, 0.03), (0.6, y + 0.95, 1.2, 0.022), (1.0, y + 1.6, 1.5, 0.012)], ("8a6434", "c89a5c"), sides=5, rings=5)
	rope(m, [(1.0, y + 1.6, 1.5), (1.14, y + 1.72, 0.02)], 0.008)
	m.ball(0.05, (1.14, y + 1.72, 0.03), ("c83c48", "ff8a70"), fine=1)
	# Nets, and a basket.
	m.ball((0.34, 0.26, 0.15), (-0.05, 1.12, 0.22), NET, fine=2, rough=0.35, grain=3)
	for i in range(5):
		m.ball(0.05, (-0.25 + 0.1 * i, 1.05 + 0.08 * (i % 2), 0.37 - 0.03 * (i % 2)), ("c87838", "f0b060"), fine=1)
	m.lathe([(0.16, 0.0), (0.22, 0.26), (0.2, 0.26)], ("8a6434", "e2bd72"), sides=10, at=(-0.36, -0.05, 0.08))
	for i in range(4):
		m.tube([(-0.5 + 0.08 * i, -0.18, 0.34, 0.01), (-0.46 + 0.06 * i, -0.04, 0.4 + 0.02 * i, 0.055), (-0.42 + 0.05 * i, 0.12, 0.36, 0.015)], FISH, sides=5, rings=4)
	m.finish(FOLDER, reach=0.7, angle=38, ground=False)


MODELS = {"drakkar": drakkar, "war_galley": war_galley, "river_ferry": river_ferry, "fishing_skiff": fishing_skiff}

if __name__ == "__main__":
	args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [os.getcwd()]
	FOLDER = os.path.join(args[0], OUT)
	os.makedirs(FOLDER, exist_ok=True)
	bpy.ops.wm.read_factory_settings(use_empty=True)
	for name in args[1:] or MODELS:
		MODELS[name](name)
