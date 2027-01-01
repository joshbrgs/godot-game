# The villages of the storybook look: crooked timbered houses under tiles of orange and plum, a tavern, a market, a mill and
# all the trades, and what stands about between them. Run like storybook.py:
#   blender -b --python art/blender/storybook_village.py -- <folder of the project> [names...]
# It writes art/models/storybook/village/<name>.glb and art/models/storybook/props/<name>.glb, which tools/bake_storybook.gd turns
# into the meshes of art/models/buildings and art/models/props.
#
# Doors are towards -y (the game's +z). A cell is two metres, and nothing may reach much beyond the cells a building has.
import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
	sys.path.insert(0, HERE)

import bpy  # Before bmesh, which comes with it.
import bmesh
from mathutils import Vector

import storybook_castle as castle
from storybook_castle import FLAME, FOOT, GOLD, HOLLOW, IRON, PALE, PANE, PLANK, SIDES, STONE, TILES, WOOD, banner, block, cone, crown, drum, face, \
	finial, gable, ivy, lantern, log, loop, pennant, slabs, solid, stones, tiles, tower, window
from storybook_kit import TAU, Model, mix, rgb

PLUM = ("54346e", "b07cc4")
ROSE = ("8a3040", "e0705c")
MOSSY = ("45603a", "93ac58")
PLASTER = ("ecdcba", "fff6de")
CREAM = ("eccb94", "ffe7b8")
TIMBER = ("3f2a2c", "73503f")
TEAL = ("2c5a66", "52929a")
RED = ("8a2f3a", "cf5a50")
CLOTHS = ("c83c48", "f2e4c8", "e8a23c", "3f8f8c", "7c4f9c")
BLOOMS = ("ff7f9f", "ffd25c", "c38bff", "ffffff", "ff9a50")


# Houses in general ------------------------------------------------------------------------------------------------------

def frame(m, out, middle, half, z0, z1, bays=3, holes=(), plaster=PLASTER, brace=True, post=0.17, gaps=()):
	"""A wall of plaster between timbers, facing out. holes are bays that get no brace, for what goes there, and gaps are
	stretches (middle, half as wide) without a post."""
	put = face(middle, out)
	d = m.dice
	for i in range(bays):
		u0, u1 = -half + 2 * half * i / bays, -half + 2 * half * (i + 1) / bays
		mesh = bmesh.new()
		mid = (u0 + u1) / 2
		mesh.faces.new([mesh.verts.new(put(u, h, 0.0)) for u, h in ((u0, z0), (u1, z0), (u1, z1), (u0, z1))])
		daub(m, mesh, put(0, 0, 1) - put(0, 0, 0), plaster)
		if brace and i not in holes:
			lean = 1 if i < bays / 2 else -1
			m.beam(put(mid - lean * (u1 - u0) * 0.42, z0 + 0.05, 0.05), put(mid + lean * (u1 - u0) * 0.42, z1 - 0.05, 0.05), (0.12, 0.12), TIMBER, dye="wood")
	for i in range(bays + 1):
		u = -half + 2 * half * i / bays
		if any(abs(u - at) < wide + post / 2 for at, wide in gaps):
			continue
		m.beam(put(u, z0 - 0.04, 0.05), put(u + d.uniform(-0.02, 0.02), z1 - 0.12, 0.05), post, TIMBER, dye="wood")
	# The upper one stays below a roof that starts there.
	for h in (z0, z1 - post):
		m.beam(put(-half - 0.08, h, 0.07), put(half + 0.08, h + d.uniform(-0.03, 0.03), 0.07), post * 1.1, TIMBER, dye="wood")
	return put


def daub(m, mesh, out, plaster):
	"""Plaster in small pieces, a little uneven. In one piece the shade of the timbers would lie on all of it."""
	bmesh.ops.subdivide_edges(mesh, edges=mesh.edges[:], cuts=4, use_grid_fill=True)
	for v in mesh.verts:
		v.co += out * m.dice.uniform(0.0, 0.02)
	m.add(mesh, plaster, jitter=0.02)


def storey(m, x0, x1, y0, y1, z0, z1, bays=(3, 2), holes=((), (), (), ()), sides=(0, 1, 2, 3), plaster=PLASTER, gaps={}):
	"""Four such walls. holes go by side: +x, -x, the front and the back. Gives back what puts things on each."""
	solid(m, (x0 + 0.03, y0 + 0.03, z0), (x1 - 0.03, y1 - 0.03, z1), plaster[0], dye="")
	found = {}
	for i in sides:
		out = SIDES[i]
		middle = ((x0 + x1) / 2 if out[0] == 0 else (x1 if out[0] > 0 else x0), (y0 + y1) / 2 if out[1] == 0 else (y1 if out[1] > 0 else y0))
		half = (x1 - x0) / 2 if out[0] == 0 else (y1 - y0) / 2
		found[i] = frame(m, out, middle, half, z0, z1, bays[0] if out[0] == 0 else bays[1], holes[i], plaster, gaps=gaps.get(i, ()))
	return found


def footing(m, x0, x1, y0, y1, high=0.5, sides=(0, 1, 2, 3), paint=STONE, skip=None):
	solid(m, (x0 + 0.04, y0 + 0.04, -0.3), (x1 - 0.04, y1 - 0.04, high))
	for i in sides:
		out = SIDES[i]
		middle = ((x0 + x1) / 2 if out[0] == 0 else (x1 if out[0] > 0 else x0), (y0 + y1) / 2 if out[1] == 0 else (y1 if out[1] > 0 else y0))
		half = (x1 - x0) / 2 if out[0] == 0 else (y1 - y0) / 2
		stones(m, face(middle, out), (-half - 0.04, half + 0.04), (-0.3, high), paint, tall=0.38, long=0.55, deep=0.07, moss=0.35, skip=skip if i == 2 else None)


def pane(m, put, u, h, wide=0.62, tall=0.72, shutters=TEAL, box=False):
	"""A window of a house: leaded, with its shutters open and maybe a box of flowers. h is its sill."""
	half = wide / 2
	mesh = bmesh.new()
	mesh.faces.new([mesh.verts.new(put(u + a, h + b, 0.085)) for a, b in ((-half, 0), (half, 0), (half, tall), (-half, tall))])
	m.add(mesh, PANE, glow=True)
	for s in (-1, 1):
		m.beam(put(u + s * half, h - 0.04, 0.1), put(u + s * half, h + tall + 0.04, 0.1), 0.09, WOOD)
		if shutters:
			m.beam(put(u + s * (half + 0.2), h - 0.02, 0.11), put(u + s * (half + 0.2), h + tall + 0.02, 0.11), flat(put, 0.27, 0.05), shutters, bevel=0.1)
			for k in (0.2, 0.8):
				m.beam(put(u + s * (half + 0.08), h + tall * k, 0.145), put(u + s * (half + 0.32), h + tall * k, 0.145), 0.035, TIMBER, bevel=0)
	for b in (0.0, tall):
		m.beam(put(u - half - 0.07, h + b, 0.11), put(u + half + 0.07, h + b, 0.11), 0.1, WOOD)
	m.beam(put(u, h, 0.1), put(u, h + tall, 0.1), 0.04, WOOD, bevel=0)
	if box:
		m.beam(put(u - half - 0.05, h - 0.17, 0.24), put(u + half + 0.05, h - 0.17, 0.24), 0.18, PLANK)
		for i in range(5):
			a = u - half + wide * i / 4
			m.ball(0.1, put(a, h - 0.03, 0.25), ("3c7034", "86b048"), fine=1, rough=0.3)
			m.ball(0.06, put(a + 0.04, h + 0.06 + 0.04 * (i % 2), 0.3), m.dice.choice(BLOOMS), fine=1)


def flat(put, wide, thick):
	"""The thickness of an upright beam that lies flat on a wall: a beam's first side is along x, or along y if it faces x."""
	out = put(0, 0, 1) - put(0, 0, 0)
	return (wide, thick) if abs(out.y) > abs(out.x) else (thick, wide)


def door(m, put, u, sill, wide=0.86, tall=1.75, paint=TEAL, around=STONE, steps=1):
	"""Round at the top, with a lamp beside it."""
	half = wide / 2
	spring = tall - half * 0.8
	n = 4
	for i in range(n):
		a = -half + wide * (i + 0.5) / n
		top = spring + half * 0.8 * math.sqrt(max(0.0, 1 - (a / half) ** 2))
		m.beam(put(u + a, sill, 0.06), put(u + a, sill + top, 0.06), flat(put, wide / n - 0.015, 0.1), paint, bevel=0.1)
	for h in (0.35, spring - 0.1):
		m.beam(put(u - half * 0.9, sill + h, 0.13), put(u + half * 0.7, sill + h, 0.13), 0.06, IRON)
	m.ball(0.05, put(u + half * 0.6, sill + tall * 0.48, 0.15), GOLD, fine=1)
	for s in (-1, 1):
		for i in range(4):
			h = spring * (i + 0.5) / 4
			m.ball((0.15, 0.15, spring / 7.4), put(u + s * (half + 0.1), sill + h, 0.05), around, fine=1, rough=0.2, dye="stone")
	for i in range(7):
		a = math.pi * i / 6
		m.ball((0.15, 0.15, 0.13), put(u + math.cos(a) * (half + 0.1), sill + spring + math.sin(a) * (half * 0.8 + 0.1), 0.05), around, fine=1, rough=0.2, dye="stone")
	for i in range(steps):
		at = put(u, sill - 0.14 - 0.15 * i, 0.2 + 0.26 * i)
		wide_ = half + 0.16 + 0.1 * i
		m.lathe([(0.98, -0.14), (1.0, 0.08), (0.93, 0.13)], STONE, sides=11, at=at, stretch=(wide_, 0.34) if abs((put(0, 0, 1) - put(0, 0, 0)).y) > 0.5 else (0.34, wide_),
			rough=0.03, dye="stone")


def gable_wall(m, x, half, eaves, ridge, way, along_y=False, middle=0.0, plaster=PLASTER):
	"""The plaster under the end of a roof, at x (or y) and facing way (-1 or 1), with its timbers."""
	out = (0, way) if along_y else (way, 0)
	put = face((middle, x) if along_y else (x, middle), out)
	mesh = bmesh.new()
	mesh.faces.new([mesh.verts.new(put(u, h, 0)) for u, h in ((-half, eaves), (half, eaves), (0, ridge))])
	daub(m, mesh, put(0, 0, 1) - put(0, 0, 0), plaster)
	tall = ridge - eaves
	m.beam(put(0, eaves, 0.05), put(0, ridge - 0.1, 0.05), 0.15, TIMBER, dye="wood")
	m.beam(put(-half * 0.5, eaves + tall * 0.48, 0.05), put(half * 0.5, eaves + tall * 0.48, 0.05), 0.13, TIMBER, dye="wood")
	for s in (-1, 1):
		m.beam(put(s * half * 0.62, eaves, 0.05), put(s * half * 0.1, eaves + tall * 0.46, 0.05), 0.12, TIMBER, dye="wood")
	return put


def chimney(m, x, y, low, high, r=0.3):
	n = round((high - low) / 0.3)
	for i in range(n):
		t = i / max(1, n - 1)
		m.lathe([(r * (1.1 - 0.2 * t), -0.16), (r * (1.15 - 0.2 * t), 0.0), (r * (1.08 - 0.2 * t), 0.15)], STONE if i % 2 else PALE, sides=7,
			at=(x + 0.05 * math.sin(i * 1.3), y, low + 0.15 + i * 0.3), rough=0.07, dye="stone")
	m.lathe([(r * 1.05, 0), (r * 1.2, 0.08), (r * 0.9, 0.14)], ("7f4038", "b8644a"), sides=8, at=(x, y, high))
	for s in (-1, 1):
		m.lathe([(0.09, 0), (0.07, 0.26)], TILES, sides=6, at=(x + s * 0.11, y, high + 0.1))


def sign(m, put, u, h, draw, paint="e8e8e8", dye="team"):
	"""Hangs out over the street; draw adds what is on it at a point."""
	m.beam(put(u, h, 0.0), put(u, h + 0.05, 0.95), 0.07, WOOD)
	m.beam(put(u, h - 0.35, 0.0), put(u, h, 0.5), 0.05, WOOD)
	for k in (0.42, 0.84):
		m.beam(put(u, h - 0.02, k), put(u, h - 0.2, k), 0.025, IRON, bevel=0)
	m.beam(put(u, h - 0.45, 0.3), put(u, h - 0.45, 0.95), flat(put, 0.5, 0.07)[::-1], paint, bevel=0.12, dye=dye)
	draw(put(u, h - 0.45, 0.63))


def barrel(m, x, y, z=0.0, r=0.27, tall=0.66, lying=False):
	turn = (90, 0, 0) if lying else (0, 0, 0)
	m.lathe([(r * 0.8, 0), (r, tall * 0.3), (r * 1.04, tall * 0.5), (r, tall * 0.7), (r * 0.8, tall)], PLANK, sides=10, at=(x, y, z + (r if lying else 0)), turn=turn)
	for k in (0.2, 0.74):
		at = (x, y - tall * k, z + r) if lying else (x, y, z + tall * k)
		m.lathe([(r * 0.99, 0), (r * 1.05, 0.03), (r * 0.99, 0.07)], IRON, sides=10, at=at, turn=turn)


def crate(m, x, y, z=0.0, size=0.5, turn=0.0, full=None):
	m.box((size * 0.94, size * 0.94, size * 0.8), (x, y, z + size * 0.42), PLANK, turn=(0, 0, turn), bevel=0.06)
	a = math.radians(turn)
	for s in (-1, 1):
		for h in (0.1, 0.74):
			for c, e in ((math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a))):
				m.box((size * 1.04, 0.05, 0.09), (x - e * s * size * 0.49, y + c * s * size * 0.49, z + size * h), WOOD, turn=(0, 0, math.degrees(math.atan2(e, c))), bevel=0.15)
	if full:
		for i in range(7):
			b = TAU * i / 6
			q = 0.0 if i == 6 else size * 0.29
			m.ball(size * 0.17, (x + math.cos(b) * q, y + math.sin(b) * q, z + size * (0.94 if i == 6 else 0.86)), full, fine=1, rough=0.1)


def sack(m, x, y, z=0.0, size=0.3):
	m.ball((size * 0.8, size * 0.7, size), (x, y, z + size * 0.85), ("a98c63", "e2c998"), fine=2, rough=0.15, grain=1.5)
	m.lathe([(size * 0.25, 0), (size * 0.16, size * 0.2), (size * 0.32, size * 0.42)], ("c0a478", "e2c998"), sides=7, at=(x, y, z + size * 1.65))


def bush(m, x, y, r=0.3, blooms=None):
	m.ball((r, r, r * 0.85), (x, y, r * 0.6), ("2f6430", "8ab84a"), fine=2, rough=0.35, grain=2.5)
	for i in range(5 if blooms else 0):
		a, b = m.dice.uniform(0, TAU), m.dice.uniform(0.2, 1.1)
		m.ball(0.06, (x + math.cos(a) * r * math.cos(b), y + math.sin(a) * r * math.cos(b), r * 0.6 + r * 0.85 * math.sin(b)), blooms, fine=1)


def dormer(m, x, y_wall, z, paint, wide=0.55, deep=1.0):
	"""A little window with a roof of its own, looking out of a roof towards -y."""
	solid(m, (x - wide, y_wall, z), (x + wide, y_wall + deep, z + 0.75), PLASTER[1], dye="")
	put = face((x, y_wall), (0, -1))
	pane(m, put, 0, z + 0.12, 0.55, 0.52, None)
	gable_wall(m, y_wall, wide, z + 0.72, z + 1.32, -1, along_y=True, middle=x)
	gable(m, y_wall, y_wall + deep, wide, z + 0.72, z + 1.32, paint, over=0.16, along_y=True, middle=x)


# Homes ------------------------------------------------------------------------------------------------------------------

def house(name, kind, joined):
	"""joined: 1 if the row goes on towards -x, 2 towards +x; there its walls and roof run to the edge of its cells."""
	m = Model(name, 200 + kind * 4 + joined)
	x0, x1 = -2.0 if joined & 1 else -1.68, 2.0 if joined & 2 else 1.68
	y0, y1 = -1.5, 1.5
	sides = [i for i in (0, 1, 2, 3) if not (i == 0 and joined & 2 or i == 1 and joined & 1)]
	gap = lambda u, h: -0.97 < u - (0.0 - (x0 + x1) / 2) + 0.0 < -0.03 and h > 0.3
	footing(m, x0, x1, y0, y1, 0.45, sides)
	roof = TILES if (kind + joined) % 2 else PLUM
	middle = (x0 + x1) / 2
	below = {2: [(-0.72 - middle, 0.46), (0.9 - middle, 0.33)], 3: [(0, 0.33)]}
	if kind == 1:
		eaves, ridge = 2.35, 4.75
		walls = storey(m, x0, x1, y0, y1, 0.45, eaves, (4, 3), ((1,), (1,), (0, 1, 2, 3), (1, 2)), sides, gaps=below)
		half = y1 - y0
	else:
		walls = storey(m, x0, x1, y0, y1, 0.45, 2.35, (4, 3), ((1,), (1,), (0, 1, 2, 3), (1, 2)), sides, CREAM, below)
		y0, y1 = -1.75, 1.6
		for i in range(5):
			x = x0 + 0.2 + (x1 - x0 - 0.4) * i / 4
			m.beam((x, y0 - 0.1, 2.44), (x, y1, 2.44), 0.16, TIMBER, dye="wood")
		upper = storey(m, x0, x1, y0, y1, 2.52, 4.1, (4, 3), ((1,), (1,), (1, 2), (1, 2)), sides, gaps={2: [(0, 0.47)]})
		pane(m, upper[2], -0.02, 2.95, 0.95, 0.74, RED, True)
		eaves, ridge = 4.1, 6.5
	front = walls[2]
	door(m, front, -0.72 - middle, 0.38, tall=1.55, paint=TEAL if joined % 2 else RED, steps=2)
	lantern(m, front, -0.05 - middle, 1.5, 0.75)
	pane(m, front, 0.9 - middle, 1.05, 0.66, 0.72, TEAL if joined % 2 else RED, True)
	pane(m, walls[3], 0.0, 1.1)
	half, mid = (y1 - y0) / 2, (y0 + y1) / 2
	for i, x, way in ((0, x1, 1), (1, x0, -1)):
		if i in sides:
			gable_wall(m, x, half, eaves, ridge, way, middle=mid)
			pane(m, walls[i], 0.0, 1.1)
			pane(m, face((x, mid), (way, 0)), 0.0 + 0.32, eaves + 0.3, 0.42, 0.5, None)
	over = 0.3
	gable(m, x0 + (over if joined & 1 else 0), x1 - (over if joined & 2 else 0), half, eaves, ridge, roof, over, middle=mid, boards=(not joined & 1, not joined & 2))
	if kind == 2:
		dormer(m, 0.75 if joined != 1 else -0.75, -1.45, eaves + 0.35, roof, 0.5, 1.2)
	chimney(m, 1.05, 0.65, eaves + 0.6, ridge + 0.65)
	if not joined & 2:
		bush(m, 1.62, -1.72, 0.26, BLOOMS[kind])
	if not joined & 1:
		barrel(m, -1.66, -1.72, 0, 0.22, 0.56)
		ivy(m, walls[2], -1.55 - middle, 0.2, eaves - 0.2, 0.22)
	m.finish(VILLAGE, reach=0.9, angle=35)


def hall(name, kind):
	"""The heart of a village: a hall with a tower for its bell."""
	m = Model(name, 220 + kind)
	footing(m, -2.6, 1.5, -1.9, 1.9, 0.6)
	walls = storey(m, -2.6, 1.5, -1.9, 1.9, 0.6, 2.9, (5, 4), ((), (1, 2), (0, 1, 2, 3, 4), (1, 3)), (1, 2, 3), gaps={2: [(0, 0.55), (-1.35, 0.35), (1.35, 0.35)]})
	door(m, walls[2], 0.0, 0.58, 1.1, 2.0, RED, steps=3)
	for u in (-1.35, 1.35):
		pane(m, walls[2], u, 1.35, 0.7, 0.9, TEAL, True)
		pane(m, walls[3], u * 0.6, 1.4, 0.7, 0.9)
		pane(m, walls[1], u * 0.55, 1.4, 0.6, 0.85)
	lantern(m, walls[2], 0.82, 1.9, 0.9)
	lantern(m, walls[2], -0.82, 1.9, 0.9)
	gable_wall(m, -2.6, 1.9, 2.9, 5.5, -1)
	gable(m, -2.6, 1.4, 1.9, 2.9, 5.5, PLUM)
	dormer(m, -1.2, -1.65, 3.25, PLUM)
	dormer(m, 0.35, -1.65, 3.25, PLUM)
	chimney(m, -1.9, 0.9, 3.9, 6.0)
	# The tower.
	x, y = 1.85, 0.1
	top = 5.0 if kind == 1 else 6.0
	solid(m, (x - 0.85, y - 0.85, -0.3), (x + 0.85, y + 0.85, top))
	for i, out in enumerate(SIDES):
		put = face((x + out[0] * 0.85, y + out[1] * 0.85), out)
		stones(m, put, (-0.88, 0.88), (-0.3, top - 1.5), STONE, tall=0.4, long=0.55, deep=0.06, moss=0.3)
		frame(m, out, (x + out[0] * 0.92, y + out[1] * 0.92), 0.92, top - 1.5, top, 2, (0, 1), CREAM)
		put = face((x + out[0] * 0.95, y + out[1] * 0.95), out)
		if i != 1:
			window(m, put, 0.0, 1.5, 0.42, 1.1)
			# A clock.
			m.lathe([(0.48, 0.0), (0.5, 0.06), (0.42, 0.08)], GOLD, sides=14, at=put(0, top - 0.75, 0.06), turn=(90, 0, math.degrees(math.atan2(out[1], out[0])) + 90))
			m.lathe([(0.4, 0.0), (0.02, 0.02)], "f6ecd2", sides=14, at=put(0, top - 0.75, 0.13), turn=(90, 0, math.degrees(math.atan2(out[1], out[0])) + 90))
			m.beam(put(0, top - 0.75, 0.17), put(0, top - 0.43, 0.17), 0.04, IRON, bevel=0)
			m.beam(put(0, top - 0.75, 0.17), put(0.2, top - 0.66, 0.17), 0.045, IRON, bevel=0)
	for a in (-1, 1):
		for b in (-1, 1):
			m.beam((x + a * 0.75, y + b * 0.75, top), (x + a * 0.75, y + b * 0.75, top + 0.85), 0.15, TIMBER, dye="wood")
	m.lathe([(0.3, 0.0), (0.24, 0.12), (0.17, 0.35), (0.05, 0.45)], GOLD, sides=10, at=(x, y, top + 0.25))
	cone(m, x, y, top + 0.85, 1.35, 2.1, TILES, sides=8, tip=1.0)
	pennant(m, x, y, top + 3.4, 0.9)
	for a in (-1, 1):
		bush(m, -0.55 + a * 1.9, -2.2, 0.3, BLOOMS[a])
	# A yard, open towards the street.
	for s in (-1, 1):
		fence(m, [(s * 2.95, 2.95), (s * 2.95, -2.6)])
		fence(m, [(s * 2.95, -2.75), (s * 1.9, -2.75)])
		bush(m, s * 2.6, -2.45, 0.26, BLOOMS[1 - s])
	fence(m, [(-2.95, 2.95), (2.95, 2.95)])
	for i in range(5):
		bush(m, -2.3 + 1.1 * i, 2.55, 0.22 + 0.05 * (i % 2), BLOOMS[i])
	if kind == 2:
		banner(m, face((x + 0.9, y), (1, 0)), 0, top - 1.55, 0.6, 1.3, 0.1)
	m.finish(VILLAGE, reach=1.0, angle=35)


def tavern(name, kind):
	"""Crooked and roomy: a long house, a wing towards the street, and a round tower with the stairs."""
	m = Model(name, 230 + kind)
	up = 0.0 if kind == 1 else 1.55
	footing(m, -2.7, 2.7, -0.9, 2.3, 0.55, (0, 1, 2, 3))
	walls = storey(m, -2.7, 2.7, -0.9, 2.3, 0.55, 2.8, (6, 3), ((1,), (1,), (0, 1, 2, 3, 4, 5), (1, 4)), plaster=CREAM, gaps={2: [(-0.62, 0.5), (-2.05, 0.35)]})
	if up:
		for i in range(7):
			x = -2.5 + 5.0 * i / 6
			m.beam((x, -1.15, 2.88), (x, 2.5, 2.88), 0.16, TIMBER, dye="wood")
		second = storey(m, -2.75, 2.75, -1.1, 2.4, 2.95, 2.8 + up, (6, 3), ((1,), (1,), (1, 4), (1, 4)))
		for u in (-1.35,):
			pane(m, second[2], u, 3.35, 0.7, 0.7, TEAL, True)
		pane(m, second[0], 0, 3.35)
		pane(m, second[1], 0, 3.35)
		pane(m, second[3], 1.35, 3.35)
		pane(m, second[3], -1.35, 3.35)
	eaves, ridge = 2.8 + up, 5.5 + up
	for s in (-1, 1):
		gable_wall(m, s * 2.72, 1.68, eaves, ridge, s, middle=0.7)
		pane(m, walls[0 if s > 0 else 1], 0, 1.25)
		pane(m, face((s * 2.72, 0.7), (s, 0)), 0.34, eaves + 0.4, 0.5, 0.6, None)
	gable(m, -2.7, 2.7, 1.72, eaves, ridge, PLUM, middle=0.7, over=0.3)
	# The wing.
	footing(m, 0.2, 2.5, -2.3, -0.9, 0.55, (0, 1, 2))
	wing = storey(m, 0.2, 2.5, -2.3, -0.9, 0.55, 2.7, (3, 2), ((0,), (), (0, 1, 2), ()), (0, 1, 2), CREAM, {2: [(0, 0.58)]})
	for i in range(4):
		x = 0.3 + 2.1 * i / 3
		m.beam((x, -2.6, 2.79), (x, -0.9, 2.79), 0.15, TIMBER, dye="wood")
	over = storey(m, 0.1, 2.6, -2.55, -0.8, 2.87, 4.25 + up * 0.6, (3, 2), ((), (), (1,), ()), (0, 1, 2))
	pane(m, over[2], 0, 3.2, 0.85, 0.8, RED, True)
	gable_wall(m, -2.55, 1.25, 4.25 + up * 0.6, 6.1 + up * 0.6, -1, along_y=True, middle=1.35)
	gable(m, -2.5, 0.9, 1.25, 4.25 + up * 0.6, 6.1 + up * 0.6, TILES, along_y=True, middle=1.35, over=0.28)
	pane(m, wing[2], 0, 1.15, 1.15, 0.95, TEAL, True)
	# The way in, in the corner, and the stairs in their tower.
	door(m, walls[2], -0.62, 0.52, 1.0, 1.95, RED, steps=2)
	lantern(m, walls[2], -1.35, 1.75, 0.9)
	pane(m, walls[2], -2.05, 1.2, 0.7, 0.85, TEAL)
	tower(m, -2.35, -0.95, 0.0, 4.4 + up, 0.66, 0, wide=0.8, crowned=False, moss=0.3)
	cone(m, -2.35, -0.95, 4.35 + up, 0.98, 2.1, TILES, sides=10, tip=0.9)
	for h, a in ((1.3, -30), (2.6, 20), (3.5 + up, -20)):
		b = math.radians(a)
		out = (math.sin(b), -math.cos(b))
		window(m, face((-2.35 + out[0] * 0.7, -0.95 + out[1] * 0.7), out), 0, h, 0.3, 0.7)

	def mug(at):
		m.lathe([(0.11, -0.13), (0.12, 0.12)], GOLD, sides=8, at=at)
		m.ball((0.13, 0.13, 0.07), (at.x, at.y, at.z + 0.14), "fff6e0", fine=1, rough=0.2)
	sign(m, over[2], -0.95, 3.3, mug)
	chimney(m, 2.1, 1.5, eaves + 0.6, ridge + 0.7, 0.34)
	for x, y in ((-1.5, -1.75), (-1.95, -1.9), (-1.7, -2.2)):
		barrel(m, x, y)
	m.beam((-0.7, -2.45, 0.55), (-0.0, -2.45, 0.55), (0.4, 0.07), PLANK)
	for x in (-0.6, -0.1):
		m.beam((x, -2.45, 0), (x, -2.45, 0.52), 0.1, WOOD)
	ivy(m, over[0], 0.4, 0.5, 4.0, 0.3)
	m.finish(VILLAGE, reach=1.0, angle=35)


def market(name, kind):
	"""A roof on posts over the stalls; later with the guild's room above and a bell."""
	m = Model(name, 240 + kind)
	slabs(m, -1.95, 1.95, -1.95, 1.95, 0.1, 0.6)
	for s in (0, 1, 2, 3):
		out = SIDES[s]
		stones(m, face((out[0] * 1.95, out[1] * 1.95), out), (-1.95, 1.95), (-0.3, 0.08), FOOT, tall=0.4)
	high = 2.35
	for x in (-1.65, 0.0, 1.65):
		for y in (-1.5, 1.5):
			if kind == 2:
				m.lathe([(0.24, 0.1), (0.2, 0.3), (0.18, 1.5), (0.25, 1.7)], PALE, sides=8, at=(x, y, 0), dye="stone")
				m.beam((x, y, 1.65), (x, y, high), 0.2, TIMBER, dye="wood")
			else:
				m.beam((x, y, 0.1), (x, y, high), 0.19, TIMBER, dye="wood")
			for s in (-1, 1):
				if abs(x + s * 0.5) < 1.7:
					m.beam((x, y, high - 0.6), (x + s * 0.5, y, high - 0.03), 0.11, TIMBER, dye="wood")
	for y in (-1.5, 1.5):
		m.beam((-1.85, y, high), (1.85, y, high), 0.2, TIMBER, dye="wood")
	for x in (-1.65, 0, 1.65):
		m.beam((x, -1.7, high + 0.1), (x, 1.7, high + 0.1), 0.18, TIMBER, dye="wood")
	eaves, ridge = high + 0.2, high + 2.2
	if kind == 2:
		walls = storey(m, -1.8, 1.8, -1.65, 1.65, high + 0.25, high + 1.75, (4, 3), ((1,), (1,), (1, 2), (1, 2)))
		for i in (2, 3):
			for u in (-0.55, 0.55):
				pane(m, walls[i], u, high + 0.6, 0.62, 0.75, TEAL, i == 2)
		pane(m, walls[0], 0, high + 0.6)
		pane(m, walls[1], 0, high + 0.6)
		eaves, ridge = high + 1.75, high + 3.7
	for s in (-1, 1):
		gable_wall(m, s * 1.8, 1.68, eaves, ridge, s)
	gable(m, -1.8, 1.8, 1.72, eaves, ridge, TILES if kind == 1 else ROSE, over=0.28)
	x, y = 0.0, 0.0
	for a in (-1, 1):
		for b in (-1, 1):
			m.beam((a * 0.3, b * 0.3, ridge - 0.35), (a * 0.3, b * 0.3, ridge + 0.75), 0.1, TIMBER, dye="wood")
	m.lathe([(0.2, 0.0), (0.16, 0.1), (0.1, 0.26), (0.03, 0.32)], GOLD, sides=8, at=(0, 0, ridge + 0.3))
	cone(m, 0, 0, ridge + 0.72, 0.6, 0.95, PLUM, sides=8, tip=0.7)
	# Awnings in stripes, and what is sold.
	for side in (-1, 1):
		n = 8
		for i in range(n):
			a, b = -1.6 + 3.2 * i / n, -1.6 + 3.2 * (i + 1) / n
			mesh = bmesh.new()
			points = [(a, 1.55, 2.05), (b, 1.55, 2.05), (b, 2.15, 1.72), (a, 2.15, 1.72)]
			v = [mesh.verts.new((x, side * y, z)) for x, y, z in points] + [mesh.verts.new((x, side * 2.16, 1.58 - 0.05 * (k == 1))) for k, x in enumerate((b, (a + b) / 2, a))]
			mesh.faces.new((v[3], v[2], v[1], v[0]) if side > 0 else (v[0], v[1], v[2], v[3]))
			mesh.faces.new((v[6], v[5], v[4], v[2], v[3]) if side > 0 else (v[3], v[2], v[4], v[5], v[6]))
			m.add(mesh, "e8e8e8" if i % 2 else "fff2d8", dye="team" if i % 2 else "")
		m.beam((-1.45, side * 1.5, 0.72), (1.45, side * 1.5, 0.72), (0.55, 0.08), PLANK)
		for x in (-1.3, 1.3):
			m.beam((x, side * 1.5, 0.1), (x, side * 1.5, 0.7), 0.12, WOOD)
		for i, fruit in enumerate(("d8433c", "f09a30", "86b04a", "8a4f9e")):
			crate(m, -1.05 + 0.7 * i, side * 1.5, 0.76, 0.42, 4 * i, fruit)
	sack(m, 1.55, -0.6)
	sack(m, 1.5, -0.1, 0, 0.26)
	barrel(m, -1.5, 0.3)
	lantern(m, face((1.65, -1.6), (0, -1)), 0, 1.55 if kind == 1 else 1.8, 0.8)
	m.finish(VILLAGE, reach=1.0, angle=35)


def sails(m, x, y, z, long, wide, turn=22.0):
	"""Four of them, of cloth on lattices."""
	m.beam((x, y + 0.5, z), (x, y - 0.28, z), 0.2, WOOD)
	m.ball(0.16, (x, y - 0.3, z), GOLD, fine=1)
	for k in range(4):
		a = math.radians(turn + 90 * k)
		way, side = Vector((math.sin(a), 0, math.cos(a))), Vector((math.cos(a), 0, -math.sin(a)))
		hub = Vector((x, y - 0.18, z))
		m.beam(hub, hub + way * long, 0.1, WOOD)
		mesh = bmesh.new()
		grid = []
		for i in range(5):
			t = i / 4
			grid.append([mesh.verts.new(hub + way * (long * (0.22 + 0.76 * t)) + side * (s * wide) + Vector((0, 0.05 * math.sin(s * 3) - 0.03, 0))) for s in (0.05, 0.55, 1.0)])
		for p, q in zip(grid, grid[1:]):
			for j in range(2):
				mesh.faces.new((p[j], p[j + 1], q[j + 1], q[j]))
				mesh.faces.new([mesh.verts.new(v.co + Vector((0, 0.01, 0))) for v in (q[j], q[j + 1], p[j + 1], p[j])])
		m.add(mesh, ("e4d2b0", "fff3d8"))
		for i in range(5):
			t = 0.22 + 0.76 * i / 4
			m.beam(hub + way * long * t - side * 0.02, hub + way * long * t + side * wide, 0.05, PLANK, bevel=0)
		m.beam(hub + way * long * 0.2 + side * wide, hub + way * long + side * wide, 0.05, PLANK, bevel=0)


def mill(name, kind):
	m = Model(name, 250 + kind)
	if kind == 1:
		base, high, top = 1.45, 4.4, 1.0
		solid(m, (-0.9, -0.9, -0.3), (0.9, 0.9, 1.0))
		stones(m, drum(0, 0, base - 0.06), (-math.pi * base, math.pi * base), (-0.3, 1.0), STONE, long=0.5, tall=0.4, deep=0.08, moss=0.4)
		m.lathe([(base - 0.08, -0.3), (base - 0.08, 0.98)], castle.MORTAR, sides=16, dye="stone")
		m.lathe([(base + 0.12, 0.96), (base + 0.1, 1.1)], TIMBER, sides=16)
		m.lathe([(1.3, 1.05), (1.18, 2.2), (1.08, 3.3), (top, high)], PLASTER, sides=12)
		for k in range(6):
			a = TAU * (k + 0.5) / 6
			m.beam((math.cos(a) * 1.31, math.sin(a) * 1.31, 1.05), (math.cos(a) * 1.0, math.sin(a) * 1.0, high), 0.15, TIMBER, dye="wood")
			b = TAU * (k + 1.5) / 6
			m.beam((math.cos(a) * 1.29, math.sin(a) * 1.29, 1.2), (math.cos(b) * 1.12, math.sin(b) * 1.12, 2.65), 0.11, TIMBER, dye="wood")
			m.beam((math.cos(a) * 1.15, math.sin(a) * 1.15, 2.7), (math.cos(b) * 1.15, math.sin(b) * 1.15, 2.7), 0.12, TIMBER, dye="wood")
	else:
		base, high, top = 1.5, 5.6, 1.05
		m.lathe([(base, -0.3), (base - 0.04, 0.5), (1.24, 3.0), (top, high)], castle.MORTAR, sides=16, dye="stone")
		rows = 13
		for j in range(rows):
			z0, z1 = -0.25 + (high + 0.2) * j / rows, -0.25 + (high + 0.2) * (j + 1) / rows
			r = base - (base - top) * max(0.0, (z0 + z1) / 2) / high
			stones(m, drum(0, 0, r), (-math.pi * r + 0.2 * (j % 2), math.pi * r + 0.2 * (j % 2)), (z0, z1), PALE, long=0.55, tall=1, deep=0.06, moss=0.3 if j < 4 else 0)
		# The stage.
		for k in range(12):
			a = TAU * k / 12
			b = TAU * (k + 1) / 12
			m.beam((math.cos(a) * 1.25, math.sin(a) * 1.25, 1.95), (math.cos(a) * 1.78, math.sin(a) * 1.78, 2.5), 0.1, TIMBER, dye="wood")
			m.beam((math.cos(a) * 1.82, math.sin(a) * 1.82, 2.5), (math.cos(a) * 1.82, math.sin(a) * 1.82, 3.15), 0.09, WOOD)
			m.beam((math.cos(a) * 1.82, math.sin(a) * 1.82, 3.1), (math.cos(b) * 1.82, math.sin(b) * 1.82, 3.1), 0.08, WOOD)
		m.lathe([(1.9, 2.48), (1.92, 2.6)], PLANK, sides=12)
	put = face((0, -base + (0.02 if kind == 2 else 0.06)), (0, -1))
	door(m, put, 0, 0.1, 0.85, 1.65, TEAL, steps=1)
	lantern(m, face((0, -base + 0.1), (0, -1)), 0.72, 1.35, 0.8)
	for a, h in ((75, 2.95 if kind == 1 else 3.6), (-75, 1.7 if kind == 1 else 1.5), (180, 2.95 if kind == 1 else 4.1)):
		b = math.radians(a)
		out = (math.sin(b), -math.cos(b))
		r = (1.3 - (h - 1.05) * 0.09 if kind == 1 else base - (base - top) * (h + 0.4) / high) + 0.02
		pane(m, face((out[0] * r, out[1] * r), out), 0, h, 0.46, 0.6, None)
	m.lathe([(top + 0.2, high - 0.05), (top + 0.18, high + 0.12)], TIMBER, sides=12)
	cone(m, 0, 0, high + 0.1, top + 0.38, 1.9, PLUM if kind == 1 else TILES, sides=12)
	sails(m, 0, -top - 0.35, high + 0.25, 2.15 if kind == 1 else 2.45, 0.6)
	for x, y in ((1.15, -1.5), (1.5, -1.25), (1.45, -1.65)):
		sack(m, x, y, 0, 0.27)
	barrel(m, -1.35, -1.45, 0, 0.24)
	m.finish(VILLAGE, reach=1.0, angle=35)


def smithy(name, kind):
	"""Open in front and on both sides, and deep enough to walk in; the forge glows before a stone wall at the back. Everything from
	y = 0.1 backwards is in the way, which is what open_front in smithy.tres says."""
	m = Model(name, 260 + kind)
	slabs(m, -2.9, 2.9, -2.9, 2.8, 0.06, 0.75, ("6f675f", "a0937f"))
	high = 3.0
	footing(m, -2.75, 2.75, 1.2, 2.7, 0.3, (0, 1, 3))
	solid(m, (-2.7, 1.9, 0), (2.7, 2.66, high))
	for i, half, middle in ((3, 2.75, (0, 2.68)), (0, 0.75, (2.72, 1.95)), (1, 0.75, (-2.72, 1.95))):
		stones(m, face(middle, SIDES[i]), (-half, half), (0.3, high), STONE, moss=0.2)
	inside = face((0, 1.9), (0, -1))
	stones(m, inside, (-2.7, 2.7), (0.1, high), ("5f5a5c", "8f867c"), skip=lambda u, h: abs(u) < 0.7 and h < 1.6)
	for s in (-1, 1):
		solid(m, (s * 2.72 - 0.05, 1.2, 0), (s * 2.72 + 0.05, 1.9, high))
		stones(m, face((s * 2.67, 1.55), (-s, 0)), (-0.35, 0.35), (0.1, high), STONE)
	# The forge, its hood, and a bellows beside it.
	stones(m, face((0, 1.0), (0, -1)), (-0.95, 0.95), (0.05, 0.85), STONE, tall=0.4, long=0.5)
	for s in (-1, 1):
		stones(m, face((s * 0.93, 1.45), (s, 0)), (-0.45, 0.45), (0.05, 0.85), STONE, tall=0.4, long=0.5)
	solid(m, (-0.92, 1.01, 0), (0.92, 1.9, 0.86))
	m.ball((0.7, 0.34, 0.13), (0, 1.4, 0.9), ("3a2a2c", "5a3a34"), fine=2, rough=0.4, grain=3)
	for i in range(13):
		m.ball(0.1, (m.dice.uniform(-0.5, 0.5), 1.38 + m.dice.uniform(-0.22, 0.22), 1.0), FLAME, fine=1, rough=0.3, glow=True)
	m.lathe([(1.0, 1.75), (0.6, 2.5), (0.45, 3.3)], STONE, sides=8, at=(0, 1.6, 0), stretch=(1, 0.72), dye="stone")
	m.lathe([(1.06, 1.68), (1.06, 1.8)], IRON, sides=8, at=(0, 1.6, 0), stretch=(1, 0.72))
	chimney(m, 0, 1.75, 3.2, 6.9 + 0.35 * kind, 0.46)
	m.ball((0.3, 0.42, 0.2), (1.4, 1.5, 0.75), ("6e4630", "a8744c"), fine=2)
	m.box((0.62, 0.9, 0.07), (1.4, 1.5, 0.94), PLANK)
	m.beam((1.4, 1.1, 0.95), (1.4, 0.55, 1.25), 0.06, WOOD)
	for x in (1.15, 1.65):
		m.beam((x, 1.5, 0), (x, 1.5, 0.7), 0.1, WOOD)
	m.lathe([(0.07, 0.0), (0.03, 0.45)], IRON, sides=6, at=(1.15, 1.5, 0.75), turn=(0, -90, 0))
	# Posts at the front, and halfway at the sides where the roof is heaviest.
	for x in (-2.7, 2.7):
		for y in (-2.65, -0.3):
			m.beam((x, y, 0), (x, y, high), 0.22, TIMBER, dye="wood")
			m.lathe([(0.22, 0.0), (0.18, 0.28)], STONE, sides=7, at=(x, y, 0), dye="stone")
			m.beam((x, y + 0.02, high - 0.8), (x * 0.72, y + 0.02, high - 0.05), 0.14, TIMBER, dye="wood")
		m.beam((x, -2.6, high - 0.7), (x, -1.9, high - 0.05), 0.13, TIMBER, dye="wood")
		m.beam((x, -2.85, high), (x, 2.7, high), 0.22, TIMBER, dye="wood")
	for y in (-2.65, -0.3):
		m.beam((-2.9, y, high), (2.9, y, high), 0.24, TIMBER, dye="wood")
	eaves, ridge = high + 0.1, high + 2.7
	if kind > 1:
		walls = storey(m, -2.75, 2.75, -2.7, 2.65, high + 0.1, high + 1.4, (6, 5), ((1, 3), (1, 3), (1, 4), (1, 4)))
		for u in (-1.35, 1.35):
			pane(m, walls[2], u, high + 0.4, 0.6, 0.64, RED if kind == 2 else TEAL, True)
		for i in (0, 1):
			for u in (-1.05, 1.05):
				pane(m, walls[i], u, high + 0.4, 0.55, 0.62)
		eaves, ridge = high + 1.4, high + 4.0
	for s in (-1, 1):
		gable_wall(m, s * 2.75, 2.68, eaves, ridge, s)
	gable(m, -2.75, 2.75, 2.72, eaves, ridge, ROSE, over=0.28)
	# The anvil on its block, a tub, tools on the wall, and the sign.
	x, y = -1.35, 0.5
	m.lathe([(0.32, 0.05), (0.28, 0.55)], WOOD, sides=8, at=(x, y, 0), rough=0.06)
	m.box((0.56, 0.24, 0.15), (x, y, 0.79), ("5a5668", "9a97a8"), bevel=0.2)
	m.box((0.24, 0.2, 0.18), (x, y, 0.63), IRON)
	m.lathe([(0.02, 0.0), (0.1, 0.26)], ("5a5668", "9a97a8"), sides=6, at=(x - 0.5, y, 0.79), turn=(0, 90, 0))
	m.beam((x + 0.1, y - 0.05, 0.9), (x + 0.34, y + 0.2, 0.92), 0.05, PLANK)
	m.box((0.12, 0.12, 0.1), (x + 0.08, y - 0.07, 0.91), IRON)
	m.lathe([(0.36, 0.05), (0.4, 0.58), (0.35, 0.58), (0.34, 0.46)], PLANK, sides=10, at=(0.35, 0.55, 0), close=(True, False))
	m.lathe([(0.35, 0.49), (0.01, 0.5)], "3f7fa6", sides=10, at=(0.35, 0.55, 0))
	m.beam((-2.45, 1.82, 1.95), (-1.05, 1.82, 1.95), 0.07, WOOD)
	for i in range(3 + kind):
		u = -2.35 + 0.28 * i
		m.beam((u, 1.8, 1.25), (u, 1.8, 1.95), 0.05, PLANK)
		m.box((0.2, 0.09, 0.11), (u, 1.77, 1.28), ("5a5668", "9a97a8"))
	# What is for sale: blades and a shield on the right.
	m.beam((1.0, 1.82, 2.15), (2.5, 1.82, 2.15), 0.07, WOOD)
	for i in range(2 + kind):
		u = 1.15 + 0.3 * i
		m.box((0.075, 0.03, 0.72), (u, 1.79, 1.72), ("b8bccb", "eef0f6"), bevel=0.3)
		m.box((0.24, 0.05, 0.05), (u, 1.79, 2.08), GOLD)
	for i in range(5):
		m.ball(0.17, (2.2 + 0.22 * (i % 2), 0.45 + 0.2 * i, 0.16), ("2b2833", "4b4657"), fine=1, rough=0.3)

	def hammer(at):
		m.beam((at.x, at.y, at.z - 0.18), (at.x, at.y, at.z + 0.1), 0.05, GOLD)
		m.box((0.13, 0.27, 0.12), (at.x, at.y, at.z + 0.1), GOLD)
	sign(m, face((2.7, -2.75), (0, -1)), 0, high - 0.1, hammer)
	lantern(m, face((-2.7, -2.75), (0, -1)), 0, 1.9, 0.95)
	lantern(m, face((0.0, -0.42), (0, -1)), 0, high - 0.55, 0.9)
	if kind == 3:
		banner(m, face((0, -2.75), (0, -1)), 0, high + 1.3, 0.6, 1.15, 0.1)
		for s in (-1, 1):
			finial(m, s * 2.9, 0, ridge + 0.25)
	barrel(m, -2.3, 0.75)
	m.finish(VILLAGE, reach=1.0, angle=35)


def barracks(name, kind):
	m = Model(name, 270 + kind)
	footing(m, -2.9, 2.9, -1.6, 1.8, 0.4)
	for i, half, middle in ((2, 2.9, (0, -1.58)), (3, 2.9, (0, 1.78)), (0, 1.7, (2.88, 0.1)), (1, 1.7, (-2.88, 0.1))):
		stones(m, face(middle, SIDES[i]), (-half, half), (0.4, 2.2), STONE, moss=0.15, skip=(lambda u, h: abs(u + 0.3) < 0.62) if i == 2 else None)
	solid(m, (-2.86, -1.56, 0), (2.86, 1.76, 2.2))
	front = face((0, -1.6), (0, -1))
	door(m, front, -0.3, 0.38, 1.15, 1.75, RED, steps=2)
	walls = storey(m, -2.95, 2.95, -1.75, 1.85, 2.25, 3.6, (7, 4), ((1, 2), (1, 2), (1, 3, 5), (1, 3, 5)))
	for i in (2, 3):
		for u in (-1.7, 0, 1.7):
			pane(m, walls[i], u, 2.6, 0.5, 0.62, RED)
	for u in (-2.3, 1.1, 2.3):
		loop(m, front, u, 1.35)
	for i, u in enumerate((-1.55, 0.7, 1.7)):
		m.lathe([(0.36, 0.0), (0.33, 0.06), (0.05, 0.14)], ("d0d0d0", "f4f4f4"), sides=12, at=front(u, 1.35, 0.09), turn=(90, 0, 0), dye="team")
		m.lathe([(0.37, -0.01), (0.39, 0.03), (0.35, 0.05)], GOLD, sides=12, at=front(u, 1.35, 0.09), turn=(90, 0, 0), close=(False, False))
		m.ball((0.08, 0.06, 0.08), front(u, 1.35, 0.24), GOLD, fine=1)
	for s in (-1, 1):
		gable_wall(m, s * 2.95, 1.8, 3.6, 5.7, s, middle=0.05)
		pane(m, walls[0 if s > 0 else 1], 0, 2.6, 0.5, 0.62)
		lantern(m, front, -0.3 + s * 0.85, 1.65, 0.85)
	gable(m, -2.95, 2.95, 1.82, 3.6, 5.7, TILES, middle=0.05, over=0.22)
	chimney(m, -1.6, 0.9, 4.3, 6.2)
	if kind == 2:
		tower(m, 2.35, 0.95, 0.0, 6.1, 0.78, 2.1, moss=0.15)
		pennant(m, 2.35, 0.95, 9.3, 0.9)
		window(m, face((2.35, 0.95 - 0.82), (0, -1)), 0, 4.9, 0.34, 0.85)
	# A rack of spears, a post to hit, and the banner.
	banner(m, walls[2], 0.85, 3.5, 0.55, 1.25, 0.1)
	banner(m, walls[2], -0.85, 3.5, 0.55, 1.25, 0.1)
	m.beam((2.0, -2.0, 0.9), (2.9, -2.0, 0.9), 0.08, WOOD)
	for i in range(4):
		x = 2.05 + 0.25 * i
		m.beam((x, -2.2, 0), (x + 0.03, -1.9, 1.9), 0.05, PLANK)
		m.lathe([(0.055, 0), (0.07, 0.06), (0.004, 0.3)], ("8a8798", "d8d6e2"), sides=4, at=(x + 0.03, -1.9, 1.88))
	m.finish(VILLAGE, reach=1.0, angle=35)


def target(m, x, y, high=0.95, r=0.46):
	"""Of straw, on three legs, with rings in the owner's colour and an arrow or two."""
	for a, b in ((-0.34, -0.1), (0.34, -0.1), (0, 0.5)):
		m.beam((x + a, y + b, 0), (x, y + 0.08, high + r * 0.9), 0.07, WOOD)
	m.lathe([(r, -0.12), (r * 1.05, 0.0), (r, 0.12)], ("b8904a", "f0d080"), sides=14, at=(x, y, high), turn=(80, 0, 0))
	for k, paint in enumerate(("fff6e0", "e8e8e8", "fff6e0", "e8e8e8")):
		q = r * (0.9 - 0.23 * k)
		m.lathe([(q, 0.0), (q * 0.98, 0.012), (0.01, 0.014)], paint, sides=14, at=(x, y - 0.12 - 0.012 * k, high + 0.022), turn=(80, 0, 0), dye="team" if k % 2 else "")
	for i in range(3):
		a = m.dice.uniform(0, TAU)
		q = r * m.dice.uniform(0.05, 0.6)
		at = Vector((x + math.cos(a) * q, y - 0.16, high + math.sin(a) * q))
		m.beam(at, at + Vector((m.dice.uniform(-0.05, 0.05), -0.5, 0.08)), 0.025, PLANK, bevel=0)
		m.box((0.1, 0.13, 0.02), at + Vector((0, -0.47, 0.075)), "fff6e0", bevel=0)
		m.box((0.02, 0.13, 0.1), at + Vector((0, -0.47, 0.075)), "fff6e0", bevel=0)


def dummy(m, x, y, turn=0.0):
	"""Of straw on a post, with a shield in the owner's colour."""
	a = math.radians(turn)
	c, s = math.cos(a), math.sin(a)
	m.beam((x, y, 0), (x, y, 1.25), 0.08, WOOD)
	m.beam((x - c * 0.36, y - s * 0.36, 0.98), (x + c * 0.36, y + s * 0.36, 1.02), 0.065, WOOD)
	m.ball((0.19, 0.16, 0.28), (x, y, 0.8), ("b8904a", "f0d080"), fine=2, rough=0.12)
	m.ball(0.13, (x, y, 1.26), ("b8904a", "f0d080"), fine=2, rough=0.08)
	m.lathe([(0.15, 0), (0.13, 0.08), (0.01, 0.2)], ("6a6678", "a8a6b6"), sides=9, at=(x, y, 1.3))
	m.lathe([(0.19, 0), (0.17, 0.03), (0.02, 0.06)], ("d8d8d8", "f4f4f4"), sides=11, at=(x + c * 0.36 + s * 0.08, y + s * 0.36 - c * 0.08, 0.96), turn=(90, 0, turn), dye="team")


def proving_grounds(name, kind):
	"""A ring of sand with a rail around it and a stand for those who watch, dummies to hit, and the house where the master-at-arms keeps
	the blunted weapons. The better one has a stand of stone with a roof, and a tower."""
	m = Model(name, 310 + kind)
	ring_x, ring_y, r = 0.75, -0.75, 2.2
	m.lathe([(3.05, -0.25), (3.0, 0.05), (r + 0.1, 0.09)], ("7d7466", "b4a68e"), sides=24, at=(ring_x, ring_y, 0), rough=0.03, dye="stone")
	m.lathe([(r + 0.12, 0.1), (r * 0.6, 0.115), (0.01, 0.12)], ("d0a868", "f0d8a0"), sides=24, at=(ring_x, ring_y, 0), rough=0.03)
	posts = 14
	for i in range(posts):
		a, b = TAU * (i + 0.5) / posts, TAU * (i + 1.5) / posts
		p = (ring_x + math.cos(a) * (r + 0.12), ring_y + math.sin(a) * (r + 0.12))
		q = (ring_x + math.cos(b) * (r + 0.12), ring_y + math.sin(b) * (r + 0.12))
		m.beam((*p, 0), (*p, 0.78), 0.11, TIMBER, dye="wood")
		m.ball(0.075, (*p, 0.8), GOLD if i % 2 else PALE, fine=1)
		if i == 9: # Where one goes in.
			continue
		for h in (0.36, 0.64):
			m.beam((*p, h), (*q, h), 0.06, PLANK)
	# Two at it, or rather their marks in the sand, and what they dropped.
	for i in range(9):
		a = i * 2.4
		q = 0.35 + 0.17 * i
		m.ball((0.12, 0.07, 0.012), (ring_x + math.cos(a) * q, ring_y + math.sin(a) * q, 0.122), "b48c54", fine=1, turn=(0, 0, i * 47))
	m.beam((ring_x - 0.5, ring_y + 0.3, 0.15), (ring_x + 0.25, ring_y + 0.55, 0.15), 0.05, ("b09474", "dcc09a"), bevel=0)
	m.beam((ring_x - 0.35, ring_y + 0.22, 0.155), (ring_x - 0.25, ring_y + 0.5, 0.155), 0.05, WOOD, bevel=0)
	# The stand, at the back.
	x0, x1 = (-0.9, 3.55)
	steps = 3
	for j in range(steps):
		y = 1.85 + 0.55 * j
		top = 0.5 + 0.48 * j
		if kind == 1:
			m.box((x1 - x0, 0.5, 0.09), ((x0 + x1) / 2, y, top), PLANK, bevel=0.1)
			for i in range(5):
				x = x0 + 0.2 + (x1 - x0 - 0.4) * i / 4
				m.beam((x, y, 0), (x, y, top), 0.1, TIMBER, dye="wood")
		else:
			solid(m, (x0, y - 0.27, 0), (x1, y + 0.3, top - 0.02))
			stones(m, face(((x0 + x1) / 2, y - 0.27), (0, -1)), (-(x1 - x0) / 2, (x1 - x0) / 2), (max(0.0, top - 0.5), top), STONE, tall=0.25, long=0.5)
			m.box((x1 - x0 + 0.06, 0.6, 0.09), ((x0 + x1) / 2, y, top + 0.03), PALE, bevel=0.1, dye="stone")
	back = 3.4
	high = 2.7 if kind == 1 else 3.3
	for i in range(4):
		x = x0 + 0.1 + (x1 - x0 - 0.2) * i / 3
		m.beam((x, back, 0), (x, back, high + 0.35), 0.15, TIMBER, dye="wood")
		if kind == 2:
			m.beam((x, 1.62, 0), (x, 1.62, high - 0.45), 0.14, TIMBER, dye="wood")
			m.lathe([(0.16, 0), (0.12, 0.2)], STONE, sides=7, at=(x, 1.62, 0), dye="stone")
	if kind == 1: # A cloth over the last row, in stripes.
		n = 8
		for i in range(n):
			x = x0 + (x1 - x0) * (i + 0.5) / n
			m.beam((x, back + 0.1, high + 0.32), (x, 2.05, high - 0.28), ((x1 - x0) / n, 0.035), ("d4d4d4", "f2f2f2") if i % 2 else ("e8dcc0", "fff4dc"), bevel=0, dye="" if i % 2 == 0 else "team")
			m.lathe([(0.2, 0), (0.02, -0.16)][::-1], ("d4d4d4", "f2f2f2") if i % 2 else ("e8dcc0", "fff4dc"), sides=5, at=(x, 2.05, high - 0.29), stretch=(1.2, 0.15), dye="" if i % 2 == 0 else "team")
		for s in (x0 + 0.1, x1 - 0.1):
			m.beam((s, 2.05, 0.4), (s, 2.05, high - 0.3), 0.1, TIMBER, dye="wood")
	else:
		half = 0.5 * (back - 1.62) + 0.1
		gable(m, x0 - 0.1, x1 + 0.1, half + 0.15, high - 0.45, high + 0.95, TILES, middle=(back + 1.62) / 2, over=0.2)
		for s, x in ((-1, x0), (1, x1)):
			gable_wall(m, x, half, high - 0.45, high + 0.9, s, middle=(back + 1.62) / 2)
	behind = face(((x0 + x1) / 2, back - 0.06), (0, -1))
	for u in (-1.35, 0, 1.35):
		banner(m, behind, u, high - 0.1 if kind == 1 else high - 0.6, 0.5, 0.95, 0.06)
	# The house.
	hx0, hx1, hy0, hy1 = -3.7, -1.75, 0.35, 3.5
	footing(m, hx0, hx1, hy0, hy1, 0.45)
	walls = storey(m, hx0, hx1, hy0, hy1, 0.45, 2.3, (2, 4), ((1,), (1, 2), (0, 1), (1,)), gaps={2: [(-0.25, 0.46)], 0: [(0, 0.33)], 1: [(0, 0.33)]})
	door(m, walls[2], -0.25, 0.38, 0.82, 1.6, RED, steps=2)
	lantern(m, walls[2], 0.55, 1.5, 0.8)
	pane(m, walls[1], 0, 1.05)
	for s, y in ((-1, hy0), (1, hy1)):
		gable_wall(m, y, (hx1 - hx0) / 2, 2.3, 4.0, s, along_y=True, middle=(hx0 + hx1) / 2)
	gable(m, hy0, hy1, (hx1 - hx0) / 2 + 0.02, 2.3, 4.0, TILES, along_y=True, middle=(hx0 + hx1) / 2, over=0.25)
	chimney(m, -3.0, 2.6, 2.8, 4.7)
	crossed = face(((hx0 + hx1) / 2, hy0 - 0.05), (0, -1))
	m.lathe([(0.3, 0.0), (0.28, 0.05), (0.05, 0.12)], ("d0d0d0", "f4f4f4"), sides=12, at=crossed(0, 2.9, 0.08), turn=(90, 0, 0), dye="team")
	for s in (-1, 1):
		m.beam(crossed(-0.42 * s, 2.5, 0.16), crossed(0.42 * s, 3.3, 0.16), (0.07, 0.03), ("a8a6b8", "e4e2ee"), bevel=0)
		m.beam(crossed(-0.38 * s - 0.1, 2.66, 0.18), crossed(-0.38 * s + 0.12, 2.46, 0.18), 0.05, GOLD, bevel=0)
	# In the yard before it.
	dummy(m, -2.3, -1.0, 15)
	dummy(m, -3.1, -1.9, -20)
	dummy(m, -2.35, -2.9, 10)
	m.beam((-3.65, -0.45, 0.85), (-2.75, -0.45, 0.85), 0.07, WOOD)
	for i, x in enumerate((-3.6, -3.35, -3.1, -2.85)):
		m.beam((x, -0.65, 0), (x + 0.04, -0.4, 1.5 + 0.1 * (i % 2)), 0.045, PLANK)
		m.ball(0.06, (x + 0.04, -0.4, 1.54 + 0.1 * (i % 2)), ("c8b48c", "f0e0bc"), fine=1)
	barrel(m, -3.55, -3.2, 0, 0.24, 0.58)
	for i in range(4):
		a = i * 1.7
		m.beam((-3.55 + math.cos(a) * 0.06, -3.2 + math.sin(a) * 0.06, 0.3), (-3.55 + math.cos(a) * 0.17, -3.2 + math.sin(a) * 0.17, 1.0 + 0.1 * i), 0.045, ("b09474", "dcc09a"), bevel=0)
	# Two poles at the way in.
	for x in (-1.35, 2.85):
		m.beam((x, -3.45, 0), (x, -3.45, 3.3), 0.12, TIMBER, dye="wood")
		m.lathe([(0.24, 0), (0.18, 0.25)], STONE, sides=8, at=(x, -3.45, 0), dye="stone")
		pennant(m, x, -3.45, 3.25, 1.0)
	if kind == 2:
		tower(m, -3.05, 3.0, 0.0, 5.0, 0.72, 1.9, moss=0.15)
		pennant(m, -3.05, 3.0, 7.9, 0.9)
		window(m, face((-3.05, 3.0 - 0.76), (0, -1)), 0, 3.9, 0.32, 0.8)
	m.finish(VILLAGE, reach=1.0, angle=35)


def archery_range(name, kind):
	"""The bowyer's house, and beside it a lane with targets."""
	m = Model(name, 275 + kind)
	x0, x1, y0, y1 = -2.75, -0.55, -1.35, 1.7
	footing(m, x0, x1, y0, y1, 0.45)
	walls = storey(m, x0, x1, y0, y1, 0.45, 2.4, (3, 4), ((1, 2), (1, 2), (0, 1, 2), (1,)), plaster=CREAM, gaps={2: [(-0.4, 0.46), (0.62, 0.28)], 0: [(0, 0.33)], 1: [(0, 0.33)]})
	door(m, walls[2], -0.4, 0.38, 0.84, 1.62, TEAL, steps=2)
	pane(m, walls[2], 0.62, 1.15, 0.45, 0.62, None, True)
	lantern(m, walls[2], 0.2, 1.6, 0.8)
	pane(m, walls[1], 0, 1.1)
	pane(m, walls[0], 0, 1.1)
	eaves = 2.4
	if kind > 1:
		for i in range(5):
			y = y0 + 0.2 + (y1 - y0 - 0.4) * i / 4
			m.beam((x0 - 0.12, y, 2.48), (x1 + 0.12, y, 2.48), 0.15, TIMBER, dye="wood")
		upper = storey(m, x0 - 0.05, x1 + 0.15, y0 - 0.2, y1, 2.55, 3.85, (3, 4), ((1, 2), (1, 2), (1,), (1,)), gaps={0: [(0, 0.33)], 1: [(0, 0.33)]})
		for i in (0, 1, 2):
			pane(m, upper[i], 0, 2.92, 0.6, 0.62, RED, i == 2)
		eaves = 3.85
	half = (x1 - x0) / 2 + (0.1 if kind > 1 else 0)
	middle = (x0 + x1) / 2 + (0.05 if kind > 1 else 0)
	gable_wall(m, y0 - (0.2 if kind > 1 else 0), half, eaves, eaves + 1.85, -1, along_y=True, middle=middle)
	gable_wall(m, y1, half, eaves, eaves + 1.85, 1, along_y=True, middle=middle)
	gable(m, y0 - (0.2 if kind > 1 else 0), y1, half + 0.02, eaves, eaves + 1.85, MOSSY, along_y=True, middle=middle, over=0.26)
	chimney(m, x0 + 0.5, 1.0, eaves + 0.4, eaves + 2.1, 0.26)

	def bow(at):
		for i in range(6):
			a, b = -1.1 + 2.2 * i / 6, -1.1 + 2.2 * (i + 1) / 6
			m.beam((at.x, at.y - 0.12 + math.cos(a) * 0.2, at.z + math.sin(a) * 0.17), (at.x, at.y - 0.12 + math.cos(b) * 0.2, at.z + math.sin(b) * 0.17), 0.07, GOLD)
	sign(m, walls[2], -0.98, 2.25, bow)
	# The lane.
	for x in (0.45, 1.45, 2.45):
		target(m, x, 1.2 + 0.15 * (x == 1.45))
	fence(m, [(-0.3, 1.85), (2.9, 1.85)])
	fence(m, [(2.9, 1.85), (2.9, -1.4)])
	m.beam((0.0, -1.35, 0.62), (2.6, -1.35, 0.62), 0.09, WOOD)
	for x in (0.05, 1.3, 2.55):
		m.beam((x, -1.35, 0), (x, -1.35, 0.68), 0.12, WOOD)
	for x in (0.7, 1.95):
		barrel(m, x, -1.0, 0, 0.17, 0.5)
		for i in range(6):
			a = TAU * i / 6
			at = Vector((x + math.cos(a) * 0.08, -1.0 + math.sin(a) * 0.08, 0.3))
			top = at + Vector((math.cos(a) * 0.06, math.sin(a) * 0.06, 0.55))
			m.beam(at, top, 0.025, PLANK, bevel=0)
			m.box((0.07, 0.02, 0.13), top, ("fff6e0", "e8e8e8")[i % 2], bevel=0, dye="team" if i % 2 else "")
	if kind == 3:
		tower(m, 2.15, 0.15, 0.0, 4.9, 0.68, 0, wide=0.85, crowned=True, moss=0.25)
		for k in range(5):
			a = TAU * (k + 0.5) / 5
			m.beam((2.15 + math.cos(a) * 0.6, 0.15 + math.sin(a) * 0.6, 4.9), (2.15 + math.cos(a) * 0.6, 0.15 + math.sin(a) * 0.6, 6.15), 0.12, TIMBER, dye="wood")
		cone(m, 2.15, 0.15, 6.1, 1.05, 1.8, MOSSY, sides=10)
		pennant(m, 2.15, 0.15, 8.4, 0.85)
		put = face((2.15, 0.15 - 0.72), (0, -1))
		banner(m, put, 0, 4.5, 0.5, 1.2, 0.1)
		window(m, put, 0, 2.0, 0.3, 0.8)
	m.finish(VILLAGE, reach=1.0, angle=35)


def stable(name):
	m = Model(name, 281)
	footing(m, -2.8, 2.8, -0.3, 1.8, 0.35)
	walls = storey(m, -2.8, 2.8, -0.3, 1.8, 0.35, 2.5, (6, 2), ((), (), (0, 1, 2, 3, 4, 5), (1, 3)), plaster=CREAM)
	for s in (-1, 1):
		gable_wall(m, s * 2.8, 1.05, 2.5, 4.6, s, middle=0.75)
	gable(m, -2.8, 2.8, 1.1, 2.5, 4.6, ROSE, middle=0.75, over=0.28)
	# Stalls, under a roof of their own that leans on the barn.
	for i in range(5):
		x = -2.7 + 5.4 * i / 4
		m.beam((x, -1.75, 0), (x, -1.75, 1.85), 0.17, TIMBER, dye="wood")
		m.beam((x, -1.9, 1.85), (x, -0.25, 2.55), 0.14, TIMBER, dye="wood")
		for h in (0.5, 0.95):
			m.beam((x, -1.7, h), (x, -0.3, h), (0.06, 0.24), PLANK)
		if i < 4:
			for h in (0.35, 0.75) if i != 1 else ():
				m.beam((x + 0.1, -1.78, h + 0.1), (x + 1.25, -1.78, h + 0.1), (0.07, 0.26), PLANK)
			m.ball((0.45, 0.4, 0.14), (x + 0.68, -0.8, 0.08), ("b8904a", "f0d080"), fine=2, rough=0.3, grain=3)
			pane(m, walls[2], x + 0.68, 1.2, 0.5, 0.5, None)
	m.beam((-2.85, -1.75, 1.85), (2.85, -1.75, 1.85), 0.18, TIMBER, dye="wood")

	def lean(u, v, lift):
		return Vector((-3.0 + 6.0 * u, -2.05 + 1.95 * v, 1.78 + 0.85 * v + lift))
	mesh = bmesh.new()
	mesh.faces.new([mesh.verts.new(lean(u, v, -0.03)) for u, v in ((0, 0), (1, 0), (1, 1), (0, 1))])
	mesh.faces.new([mesh.verts.new(lean(u, v, -0.05)) for u, v in ((0, 1), (1, 1), (1, 0), (0, 0))])
	m.add(mesh, "6a302a")
	tiles(m, lean, 6, lambda v: 16, ROSE)
	# Hay up in the gable, a trough, bales, and the sign of a shoe.
	side = face((2.84, 0.75), (1, 0))
	m.beam(side(-0.35, 2.7, 0.06), side(-0.35, 3.5, 0.06), (0.06, 0.6), HOLLOW, bevel=0)
	m.ball((0.25, 0.42, 0.22), side(-0.35, 2.85, 0.1), ("b8904a", "f0d080"), fine=2, rough=0.35, grain=3)
	for x, y, z in ((3.15, 0.2, 0.22), (3.15, 0.85, 0.22), (3.12, 0.5, 0.64)):
		m.box((0.5, 0.6, 0.42), (x, y, z), ("b8904a", "f0d080"), bevel=0.14, wobble=0.05)
		m.box((0.52, 0.06, 0.44), (x, y, z), WOOD)

	def shoe(at):
		for i in range(7):
			a = math.pi * (0.0 + i / 6)
			b = math.pi * ((i + 1) / 6)
			if i < 6:
				m.beam((at.x, at.y + math.cos(a) * 0.15, at.z - 0.02 - math.sin(a) * 0.15), (at.x, at.y + math.cos(b) * 0.15, at.z - 0.02 - math.sin(b) * 0.15), 0.06, GOLD)
	sign(m, face((-2.7, -1.84), (0, -1)), 0, 1.75, shoe)
	m.box((1.1, 0.4, 0.34), (2.1, -2.15, 0.24), PLANK, bevel=0.1)
	m.box((0.95, 0.26, 0.04), (2.1, -2.15, 0.42), "3f7fa6", bevel=0)
	lantern(m, face((2.7, -1.84), (0, -1)), 0, 1.3, 0.8)
	m.finish(VILLAGE, reach=1.0, angle=35)


def watchtower(name, kind):
	m = Model(name, 290 + kind)
	if kind == 1:
		# On four legs, for now.
		for a in (-1, 1):
			for b in (-1, 1):
				m.beam((a * 0.95, b * 0.95, -0.2), (a * 0.72, b * 0.72, 5.2), 0.22, TIMBER, dye="wood")
				m.ball(0.24, (a * 0.97, b * 0.97, 0.05), STONE, fine=1, rough=0.3, dye="stone")
			for z in (0.5, 2.7):
				r = 0.93 - 0.05 * z
				m.beam((a * r, -r, z), (a * (r - 0.1), r, z + 2.0), 0.13, WOOD)
				m.beam((-r, a * r, z), (r, a * (r - 0.1), z + 2.0), 0.13, WOOD)
				m.beam((-r, a * r, z + 2.0), (r, a * r, z + 2.0), 0.13, WOOD)
				m.beam((a * r, -r, z + 2.0), (a * r, r, z + 2.0), 0.13, WOOD)
		for s in (-0.22, 0.22):
			m.beam((s, -1.07, 0), (s, -0.83, 5.2), 0.07, PLANK)
		for i in range(14):
			m.beam((-0.22, -1.06 + 0.017 * i, 0.35 + 0.36 * i), (0.22, -1.06 + 0.017 * i, 0.35 + 0.36 * i), 0.05, PLANK, bevel=0)
		z = 5.2
		m.box((2.3, 2.3, 0.12), (0, 0, z + 0.05), PLANK, bevel=0.1)
		for i, out in enumerate(SIDES):
			put = face((out[0] * 1.08, out[1] * 1.08), out)
			for k in range(6):
				m.beam(put(-0.92 + 0.37 * k, z + 0.1, 0), put(-0.92 + 0.37 * k, z + 0.82 + 0.05 * (k % 2), 0), flat(put, 0.33, 0.07), PLANK, bevel=0.12)
			if i != 3:
				m.lathe([(0.3, 0.0), (0.27, 0.05), (0.02, 0.1)], ("d0d0d0", "f4f4f4"), sides=10, at=put(0, z + 0.45, 0.05),
					turn=(90, 0, math.degrees(math.atan2(out[1], out[0])) + 90), dye="team")
		for a in (-1, 1):
			for b in (-1, 1):
				m.beam((a * 1.0, b * 1.0, z), (a * 0.95, b * 0.95, z + 1.95), 0.15, TIMBER, dye="wood")
		cone(m, 0, 0, z + 1.9, 1.19, 1.6, PLUM, sides=8)
		lantern(m, face((0, -0.84), (0, -1)), 0.8, z + 1.1, 0.8)
	else:
		tower(m, 0, 0, 0.0, 5.3, 0.95, 0, moss=0.25, crowned=True)
		for a, h in ((0, 2.9), (120, 2.2), (240, 3.6)):
			b = math.radians(a)
			out = (math.sin(b), -math.cos(b))
			window(m, face((out[0] * 0.98, out[1] * 0.98), out), 0, h, 0.34, 0.9)
		door(m, face((0, -1.1), (0, -1)), 0, 0.0, 0.7, 1.55, RED, steps=0)
		for k in range(6):
			a = TAU * (k + 0.5) / 6
			m.beam((math.cos(a) * 0.85, math.sin(a) * 0.85, 5.3), (math.cos(a) * 0.85, math.sin(a) * 0.85, 6.7), 0.13, TIMBER, dye="wood")
		for i in range(6):
			m.ball(0.12, (m.dice.uniform(-0.2, 0.2), m.dice.uniform(-0.2, 0.2), 5.75), FLAME, fine=1, rough=0.3, glow=True)
		m.lathe([(0.15, 5.3), (0.4, 5.65), (0.42, 5.7)], IRON, sides=8)
		cone(m, 0, 0, 6.65, 1.22, 2.0, PLUM, sides=12)
		pennant(m, 0, 0, 9.2, 0.9)
		banner(m, face((0, -1.05), (0, -1)), 0, 5.0, 0.55, 1.1, 0.1)
		ivy(m, drum(0, 0, 1.0), 1.2, 0.2, 3.2, 0.35)
	m.finish(VILLAGE, reach=1.0, angle=35)


def lodge(name):
	"""The hunters': of logs, with a roof of moss-green shingles and antlers over the door."""
	m = Model(name, 301)
	footing(m, -1.7, 1.7, -1.3, 1.4, 0.3)
	solid(m, (-1.55, -1.15, 0), (1.55, 1.25, 2.1), TIMBER[0], "")
	for i in range(6):
		z = 0.45 + 0.29 * i
		for y in (-1.25, 1.35):
			if y < 0 and i < 6:
				m.tube([(-1.9, y, z, 0.155), (-0.5, y, z, 0.15)], ("5a4038", "9a7352"), sides=7, rings=2, rough=0.04)
				m.tube([(0.5, y, z, 0.155), (1.9, y, z, 0.15)], ("5a4038", "9a7352"), sides=7, rings=2, rough=0.04)
			else:
				m.tube([(-1.9, y, z, 0.155), (1.9, y, z, 0.15)], ("5a4038", "9a7352"), sides=7, rings=3, rough=0.04)
		for x in (-1.65, 1.65):
			m.tube([(x, -1.5, z + 0.14, 0.155), (x, 1.6, z + 0.14, 0.15)], ("5a4038", "9a7352"), sides=7, rings=3, rough=0.04)
	front = face((0, -1.3), (0, -1))
	door(m, front, 0, 0.28, 0.9, 1.7, RED, steps=2)
	pane(m, face((0, -1.4), (0, -1)), 1.12, 0.95, 0.5, 0.55, None)
	pane(m, face((1.8, 0), (1, 0)), 0, 1.0, 0.55, 0.55, None)
	for s in (-1, 1):
		gable_wall(m, s * 1.6, 1.4, 2.15, 4.05, s, middle=0.05, plaster=PLANK)
	gable(m, -1.65, 1.65, 1.42, 2.15, 4.05, MOSSY, middle=0.05, over=0.38)
	chimney(m, 1.0, 0.6, 2.9, 4.7)
	for s in (-1, 1):
		base = front(s * 0.08, 2.08, 0.2)
		m.tube([(*base, 0.04), (base.x + s * 0.3, base.y - 0.1, base.z + 0.12, 0.035), (base.x + s * 0.42, base.y - 0.1, base.z + 0.45, 0.01)], ("c8b28a", "f2e4c4"), sides=5, rings=5)
		for k in (0.18, 0.34):
			m.tube([(base.x + s * k, base.y - 0.1, base.z + 0.08, 0.025), (base.x + s * (k - 0.03), base.y - 0.16, base.z + 0.33, 0.006)], ("c8b28a", "f2e4c4"), sides=4, rings=2)
	# A hide on a frame, and wood.
	m.beam((-1.95, -1.55, 0), (-1.85, -1.55, 1.5), 0.07, WOOD)
	m.beam((-1.05, -1.55, 0), (-1.15, -1.55, 1.5), 0.07, WOOD)
	m.beam((-2.0, -1.55, 1.4), (-1.0, -1.55, 1.4), 0.07, WOOD)
	m.ball((0.34, 0.03, 0.5), (-1.5, -1.55, 0.85), ("8a5a3a", "c48a5a"), fine=2, rough=0.35, grain=2)
	for i in range(6):
		m.tube([(1.95, -0.6, 0.12 + 0.2 * (i // 3), 0.1), (1.95, 0.3, 0.12 + 0.2 * (i // 3), 0.1)] if i % 3 == 0 else
			[(1.95 + 0.0, -0.6 + 0.0, 0.3, 0.02), (1.95, 0.3, 0.3, 0.02)], ("8a6248", "c29a6c"), sides=6, rings=1)
	lantern(m, front, -0.68, 1.35, 0.8)
	bush(m, 1.6, -1.65, 0.28, "d8433c")
	m.finish(VILLAGE, reach=0.9, angle=35)


# For the elves to paint over.
ROOFING = TILES


def lumber_yard(name):
	"""Two cells by one: a saw under a roof, and heaps of logs."""
	m = Model(name, 311)
	for x in (-1.8, 0.1):
		for y in (-0.75, 0.75):
			m.beam((x, y, 0), (x, y, 1.75 + 0.35 * (y > 0)), 0.17, TIMBER, dye="wood")
			m.beam((x, y, 1.2), (x + (0.5 if x < 0 else -0.5), y, 1.72 + 0.35 * (y > 0)), 0.1, TIMBER, dye="wood")

	def lean(u, v, lift):
		return Vector((-2.05 + 2.4 * u, -1.05 + 2.1 * v, 1.7 + 0.5 * v + lift))
	mesh = bmesh.new()
	mesh.faces.new([mesh.verts.new(lean(u, v, -0.03)) for u, v in ((0, 0), (1, 0), (1, 1), (0, 1))])
	mesh.faces.new([mesh.verts.new(lean(u, v, -0.06)) for u, v in ((0, 1), (1, 1), (1, 0), (0, 0))])
	m.add(mesh, "6a302a")
	tiles(m, lean, 6, lambda v: 7, ROOFING)
	# The bench with a log on it and a blade standing in it.
	for x in (-1.5, -0.2):
		m.beam((x - 0.1, -0.3, 0), (x + 0.1, 0.3, 0.6), 0.09, WOOD)
		m.beam((x + 0.1, -0.3, 0.6), (x - 0.1, 0.3, 0), 0.09, WOOD)
	m.tube([(-1.75, 0, 0.72, 0.19), (0.05, 0, 0.72, 0.17)], ("8a6248", "b88a62"), sides=8, rings=2, rough=0.04)
	m.lathe([(0.42, -0.012), (0.42, 0.012)], ("8a8798", "d8d6e2"), sides=18, at=(-0.85, 0, 0.78), turn=(0, 90, 0))
	# Heaps: the ends show their rings.
	for j, count in enumerate((3, 2, 1)):
		for i in range(count):
			y = -0.5 + 0.44 * i + 0.22 * j - 0.02
			z = 0.22 + 0.37 * j
			m.tube([(0.55, y, z, 0.21), (1.95, y, z, 0.2)], ("6a4a40", "a47c58"), sides=8, rings=2, rough=0.05, cap=False)
			for x, way in ((0.55, -1), (1.95, 1)):
				m.lathe([(0.21, 0), (0.12, 0.012), (0.01, 0.014)], ("e0b47a", "f6d8a0"), sides=8, at=(x, y, z), turn=(0, 90 * way, 0))
	for i in range(5):
		m.box((1.2, 0.2, 0.06), (1.25 + 0.03 * (i % 2), 0.95, 0.06 + 0.08 * i), ("c29a6c", "ecc890"), turn=(0, 0, 3 * (i % 2)), bevel=0.1)
	m.lathe([(0.25, 0), (0.22, 0.4)], ("8a6248", "e0b47a"), sides=8, at=(0.35, -1.05, 0))
	m.beam((0.35, -1.05, 0.42), (0.62, -1.12, 1.0), 0.05, PLANK)
	m.box((0.05, 0.26, 0.17), (0.36, -1.05, 0.47), ("8a8798", "d8d6e2"), turn=(0, -25, 0))
	lantern(m, face((-1.8, -0.84), (0, -1)), 0, 1.0, 0.7)
	m.finish(VILLAGE, reach=0.8, angle=35)


def mine(name, kind):
	"""A hill of coloured rock with a way in between timbers, and rails out of it."""
	m = Model(name, 320 + kind)

	def rock(at, normal):
		band = math.sin(at.z * 4.6 + 0.8 * math.sin(at.x * 1.3))
		tone = mix(rgb("7f6a72"), rgb("c49a80"), 0.5 + 0.35 * band)
		return mix(tone, rgb("7fa24a"), 0.85 if normal.z > 0.72 else 0.0)
	tall = 2.3 if kind == 1 else 2.8
	m.clump([(-0.9, 0.7, 0.4, (1.0, 1.1, tall * 0.72)), (0.6, 0.8, 0.5, (1.25, 1.0, tall * 0.8)), (-0.1, 1.1, 0.3, (1.6, 0.75, tall * 0.9)), (1.4, 0.3, 0.1, (0.55, 0.9, 1.2)),
		(-1.5, 0.1, 0.1, (0.45, 0.8, 1.0))], rock, 700, voxel=0.14, rough=0.42, grain=1.1, jitter=0.07)
	solid(m, (-0.62, -0.75, -0.2), (0.62, 0.3, 1.7), HOLLOW, "")
	for s in (-1, 1):
		for y in (-0.95, -0.45):
			m.beam((s * 0.72, y, -0.2), (s * 0.66, y, 1.72), 0.22, TIMBER, dye="wood")
		m.beam((s * 0.66, -0.97, 1.2), (s * 0.28, -0.97, 1.72), 0.13, TIMBER, dye="wood")
	for y in (-0.95, -0.45):
		m.beam((-0.98, y, 1.8), (0.98, y, 1.8), 0.24, TIMBER, dye="wood")
	m.beam((-0.9, -0.72, 1.93), (0.9, -0.72, 1.93), (0.75, 0.07), PLANK)
	for s in (-1, 1):
		m.beam((s * 0.3, -1.95, 0.08), (s * 0.3, -0.3, 0.08), 0.06, ("5a5668", "9a97a8"))
	for i in range(5):
		m.beam((-0.48, -1.85 + 0.34 * i, 0.03), (0.48, -1.85 + 0.34 * i, 0.03), (0.13, 0.07), WOOD)
	# The cart, full.
	m.box((0.66, 0.8, 0.42), (0, -1.45, 0.42), PLANK, bevel=0.08)
	for s in (-1, 1):
		m.box((0.72, 0.07, 0.48), (0, -1.45 + s * 0.38, 0.43), IRON, bevel=0.1)
		for y in (-1.7, -1.2):
			m.lathe([(0.14, -0.03), (0.14, 0.03)], IRON, sides=9, at=(s * 0.32, y, 0.15), turn=(0, 90, 0))
	for i in range(8):
		m.ball(0.15, (m.dice.uniform(-0.2, 0.2), -1.45 + m.dice.uniform(-0.26, 0.26), 0.68 + 0.07 * (i % 2)), (("6f6878", "a9a2b4"), GOLD, ("6f6878", "a9a2b4"))[i % 3], fine=1, rough=0.3)
	lantern(m, face((0.7, -1.07), (0, -1)), 0, 1.15, 0.8)
	for i in range(4 if kind == 1 else 7):
		a = 0.5 + i * 0.9
		x, y = 1.25 * math.cos(a) * (1 if i % 2 else -1), 0.1 + 0.5 * math.sin(a)
		m.lathe([(0.1, -0.2), (0.12, 0.1), (0.01, 0.4)], ("5b6fe0", "c6d2ff"), sides=5, at=(x, -0.7 - 0.1 * (i % 3), 0.5 + 0.22 * i), turn=(40 - 10 * i, 25 * (1 if x > 0 else -1), 0))
	if kind == 2:
		# A wheel that lifts.
		for s in (-1, 1):
			m.beam((-1.45 + s * 0.4, -0.2, 0), (-1.45, 0.3, 3.2), 0.16, TIMBER, dye="wood")
			m.beam((-1.45 + s * 0.4, 0.8, 0), (-1.45, 0.3, 3.2), 0.16, TIMBER, dye="wood")
		for i in range(10):
			a, b = TAU * i / 10, TAU * (i + 1) / 10
			m.beam((-1.45, 0.3 + math.cos(a) * 0.5, 3.0 + math.sin(a) * 0.5), (-1.45, 0.3 + math.cos(b) * 0.5, 3.0 + math.sin(b) * 0.5), 0.09, WOOD)
			if i % 2 == 0:
				m.beam((-1.45, 0.3, 3.0), (-1.45, 0.3 + math.cos(a) * 0.5, 3.0 + math.sin(a) * 0.5), 0.05, WOOD)
	barrel(m, 1.5, -1.25)
	crate(m, -1.45, -1.35, 0, 0.5, 12, ("6f6878", "a9a2b4"))
	m.finish(VILLAGE, reach=1.0, angle=25)


def shrine(name, kind):
	"""The library: a round reading room under a dome of slate, with tall windows, a porch, and later a tower to watch the stars from."""
	m = Model(name, 330 + kind)
	r, high = 1.42, 2.5 if kind == 1 else 3.1
	m.lathe([(1.72, -0.3), (1.7, 0.3)], STONE, sides=18, at=(0, 0.2, 0), dye="stone")
	m.lathe([(1.6, 0.28), (1.56, 0.42)], PALE, sides=18, at=(0, 0.2, 0), dye="stone")
	m.lathe([(r, 0.3), (r, high)], castle.MORTAR, sides=20, at=(0, 0.2, 0), dye="stone")
	wall = drum(0, 0.2, r)
	around = TAU * r
	glass = [around * k / 8 for k in (-3, -2, -1, 1, 2, 3)]
	stones(m, wall, (-around / 2, around / 2), (0.4, high), PALE, tall=0.32, long=0.5, deep=0.05, moss=0.1,
		skip=lambda u, h: any(abs(u - g) < 0.24 for g in glass) and 0.8 < h < high - 0.3 or abs(u) < 0.5 and h < 2.2)
	for g in glass: # Tall windows between buttresses.
		a = g / r
		out = (math.sin(a), -math.cos(a))
		window(m, face((out[0] * r * 0.97, 0.2 + out[1] * r * 0.97), out), 0, 0.95, 0.42, high - 1.5)
	for k in range(8):
		a = TAU * (k + 0.5) / 8
		out = (math.sin(a), -math.cos(a))
		x, y = out[0] * (r + 0.1), 0.2 + out[1] * (r + 0.1)
		m.lathe([(0.17, 0.3), (0.14, 0.6), (0.11, high - 0.1), (0.16, high + 0.05)], STONE, sides=7, at=(x, y, 0), dye="stone")
		m.ball((0.07, 0.07, 0.1), (x, y, high + 0.38), GOLD, fine=1)
	m.lathe([(r + 0.22, high), (r + 0.26, high + 0.1), (r + 0.18, high + 0.26)], PALE, sides=20, at=(0, 0.2, 0), dye="stone")
	rows = 7 # A dome, course by course.
	for j in range(rows):
		t0, t1 = math.pi / 2 * j / rows, math.pi / 2 * (j + 1.15) / rows
		q0, q1 = (r + 0.16) * math.cos(t0), (r + 0.16) * math.cos(min(t1, math.pi / 2))
		z0, z1 = high + 0.22 + 1.35 * math.sin(t0), high + 0.22 + 1.35 * math.sin(min(t1, math.pi / 2))
		n = max(6, round(TAU * q0 / 0.34))
		for i in range(n):
			a = TAU * (i + 0.5 * (j % 2)) / n
			c, s = math.cos(a), math.sin(a)
			wide = TAU * q0 / n * 0.94
			m.beam((c * (q0 + 0.03), 0.2 + s * (q0 + 0.03), z0), (c * (q1 + 0.0), 0.2 + s * (q1 + 0.0), z1), 0.05, PLUM) if wide < 0.1 else \
				m.box((0.06, wide, math.hypot(q0 - q1, z1 - z0) + 0.04), (c * (q0 + q1) / 2, 0.2 + s * (q0 + q1) / 2, (z0 + z1) / 2), PLUM,
					turn=(0, -math.degrees(math.atan2(q0 - q1, z1 - z0)), math.degrees(a)), bevel=0.3)
	top = high + 1.5
	m.lathe([(0.3, top - 0.12), (0.32, top + 0.05), (0.27, top + 0.1)], PALE, sides=10, at=(0, 0.2, 0), dye="stone")
	if kind == 1:
		m.lathe([(0.2, top + 0.08), (0.2, top + 0.42)], FLAME, sides=8, at=(0, 0.2, 0), glow=True)
		for k in range(6):
			a = TAU * k / 6
			m.beam((math.cos(a) * 0.23, 0.2 + math.sin(a) * 0.23, top + 0.05), (math.cos(a) * 0.23, 0.2 + math.sin(a) * 0.23, top + 0.45), 0.05, IRON)
		cone(m, 0, 0.2, top + 0.42, 0.36, 0.5, PLUM, sides=8, tip=0.6)
	else: # Rings of brass around a star.
		m.ball((0.15, 0.15, 0.15), (0, 0.2, top + 0.62), FLAME, fine=1, glow=True)
		m.beam((0, 0.2, top), (0, 0.2, top + 0.5), 0.06, GOLD)
		for tilt, q in (((20, 0, 0), 0.5), ((80, 25, 0), 0.44), ((60, 90, 40), 0.38)):
			m.lathe([(q, -0.025), (q + 0.035, 0), (q, 0.025)], GOLD, sides=16, at=(0, 0.2, top + 0.62), turn=tilt, close=(False, False))
		tower(m, 1.32, 1.0, 0.0, high + 1.5, 0.5, 0, wide=0.6, crowned=False, moss=0.2)
		cone(m, 1.32, 1.0, high + 1.45, 0.74, 1.5, PLUM, sides=9, tip=0.8)
		window(m, face((1.32 + 0.35, 1.0 - 0.38), (0.68, -0.73)), 0, high + 0.5, 0.3, 0.6)
	# The porch, with a book over the door.
	front = face((0, -1.32), (0, -1))
	door(m, front, 0, 0.42, 0.8, 1.6, TEAL, PALE, steps=2)
	for s in (-1, 1):
		m.lathe([(0.15, 0.2), (0.12, 0.34), (0.1, 1.95), (0.16, 2.08)], PALE, sides=9, at=(s * 0.72, -1.72, 0), dye="stone")
		lantern(m, face((s * 0.72, -1.82), (0, -1)), 0, 1.25, 0.6)
		bush(m, s * 1.5, -1.3, 0.24, BLOOMS[s + 1])
	gable(m, -1.95, -1.0, 0.86, 2.06, 2.78, PLUM, along_y=True, over=0.1)
	m.add(_triangle(face((0, -1.86), (0, -1)), 0.8, 2.08, 2.72), PALE, dye="stone")
	for s in (-1, 1):
		m.box((0.2, 0.05, 0.24), (s * 0.095, -1.9, 2.32), "fff4d8", turn=(0, 0, s * 14), bevel=0.15)
	m.box((0.44, 0.03, 0.29), (0, -1.875, 2.31), ("54346e", "7c5494"), bevel=0.1)
	if kind == 2:
		for s in (-1, 1):
			a = s * 0.78
			out = (math.sin(a), -math.cos(a))
			banner(m, face((out[0] * (r + 0.02), 0.2 + out[1] * (r + 0.02)), out), 0, high - 0.05, 0.3, 0.9, 0.2)
	ivy(m, drum(0, 0.2, r), -2.9, 0.4, 2.2, 0.3)
	m.finish(VILLAGE, reach=0.9, angle=35)


def _triangle(put, half, low, high):
	mesh = bmesh.new()
	mesh.faces.new([mesh.verts.new(put(u, h, 0)) for u, h in ((-half, low), (half, low), (0, high))])
	return mesh


def boathouse(name, kind):
	"""On posts at the shore, with its jetty out over the water towards -y."""
	m = Model(name, 340 + kind)
	for x in (-2.2, 0, 2.2):
		for y in (-5.2, -3.4, -1.6, 0.4, 2.2):
			if y < -2.5 and x > 1:
				continue
			log_ = ("4a3a3c", "86654c")
			m.tube([(x if y > -2.5 else x * 0.5 - 0.6, y, -3.4, 0.17), (x if y > -2.5 else x * 0.5 - 0.6, y, 0.45, 0.15)], log_, sides=7, rings=2, rough=0.05)
	for i in range(19):
		y = -2.3 + 0.26 * i
		m.box((4.9, 0.24, 0.1), (0, y, 0.3), PLANK, bevel=0.1, turn=(0, 0, m.dice.uniform(-0.6, 0.6)))
	for i in range(13):
		y = -5.4 + 0.26 * i
		m.box((1.75, 0.24, 0.1), (-1.15, y, 0.3), PLANK, bevel=0.1, turn=(0, 0, m.dice.uniform(-1.5, 1.5)))
	walls = storey(m, -2.3, 2.3, -0.6, 2.4, 0.35, 2.4, (5, 3), ((1,), (1,), (0, 1, 2, 3, 4), (1, 3)), plaster=CREAM, gaps={2: [(0.75, 0.9), (-1.45, 0.42)]})
	# Wide doors for boats, standing open.
	m.beam(walls[2](0.75, 0.4, 0.04), walls[2](0.75, 2.2, 0.04), (1.7, 0.08), HOLLOW, bevel=0)
	for s in (-1, 1):
		m.box((0.85, 0.09, 1.75), (0.75 + s * 1.28, -0.86 - 0.05, 1.28), TEAL, turn=(0, 0, -s * 28), bevel=0.1)
	door(m, walls[2], -1.45, 0.36, 0.8, 1.6, RED, steps=0)
	pane(m, walls[0], 0, 1.1)
	pane(m, walls[1], 0, 1.1)
	for s in (-1, 1):
		gable_wall(m, s * 2.3, 1.5, 2.4, 4.0 + 0.3 * (kind - 1), s, middle=0.9)
	gable(m, -2.3, 2.3, 1.52, 2.4, 4.0 + 0.3 * (kind - 1), TILES if kind == 2 else PLUM, middle=0.9, over=0.28)
	for y in (-5.2, -3.3):
		m.tube([(-0.35, y, 0.2, 0.1), (-0.35, y, 1.0, 0.09)], WOOD, sides=6, rings=1)
		m.lathe([(0.13, 0), (0.15, 0.06), (0.13, 0.12)], ("c8a870", "ecd4a0"), sides=8, at=(-0.35, y, 0.7))
	# A lamp at the end, nets, barrels.
	m.tube([(-1.95, -5.3, 0.2, 0.09), (-1.95, -5.3, 2.0, 0.07)], WOOD, sides=6, rings=2)
	lantern(m, face((-1.95, -5.36), (0, -1)), 0, 1.35, 0.9)
	barrel(m, 1.9, -1.9, 0.35)
	crate(m, 1.3, -2.0, 0.35, 0.5, 10, ("7f9fb8", "c8dcea"))
	for i in range(3):
		m.ball((0.09, 0.04, 0.2), (-2.15 + 0.3 * i, -1.55, 1.25), ("7f9fb8", "dbe8f0"), fine=1)
		m.beam((-2.15 + 0.3 * i, -1.55, 1.42), (-2.15 + 0.3 * i, -1.55, 1.62), 0.02, WOOD, bevel=0)
	m.beam((-2.35, -1.55, 1.65), (-1.3, -1.55, 1.65), 0.07, WOOD)
	for x in (-2.3, -1.35):
		m.beam((x, -1.55, 0.35), (x, -1.55, 1.7), 0.08, WOOD)
	if kind == 2:
		pennant(m, 2.3, 0.9, 4.4)
		finial(m, -2.5, 0.9, 4.5)
	m.finish(VILLAGE, reach=1.0, angle=35, ground=False)


# What stands about --------------------------------------------------------------------------------------------------------

def well(name):
	m = Model(name, 401)
	m.lathe([(0.6, -0.2), (0.6, 0.62), (0.42, 0.62), (0.42, 0.3)], castle.MORTAR, sides=14, close=(False, False), dye="stone")
	m.lathe([(0.43, 0.36), (0.01, 0.37)], "3f7fa6", sides=14)
	stones(m, drum(0, 0, 0.58), (-math.pi * 0.58, math.pi * 0.58), (-0.15, 0.6), STONE, long=0.36, tall=0.26, deep=0.07, moss=0.45)
	for k in range(10):
		a = TAU * k / 10
		block(m, (0.34, 0.26, 0.12), (math.cos(a) * 0.53, math.sin(a) * 0.53, 0.65), PALE, turn=(0, 0, math.degrees(a) + 90))
	for s in (-1, 1):
		m.beam((s * 0.58, 0, 0.2), (s * 0.56, 0, 1.65), 0.12, TIMBER, dye="wood")
	m.beam((-0.68, 0, 1.3), (0.72, 0, 1.3), 0.1, WOOD)
	m.beam((0.72, 0, 1.3), (0.72, -0.18, 1.18), 0.05, IRON)
	m.lathe([(0.1, -0.2), (0.1, 0.2)], ("c8a870", "ecd4a0"), sides=8, at=(0, 0, 1.3), turn=(0, 90, 0))
	m.beam((0, -0.08, 1.3), (0, -0.08, 0.95), 0.025, "e0c890", bevel=0)
	m.lathe([(0.1, 0), (0.13, 0.2)], PLANK, sides=8, at=(0, -0.08, 0.76))
	gable(m, -0.62, 0.62, 0.5, 1.6, 2.15, TILES, over=0.16)
	m.finish(PROPS, reach=0.5, angle=35)


def lantern_post(name):
	m = Model(name, 402)
	m.tube([(0, 0, -0.1, 0.09), (0.02, 0, 1.0, 0.065), (0, 0, 2.05, 0.06)], TIMBER, sides=7, rings=5, rough=0.04)
	for i in range(5):
		a = TAU * i / 5
		m.ball(0.1, (math.cos(a) * 0.14, math.sin(a) * 0.14, 0.04), STONE, fine=1, rough=0.3, dye="stone")
	m.ball(0.08, (0, 0, 2.08), GOLD, fine=1)
	return m


def garden(name):
	"""A bed of flowers behind a fence."""
	m = Model(name, 403)
	m.ball((0.72, 0.5, 0.09), (0, 0, 0.02), ("4f3a34", "7a5a48"), fine=2, rough=0.15)
	for i in range(13):
		x, y = m.dice.uniform(-0.55, 0.55), m.dice.uniform(-0.32, 0.32)
		high = m.dice.uniform(0.2, 0.42)
		m.ball((0.1, 0.1, 0.11), (x, y, 0.13), ("3c7034", "86b048"), fine=1, rough=0.4)
		m.beam((x, y, 0.1), (x, y, high), 0.02, "4f8a3a", bevel=0)
		m.lathe([(0.02, 0.0), (0.075, 0.03), (0.02, 0.06)], m.dice.choice(BLOOMS), sides=6, at=(x, y, high))
	fence(m, [(-0.8, -0.55), (0.8, -0.55)])
	fence(m, [(-0.8, -0.55), (-0.8, 0.5)])
	fence(m, [(0.8, -0.55), (0.8, 0.5)])
	m.finish(PROPS, reach=0.4, angle=35)


def fence(m, ends, paint=("8a6a50", "d0a87c")):
	(x0, y0), (x1, y1) = ends
	long = math.hypot(x1 - x0, y1 - y0)
	n = max(2, round(long / 0.27))
	turn = math.degrees(math.atan2(y1 - y0, x1 - x0))
	for i in range(n + 1):
		t = i / n
		x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
		high = m.dice.uniform(0.52, 0.6) + (0.12 if i in (0, n) else 0)
		m.box((0.12, 0.06, high), (x, y, high / 2 - 0.03), paint, turn=(0, 0, turn), bevel=0.25)
		m.lathe([(0.075, 0), (0.004, 0.1)], paint[1], sides=4, at=(x, y, high - 0.04), turn=(0, 0, turn + 45), stretch=(1, 1))
	for h in (0.2, 0.42):
		m.beam((x0, y0, h), (x1, y1, h), 0.05, paint)


def fence_run(name):
	"""Along the edge of a cell, with something in flower at its foot."""
	m = Model(name, 404)
	fence(m, [(-1.0, 0.0), (1.0, 0.0)])
	bush(m, 0.55, 0.28, 0.24, BLOOMS[0])
	bush(m, -0.6, 0.25, 0.18, BLOOMS[1])
	m.finish(PROPS, reach=0.4, angle=35)


def signpost(name):
	m = Model(name, 405)
	m.tube([(0, 0, -0.1, 0.08), (0.03, 0, 1.0, 0.065), (0, 0, 1.85, 0.05)], TIMBER, sides=6, rings=4, rough=0.05)
	for z, turn, long in ((1.6, 20, 0.75), (1.3, 155, 0.65), (1.02, -50, 0.6)):
		a = math.radians(turn)
		x, y = math.cos(a), math.sin(a)
		m.box((long, 0.06, 0.2), (x * long * 0.42, y * long * 0.42 - 0.04, z), PLANK, turn=(0, 4, turn), bevel=0.15)
		m.lathe([(0.14, -0.03), (0.14, 0.03)], PLANK, sides=3, at=(x * long * 0.93, y * long * 0.93 - 0.04, z - 0.03), turn=(90, 0, turn))
	cone(m, 0, 0, 1.85, 0.22, 0.28, TILES, sides=8, tip=0.3)
	m.ball(0.13, (0.1, -0.08, 0.05), STONE, fine=1, rough=0.3, dye="stone")
	m.ball(0.1, (-0.1, 0.02, 0.04), STONE, fine=1, rough=0.3, dye="stone")
	m.finish(PROPS, reach=0.4, angle=35)


PAPER = ("d8bf8c", "fff0cc")


def notice_board(name):
	m = Model(name, 408)
	d = random.Random(408)
	for s in (-1, 1):
		m.tube([(s * 0.78, 0, -0.1, 0.09), (s * 0.76, 0.01, 0.9, 0.075), (s * 0.78, 0, 1.95, 0.065)], TIMBER, sides=7, rings=4, rough=0.05)
		for k in range(3):
			a = TAU * k / 3 + s
			m.ball(0.12, (s * 0.78 + math.cos(a) * 0.13, math.sin(a) * 0.13, 0.04), STONE, fine=1, rough=0.3, dye="stone")
	for k in range(4):
		m.box((1.5, 0.05, 0.26), (d.uniform(-0.02, 0.02), 0, 0.78 + k * 0.27), PLANK, turn=(0, d.uniform(-1.2, 1.2), 0), bevel=0.15)
	for z in (0.62, 1.76):
		m.beam((-0.8, -0.02, z), (0.8, -0.02, z + 0.02), 0.09, WOOD)
	gable(m, -0.95, 0.95, 0.3, 1.86, 2.2, TILES, over=0.1)
	# Notices, pinned on over each other and curling up.
	for x, z, w, h, turn in ((-0.5, 1.42, 0.34, 0.42, 5), (-0.08, 1.33, 0.3, 0.5, -4), (0.36, 1.46, 0.38, 0.32, 3), (-0.42, 0.95, 0.4, 0.3, -7), (0.1, 0.9, 0.28, 0.34, 8), (0.5, 1.0, 0.3, 0.42, -3)):
		m.box((w, 0.018, h), (x, -0.05, z), PAPER, turn=(d.uniform(-5, 1), turn, 0), bevel=0)
		for line in range(3):
			m.box((w * (0.68 if line < 2 else 0.4), 0.008, 0.018), (x, -0.066, z + h * (0.2 - line * 0.18)), "6a4a3c", turn=(0, turn, 0), bevel=0)
		m.ball(0.028, (x, -0.075, z + h * 0.42), "c8343c", fine=1)
	m.finish(PROPS, reach=0.5, angle=35)


def things(name, build, seed):
	m = Model(name, seed)
	build(m)
	m.finish(PROPS, reach=0.4, angle=35)


def _barrels(m):
	barrel(m, -0.3, 0.1)
	barrel(m, 0.32, 0.18, 0, 0.25, 0.6)
	barrel(m, 0.05, -0.15, 0, 0.24, 0.62, True)


def _crates(m):
	crate(m, -0.25, 0.1, 0, 0.55, 8)
	crate(m, 0.35, 0.05, 0, 0.46, -14, "f09a30")
	crate(m, -0.2, 0.1, 0.5, 0.4, 25, "d8433c")


def _sacks(m):
	for x, y, s in ((-0.28, 0, 0.3), (0.25, 0.12, 0.32), (0.02, -0.25, 0.26)):
		sack(m, x, y, 0, s)


def _bench(m):
	m.beam((-0.62, 0, 0.42), (0.62, 0, 0.42), (0.36, 0.08), PLANK)
	m.beam((-0.62, 0.17, 0.72), (0.62, 0.17, 0.74), (0.06, 0.18), PLANK)
	for x in (-0.48, 0.48):
		m.beam((x, 0, 0), (x, 0, 0.4), (0.1, 0.3), WOOD)
		m.beam((x, 0.16, 0.3), (x, 0.19, 0.8), 0.07, WOOD)


MODELS = {"lodge_1": lodge, "lumber_yard_1": lumber_yard, "stable_1": stable}
for kind in (1, 2):
	for joined in range(4):
		MODELS["house/house_%d_%d" % (kind, joined)] = lambda n, k=kind, j=joined: house(n, k, j)
	for name, build in (("village", hall), ("tavern", tavern), ("market", market), ("mill", mill), ("barracks", barracks), ("proving_grounds", proving_grounds), ("watchtower", watchtower), ("mine", mine),
			("shrine", shrine), ("boathouse", boathouse)):
		MODELS["%s_%d" % (name, kind)] = lambda n, k=kind, b=build: b(n, k)
for kind in (1, 2, 3):
	MODELS["smithy_%d" % kind] = lambda n, k=kind: smithy(n, k)
	MODELS["archery_range_%d" % kind] = lambda n, k=kind: archery_range(n, k)


def post(name):
	m = lantern_post(name)
	lantern(m, face((0, -0.02), (0, -1)), 0, LAMP_AT, 0.95)
	m.finish(PROPS, reach=0.4, angle=35)


def street_lamp(name):
	"""Two lamps over the road."""
	m = Model(name, 421)
	m.lathe([(0.26, -0.1), (0.24, 0.16), (0.16, 0.22)], STONE, sides=8, rough=0.04, dye="stone")
	m.tube([(0, 0, 0.1, 0.085), (0, 0, 1.3, 0.065), (0, 0, 2.55, 0.055)], TIMBER, sides=7, rings=5, rough=0.03)
	for s in (-1, 1):
		lantern(m, face((s * 0.04, 0), (s, 0)), 0, 1.98, 1.05)
	cone(m, 0, 0, 2.5, 0.2, 0.26, PLUM, sides=7, tip=0.3)
	m.finish(PROPS, reach=0.4, angle=35)


# How high the flame is, as DOOR_LIGHT in systems/night_lights.gd.
LAMP_AT = 1.62
THINGS = {"well": well, "lantern_post": post, "garden": garden, "fence": fence_run, "signpost": signpost, "notice_board": notice_board, "torch_post": street_lamp,
	"barrels": lambda n: things(n, _barrels, 411), "crates": lambda n: things(n, _crates, 412), "sacks": lambda n: things(n, _sacks, 413), "bench": lambda n: things(n, _bench, 414)}

if __name__ == "__main__":
	args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [os.getcwd()]
	VILLAGE, PROPS = (os.path.join(args[0], "art/models/storybook", folder) for folder in ("village", "props"))
	os.makedirs(os.path.join(VILLAGE, "house"), exist_ok=True)
	os.makedirs(PROPS, exist_ok=True)
	bpy.ops.wm.read_factory_settings(use_empty=True)
	for name in args[1:] or [*MODELS, *THINGS]:
		(MODELS.get(name) or THINGS[name])(name)
