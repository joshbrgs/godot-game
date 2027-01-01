# The insides of things: the pieces that mines, temples and the vampires' castle are put together from, by systems/delve_room.gd, and what
# stands in there. Run like storybook.py:
#   blender -b --python art/blender/storybook_rooms.py -- <folder of the project> [names...]
# It writes art/models/storybook/rooms/, which tools/bake_storybook.gd turns into meshes.
#
# A cell is 3 m wide. Floors have their ceiling with them. Walls stand at +y and are looked at from -y; so does what hangs on them.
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
import storybook_gloom as gloom
import storybook_things as things
import storybook_village as village
from storybook_kit import TAU, Model, mix, rgb, rise

OUT = "art/models/storybook/rooms"
HALF = 1.5
FLAME = "ffb03c"
PANE = "ffc85a"
BONE = gloom.BONE
IRON = gloom.BLACK
WAX = ("d8c8a8", "fff4d8")


def inner():
	"""Coordinates on the wall of a cell: along it, up, and out of it into the room."""
	return castle.face((0, HALF), (0, -1))


def backing(m, high, paint):
	"""Behind the blocks, so that one sees no gaps."""
	m.box((3.0, 0.34, high), (0, HALF + 0.2, high / 2), paint, bevel=0)


def flags(m, paint, count=3, gap=0.03, turn=0.0, other=None):
	"""A floor of slabs, every other one of another colour if there is one."""
	size = 3.0 / count
	m.box((3.0, 3.0, 0.1), (0, 0, -0.13), "1c1a24", bevel=0)
	for i in range(count):
		for j in range(count):
			colour = other if other and (i + j) % 2 else paint
			shade = mix(rgb(colour[0]), rgb(colour[1]), m.dice.uniform(0.2, 0.9))
			m.box((size - gap, size - gap, 0.14), (-HALF + size * (i + 0.5), -HALF + size * (j + 0.5), -0.07 + m.dice.uniform(-0.012, 0.012)), lambda at, n, c=shade: c, bevel=0.14,
				turn=(m.dice.uniform(-0.5, 0.5), m.dice.uniform(-0.5, 0.5), turn))


def candle(m, at, high=0.16, lit=True, r=0.035):
	x, y, z = at
	m.lathe([(r * 1.1, 0), (r, high)], WAX, sides=6, at=at)
	if lit:
		m.ball((r * 0.6, r * 0.6, r * 1.5), (x, y, z + high + r * 1.3), FLAME, fine=1, glow=True)


# The castle of the dead -------------------------------------------------------------------------------------------------

DREAD = 4.3
SLAB = ("2a2636", "4a4460")
SLAB_RED = ("3c1624", "6e2438")
PAPER = ("3a1830", "5e2848")
PANEL = ("2a1c24", "4c343a")
STONE = ("4a465c", "7c768e")


def dread_floor(name, kind):
	m = Model(name, 1200 + kind)
	flags(m, SLAB, 3, other=SLAB_RED)
	if kind: # A star of lighter stone in it.
		m.lathe([(0.95, 0.0), (0.93, 0.02)], ("6a647a", "8e88a0"), sides=16, at=(0, 0, -0.005))
		m.lathe([(0.8, 0.0), (0.79, 0.025)], SLAB_RED, sides=16, at=(0, 0, 0.0))
		for i in range(8):
			a = TAU * i / 8
			m.beam((0, 0, 0.022), (math.cos(a) * 0.76, math.sin(a) * 0.76, 0.022), (0.12 if i % 2 == 0 else 0.07, 0.02), ("8a744a", "c8a864"), bevel=0)
	m.box((3.0, 3.0, 0.12), (0, 0, DREAD + 0.12), ("1a1620", "241e2c"), bevel=0)
	for y in (-0.75, 0.75):
		m.beam((-1.5, y, DREAD), (1.5, y, DREAD), (0.22, 0.26), PANEL)
	m.beam((0, -1.5, DREAD - 0.02), (0, 1.5, DREAD - 0.02), (0.3, 0.34), PANEL)
	m.finish(FOLDER, reach=0.6, angle=35)


def dread_wall(name, kind):
	m = Model(name, 1210 + kind)
	put = inner()
	backing(m, DREAD, "1c1824")
	# Panels below, a rail, and paper with a pattern or stone above.
	for i in range(3):
		u = -1.0 + i
		m.beam(put(u, 0.12, 0.03), put(u, 1.16, 0.03), (0.9, 0.1), PANEL, bevel=0.1)
		m.beam(put(u, 0.28, 0.08), put(u, 1.0, 0.08), (0.62, 0.06), ("3a262c", "644248"), bevel=0.35)
	m.beam(put(-1.5, 0.08, 0.08), put(1.5, 0.08, 0.08), (0.2, 0.2), PANEL, bevel=0.1)
	m.beam(put(-1.5, 1.24, 0.1), put(1.5, 1.24, 0.1), (0.13, 0.13), ("5a3a3c", "84585a"), bevel=0.25)
	m.beam(put(-1.5, DREAD - 0.16, 0.08), put(1.5, DREAD - 0.16, 0.08), (0.26, 0.26), PANEL, bevel=0.2)
	if kind == 0:
		m.beam(put(0, 1.3, -0.02), put(0, DREAD - 0.2, -0.02), (3.0, 0.06), PAPER, bevel=0)
		for i in range(6):
			for j in range(7):
				u, h = -1.25 + 0.5 * i, 1.55 + 0.38 * j + (0.19 if i % 2 else 0)
				if h < DREAD - 0.35:
					m.ball((0.07, 0.012, 0.11), put(u, h, 0.015), ("7a3a5c", "9a5274"), fine=1)
		# A sconce of three candles before a plate of brass.
		m.ball((0.17, 0.03, 0.26), put(0, 1.9, 0.02), ("7a6438", "c8a45c"), fine=2)
		for s in (-1, 0, 1):
			m.tube([(*put(0, 1.74, 0.05), 0.022), (*put(s * 0.13, 1.66, 0.2), 0.02), (*put(s * 0.2, 1.78, 0.3 if s == 0 else 0.22), 0.018)], IRON, sides=5, rings=5)
			p = put(s * 0.2, 1.79, 0.3 if s == 0 else 0.22)
			m.lathe([(0.02, -0.02), (0.055, 0.0), (0.05, 0.015)], IRON, sides=7, at=p)
			candle(m, p, 0.13 + 0.03 * (s == 0))
	else:
		castle.stones(m, castle.face((0, HALF + 0.02), (0, -1)), (-1.5, 1.5), (1.3, DREAD - 0.2), STONE, deep=0.05, dye="", skip=lambda u, h: abs(u) < 0.5 and 1.5 < h < 3.75)
		castle.window(m, put, 0.0, 1.62, 0.9, 2.1)
		for s in (-1, 1): # Curtains, which are never drawn back all the way.
			for i in range(4):
				u = s * (0.42 + 0.13 * i)
				m.tube([(*put(u, 3.9, 0.17), 0.075), (*put(u + s * 0.03, 2.6, 0.2), 0.08), (*put(s * (0.5 + 0.1 * i), 1.95, 0.17), 0.055), (*put(u + s * 0.05, 0.9, 0.18), 0.085)], ("4a0e22", "96243e"), sides=5, rings=9, rough=0.08)
			m.tube([(*put(s * 0.44, 1.97, 0.26), 0.03), (*put(s * 0.9, 1.95, 0.26), 0.03)], ("7a6438", "c8a45c"), sides=5, rings=2)
		m.beam(put(-1.1, 3.95, 0.2), put(1.1, 3.95, 0.2), 0.06, IRON)
		for s in (-1, 1):
			m.ball(0.07, put(s * 1.13, 3.95, 0.2), ("7a6438", "c8a45c"), fine=1)
	m.finish(FOLDER, reach=0.7, angle=35)


def dread_post(name):
	m = Model(name, 1220)
	m.box((0.62, 0.62, 0.34), (0, 0, 0.15), STONE, bevel=0.14)
	for i in range(4):
		a = TAU * i / 4 + TAU / 8
		m.lathe([(0.13, 0.3), (0.1, 0.5), (0.1, DREAD - 0.6), (0.17, DREAD - 0.3)], STONE, sides=7, at=(math.cos(a) * 0.17, math.sin(a) * 0.17, 0))
	m.box((0.66, 0.66, 0.34), (0, 0, DREAD - 0.14), STONE, bevel=0.14)
	m.finish(FOLDER, reach=0.6, angle=35)


def dread_pillar(name):
	m = Model(name, 1221)
	m.lathe([(0.55, 0.0), (0.53, 0.2), (0.4, 0.32), (0.36, 0.5)], STONE, sides=8, rough=0.02)
	for i in range(8):
		a = TAU * i / 8
		m.lathe([(0.1, 0.45), (0.1, DREAD - 0.8), (0.16, DREAD - 0.4)], STONE, sides=6, at=(math.cos(a) * 0.24, math.sin(a) * 0.24, 0))
	m.lathe([(0.34, DREAD - 0.75), (0.5, DREAD - 0.35), (0.56, DREAD - 0.1), (0.56, DREAD + 0.05)], ("6a647a", "a8a2b4"), sides=8, rough=0.02)
	for i in range(4):
		gloom.bat(m, (math.cos(TAU * i / 4) * 0.42, math.sin(TAU * i / 4) * 0.42, DREAD - 1.15), 0.7, 90 * i + 90)
	m.finish(FOLDER, reach=0.6, angle=35)


def dread_door(name):
	"""Seen from inside, so from +y."""
	m = Model(name, 1222)
	for s in (-1, 1):
		for i in range(3):
			x = s * (0.17 + 0.32 * i)
			top = 2.7 - 0.38 * i
			m.box((0.31, 0.16, top), (x, 0, top / 2), ("4a1226", "8e2440"), bevel=0.08)
		for z in (0.5, 1.6):
			m.beam((s * 0.06, 0.1, z), (s * 0.95, 0.1, z), (0.12, 0.05), IRON)
		for i in range(4):
			a, b = i / 4, (i + 1) / 4
			p = lambda t: (s * 1.15 * (1 - t ** 2.2), 0.05, 0.1 + 3.1 * t ** 0.8)
			m.beam(p(a), p(b), (0.34, 0.5), ("6a647a", "a8a2b4"))
		m.ball(0.07, (s * 0.14, 0.12, 1.2), ("7a6438", "c8a45c"), fine=1)
	m.finish(FOLDER, reach=0.6, angle=35)


def dread_brazier(name, lit):
	"""A candelabrum as high as one's chest."""
	m = Model(name, 1223)
	m.lathe([(0.3, 0.0), (0.24, 0.06), (0.07, 0.12), (0.045, 0.3)], IRON, sides=8)
	m.lathe([(0.04, 0.25), (0.035, 0.6), (0.08, 0.66), (0.035, 0.72), (0.035, 1.05), (0.06, 1.1)], IRON, sides=7)
	for i in range(5):
		a = TAU * i / 5
		c, s = math.cos(a), math.sin(a)
		m.tube([(0, 0, 0.78, 0.022), (c * 0.18, s * 0.18, 0.72, 0.022), (c * 0.3, s * 0.3, 0.9, 0.018)], IRON, sides=5, rings=6)
		m.lathe([(0.02, -0.02), (0.06, 0), (0.05, 0.02)], IRON, sides=7, at=(c * 0.3, s * 0.3, 0.9))
		candle(m, (c * 0.3, s * 0.3, 0.91), 0.1 + 0.04 * (i % 3), lit, 0.032)
	candle(m, (0, 0, 1.1), 0.18, lit, 0.04)
	m.finish(FOLDER, reach=0.4, angle=35)


# Lost mines -------------------------------------------------------------------------------------------------------------

MINE = 2.35
ROCK = ("3e3a4a", "6c667c")
DEEP_ROCK = ("2a2634", "46425a")
EARTH = ("4a382e", "70564a")
BEAM = ("5a3a2a", "94684a")
CRYSTAL = ("3a8ac8", "a4f0ff")
RUST = ("6a4438", "a87458")


def boulder(m, at, size, paint=ROCK, glow=False):
	m.ball(size, at, paint, fine=1, rough=0.22, turn=(m.dice.uniform(0, 90), m.dice.uniform(0, 90), m.dice.uniform(0, 360)), glow=glow)


def crystals(m, at, out, size=1.0, count=5):
	"""They grow out of one spot, and shine a little."""
	out = Vector(out).normalized()
	side = out.cross(Vector((0, 0, 1)) if abs(out.z) < 0.9 else Vector((1, 0, 0))).normalized()
	up = side.cross(out)
	for i in range(count):
		a = TAU * i / count + m.dice.uniform(-0.3, 0.3)
		lean = 0.0 if i == 0 else m.dice.uniform(0.35, 0.7)
		way = (out + (side * math.cos(a) + up * math.sin(a)) * lean).normalized()
		long = size * (0.42 if i == 0 else m.dice.uniform(0.2, 0.34))
		start = Vector(at) + (side * math.cos(a) + up * math.sin(a)) * 0.05 * size * (i > 0)
		thick = long * 0.2
		m.tube([(*start, thick * 0.8), (*(start + way * long * 0.7), thick), (*(start + way * long), 0.004)], CRYSTAL, sides=6, rings=2, glow=True)


def mine_floor(name, kind):
	m = Model(name, 1300 + kind)
	m.box((3.0, 3.0, 0.16), (0, 0, -0.1), EARTH, bevel=0)
	d = m.dice
	for i in range(26): # Trodden earth, with stones in it.
		x, y = d.uniform(-1.4, 1.4), d.uniform(-1.4, 1.4)
		r = d.uniform(0.16, 0.4)
		m.ball((r, r * d.uniform(0.7, 1.0), 0.035), (x, y, -0.02), EARTH if i % 3 else ROCK, fine=1, rough=0.15)
	for i in range(12):
		side = d.choice((-1, 1))
		boulder(m, (side * d.uniform(0.95, 1.4), d.uniform(-1.4, 1.4), 0.02), d.uniform(0.05, 0.12))
	# Rock overhead.
	m.box((3.0, 3.0, 0.2), (0, 0, MINE + 0.28), "1c1a24", bevel=0)
	for i in range(5):
		for j in range(5):
			r = d.uniform(0.38, 0.5)
			m.ball((r, r, 0.2), (-1.2 + 0.6 * i + d.uniform(-0.1, 0.1), -1.2 + 0.6 * j + d.uniform(-0.1, 0.1), MINE + 0.17 + d.uniform(-0.03, 0.05)), DEEP_ROCK if (i + j) % 2 else ROCK, fine=1, rough=0.25)
	if kind == 0: # Rails, and a frame that holds the rock up.
		for i in range(5):
			m.box((1.15, 0.17, 0.08), (d.uniform(-0.03, 0.03), -1.2 + 0.6 * i, 0.03), BEAM, turn=(0, 0, d.uniform(-4, 4)), bevel=0.15)
		for s in (-1, 1):
			m.beam((s * 0.38, -1.5, 0.1), (s * 0.38, 1.5, 0.1), (0.06, 0.08), RUST, bevel=0.1)
		for s in (-1, 1):
			m.beam((s * 1.36, 0, -0.05), (s * 1.26, 0, MINE - 0.05), (0.2, 0.2), BEAM)
			m.beam((s * 1.3, 0, MINE - 0.65), (s * 0.75, 0, MINE - 0.08), 0.13, BEAM)
			m.box((0.3, 0.3, 0.12), (s * 1.35, 0, 0.04), ROCK, bevel=0.2)
		m.beam((-1.5, 0, MINE - 0.05), (1.5, 0, MINE - 0.05), (0.24, 0.26), BEAM)
	else: # A chamber: a pick that somebody dropped, ore, and a puddle.
		m.ball((0.5, 0.34, 0.012), (-0.55, 0.5, 0.012), ("2c4a5c", "5a8498"), fine=2)
		m.beam((0.35, -0.75, 0.06), (0.95, -0.35, 0.06), 0.05, BEAM)
		m.tube([(1.13, -0.46, 0.04, 0.012), (0.98, -0.34, 0.08, 0.035), (0.76, -0.18, 0.05, 0.012)], IRON, sides=5, rings=5)
		for i in range(7):
			boulder(m, (0.75 + d.uniform(-0.3, 0.3), 0.85 + d.uniform(-0.25, 0.25), 0.06), d.uniform(0.07, 0.15))
		crystals(m, (0.8, 0.85, 0.1), (0.1, 0, 1), 0.5, 4)
		m.box((1.0, 0.2, 0.05), (-0.5, -0.85, 0.03), BEAM, turn=(0, 0, 24), bevel=0.15)
	m.finish(FOLDER, reach=0.6, angle=35)


def rock_face(m, skip=None):
	d = m.dice
	m.box((3.0, 0.4, MINE + 0.3), (0, HALF + 0.3, MINE / 2 + 0.1), "1c1a24", bevel=0)
	for j in range(5):
		for i in range(6):
			x, z = -1.3 + 0.52 * i + (0.24 if j % 2 else 0) + d.uniform(-0.08, 0.08), 0.15 + 0.53 * j + d.uniform(-0.06, 0.06)
			if skip and skip(x, z):
				continue
			r = d.uniform(0.3, 0.4)
			m.ball((r, 0.24, r * 0.95), (min(1.4, x), HALF + 0.16 - d.uniform(0.0, 0.07), z), ROCK if (i * 3 + j) % 4 else DEEP_ROCK, fine=1, rough=0.2)
	for i in range(7):
		boulder(m, (d.uniform(-1.4, 1.4), HALF - 0.08, 0.04), d.uniform(0.08, 0.17))


def mine_wall(name, kind):
	m = Model(name, 1310 + kind)
	put = inner()
	d = m.dice
	if kind == 0:
		rock_face(m, skip=lambda x, z: 0.35 < z < 1.75 and abs(x) < 1.0)
		for i in range(5): # Planks that hold it back.
			h = 0.5 + 0.3 * i
			m.beam(put(-1.28, h + d.uniform(-0.03, 0.03), 0.08), put(1.28, h + d.uniform(-0.03, 0.03), 0.08), (0.06, 0.26), BEAM, bevel=0.12)
		for s in (-1, 1):
			m.beam(put(s * 1.12, 0, 0.2), put(s * 1.05, MINE, 0.18), 0.18, BEAM)
		m.beam(put(-1.3, MINE - 0.12, 0.2), put(1.3, MINE - 0.12, 0.2), (0.18, 0.2), BEAM)
		castle.lantern(m, put, 0, 1.62, 0.72)
		m.beam(put(0, 1.9, 0.1), put(0, MINE - 0.15, 0.14), 0.1, BEAM)
	else: # A vein that nobody came back for.
		rock_face(m)
		for u, h, size in ((-0.55, 1.45, 1.0), (0.1, 1.05, 1.25), (0.62, 0.72, 0.85), (-0.2, 1.85, 0.7), (1.0, 1.3, 0.6)):
			crystals(m, put(u, h, 0.04), (u * 0.3, -1, 0.15), size)
		m.beam(put(-0.95, 0.75, 0.12), put(-0.62, 0.3, 0.5), 0.05, BEAM)
		m.tube([(*put(-1.12, 0.6, 0.18), 0.014), (*put(-0.95, 0.78, 0.13), 0.035), (*put(-0.75, 0.9, 0.0), 0.014)], IRON, sides=5, rings=5)
	m.finish(FOLDER, reach=0.6, angle=35)


def mine_post(name):
	m = Model(name, 1320)
	for j in range(6):
		m.ball((0.36, 0.36, 0.32), (m.dice.uniform(-0.05, 0.05), m.dice.uniform(-0.05, 0.05), 0.1 + 0.45 * j), ROCK if j % 2 else DEEP_ROCK, fine=1, rough=0.2)
	m.finish(FOLDER, reach=0.6, angle=35)


def mine_pillar(name):
	m = Model(name, 1321)
	for s in (-1, 1):
		for q in (-1, 1):
			m.beam((s * 0.2, q * 0.2, 0), (s * 0.18, q * 0.18, MINE), 0.22, BEAM)
	for z in (0.35, 1.25, MINE - 0.3):
		for s in (-1, 1):
			m.beam((-0.36, s * 0.31, z), (0.36, s * 0.31, z), (0.07, 0.13), RUST)
			m.beam((s * 0.31, -0.36, z), (s * 0.31, 0.36, z), (0.07, 0.13), RUST)
	m.beam((-0.7, 0, MINE - 0.06), (0.7, 0, MINE - 0.06), (0.26, 0.24), BEAM)
	for s in (-1, 1):
		m.beam((s * 0.22, 0, MINE - 0.7), (s * 0.68, 0, MINE - 0.12), 0.13, BEAM)
	castle.lantern(m, castle.face((0, -0.31), (0, -1)), 0, 1.4, 0.68)
	for i in range(3): # A coil of rope.
		m.lathe([(0.17, -0.025), (0.2, 0), (0.17, 0.025)], ("a8865a", "dcc08c"), sides=12, at=(0.36 + 0.03 * i, 0, 1.0 - 0.02 * i), turn=(0, 90, 0), close=(False, False))
	for i in range(5):
		a = TAU * i / 5
		boulder(m, (math.cos(a) * 0.42, math.sin(a) * 0.42, 0.03), 0.12)
	m.finish(FOLDER, reach=0.6, angle=35)


def mine_door(name):
	"""The way out, with daylight between its planks. Seen from +y."""
	m = Model(name, 1322)
	m.box((1.9, 0.04, 2.1), (0, -0.06, 1.05), "fff0c0", bevel=0, glow=True)
	for i in range(6):
		x = -0.8 + 0.32 * i
		m.box((0.27 if i % 2 else 0.29, 0.09, 2.1 - 0.08 * (i % 3)), (x, 0, 1.06), BEAM, turn=(0, m.dice.uniform(-1.2, 1.2), 0), bevel=0.12)
	for z in (0.5, 1.6):
		m.beam((-0.95, 0.08, z), (0.95, 0.08, z), (0.07, 0.18), BEAM)
		for s in (-1, 1):
			m.ball(0.045, (s * 0.64, 0.13, z), IRON, fine=1)
	m.beam((-0.85, 0.08, 0.58), (0.85, 0.08, 1.52), (0.06, 0.16), BEAM)
	for s in (-1, 1):
		m.beam((s * 1.1, 0.04, 0), (s * 1.04, 0.04, MINE), 0.26, BEAM)
		for j in range(5):
			m.ball((0.26, 0.24, 0.32), (s * 1.36, 0.0, 0.1 + 0.5 * j), ROCK if j % 2 else DEEP_ROCK, fine=1, rough=0.2)
	m.beam((-1.5, 0.05, MINE - 0.12), (1.5, 0.05, MINE - 0.12), 0.28, BEAM)
	m.finish(FOLDER, reach=0.6, angle=35)


# Forgotten temples ------------------------------------------------------------------------------------------------------

TEMPLE = 3.5
OLD = ("4e6068", "8ea4a2")
OLD_DARK = ("36464e", "62787c")
OLD_PALE = ("84968e", "c8d4c0")
OLD_GOLD = ("9a6e30", "e8b858")
MOSS = ("3e6a40", "88b45c")
RUNE = "7af0d8"
LETTERS = ( # Strokes, each from one point to another.
	(((0, -1), (0, 1)), ((0, 0.9), (0.6, 0.3)), ((0, 0.2), (0.6, -0.4))),
	(((-0.5, -1), (-0.5, 1)), ((-0.5, 1), (0.5, 0)), ((0.5, 0), (0.5, -1))),
	(((0, -1), (0, 1)), ((-0.5, 0.4), (0, 1)), ((0.5, 0.4), (0, 1))),
	(((-0.5, 1), (0.5, -1)), ((0.5, 1), (-0.5, -1))),
	(((0, -1), (0, 1)), ((-0.5, -0.3), (0.5, 0.4))),
)


def rune(m, put, u, h, size, which):
	"""Letters that nobody reads any more. They still shine a little."""
	for a, b in LETTERS[which % len(LETTERS)]:
		m.beam(put(u + a[0] * size, h + a[1] * size, 0.055), put(u + b[0] * size, h + b[1] * size, 0.055), size * 0.2, RUNE, bevel=0, glow=True)


def temple_floor(name, kind):
	m = Model(name, 1330 + kind)
	d = m.dice
	flags(m, OLD, 3, other=OLD_DARK if kind == 0 else None)
	if kind == 0:
		m.lathe([(0.62, 0.0), (0.61, 0.015)], OLD_PALE, sides=16, at=(0, 0, 0))
		m.lathe([(0.5, 0.0), (0.49, 0.022)], OLD_DARK, sides=16, at=(0, 0, 0))
		for i in range(6):
			a = TAU * i / 6
			m.beam((math.cos(a) * 0.12, math.sin(a) * 0.12, 0.02), (math.cos(a) * 0.46, math.sin(a) * 0.46, 0.02), (0.09, 0.02), OLD_GOLD, bevel=0)
	else: # Fallen stones, moss, and the bones of someone who got this far.
		for i in range(7):
			m.ball((d.uniform(0.15, 0.34), d.uniform(0.12, 0.26), 0.03), (d.uniform(-1.3, 1.3), d.uniform(-1.3, 1.3), 0.0), MOSS, fine=1, rough=0.25)
		for i in range(6):
			castle.block(m, tuple(d.uniform(0.12, 0.3) for _ in range(3)), (0.85 + d.uniform(-0.35, 0.35), -0.85 + d.uniform(-0.35, 0.35), 0.08), OLD, turn=(d.uniform(0, 40), d.uniform(0, 40), d.uniform(0, 90)), dye="")
		m.ball((0.1, 0.12, 0.1), (-0.62, 0.55, 0.09), BONE, fine=2)
		m.box((0.1, 0.08, 0.06), (-0.62, 0.45, 0.04), BONE, bevel=0.3)
		for s in (-1, 1):
			m.ball((0.024, 0.02, 0.028), (-0.62 + s * 0.04, 0.445, 0.1), "1c1420", fine=1)
		for i in range(4):
			y = 0.75 + 0.09 * i
			m.tube([(-0.78, y, 0.02, 0.016), (-0.7, y + 0.01, 0.12, 0.018), (-0.55, y, 0.12, 0.018), (-0.46, y, 0.02, 0.016)], BONE, sides=5, rings=6)
		m.beam((-0.3, 0.6, 0.03), (0.05, 0.85, 0.03), 0.04, BONE)
		m.beam((-0.62, 0.7, 0.05), (-0.6, 1.15, 0.05), 0.05, BONE)
	# A ceiling in coffers.
	m.box((3.0, 3.0, 0.14), (0, 0, TEMPLE + 0.24), "1c2228", bevel=0)
	for i in range(2):
		for j in range(2):
			m.box((1.2, 1.2, 0.1), (-0.75 + 1.5 * i, -0.75 + 1.5 * j, TEMPLE + 0.14), OLD_DARK, bevel=0.1)
			m.ball((0.16, 0.16, 0.05), (-0.75 + 1.5 * i, -0.75 + 1.5 * j, TEMPLE + 0.09), OLD_GOLD, fine=1)
	for y in (-1.5, 0, 1.5):
		for way in (0, 1):
			a, b = ((-1.5, y * 0.94), (1.5, y * 0.94)) if way == 0 else ((y * 0.94, -1.5), (y * 0.94, 1.5))
			m.beam((*a, TEMPLE + 0.06), (*b, TEMPLE + 0.06), (0.2, 0.22), OLD, bevel=0.1)
	m.finish(FOLDER, reach=0.6, angle=35)


def temple_wall(name, kind):
	m = Model(name, 1340 + kind)
	put = inner()
	backing(m, TEMPLE, "1c2228")
	niche = lambda u, h: abs(u) < 0.66 and 0.5 < h < 2.75
	tablet = lambda u, h: abs(u) < 0.75 and 1.0 < h < 2.4
	castle.stones(m, put, (-1.5, 1.5), (0.34, TEMPLE - 0.3), OLD, tall=0.46, long=0.8, deep=0.07, moss=0.16, dye="", skip=niche if kind else tablet)
	m.beam(put(-1.5, 0.17, 0.08), put(1.5, 0.17, 0.08), (0.26, 0.36), OLD_DARK, bevel=0.14)
	m.beam(put(-1.5, TEMPLE - 0.16, 0.1), put(1.5, TEMPLE - 0.16, 0.1), (0.3, 0.3), OLD_DARK, bevel=0.14)
	for i in range(6):
		m.ball((0.1, 0.03, 0.1), put(-1.25 + 0.5 * i, TEMPLE - 0.16, 0.26), OLD_GOLD, fine=1)
	if kind == 0:
		m.beam(put(0, 1.0, 0.02), put(0, 2.4, 0.02), (1.5, 0.08), OLD_PALE, bevel=0.06)
		for j in range(3):
			for i in range(5):
				rune(m, put, -0.52 + 0.26 * i, 2.1 - 0.4 * j, 0.11, i * 2 + j * 3)
		for s in (-1, 1):
			m.beam(put(s * 0.8, 0.95, 0.07), put(s * 0.8, 2.45, 0.07), (0.14, 0.14), OLD, bevel=0.2)
		for h in (0.95, 2.45):
			m.beam(put(-0.9, h, 0.07), put(0.9, h, 0.07), (0.14, 0.14), OLD, bevel=0.2)
	else: # One of the old ones, leaning on a sword, with candles burnt down at their feet.
		for s in (-1, 1):
			m.beam(put(s * 0.7, 0.5, 0.09), put(s * 0.7, 2.3, 0.09), (0.2, 0.2), OLD_PALE, bevel=0.15)
			m.beam(put(s * 0.7, 2.3, 0.09), put(0, 2.85, 0.09), (0.2, 0.2), OLD_PALE, bevel=0.15)
		m.beam(put(-0.85, 0.46, 0.14), put(0.85, 0.46, 0.14), (0.34, 0.16), OLD_PALE, bevel=0.15)
		at = put(0, 0.54, 0.1)
		m.lathe([(0.33, 0), (0.28, 0.5), (0.2, 0.85), (0.3, 1.16), (0.24, 1.32), (0.1, 1.4)], OLD, sides=9, at=at, stretch=(1, 0.62), rough=0.02)
		m.lathe([(0.2, 1.3), (0.2, 1.5), (0.15, 1.7), (0.02, 1.85)], OLD_DARK, sides=9, at=at, stretch=(1, 0.8))
		m.ball((0.12, 0.05, 0.15), put(0, 2.06, 0.25), "12161c", fine=2)
		for s in (-1, 1):
			m.ball((0.022, 0.014, 0.022), put(s * 0.045, 2.08, 0.3), RUNE, fine=1, glow=True)
			m.tube([(*put(s * 0.28, 1.72, 0.12), 0.1), (*put(s * 0.3, 1.45, 0.26), 0.085), (*put(s * 0.04, 1.4, 0.36), 0.06)], OLD, sides=7, rings=6)
		m.beam(put(0, 0.56, 0.36), put(0, 1.28, 0.36), (0.1, 0.035), OLD_PALE, bevel=0.2)
		m.beam(put(-0.17, 1.28, 0.36), put(0.17, 1.28, 0.36), 0.055, OLD_GOLD)
		m.beam(put(0, 1.28, 0.36), put(0, 1.5, 0.36), 0.05, OLD_GOLD)
		for i in range(6):
			candle(m, put(-0.66 + 0.11 * i if i < 3 else 0.11 * i, 0.54, 0.24), 0.05 + 0.05 * (i % 3), lit=i % 2 == 0)
	m.finish(FOLDER, reach=0.7, angle=35)


def temple_post(name):
	m = Model(name, 1350)
	m.box((0.6, 0.6, 0.36), (0, 0, 0.17), OLD_DARK, bevel=0.14)
	for j in range(6):
		z = 0.36 + 0.47 * j
		m.box((0.46 - 0.02 * (j % 2), 0.46 - 0.02 * (j % 2), 0.45), (0, 0, z + 0.23), OLD if j % 2 else OLD_PALE, bevel=0.12)
	m.box((0.6, 0.6, 0.34), (0, 0, TEMPLE - 0.16), OLD_DARK, bevel=0.14)
	m.finish(FOLDER, reach=0.6, angle=35)


def temple_pillar(name):
	m = Model(name, 1351)
	m.box((1.0, 1.0, 0.2), (0, 0, 0.09), OLD_DARK, bevel=0.14)
	m.lathe([(0.45, 0.18), (0.48, 0.28), (0.38, 0.38)], OLD_PALE, sides=12)
	n = 10 # Fluted, and a little thicker in the middle.
	for i in range(n):
		a = TAU * i / n
		c, s = math.cos(a), math.sin(a)
		m.tube([(c * 0.25, s * 0.25, 0.34, 0.1), (c * 0.27, s * 0.27, 1.3, 0.105), (c * 0.22, s * 0.22, TEMPLE - 0.55, 0.09)], OLD if i % 2 else OLD_PALE, sides=6, rings=5)
	m.lathe([(0.24, 0.3), (0.22, TEMPLE - 0.5)], OLD_DARK, sides=8)
	m.lathe([(0.3, TEMPLE - 0.6), (0.34, TEMPLE - 0.55), (0.3, TEMPLE - 0.5), (0.5, TEMPLE - 0.25)], OLD_GOLD, sides=12)
	m.box((1.05, 1.05, 0.26), (0, 0, TEMPLE - 0.12), OLD_PALE, bevel=0.14)
	for i in range(3): # A root that found its way down.
		a = 1.0 + 0.5 * i
		m.tube([(math.cos(a + 0.5 * k) * 0.39, math.sin(a + 0.5 * k) * 0.39, TEMPLE - 0.3 - k * (0.5 + 0.08 * i), 0.045 - 0.006 * k) for k in range(5)], ("4a3a30", "7c6450"), sides=5, rings=10)
		for k in range(4):
			m.ball((0.09, 0.09, 0.07), (math.cos(a + 0.5 * k) * 0.43, math.sin(a + 0.5 * k) * 0.43, TEMPLE - 0.5 - k * 0.55), MOSS, fine=1, rough=0.3)
	m.finish(FOLDER, reach=0.6, angle=35)


def temple_door(name):
	"""Of bronze, with a line of daylight where the wings meet. Seen from +y."""
	m = Model(name, 1352)
	m.box((0.1, 0.05, 2.9), (0, -0.04, 1.45), "fff0c0", bevel=0, glow=True)
	for s in (-1, 1):
		m.box((0.98, 0.14, 2.9), (s * 0.52, 0, 1.45), ("3c5a56", "6a9488"), bevel=0.05)
		for j in range(3):
			z = 0.52 + 0.94 * j
			m.box((0.72, 0.06, 0.78), (s * 0.52, 0.08, z), ("4a706a", "86b0a2"), bevel=0.2)
			m.ball((0.16, 0.05, 0.16), (s * 0.52, 0.12, z), OLD_GOLD, fine=2)
			for i in range(6):
				a = TAU * i / 6
				m.ball((0.035, 0.03, 0.035), (s * 0.52 + math.cos(a) * 0.26, 0.12, z + math.sin(a) * 0.26), OLD_GOLD, fine=1)
		m.lathe([(0.11, -0.02), (0.13, 0), (0.11, 0.02)], OLD_GOLD, sides=12, at=(s * 0.16, 0.17, 1.35), turn=(90, 0, 0), close=(False, False))
		for j in range(6):
			castle.block(m, (0.44 - 0.05 * (j % 2), 0.42, 0.49), (s * 1.24, 0.0, 0.25 + 0.5 * j), OLD if j % 2 else OLD_PALE, dye="")
	m.beam((-1.5, 0, 3.2), (1.5, 0, 3.2), (0.44, 0.56), OLD_PALE, bevel=0.1)
	m.ball((0.24, 0.08, 0.24), (0, 0.22, 3.2), OLD_GOLD, fine=2)
	front = lambda u, h, d: Vector((-u, 0.17 + d, h))
	for i in (-2, -1, 1, 2):
		rune(m, front, 0.34 * i + 0.1 * (1 if i > 0 else -1), 3.2, 0.12, i + 2)
	m.finish(FOLDER, reach=0.6, angle=35)


def temple_brazier(name, lit):
	m = Model(name, 1353)
	m.lathe([(0.34, 0), (0.34, 0.1), (0.2, 0.18), (0.15, 0.4), (0.22, 0.54)], OLD_PALE, sides=8)
	m.lathe([(0.12, 0.52), (0.3, 0.6), (0.4, 0.74), (0.43, 0.76), (0.4, 0.78), (0.34, 0.72)], OLD_GOLD, sides=12)
	for i in range(4):
		a = TAU * i / 4
		m.ball((0.05, 0.05, 0.07), (math.cos(a) * 0.42, math.sin(a) * 0.42, 0.72), OLD_GOLD, fine=1)
	coals(m, 0.33, 0.74, lit)
	if lit:
		things.fire(m, (0, 0, 0.74), 1.55)
	m.finish(FOLDER, reach=0.4, angle=35)


# What is found in both --------------------------------------------------------------------------------------------------

def coals(m, r, z, lit):
	for i in range(18):
		a, q = i * 2.4, r * 0.85 * math.sqrt(i / 18)
		hot = lit and i % 3 != 0
		m.ball(0.07, (math.cos(a) * q, math.sin(a) * q, z), ("ff7a30" if i % 2 else FLAME) if hot else things.COAL, fine=1, rough=0.3, glow=hot)


def delve_brazier(name, lit):
	m = Model(name, 1360)
	for i in range(3):
		a = TAU * i / 3 + 0.3
		c, s = math.cos(a), math.sin(a)
		m.tube([(c * 0.33, s * 0.33, 0, 0.03), (c * 0.2, s * 0.2, 0.3, 0.028), (c * 0.28, s * 0.28, 0.72, 0.03)], IRON, sides=5, rings=6)
	m.lathe([(0.19, 0.28), (0.21, 0.3), (0.19, 0.32)], IRON, sides=10, close=(False, False))
	m.lathe([(0.1, 0.48), (0.26, 0.58), (0.32, 0.74), (0.33, 0.78), (0.28, 0.72)], IRON, sides=11)
	coals(m, 0.28, 0.72, lit)
	if lit:
		things.fire(m, (0, 0, 0.72), 1.3)
	m.finish(FOLDER, reach=0.4, angle=35)


def delve_chest(name, opened):
	m = Model(name, 1361)
	things._chest(m, 0.88, 0.6, 0.34, opened, ("5c3628", "a06a46"), IRON, OLD_GOLD, full=opened)
	m.finish(FOLDER, reach=0.4, angle=35)


WEB = ("a8a4b8", "f0eefc")


def delve_eggs(name, hatched):
	m = Model(name, 1362)
	d = m.dice
	m.ball((0.72, 0.68, 0.07), (0, 0, 0.03), WEB, fine=2, rough=0.15)
	for i in range(9):
		a = TAU * i / 9
		r = d.uniform(0.66, 0.78)
		m.tube([(math.cos(a) * 0.35, math.sin(a) * 0.35, 0.16, 0.014), (math.cos(a) * r, math.sin(a) * r, 0.0, 0.018)], WEB, sides=4, rings=2)
	for i, (x, y, r) in enumerate(((0, 0.05, 0.24), (0.32, -0.08, 0.19), (-0.3, -0.12, 0.2), (0.08, -0.36, 0.17), (-0.18, 0.34, 0.18), (0.3, 0.3, 0.16))):
		shell = ("8a9a5c", "dce8a0") if i % 2 else ("9a8ab0", "e0d4f0")
		if not hatched:
			m.ball((r, r, r * 1.3), (x, y, r * 1.1), shell, fine=2)
			for k in range(4):
				b = k * 2.4
				m.ball(r * 0.2, (x + math.cos(b) * r * 0.82, y + math.sin(b) * r * 0.82, r * (0.9 + 0.25 * (k % 3))), ("6a3a5c", "a86a94"), fine=1)
		else:
			m.lathe([(r * 0.5, 0), (r * 0.95, r * 0.5), (r, r)], shell, sides=9, at=(x, y, 0.02), close=(True, False))
			m.lathe([(r * 0.9, r * 0.6), (r * 0.92, r * 0.98)], "3a2a40", sides=9, at=(x, y, 0.02), close=(True, False))
			for k in range(5):
				b = TAU * k / 5 + i
				p = (x + math.cos(b) * r * 0.97, y + math.sin(b) * r * 0.97)
				m.beam((*p, r * 0.9), (p[0] + math.cos(b) * 0.05, p[1] + math.sin(b) * 0.05, r * d.uniform(1.3, 1.8)), (r * 0.6, 0.02), shell, bevel=0)
	m.finish(FOLDER, reach=0.5, angle=40)


def delve_web(name, torn):
	m = Model(name, 1363)
	d = m.dice
	middle = (0.12, 1.15)
	n = 12
	ends = []
	for i in range(n):
		a = TAU * i / n + d.uniform(-0.08, 0.08)
		c, s = math.cos(a), math.sin(a)
		k = min(1.5 / max(abs(c), 0.01), (1.1 if s > 0 else 1.08) / max(abs(s), 0.01))
		ends.append((middle[0] + c * k if abs(middle[0] + c * k) < 1.5 else math.copysign(1.5, c), middle[1] + s * k))
	gone = (4, 5, 6, 7, 8) if torn else ()
	at = lambda i, t: (middle[0] + (ends[i % n][0] - middle[0]) * t, 0.05 * math.sin(i), middle[1] + (ends[i % n][1] - middle[1]) * t)
	for i in range(n):
		if i in gone: # What is left of it hangs down.
			x, y, z = at(i, 1.0)
			if z > 1.0:
				m.tube([(x, y, z, 0.014), (x * 0.95, y + 0.05, z - 0.4, 0.012), (x * 0.97, y, z - 0.8, 0.005)], WEB, sides=4, rings=4)
			continue
		m.tube([(*at(i, 0.0 if not torn else 0.25), 0.012), (*at(i, 1.0), 0.02)], WEB, sides=4, rings=1)
	for j in range(7):
		t = 0.13 + 0.125 * j
		for i in range(n):
			if i in gone or (i + 1) % n in gone or torn and t < 0.3:
				continue
			a, b = Vector(at(i, t)), Vector(at(i + 1, t))
			mid = (a + b) / 2 + (Vector((middle[0], 0, middle[1])) - (a + b) / 2) * 0.12
			m.tube([(*a, 0.009), (*mid, 0.009), (*b, 0.009)], WEB, sides=3, rings=3)
	for x, z in ((-0.7, 1.7), (0.85, 0.75)) if not torn else ((0.9, 1.6),): # Somebody who didn't get through.
		m.ball((0.12, 0.1, 0.2), (x, 0.02, z), WEB, fine=2, rough=0.12)
	m.finish(FOLDER, reach=0.5, angle=40)


MODELS = {"dread_floor_a": lambda n: dread_floor(n, 0), "dread_floor_b": lambda n: dread_floor(n, 1), "dread_wall_a": lambda n: dread_wall(n, 0),
	"dread_wall_b": lambda n: dread_wall(n, 1), "dread_post": dread_post, "dread_pillar": dread_pillar, "dread_door": dread_door,
	"dread_brazier": lambda n: dread_brazier(n, False), "dread_brazier_lit": lambda n: dread_brazier(n, True),
	"lost_mine_floor_a": lambda n: mine_floor(n, 0), "lost_mine_floor_b": lambda n: mine_floor(n, 1), "lost_mine_wall_a": lambda n: mine_wall(n, 0),
	"lost_mine_wall_b": lambda n: mine_wall(n, 1), "lost_mine_post": mine_post, "lost_mine_pillar": mine_pillar, "lost_mine_door": mine_door,
	"temple_floor_a": lambda n: temple_floor(n, 0), "temple_floor_b": lambda n: temple_floor(n, 1), "temple_wall_a": lambda n: temple_wall(n, 0),
	"temple_wall_b": lambda n: temple_wall(n, 1), "temple_post": temple_post, "temple_pillar": temple_pillar, "temple_door": temple_door,
	"temple_brazier": lambda n: temple_brazier(n, False), "temple_brazier_lit": lambda n: temple_brazier(n, True),
	"delve_brazier": lambda n: delve_brazier(n, False), "delve_brazier_lit": lambda n: delve_brazier(n, True),
	"delve_chest": lambda n: delve_chest(n, False), "delve_chest_open": lambda n: delve_chest(n, True),
	"delve_eggs": lambda n: delve_eggs(n, False), "delve_eggs_open": lambda n: delve_eggs(n, True),
	"delve_web": lambda n: delve_web(n, False), "delve_web_torn": lambda n: delve_web(n, True)}

if __name__ == "__main__":
	args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [os.getcwd()]
	FOLDER = os.path.join(args[0], OUT)
	os.makedirs(FOLDER, exist_ok=True)
	bpy.ops.wm.read_factory_settings(use_empty=True)
	for name in args[1:] or MODELS:
		MODELS[name](name)
