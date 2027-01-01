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


MODELS = {"dread_floor_a": lambda n: dread_floor(n, 0), "dread_floor_b": lambda n: dread_floor(n, 1), "dread_wall_a": lambda n: dread_wall(n, 0),
	"dread_wall_b": lambda n: dread_wall(n, 1), "dread_post": dread_post, "dread_pillar": dread_pillar, "dread_door": dread_door,
	"dread_brazier": lambda n: dread_brazier(n, False), "dread_brazier_lit": lambda n: dread_brazier(n, True)}

if __name__ == "__main__":
	args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [os.getcwd()]
	FOLDER = os.path.join(args[0], OUT)
	os.makedirs(FOLDER, exist_ok=True)
	bpy.ops.wm.read_factory_settings(use_empty=True)
	for name in args[1:] or MODELS:
		MODELS[name](name)
