# Siege engines and wagons in the storybook look: thick rounded timbers, iron that has been hammered, rope, hides and bright cloth. Run
# like storybook.py:
#   blender -b --python art/blender/storybook_engines.py -- <folder of the project> [names...]
# It writes art/models/storybook/engines/<name>.glb, and fittings/ for what stands on walls. tools/bake_storybook.gd turns them into the
# meshes of art/models/units and art/models/buildings.
#
# The front is towards +y (the game's -z), the way units walk. What people climb, stand on or shoot from is where siege.py had it: some
# are drawn by the same plans, with other timber (see redrawn()).
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
	sys.path.insert(0, HERE)

import bpy  # Before bmesh, which comes with it.
import bmesh
from mathutils import Vector

from storybook_kit import TAU, Model

OAK = ("6a4630", "a9774c")
DARK = ("4a322a", "7a5440")
PALE = ("a47a4c", "dcb67c")
IRON = ("3c4250", "7e8899")
STEEL = ("7c8a9c", "d2dce6")
BRONZE = ("9a5c2c", "e0a05a")
GOLD = ("c8862c", "ffd872")
ROPE = ("a88a54", "e4cc90")
HIDE = ("7a5040", "b8805a")
CANVAS = ("d2bc94", "fff0cc")
ROCK = ("6a7080", "b4b8bc")
OX = ("7a4a34", "b87a50")
SKIN = ("c48a6a", "f0c09a")
DARKNESS = "1e1a24"
FLAME = "ffb03c"
TEAM = ("d8d8d8", "ffffff")
OUT = "art/models/storybook"


# Parts ------------------------------------------------------------------------------------------------------------------

def wheel(m, x, y, r, wide=0.14, spokes=6, turns=True, paint=OAK, solid=False):
	"""Stands on the ground at x, y and turns when it rolls."""
	c = Vector((x, y, r))
	if turns:
		m.moving("WHEEL", r, y, 2.4 / r)
	at = lambda a, far, aside=0.0: c + Vector((aside, math.cos(a) * far, math.sin(a) * far))
	n = 12
	s = 1 if x > 0 else -1
	for k in range(n):
		a, b = TAU * k / n, TAU * (k + 1) / n
		m.beam(at(a, r * 0.84), at(b, r * 0.84), (wide, r * 0.24), paint, bevel=0.2, wobble=0.03)
		m.beam(at(a, r * 0.98), at(b, r * 0.98), (wide * 0.7, 0.05), IRON, bevel=0.1, wobble=0)
	if solid:
		m.lathe([(r * 0.8, -wide * 0.3), (r * 0.8, wide * 0.3)], paint, sides=12, at=c, turn=(0, 90, 0))
		for h in (-0.4, 0.4):
			m.beam(at(0.2, r * 0.7, s * wide * 0.36) + Vector((0, 0, h * r)), at(math.pi - 0.2, r * 0.7, s * wide * 0.36) + Vector((0, 0, h * r)), (0.05, 0.09), IRON)
	else:
		for k in range(spokes):
			a = TAU * (k + 0.5) / spokes
			m.beam(at(a, 0.05), at(a, r * 0.8), (wide * 0.5, r * 0.15), PALE, bevel=0.25)
	m.lathe([(r * 0.2, -wide * 0.75), (r * 0.27, 0.0), (r * 0.2, wide * 0.75)], DARK, sides=9, at=c, turn=(0, 90, 0))
	m.ball((wide * 0.45, r * 0.15, r * 0.15), c + Vector((s * wide * 0.72, 0, 0)), GOLD, fine=1)
	m.moving()


def cloth(m, point, cols, rows, paint=TEAM, dye="team", thick=0.03):
	"""A surface through point(u, v), seen from both sides."""
	mesh = bmesh.new()
	grid = [[Vector(point(c / cols, r / rows)) for r in range(rows + 1)] for c in range(cols + 1)]
	def out(c, r):
		# Away from the cloth where it is, or the two sides of a curved one would cross.
		across = grid[min(c + 1, cols)][r] - grid[max(c - 1, 0)][r]
		along = grid[c][min(r + 1, rows)] - grid[c][max(r - 1, 0)]
		way = across.cross(along)
		if way.length < 1e-6:
			way = (grid[1][0] - grid[0][0]).cross(grid[0][1] - grid[0][0])
		return way.normalized() * thick / 2
	for side in (1, -1):
		made = [[mesh.verts.new(p + out(c, r) * side) for r, p in enumerate(line)] for c, line in enumerate(grid)]
		for a, b in zip(made, made[1:]):
			for r in range(rows):
				q = (a[r], b[r], b[r + 1], a[r + 1])
				mesh.faces.new(q if side > 0 else q[::-1])
	m.add(mesh, paint, dye=dye)


def band(m, start, end, t, r, paint=IRON, wide=0.07):
	"""A ring of iron or rope around something round that goes from start to end."""
	start, end = Vector(start), Vector(end)
	way = (end - start).normalized()
	at = start.lerp(end, t)
	m.tube([(*(at - way * wide), r), (*(at - way * wide * 0.5), r * 1.12), (*(at + way * wide * 0.5), r * 1.12), (*(at + way * wide), r)], paint, sides=9, rings=3)


def log(m, a, b, r, paint=OAK, r2=None, sides=8):
	m.tube([(*a, r), (*Vector(a).lerp(Vector(b), 0.5), ((r2 or r) + r) / 2 * 1.02), (*b, r2 or r)], paint, sides=sides, rings=3, rough=0.03)


def rope(m, points, r=0.025):
	m.tube([(*p, r) for p in points], ROPE, sides=5, rings=max(2, len(points) * 2))


def pennant(m, x, y, z, long=0.6, tall=0.4):
	m.tube([(x, y, z - 0.2, 0.035), (x, y, z + tall + 0.15, 0.025)], DARK, sides=5, rings=2)
	m.ball(0.06, (x, y, z + tall + 0.18), GOLD, fine=1)
	cloth(m, lambda u, v: (x + 0.07 * math.sin(u * 5), y - 0.03 - long * u, z + tall - tall * v * (1 - 0.6 * u) - tall * 0.3 * u), 4, 2)


def shield(m, at, out, r=0.3):
	"""Round, on something upright; out is the way it looks, along x or y."""
	out = Vector(out)
	turn = (0, 90 * out.x, 0) if out.x else (-90 * out.y, 0, 0)
	m.lathe([(r, 0.0), (r * 0.98, 0.05), (r * 0.5, 0.09), (0.001, 0.1)], TEAM, sides=12, at=at, turn=turn, dye="team")
	m.lathe([(r * 1.1, -0.02), (r * 1.12, 0.03), (r * 0.94, 0.065)], IRON, sides=12, at=at, turn=turn, close=(True, False))
	m.ball(r * 0.25, Vector(at) + out * 0.11, GOLD, fine=1)


def ox(m, x, y, s=1.0, coat=OX):
	"""Shaggy and patient. y is where its hips are; it looks along +y."""
	at = lambda a, b, c: (x + a * s, y + b * s, c * s)
	for sx, sy, part in ((-1, 0.02, "LEG_A"), (1, 0.02, "LEG_B"), (-1, 1.02, "LEG_B"), (1, 1.02, "LEG_A")):
		m.moving(part, 0.72 * s, y + sy * s, 0.5)
		m.tube([(*at(sx * 0.2, sy, 0.86), 0.19 * s), (*at(sx * 0.23, sy + 0.03, 0.52), 0.14 * s), (*at(sx * 0.23, sy, 0.3), 0.1 * s), (*at(sx * 0.23, sy, 0.13), 0.105 * s)], coat, sides=8, rings=6)
		m.tube([(*at(sx * 0.23, sy, 0.15), 0.1 * s), (*at(sx * 0.23, sy + 0.04, 0.0), 0.13 * s)], DARK, sides=8, rings=2)
	m.moving()
	body = lambda middle, normal: tuple(c * (0.86 + 0.22 * min(1.0, max(0.0, (middle.z / s - 0.5) / 0.8))) for c in _mixed(coat, (middle.z / s - 0.45) / 0.9))
	m.clump([(*at(0, 0.0, 0.94), 0.36 * s), (*at(0, 0.35, 0.9), 0.4 * s), (*at(0, 0.75, 0.94), 0.42 * s), (*at(0, 1.05, 1.02), 0.4 * s), (*at(0, 1.1, 1.22), 0.24 * s), (*at(0, 1.36, 1.04), 0.27 * s),
		(*at(0, 1.58, 1.0), 0.21 * s)], body, 460, voxel=0.06 * s, rough=0.03, grain=3.0)
	# Its head hangs a little.
	m.clump([(*at(0, 1.66, 1.02), 0.2 * s), (*at(0, 1.82, 0.9), 0.16 * s), (*at(0, 1.94, 0.79), 0.13 * s)], coat, 170, voxel=0.045 * s, rough=0.02)
	m.ball((0.13 * s, 0.1 * s, 0.1 * s), at(0, 2.01, 0.75), ("d8b498", "f6dcc0"), fine=2)
	for k in (-1, 1):
		m.ball(0.022 * s, at(k * 0.05, 2.1, 0.77), DARKNESS, fine=1)
		m.ball(0.035 * s, at(k * 0.145, 1.82, 0.98), DARKNESS, fine=1)
		m.tube([(*at(k * 0.1, 1.64, 1.16), 0.06 * s), (*at(k * 0.3, 1.66, 1.2), 0.05 * s), (*at(k * 0.43, 1.74, 1.34), 0.035 * s), (*at(k * 0.4, 1.8, 1.5), 0.006 * s)], ("d8c8a8", "fff4dc"), sides=6, rings=7)
		m.ball((0.13 * s, 0.04 * s, 0.07 * s), at(k * 0.27, 1.6, 1.06), coat, fine=1, turn=(0, k * 20, 0))
	for i in range(5):
		m.ball((0.07 * s, 0.07 * s, 0.1 * s), at((i - 2) * 0.05, 1.68 + 0.02 * (i % 2), 1.18 - 0.03 * (i % 2)), ("5c3426", "9a6040"), fine=1)
	m.tube([(*at(0, -0.32, 1.05), 0.05 * s), (*at(0, -0.42, 0.8), 0.03 * s), (*at(0, -0.38, 0.5), 0.025 * s)], coat, sides=5, rings=5)
	m.ball((0.06 * s, 0.06 * s, 0.11 * s), at(0, -0.38, 0.42), DARK, fine=1)


def _mixed(pair, t):
	from storybook_kit import mix, rgb
	return mix(rgb(pair[0]), rgb(pair[1]), t)


# Engines ----------------------------------------------------------------------------------------------------------------

def wagon(name):
	"""An ox before a wagon with a cover that has seen some weather, and everything a town needs hanging from it."""
	m = Model(name, 901)
	ox(m, 0, 0.72, 1.0)
	# The yoke, with a bell.
	m.tube([(-0.5, 1.98, 1.3, 0.06), (-0.2, 2.0, 1.44, 0.085), (0, 2.0, 1.38, 0.08), (0.2, 2.0, 1.44, 0.085), (0.5, 1.98, 1.3, 0.06)], DARK, sides=7, rings=10)
	m.lathe([(0.075, 0.0), (0.06, 0.06), (0.03, 0.12)], GOLD, sides=8, at=(0, 2.24, 0.68))
	for s in (-1, 1):
		m.tube([(s * 0.47, 2.0, 1.28, 0.05), (s * 0.5, 1.2, 0.98, 0.05), (s * 0.5, 0.45, 0.72, 0.055)], PALE, sides=6, rings=6)
		rope(m, [(s * 0.16, 2.0, 1.4), (s * 0.24, 2.06, 1.1), (s * 0.1, 2.1, 0.88)])
	# The bed curves up at its ends, like a boat.
	for i in range(7):
		m.box((0.155, 2.1, 0.1), (-0.48 + 0.16 * i, -0.3, 0.68), OAK, bevel=0.15)
	for s in (-1, 1):
		for j in range(2):
			m.tube([(s * (0.6 + 0.05 * j), -1.42, 0.92 + 0.2 * j, 0.1), (s * (0.6 + 0.05 * j), -0.9, 0.84 + 0.2 * j, 0.1), (s * (0.6 + 0.05 * j), -0.3, 0.82 + 0.2 * j, 0.1), (s * (0.6 + 0.05 * j), 0.3, 0.84 + 0.2 * j, 0.1),
				(s * (0.6 + 0.05 * j), 0.82, 0.92 + 0.2 * j, 0.1)], (PALE, OAK)[j], sides=6, rings=8, flat=0.45)
		for y in (-1.2, -0.3, 0.6):
			m.beam((s * 0.68, y, 0.6), (s * 0.74, y, 1.2), 0.1, DARK)
	for y, h in ((-1.38, 1.0), (0.78, 0.98)):
		m.box((1.2, 0.1, 0.42), (0, y, h - 0.06), PALE, bevel=0.15)
		m.box((1.3, 0.12, 0.09), (0, y, h + 0.18), DARK, bevel=0.2)
	for y, r in ((0.34, 0.4), (-0.95, 0.5)):
		m.beam((-0.78, y, r), (0.78, y, r), 0.12, DARK)
		for s in (-1, 1):
			wheel(m, s * 0.8, y, r, 0.13, 6)

	def cover(u, v, out=0.0):
		y = -1.5 + 2.28 * u
		hoop = abs(math.sin(u * math.pi * 4))
		lean = 0.1 * (2 * u - 1) ** 2
		r = 0.72 - 0.07 * hoop + out + lean * 0.6
		a = math.pi * (v * 1.1 - 0.05)
		return Vector((math.cos(a) * r, y + 0.12 * (2 * u - 1) * math.sin(a), 1.12 + math.sin(a) * (r * 1.12 + lean)))

	cloth(m, cover, 16, 10, CANVAS, "", 0.04)
	for k in range(5):
		m.tube([(*cover(k / 4, v / 8, 0.0), 0.045) for v in range(9)], ROPE if k % 4 else DARK, sides=5, rings=12)
	for u in (0.37, 0.62):
		cloth(m, lambda a, b, u=u: cover(u + (a - 0.5) * 0.17, b, 0.035), 3, 10)
	# Patches, and what hangs from it.
	cloth(m, lambda a, b: cover(0.08 + 0.1 * a, 0.2 + 0.14 * b, 0.03), 2, 2, HIDE, "")
	cloth(m, lambda a, b: cover(0.84 + 0.1 * a, 0.68 + 0.12 * b, 0.03), 2, 2, ("b05a48", "e08a68"), "")
	m.lathe([(0.17, -0.27), (0.22, 0.0), (0.17, 0.27)], OAK, sides=10, at=(-0.26, -1.15, 1.12))
	for z in (-0.16, 0.16):
		m.lathe([(0.215, -0.03), (0.225, 0.0), (0.215, 0.03)], IRON, sides=10, at=(-0.26, -1.15, 1.12 + z))
	for a, b, c in ((0.24, -1.1, 0.95), (0.1, -0.95, 1.2), (0.42, -0.9, 1.05)):
		m.ball((0.2, 0.18, 0.17), (a, b, c), ("b8945c", "ecd29a"), fine=2, rough=0.15)
	m.lathe([(0.0, 0.0), (0.14, 0.02), (0.17, 0.14), (0.15, 0.13)], IRON, sides=9, at=(-0.84, -0.3, 0.72), turn=(0, -80, 0))
	rope(m, [(0.82, -0.05, 1.1), (0.86, 0.02, 0.92), (0.84, 0.14, 0.82), (0.84, 0.24, 0.95), (0.82, 0.16, 1.08), (0.82, -0.05, 1.1)], 0.035)
	lantern(m, 0.62, 0.95, 1.16)
	# The driver, in a hood, half asleep.
	m.box((0.95, 0.3, 0.09), (0, 0.72, 1.16), DARK, bevel=0.15)
	m.lathe([(0.24, 0.0), (0.23, 0.18), (0.17, 0.4), (0.1, 0.5)], ("5a5a68", "9a90a0"), sides=10, at=(0, 0.74, 1.18))
	m.lathe([(0.25, 0.0), (0.22, 0.08), (0.1, 0.17)], TEAM, sides=10, at=(0, 0.74, 1.5), dye="team")
	m.ball((0.125, 0.13, 0.14), (0, 0.79, 1.76), SKIN, fine=2)
	m.ball(0.03, (0, 0.92, 1.75), ("d08868", "f0a888"), fine=1)
	m.ball((0.09, 0.07, 0.1), (0, 0.87, 1.67), ("8a8078", "d8d0c0"), fine=1)
	m.lathe([(0.27, 0.0), (0.24, 0.03), (0.13, 0.05), (0.12, 0.14), (0.03, 0.22)], ("b08a40", "ecd080"), sides=11, at=(0, 0.79, 1.83), turn=(-8, 4, 0))
	for s in (-1, 1):
		m.tube([(s * 0.2, 0.76, 1.54, 0.075), (s * 0.25, 0.92, 1.36, 0.07), (s * 0.12, 1.08, 1.38, 0.05)], ("5a5a68", "9a90a0"), sides=7, rings=5)
		m.ball(0.055, (s * 0.1, 1.12, 1.39), SKIN, fine=1)
		m.tube([(s * 0.1, 0.84, 1.22, 0.09), (s * 0.13, 1.08, 1.2, 0.08), (s * 0.13, 1.14, 0.94, 0.07), (s * 0.13, 1.22, 0.9, 0.06)], DARK, sides=7, rings=6)
		rope(m, [(s * 0.1, 1.12, 1.4), (s * 0.2, 1.7, 1.26), (s * 0.15, 2.4, 1.0)], 0.013)
	m.finish(ENGINES, reach=0.8, angle=35)


def lantern(m, x, y, z):
	m.beam((x, y - 0.25, z + 0.34), (x, y + 0.08, z + 0.34), 0.035, IRON, bevel=0)
	m.lathe([(0.09, 0.0), (0.1, 0.03), (0.08, 0.04)], IRON, sides=6, at=(x, y, z))
	m.lathe([(0.07, 0.04), (0.08, 0.13), (0.06, 0.2)], FLAME, sides=6, at=(x, y, z), glow=True)
	m.lathe([(0.1, 0.2), (0.03, 0.3), (0.02, 0.34)], IRON, sides=6, at=(x, y, z))


def catapult(name):
	"""A bucket on a stubborn arm, and a skein as thick as a thigh."""
	m = Model(name, 905)
	for s in (-1, 1):
		m.beam((s * 0.5, -1.35, 0.5), (s * 0.5, 1.1, 0.56), 0.24, OAK)
		m.ball((0.13, 0.08, 0.13), (s * 0.5, 1.14, 0.56), IRON, fine=1)
		m.beam((s * 0.5, 0.5, 0.55), (s * 0.5, 0.32, 1.62), 0.2, DARK)
		m.beam((s * 0.5, -0.55, 0.6), (s * 0.5, 0.3, 1.45), 0.14, PALE)
		shield(m, (s * 0.63, 0.1, 1.02), (s, 0, 0), 0.27)
		for y, r in ((0.75, 0.38), (-0.95, 0.38)):
			wheel(m, s * 0.74, y, r, 0.16, 6, solid=True)
		# The skein's rings.
		m.lathe([(0.2, -0.05), (0.24, 0.0), (0.2, 0.05)], BRONZE, sides=10, at=(s * 0.36, 0.1, 0.68), turn=(0, 90, 0))
	for y, z in ((-1.2, 0.5), (0.95, 0.52)):
		m.beam((-0.66, y, z), (0.66, y, z), 0.2, DARK)
	m.beam((-0.64, 0.34, 1.62), (0.64, 0.34, 1.62), 0.22, DARK)
	m.ball((0.3, 0.13, 0.15), (0, 0.24, 1.62), HIDE, fine=2)
	for t in (-0.24, 0.24):
		band(m, (-0.5, 0.24, 1.62), (0.5, 0.24, 1.62), 0.5 + t, 0.15, ROPE, 0.05)
	m.tube([(-0.44, 0.1, 0.68, 0.17), (0, 0.1, 0.68, 0.13), (0.44, 0.1, 0.68, 0.17)], ROPE, sides=10, rings=8, twist=3.0, rough=0.08)
	m.tube([(-0.5, -0.95, 0.82, 0.1), (0.5, -0.95, 0.82, 0.1)], PALE, sides=8, rings=3)
	for s in (-1, 1):
		for a in (0, 1):
			m.beam((s * 0.56, -0.95 - 0.28 * a, 0.82 - 0.28 * (1 - a)), (s * 0.56, -0.95 + 0.28 * a, 0.82 + 0.28 * (1 - a)), 0.055, DARK)
		pennant(m, s * 0.5, 0.34, 1.78, 0.4, 0.26) if s > 0 else None
	# Hauled down to the back, ready.
	m.moving("ARM", 0.65, 0.1, -1.1)
	base, tip = (0, 0.1, 0.68), (0, -1.05, 1.28)
	log(m, base, tip, 0.11, PALE, 0.08)
	for t in (0.35, 0.6, 0.85):
		band(m, base, tip, t, 0.1, IRON, 0.05)
	m.lathe([(0.06, -0.12), (0.22, -0.03), (0.29, 0.1), (0.25, 0.1), (0.1, 0.02)], DARK, sides=10, at=(0, -1.12, 1.36), turn=(20, 0, 0))
	m.ball(0.22, (0, -1.14, 1.5), ROCK, fine=2, rough=0.25, grain=1.6)
	m.moving()
	for a, b in ((0.16, 0.85), (-0.12, 0.72), (0.02, 0.95)):
		m.ball(0.14, (a, b - 0.2, 0.68), ROCK, fine=1, rough=0.25)
	m.finish(ENGINES, reach=0.8, angle=35)


def ram(name):
	"""A roof like an upturned boat over a great log with a beast's head of iron."""
	m = Model(name, 907)
	for s in (-1, 1):
		m.beam((s * 0.66, -1.3, 0.5), (s * 0.66, 1.42, 0.5), 0.2, DARK)
		for y in (-1.15, 0.05, 1.25):
			m.beam((s * 0.66, y, 0.5), (s * 0.5, y, 1.35), 0.14, OAK)
			m.beam((s * 0.52, y, 1.3), (0, y, 2.0), 0.13, OAK)
		for y in (-0.85, 0.95):
			wheel(m, s * 0.78, y, 0.38, 0.16, 6, solid=True)

		def roof(u, v, out=0.0, s=s):
			t = 2 * u - 1
			return Vector((s * (0.92 * (1 - v) + 0.1 * math.sin(math.pi * v) + out * 0.8), -1.5 + 3.1 * u + 0.1 * t * v, 1.02 + 1.05 * v + 0.14 * t * t * v + out * 0.6))

		cloth(m, lambda u, v: roof(u if s > 0 else 1 - u, v), 8, 4, DARK, "", 0.05)
		# Wet hides over planks, in the owner's colours, and laced.
		n = 5
		for i in range(n):
			for j in range(2):
				u0, v0 = i / n, j * 0.47

				def hide(a, b, u0=u0, v0=v0, i=i, j=j):
					return roof(u0 + (a if s > 0 else 1 - a) * 0.215, v0 + b * 0.52, 0.06 + 0.05 * (1 - b) + 0.02 * math.sin(math.pi * a))
				cloth(m, hide, 3, 3, TEAM if (i + j) % 2 == 0 else HIDE, "team" if (i + j) % 2 == 0 else "", 0.04)
		for y in (-1.3, -0.4, 0.5, 1.4):
			m.ball(0.045, roof((y + 1.5) / 3.1, 0.04, 0.16), GOLD, fine=1)
	m.tube([(0, -1.68, 2.26, 0.09), (0, -0.8, 2.12, 0.1), (0, 0.05, 2.08, 0.1), (0, 0.9, 2.12, 0.1), (0, 1.75, 2.28, 0.09)], DARK, sides=7, rings=10)
	for y in (-1.25, 1.35):
		m.beam((-0.7, y, 0.5), (0.7, y, 0.5), 0.16, DARK)
	# The log hangs in ropes.
	m.moving("ARM", 2.0, 0.0, 0.35)
	a, b = (0, -1.3, 0.86), (0, 1.45, 0.86)
	m.tube([(*a, 0.19), (0, 0, 0.86, 0.21), (*b, 0.2)], PALE, sides=10, rings=6, rough=0.04)
	for t in (0.12, 0.35, 0.65, 0.84):
		band(m, a, b, t, 0.2, IRON if t != 0.35 and t != 0.65 else ROPE)
	for y in (-0.34, 0.49):
		for s in (-1, 1):
			rope(m, [(s * 0.2, y, 0.9), (s * 0.12, y, 1.5), (0, y, 1.98)], 0.03)
	m.clump([(0, 1.5, 0.88, 0.25), (0, 1.68, 0.84, 0.2), (0, 1.84, 0.76, 0.14)], IRON, 150, voxel=0.06, rough=0.03)
	for s in (-1, 1):
		m.tube([(s * 0.14, 1.5, 1.04, 0.075), (s * 0.34, 1.42, 1.1, 0.07), (s * 0.42, 1.56, 0.94, 0.055), (s * 0.34, 1.7, 0.84, 0.03), (s * 0.3, 1.72, 0.92, 0.008)], BRONZE, sides=7, rings=10)
		m.ball(0.035, (s * 0.13, 1.74, 0.93), FLAME, fine=1)
	m.moving()
	pennant(m, 0, -1.4, 2.3, 0.5, 0.3)
	m.finish(ENGINES, reach=0.9, angle=35)


# After the plans of siege.py --------------------------------------------------------------------------------------------

class _Piece:
	"""Something a plan has asked for. It is made at the end, when it is known what it moves with."""
	def __init__(self, name, make):
		self.name, self.make, self.part = name, make, None


def redrawn(plan, seed, folder, thicker=1.25, more=None):
	"""Draws what a function of siege.py does with its boxes and rods as rounded timbers and hammered iron."""
	def made(name):
		import siege
		m = Model(name, seed)
		pieces = []

		class data:
			objects = pieces

		class fake:
			pass
		fake.data = data
		paints = {"wood": OAK, "dark_wood": DARK, "light_wood": PALE, "stone": ROCK, "pale_stone": ("848a98", "ccccc4"), "dark_stone": ("545a6c", "8e94a0"), "canvas": CANVAS, "cloth": CANVAS, "rope": ROPE,
			"hide": HIDE, "dark_hide": DARK, "leather": ("5c3c34", "94604a"), "iron": IRON, "dark_iron": ("343a48", "687284"), "steel": STEEL, "bronze": BRONZE, "pale_bronze": ("b87838", "f4bc70"), "gold": GOLD,
			"ember": FLAME, "oil": ("4a2c14", "a86a20"), "hollow": DARKNESS, "team": TEAM, "team_dark": ("b4b4b4", "d0d0d0"), "thatch": ("8a6434", "e2bd72"), "horn": ("d8c8a8", "fff4dc"), "skin": SKIN}
		more_of = lambda paint: {"glow": paint == "ember", "dye": "team" if paint.startswith("team") else ""}

		def put(name, make):
			pieces.append(_Piece(name, make))
			return pieces[-1]

		def box(name, size, at, paint, rot=(0, 0, 0)):
			small = min(size)
			size = [max(s, 0.05) for s in size]
			if small < 0.12:
				size[size.index(min(size))] += 0.03
			return put(name, lambda: m.box(size, at, paints[paint], turn=rot, bevel=0.22 if "wood" in paint else 0.14, wobble=0.05 if "wood" in paint else 0.0, **more_of(paint)))

		def rod(name, a, b, r, paint, seg=6, r2=None):
			wide = thicker if r < 0.2 else 1.0
			r, end = r * wide, (r if r2 is None else r2) * wide
			if "wood" in paint and seg == 4:
				return put(name, lambda: m.beam(a, b, r * 1.8, paints[paint], **more_of(paint)))
			return put(name, lambda: m.tube([(*a, r), (*b, end)], paints[paint], sides=max(6, min(seg, 12)), rings=2, rough=0.03, **more_of(paint)))

		def ball(name, r, at, paint, sub=1, scale=(1, 1, 1)):
			return put(name, lambda: m.ball([r * s for s in scale], at, paints[paint], fine=2 if r > 0.15 else 1, rough=0.2 if paint == "stone" else 0.0, **more_of(paint)))

		def sheet(name, point, cols, rows, paint, thickness=0.02):
			return put(name, lambda: cloth(m, point, cols, rows, paints[paint], more_of(paint)["dye"], 0.035))

		def rolling(name, centre, r, width, M, spokes=8, tyre=True):
			return put(name, lambda: wheel(m, centre[0], centre[1], r, width * 1.15, spokes))

		def parted(piece, part, up, along_z, swing):
			for each in piece:
				each.part = (part, up, -along_z, swing)

		siege_kept = dict(vars(siege))
		siege.bpy, siege.box, siege.rod, siege.ball, siege.sheet, siege.wheel, siege.parted = fake, box, rod, ball, sheet, rolling, parted
		siege.join = lambda pieces, name: pieces
		getattr(siege, plan)({key: key for key in siege.PALETTE})
		vars(siege).update(siege_kept)
		for piece in pieces:
			if piece.part:
				m.moving(*piece.part)
			piece.make()
			m.moving()
		if more:
			more(m)
		m.finish(folder(), reach=0.9, angle=35, ground=folder() == ENGINES)
	return made


def tower_trim(m):
	"""Shields along the sides, and a roof edge to hang banners from."""
	for s in (-1, 1):
		for z in (1.6, 3.1):
			shield(m, (s * 0.9, 0.0, z), (s, 0, 0), 0.34)
		for y in (-0.86, 0.86):
			m.ball(0.12, (s * 0.78, y, 5.62), GOLD, fine=1)
	pennant(m, -0.78, -0.86, 5.6, 0.6, 0.35)


def gun_trim(m):
	for s in (-1, 1):
		m.ball(0.09, (s * 0.5, 0.85, 1.5), GOLD, fine=1)
	for i in range(3):
		# It never quite stops smoking.
		m.ball((0.13 + 0.05 * i, 0.12 + 0.04 * i, 0.1 + 0.03 * i), (0.26 + 0.05 * i, -0.87 - 0.12 * i, 2.58 + 0.17 * i), ("b8b4c8", "f0ecf4"), fine=1, rough=0.2)


MODELS = {
	"ox_wagon": wagon, "siege_catapult": catapult, "siege_ram": ram,
	"trebuchet": redrawn("trebuchet", 910, lambda: ENGINES, 1.3),
	"belfry": redrawn("siege_tower", 911, lambda: ENGINES, 1.3, tower_trim),
	"steam_gun": redrawn("steam_cannon", 912, lambda: ENGINES, 1.15, gun_trim),
	"mantlet": redrawn("mantlet", 913, lambda: ENGINES, 1.4),
	"scaling_ladder": redrawn("ladder", 914, lambda: ENGINES, 1.25),
	"oil_cauldron": redrawn("cauldron", 915, lambda: FITTINGS, 1.3),
	"wall_ballista": redrawn("ballista_tower", 916, lambda: FITTINGS, 1.4),
	"wall_mangonel": redrawn("wall_mangonel", 917, lambda: FITTINGS, 1.3),
}

if __name__ == "__main__":
	args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [os.getcwd()]
	ENGINES, FITTINGS = (os.path.join(args[0], OUT, folder) for folder in ("engines", "fittings"))
	os.makedirs(ENGINES, exist_ok=True)
	os.makedirs(FITTINGS, exist_ok=True)
	bpy.ops.wm.read_factory_settings(use_empty=True)
	for name in args[1:] or MODELS:
		MODELS[name](name)
