# What belongs to the dead, and to those who should be: the vampires' castle and their village, dead trees and iron fences, and the cemetery,
# the effigy and the gravestone that anybody can have. And the aviary. Run like storybook.py:
#   blender -b --python art/blender/storybook_gloom.py -- <folder of the project> [names...]
# It writes art/models/storybook/gloom/ (buildings), gloomprops/ and graves/, which tools/bake_storybook.gd turns into meshes.
#
# Nothing in the vampires' land is quite straight: see Crooked.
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
from storybook_kit import TAU, Model, mix, rgb, rise

OUT = "art/models/storybook"
# Slate, cold stone, and plaster that has seen no sun.
SLATE = ("2a2740", "5d5b80")
ROCK = ("3e3a4e", "6e6a80")
STONE = ("514c62", "8a849a")
PALE = ("6a647a", "a8a2b4")
ASHEN = ("8a849c", "b8b0c0")
BEAM = ("1e1a26", "453c4a")
BLACK = ("17151f", "3a3648")
WINE = ("4a1226", "8e2440")
DULL = ("6a5a3c", "a8925c")
TURF = ("4a5544", "7c8a62")
BARK = ("2c2630", "5e5258")
BONE = ("b8ac94", "efe6d0")
GOLD = ("c98a2c", "ffd667")
WOOD = ("4a3430", "86604a")
PLANK = ("6b4a3a", "a67c58")
THATCH = ("8a6a34", "cfa95a")
EARTH = ("4a3a30", "7c6450")
PANE = "ffc85a"
FLAME = "ffb03c"


def darken():
	"""From here on the parts of castles and villages are made of what the vampires use."""
	for module in (castle, village):
		for name, paint in {"PALE": PALE, "FOOT": ROCK, "STONE": STONE, "GOLD": DULL, "TIMBER": BEAM, "WOOD": BLACK, "PLANK": BEAM, "MORTAR": "3c384a", "TILES": SLATE}.items():
			if hasattr(module, name):
				setattr(module, name, paint)


class Crooked(Model):
	"""Leans one way and then the other the higher it gets."""
	lean = (0.0, 0.0)
	sway = 0.0
	tall = 8.0

	def add(self, mesh, paint, **more):
		frame = more.pop("frame", None)
		if frame is not None:
			mesh.transform(frame)
		for v in mesh.verts:
			h = max(v.co.z, 0.0) / self.tall
			v.co.x += self.lean[0] * h * h + self.sway * math.sin(h * 3.4)
			v.co.y += self.lean[1] * h * h
		super().add(mesh, paint, **more)


def spire(m, x, y, z, r, high, sides=8, hook=0.0):
	"""A roof of slate, far too steep, whose tip may have given up."""
	def wide(v):
		return r * (0.62 * (1 - v) ** 1.25 + 0.38 * (1 - v) ** 5) + 0.02

	def off(v):
		return hook * max(0.0, v - 0.55) ** 2 * 5
	m.lathe([(r * 0.9, -0.05)] + [(wide(v), high * v) for v in (0.0, 0.1, 0.25, 0.5, 0.75)], "24203a", sides=sides, at=(x, y, z))

	def at(u, v, lift):
		a = TAU * u
		return Vector((x + off(v) + math.cos(a) * (wide(v) + lift), y + math.sin(a) * (wide(v) + lift), z + high * v + lift * 0.4))
	castle.tiles(m, at, max(5, round(high / 0.42)), lambda v: max(5, round(TAU * wide(v) / 0.36)), SLATE)
	top = (x + off(1.0), y, z + high)
	m.tube([(*top[:2], top[2] - 0.35, 0.05), (*top, 0.035), (*top[:2], top[2] + 0.7, 0.01)], BLACK, sides=5, rings=3)
	m.ball(0.09, top, DULL, fine=1)
	for a in (0.6, 2.7):
		m.beam((top[0] - math.cos(a) * 0.2, top[1], top[2] + 0.34), (top[0] + math.cos(a) * 0.2, top[1], top[2] + 0.34), 0.035, BLACK, bevel=0)


def turret(m, x, y, low, high, r, roof, hook=0.0, lit=(), moss=0.0, hangs=False, sides=10):
	"""Round and thin. One that hangs grows out of a wall on a cone of stone."""
	put = castle.drum(x, y, r - 0.02)
	m.lathe([(r, low), (r - 0.03, high)], "3c384a", sides=sides, at=(x, y, 0), dye="")
	castle.stones(m, put, (-math.pi * r, math.pi * r), (low, high), STONE, tall=0.5, long=0.62, deep=0.07, moss=moss, dye="")
	if hangs:
		m.lathe([(0.06, low - r * 1.9), (r * 0.5, low - r * 1.1), (r * 0.9, low - r * 0.35), (r + 0.09, low), (r + 0.06, low + 0.12)], ROCK, sides=sides, at=(x, y, 0), rough=0.02)
	else:
		m.lathe([(r + 0.34, low - 0.4), (r + 0.26, low + 0.3), (r + 0.03, low + 1.0)], ROCK, sides=sides, at=(x, y, 0), rough=0.04)
	m.lathe([(r + 0.04, -0.3), (r + 0.24, 0.0), (r + 0.26, 0.16), (r + 0.1, 0.24)], PALE, sides=sides, at=(x, y, high), rough=0.02)
	for u, h, shines in lit:
		castle.window(m, castle.drum(x, y, r + 0.02), u, h, 0.34, 1.15, shines)
	spire(m, x, y, high + 0.2, r + 0.34, roof, sides, hook)


def bat(m, at, size=1.0, turn=0.0):
	"""Of stone, or so one hopes."""
	x, y, z = at
	c, s = math.cos(math.radians(turn)), math.sin(math.radians(turn))
	put = lambda u, f, h: Vector((x + (u * c - f * s) * size, y + (u * s + f * c) * size, z + h * size))
	m.ball((0.16 * size, 0.15 * size, 0.22 * size), put(0, 0, 0.22), ROCK, fine=1)
	m.ball(0.13 * size, put(0, -0.12, 0.46), ROCK, fine=1)
	for side in (-1, 1):
		m.tube([(*put(side * 0.07, -0.1, 0.54), 0.045 * size), (*put(side * 0.11, -0.08, 0.72), 0.004)], ROCK, sides=4, rings=1)
		m.ball(0.022 * size, put(side * 0.05, -0.235, 0.48), "ff5a3a", fine=1, glow=True)
		mesh = bmesh.new()
		edge = [put(side * 0.1, 0.06, 0.4), put(side * 0.42, 0.14, 0.78), put(side * 0.7, 0.18, 0.5), put(side * 0.52, 0.12, 0.34), put(side * 0.36, 0.1, 0.12), put(side * 0.2, 0.08, 0.16)]
		mesh.faces.new([mesh.verts.new(p) for p in edge])
		mesh.faces.new([mesh.verts.new(p + put(0, 0.02, 0) - put(0, 0, 0)) for p in reversed(edge)])
		m.add(mesh, ROCK)


def fence(m, a, b, high=1.3, every=0.24):
	"""Iron, with points."""
	a, b = Vector(a), Vector(b)
	n = max(2, round((b - a).length / every))
	for h in (0.22, high * 0.78):
		m.beam(a + Vector((0, 0, h)), b + Vector((0, 0, h)), 0.05, BLACK, bevel=0)
	for i in range(n + 1):
		p = a.lerp(b, i / n)
		lean = m.dice.uniform(-0.03, 0.03)
		top = high * (1.0 + 0.1 * (i % 2))
		m.tube([(p.x, p.y, 0.0, 0.024), (p.x + lean, p.y, top - 0.16, 0.024), (p.x + lean, p.y, top - 0.12, 0.05), (p.x + lean, p.y, top, 0.003)], BLACK, sides=4, rings=5)


def dead_branches(m, at, way, long, thick, deep=0):
	"""Like hands."""
	d = m.dice
	at, way = Vector(at), Vector(way).normalized()
	bend = Vector((d.uniform(-0.5, 0.5), d.uniform(-0.5, 0.5), d.uniform(-0.1, 0.5)))
	mid = at + way * long * 0.5 + bend * long * 0.16
	end = at + way * long + bend * long * 0.4
	m.tube([(*at, thick), (*mid, thick * 0.7), (*end, thick * (0.34 if deep < 2 else 0.1))], BARK, sides=6 - deep, rings=5 - deep, rough=0.03)
	if deep >= 2:
		return
	for i in range(3 if deep == 0 else 2):
		t = (0.55, 0.8, 1.0)[i + deep if i + deep < 3 else 2]
		start = mid.lerp(end, (t - 0.5) * 2) if t > 0.5 else at.lerp(mid, t * 2)
		turn = Vector((d.uniform(-1, 1), d.uniform(-1, 1), d.uniform(0.0, 0.8)))
		dead_branches(m, start, way * 0.75 + turn * 0.8, long * d.uniform(0.5, 0.68), thick * (0.5 - 0.06 * i), deep + 1)


def dread_castle(name):
	"""High on a rock, and higher still: a hall with a window like a wound, and towers that don't agree about which way is up."""
	m = Crooked(name, 990)
	m.tall, m.lean, m.sway = 24.0, (1.3, 0.2), 0.16
	# The rock it grew on, with a stair to the door.
	def crag(middle, normal):
		return mix(mix(rgb("37334a"), rgb("726d86"), middle.z / 2.6), rgb("5c6a52"), rise(0.72, 0.95, normal.z) * 0.6)
	d = m.dice
	m.clump([(0, 1.0, 0.2, (6.3, 5.2, 1.75))] + [(math.cos(a) * 5.0, 0.9 + math.sin(a) * 4.2, 0.2, (1.9, 1.7, d.uniform(0.9, 1.9))) for a in [TAU * i / 11 for i in range(11)] if not (-0.75 < math.cos(a) < 0.75 and math.sin(a) < 0)],
		crag, 900, voxel=0.42, rough=0.3, grain=0.7)
	for i in range(9):
		m.box((3.0 - 0.07 * i, 0.72, 0.3), (0, -6.5 + 0.44 * i, 0.06 + 0.2 * i), PALE, bevel=0.15, wobble=0.04)
	for s in (-1, 1):
		for i in range(3):
			y = -6.5 + 1.5 * i
			m.lathe([(0.3, -0.3), (0.26, 0.3), (0.2, 0.5), (0.2, 1.25), (0.3, 1.36), (0.1, 1.5)], STONE, sides=6, at=(s * 1.85, y, 0.1 + 0.68 * i), rough=0.03)
			if i == 1:
				continue
			m.lathe([(0.06, 1.5), (0.17, 1.62), (0.19, 1.9), (0.05, 2.1)], BLACK, sides=6, at=(s * 1.85, y, 0.1 + 0.68 * i))
			m.lathe([(0.11, 1.64), (0.14, 1.8), (0.05, 1.98)], FLAME, sides=5, at=(s * 1.85, y, 0.12 + 0.68 * i), glow=True)
	# The hall.
	base, eaves, ridge = 1.7, 8.6, 14.2
	half, front, back = 2.9, -2.6, 4.2
	castle.solid(m, (-half + 0.05, front + 0.05, 0.6), (half - 0.05, back - 0.05, eaves), "3c384a", dye="")
	ahead = castle.face((0, front), (0, -1))
	castle.stones(m, ahead, (-half, half), (base - 0.4, eaves), STONE, tall=0.55, long=0.85, deep=0.08, dye="", skip=lambda u, h: abs(u) < 1.15 and h < base + 3.1 or u * u + (h - 7.35) ** 2 < 1.9)
	for s in (-1, 1):
		side = castle.face((s * half, 0), (s, 0))
		castle.stones(m, side, ((front, back) if s > 0 else (-back, -front)), (base - 0.6, eaves), STONE, tall=0.55, long=0.95, deep=0.08, moss=0.15, dye="")
		for y in (-1.3, 0.9, 3.0):
			castle.window(m, side, s * y, 4.2, 0.6, 2.9, lit=(y == 0.9) == (s > 0))
		for y in (-0.2, 2.0):
			m.box((1.0, 0.6, eaves - 2.4), (s * (half + 0.35), y, (eaves + 0.6) / 2), ROCK, bevel=0.1, wobble=0.04)
			m.lathe([(0.42, 0), (0.3, 0.4), (0.02, 1.9)], SLATE, sides=4, at=(s * (half + 0.4), y, eaves - 0.6))
	behind = castle.face((0, back), (0, 1))
	castle.stones(m, behind, (-half, half), (base - 0.6, eaves), STONE, tall=0.55, long=0.95, deep=0.08, dye="")
	# Its gables, and a roof that one could not stand on.
	for y, way in ((front, -1), (back, 1)):
		put = castle.face((0, y), (0, way))
		mesh = bmesh.new()
		mesh.faces.new([mesh.verts.new(put(u, h, 0)) for u, h in ((-half, eaves), (half, eaves), (0, ridge))])
		m.add(mesh, "3c384a")
		castle.stones(m, put, (-half, half), (eaves, ridge), STONE, tall=0.5, long=0.62, deep=0.08, dye="", skip=lambda u, h: abs(u) > half * (ridge - h) / (ridge - eaves) - 0.12)
	castle.gable(m, front + 0.1, back - 0.1, half, eaves, ridge, SLATE, along_y=True, over=0.35)
	for i in range(7):
		y = front + 0.3 + (back - front - 0.6) * i / 6
		m.lathe([(0.07, -0.1), (0.035, 0.3), (0.08, 0.42), (0.004, 0.85)], BLACK, sides=5, at=(0, y, ridge + 0.1))
	# The round window, red in the middle.
	mesh = bmesh.new()
	mesh.faces.new([mesh.verts.new(ahead(math.cos(TAU * i / 16) * 1.15, 7.35 + math.sin(TAU * i / 16) * 1.15, 0.06)) for i in range(16)])
	m.add(mesh, PANE, glow=True)
	mesh = bmesh.new()
	mesh.faces.new([mesh.verts.new(ahead(math.cos(TAU * i / 10) * 0.42, 7.35 + math.sin(TAU * i / 10) * 0.42, 0.09)) for i in range(10)])
	m.add(mesh, "ff4a34", glow=True)
	for i in range(8):
		a = TAU * i / 8
		m.beam(ahead(math.cos(a) * 0.4, 7.35 + math.sin(a) * 0.4, 0.11), ahead(math.cos(a) * 1.25, 7.35 + math.sin(a) * 1.25, 0.11), 0.09, BLACK, bevel=0)
	for i in range(16):
		a, b = TAU * i / 16, TAU * (i + 1) / 16
		m.beam(ahead(math.cos(a) * 1.3, 7.35 + math.sin(a) * 1.3, 0.1), ahead(math.cos(b) * 1.3, 7.35 + math.sin(b) * 1.3, 0.1), (0.26, 0.26), PALE)
		m.beam(ahead(math.cos(a) * 0.42, 7.35 + math.sin(a) * 0.42, 0.12), ahead(math.cos(b) * 0.42, 7.35 + math.sin(b) * 0.42, 0.12), 0.08, BLACK, bevel=0)
	# The door under a pointed arch, with teeth.
	for s in (-1, 1):
		for i in range(3):
			x = s * (0.17 + 0.32 * i)
			top = 2.55 - 0.42 * i
			m.box((0.31, 0.16, top), (x, front - 0.05, base + top / 2), WINE, bevel=0.08)
		for z in (0.5, 1.5):
			m.beam((s * 0.06, front - 0.15, base + z), (s * 0.95, front - 0.15, base + z), (0.06, 0.12), BLACK)
		m.tube([(s * 0.17 + 0.09 * math.cos(a), front - 0.2, base + 1.05 + 0.09 * math.sin(a), 0.02) for a in [TAU * k / 8 for k in range(9)]], DULL, sides=4, rings=9)
		for i in range(5):
			a = i / 4
			p = ahead(s * (1.15 * (1 - a ** 2.2)), base + 0.2 + 3.0 * a ** 0.8, 0.1)
			q = ahead(s * (1.15 * (1 - min(1, a + 0.25) ** 2.2)), base + 0.2 + 3.0 * min(1, a + 0.25) ** 0.8, 0.1)
			m.beam(p, q, (0.4, 0.4), PALE) if i < 4 else None
		for i in range(2):
			x = s * (0.22 + 0.4 * i)
			m.lathe([(0.09, 0.0), (0.004, -0.5 + 0.12 * i)][::-1], BONE, sides=5, at=(x, front - 0.22, base + 3.0 - 0.6 * i))
		put = castle.face((s * 1.95, front - 0.05), (0, -1))
		castle.banner(m, put, 0.0, 6.2, 0.7, 2.6, 0.12)
		castle.lantern(m, put, 0.0, base + 1.5, 1.4)
		bat(m, (s * (half + 0.1), front - 0.5, eaves + 0.1), 1.5, 12 * s)
	# The towers. The tallest stands behind, where one can look down from it at whoever comes.
	turret(m, -3.5, front + 0.1, 0.9, 10.2, 1.05, 5.6, -0.5, ((0.0, 4.2, False), (0.0, 7.6, True)), 0.2)
	turret(m, 3.6, front + 0.3, 0.9, 8.2, 1.15, 4.8, 0.55, ((0.0, 5.6, True),), 0.1)
	turret(m, 1.4, 4.4, 0.8, 17.0, 1.55, 7.2, 0.7, ((0.0, 15.0, True), (-1.3, 15.0, True), (1.3, 15.0, True), (0.4, 11.5, False)), sides=12)
	turret(m, -3.4, 4.3, 0.8, 12.6, 1.1, 5.4, -0.35, ((-0.5, 10.6, True), (0.6, 7.0, False)))
	turret(m, 2.75, 3.2, 13.2, 15.6, 0.6, 3.2, 0.3, ((0.5, 13.9, True),), hangs=True, sides=8)
	turret(m, -4.1, 2.9, 7.8, 9.8, 0.55, 2.8, -0.3, ((-0.4, 8.3, True),), hangs=True, sides=8)
	# A bridge between two of them that nobody has any business on.
	for i in range(7):
		t = i / 6
		y = 4.4
		x = -2.35 + 2.3 * t
		z = 11.2 + 0.35 * math.sin(math.pi * t)
		m.box((0.42, 0.9, 0.28), (x, y, z), PALE, bevel=0.15)
		if i % 2 == 0:
			m.box((0.24, 0.16, 0.4), (x, y - 0.38, z + 0.3), STONE, bevel=0.15)
	for x, y, turn in ((-5.2, -2.4, 0), (5.4, -1.6, 0)):
		dead_branches(m, (x, y, 0.6), (0.3 if x < 0 else -0.25, 0.1, 1), 2.6, 0.22)
	m.finish(FOLDER["gloom"], reach=1.6, angle=35)


def dread_house(name, kind):
	"""Narrow, leaning, and with somebody at home who doesn't open."""
	m = Crooked(name, 1000 + kind)
	m.tall = 6.5
	m.lean = ((0.55, 0.0), (-0.6, -0.1), (0.35, 0.12))[kind]
	m.sway = (0.07, -0.08, 0.1)[kind]
	x0, x1, y0, y1 = ((-1.45, 1.45, -1.35, 1.35), (-1.6, 1.5, -1.3, 1.4), (-1.25, 1.25, -1.45, 1.35))[kind]
	village.footing(m, x0, x1, y0, y1, 0.5, paint=ROCK)
	walls = village.storey(m, x0, x1, y0, y1, 0.5, 2.3, (4, 3), ((1,), (1,), (0, 1, 2, 3), (1, 2)), plaster=ASHEN, gaps={2: [(-0.55, 0.47)]})
	put = walls[2]
	village.door(m, put, -0.55, 0.42, tall=1.6, paint=WINE, around=ROCK, steps=2)
	village.pane(m, put, 0.7, 1.05, 0.5, 0.75, BLACK) if kind != 1 else village.pane(m, put, 0.75, 1.0, 0.62, 0.7, None)
	castle.lantern(m, put, 0.1, 1.55, 0.8)
	grow = 0.26
	u0, u1, v0, v1 = x0 - grow * 0.6, x1 + grow * 0.6, y0 - grow, y1 + grow * 0.4
	for i in range(4):
		x = u0 + 0.2 + (u1 - u0 - 0.4) * i / 3
		m.beam((x, v0 - 0.12, 2.38), (x, v1, 2.38), 0.17, BEAM)
	upper = village.storey(m, u0, u1, v0, v1, 2.46, 4.15, (3, 3), ((1,), (1,), (0, 2) if kind == 1 else (1,), (1,)), plaster=ASHEN)
	for u in ((-0.95, 0.95) if kind == 1 else (0.0,)):
		castle.window(m, upper[2], u, 2.75, 0.46, 1.15, True)
	castle.window(m, upper[0], 0.1, 2.8, 0.4, 1.0, kind == 2)
	castle.window(m, upper[1], 0.0, 2.8, 0.4, 1.0, kind == 0)
	# A roof as high as the house.
	eaves, ridge = 4.15, (7.9, 7.3, 8.4)[kind]
	along_y = kind != 1
	half = (u1 - u0) / 2 if along_y else (v1 - v0) / 2
	middle = (u0 + u1) / 2 if along_y else (v0 + v1) / 2
	a, b = (v0, v1) if along_y else (u0, u1)
	for at, way in ((a, -1), (b, 1)):
		village.gable_wall(m, at, half, eaves, ridge, way, along_y=along_y, middle=middle, plaster=ASHEN)
	castle.gable(m, a, b, half, eaves, ridge, SLATE, 0.3, along_y=along_y, middle=middle)
	if along_y:
		castle.window(m, castle.face((middle, v0), (0, -1)), 0.32, eaves + 0.5, 0.36, 0.95, kind == 0)
	else:
		village.dormer(m, 0.55, v0 + 0.3, eaves + 0.4, SLATE, 0.5, 1.2)
	for y in (a - 0.28, b + 0.28):
		p = (middle, y) if along_y else (y, middle)
		m.tube([(*p, ridge, 0.05), (*p, ridge + 0.55, 0.02), (p[0] + 0.12, p[1], ridge + 0.75, 0.004)], BLACK, sides=5, rings=4)
	cx, cy = (u1 - 0.35, v1 - 0.6)
	for i in range(9):
		m.box((0.52 - 0.012 * i, 0.5, 0.34), (cx + 0.12 * math.sin(i * 0.9), cy, 4.5 + 0.32 * i), STONE if i % 2 else ROCK, turn=(0, 7 * math.sin(i * 1.4), 12 * i), bevel=0.14)
	m.lathe([(0.3, 0.0), (0.36, 0.1), (0.2, 0.16)], BLACK, sides=6, at=(cx + 0.08, cy, 7.35))
	# A few things one would rather not see by the door.
	if kind == 0:
		fence(m, (0.1, y0 - 0.55, 0), (x1 + 0.3, y0 - 0.55, 0), 0.95)
	elif kind == 1:
		coffin(m, (x1 - 0.1, y0 - 0.3, 0.05), (78, 0, 14))
	else:
		for i in range(3):
			m.lathe([(0.15, 0), (0.19, 0.1), (0.15, 0.26), (0.06, 0.34)], ("a84a1c", "f0923c"), sides=8, at=(x1 - 0.1 - 0.42 * i, y0 - 0.4, 0), stretch=(1.1, 1))
			m.ball(0.03, (x1 - 0.1 - 0.42 * i, y0 - 0.58, 0.18), FLAME, fine=1, glow=True)
	m.finish(FOLDER["gloom"], reach=0.9, angle=35)


def coffin(m, at, turn=(0, 0, 0), lid=True):
	from storybook_kit import _turned
	from mathutils import Matrix
	frame = Matrix.Translation(at) @ _turned(turn)
	outline = [(-0.2, 0.0), (0.2, 0.0), (0.36, 1.25), (0.22, 1.8), (-0.22, 1.8), (-0.36, 1.25)]
	for z0, z1, grow, paint in ((0.0, 0.32, 0.0, BEAM), (0.32, 0.4, 0.05, BLACK)) if lid else ((0.0, 0.32, 0.0, BEAM),):
		mesh = bmesh.new()
		low = [mesh.verts.new((x * (1 + grow), y + (grow if y > 1 else -grow if y == 0 else 0), z0)) for x, y in outline]
		top = [mesh.verts.new((x * (1 + grow), y + (grow if y > 1 else -grow if y == 0 else 0), z1)) for x, y in outline]
		mesh.faces.new(low[::-1])
		mesh.faces.new(top)
		for i in range(6):
			mesh.faces.new((low[i], low[(i + 1) % 6], top[(i + 1) % 6], top[i]))
		m.add(mesh, paint, frame=frame)
	for p, q in (((0, 0.75, 0.43), (0, 1.5, 0.43)), ((-0.17, 1.22, 0.43), (0.17, 1.22, 0.43))):
		m.beam(frame @ Vector(p), frame @ Vector(q), 0.06, DULL, bevel=0)


def crypt(name):
	"""Low, heavy, and ajar."""
	m = Crooked(name, 1010)
	m.tall, m.lean = 6.0, (-0.25, 0.0)
	m.box((3.5, 3.5, 0.5), (0, 0, 0.1), ROCK, bevel=0.1)
	castle.solid(m, (-1.3, -1.1, 0.3), (1.3, 1.5, 2.5), "3c384a", dye="")
	for middle, out, half in (((0, -1.1), (0, -1), 1.3), ((0, 1.5), (0, 1), 1.3), ((1.3, 0.2), (1, 0), 1.3), ((-1.3, 0.2), (-1, 0), 1.3)):
		castle.stones(m, castle.face(middle, out), (-half, half), (0.35, 2.5), STONE, deep=0.08, moss=0.25, dye="", skip=(lambda u, h: abs(u) < 0.6 and h < 2.1) if out == (0, -1) else None)
	castle.gable(m, -1.15, 1.55, 1.35, 2.5, 4.0, SLATE, 0.28, along_y=True)
	put = castle.face((0, -1.1), (0, -1))
	mesh = bmesh.new()
	mesh.faces.new([mesh.verts.new(put(u, h, 0.0)) for u, h in ((-1.35, 2.5), (1.35, 2.5), (0, 4.0))])
	m.add(mesh, STONE)
	m.box((0.5, 0.05, 1.7), (-0.28, -1.12, 1.2), "1a1622", bevel=0)
	m.box((0.6, 0.14, 1.75), (0.28, -1.3, 1.22), ROCK, turn=(0, 0, -24), bevel=0.1)
	for s in (-1, 1):
		m.lathe([(0.24, 0.0), (0.17, 0.2), (0.15, 1.7), (0.26, 1.95)], PALE, sides=8, at=(s * 0.95, -1.5, 0.35), rough=0.02)
		bat(m, (s * 0.95, -1.5, 2.3), 0.9, 10 * s)
	m.box((2.5, 0.6, 0.25), (0, -1.45, 2.42), PALE, bevel=0.15)
	m.ball((0.17, 0.1, 0.19), (0, -1.2, 3.1), BONE, fine=2)
	for s in (-1, 1):
		m.ball((0.045, 0.03, 0.05), (s * 0.065, -1.3, 3.12), "1a1622", fine=1)
	m.finish(FOLDER["gloom"], reach=0.9, angle=35)


# Things -----------------------------------------------------------------------------------------------------------------

def dead_tree(name, kind):
	m = Model(name, 1020 + kind)
	lean = (0.5, -0.35, 0.15)[kind]
	tall = (3.0, 2.3, 3.8)[kind]
	trunk = [(0, 0, -0.2, 0.42), (lean * 0.1, 0.05, 0.5, 0.27), (lean * 0.6, -0.1, tall * 0.55, 0.21), (lean * 1.6, 0.05, tall, 0.13)]
	m.tube(trunk, BARK, sides=8, rings=9, rough=0.06)
	for i in range(5):
		a = TAU * i / 5 + 0.3
		m.tube([(math.cos(a) * 0.2, math.sin(a) * 0.2, 0.22, 0.13), (math.cos(a) * 0.5, math.sin(a) * 0.5, 0.06, 0.09), (math.cos(a) * 0.85, math.sin(a) * 0.85, -0.08, 0.02)], BARK, sides=5, rings=4)
	from storybook_kit import along
	for i in range(5):
		t = 0.5 + 0.12 * i
		x, y, z, r = along(trunk, t)
		a = i * 2.4 + kind
		dead_branches(m, (x, y, z), (math.cos(a), math.sin(a), 0.55), tall * (0.5 - 0.04 * i), r * 0.62, 0 if i % 2 else 1)
	dead_branches(m, trunk[-1][:3], (lean, 0.1, 1), tall * 0.42, 0.11, 0)
	m.ball((0.13, 0.06, 0.16), (lean * 0.45, -0.26, tall * 0.4), "1a1622", fine=1)
	if kind == 0: # A crow.
		x, y, z, _ = along(trunk, 1.0)
		crow(m, (x + 0.05, y - 0.05, z + 0.05))
	m.finish(FOLDER["gloomprops"], reach=0.8, angle=40)


def crow(m, at, size=1.0):
	x, y, z = at
	black = ("16141e", "3c3850")
	m.ball((0.09 * size, 0.17 * size, 0.1 * size), (x, y, z + 0.13 * size), black, fine=2, turn=(25, 0, 0))
	m.ball(0.075 * size, (x, y - 0.14 * size, z + 0.25 * size), black, fine=2)
	m.tube([(x, y - 0.2 * size, z + 0.25 * size, 0.026 * size), (x, y - 0.33 * size, z + 0.22 * size, 0.003)], "5a5048", sides=4, rings=1)
	m.tube([(x, y + 0.12 * size, z + 0.1 * size, 0.06 * size), (x, y + 0.36 * size, z + 0.0, 0.04 * size)], black, sides=5, rings=1, flat=0.4)
	for s in (-1, 1):
		m.ball(0.014 * size, (x + s * 0.06 * size, y - 0.18 * size, z + 0.275 * size), "ffe0a0", fine=1)
		m.beam((x + s * 0.03 * size, y, z + 0.05 * size), (x + s * 0.03 * size, y - 0.02 * size, z - 0.02 * size), 0.015 * size, "5a5048", bevel=0)


def iron_fence(name):
	"""One cell long, along x."""
	m = Model(name, 1030)
	fence(m, (-0.98, 0, 0), (0.98, 0, 0), 1.35, 0.245)
	m.box((0.3, 0.3, 1.5), (-1.0, 0, 0.7), ROCK, bevel=0.1)
	m.lathe([(0.24, 0.0), (0.16, 0.12), (0.01, 0.34)], PALE, sides=4, at=(-1.0, 0, 1.45))
	m.finish(FOLDER["gloomprops"], reach=0.5, angle=35)


def dread_lamp(name):
	m = Model(name, 1031)
	m.tube([(0, 0, 0, 0.1), (0, 0, 0.3, 0.055), (0.02, 0, 2.2, 0.045), (0.2, 0, 2.62, 0.04), (0.45, 0, 2.5, 0.03)], BLACK, sides=6, rings=12)
	m.lathe([(0.02, 0.1), (0.16, -0.06), (0.14, -0.1)][::-1], BLACK, sides=6, at=(0.45, 0, 2.45))
	m.lathe([(0.07, -0.42), (0.12, -0.28), (0.1, -0.1)], FLAME, sides=6, at=(0.45, 0, 2.45), glow=True)
	m.lathe([(0.03, -0.5), (0.1, -0.42), (0.08, -0.4)], BLACK, sides=6, at=(0.45, 0, 2.45))
	m.finish(FOLDER["gloomprops"], reach=0.5, angle=35)


def coffins(name):
	m = Model(name, 1032)
	coffin(m, (-0.3, -0.9, 0.0), (0, 0, 8))
	coffin(m, (0.75, -0.8, 0.0), (0, 0, -14), lid=False)
	coffin(m, (0.1, -0.6, 0.42), (0, 4, 30))
	m.finish(FOLDER["gloomprops"], reach=0.5, angle=35)


def gravestone(name):
	"""For the cemetery. All the same, as those who lie there would want it."""
	m = Model(name, 1040)
	m.ball((0.27, 0.5, 0.13), (0, -0.45, 0.0), ("54603c", "8ea65a"), fine=2, rough=0.12, grain=2)
	outline = [(-0.27, 0.0), (0.27, 0.0), (0.27, 0.56), (0.19, 0.74), (0.0, 0.82), (-0.19, 0.74), (-0.27, 0.56)]
	mesh = bmesh.new()
	back = [mesh.verts.new((x, 0.16, z)) for x, z in outline]
	front = [mesh.verts.new((x * 0.95, 0.0, z * 0.985)) for x, z in outline]
	mesh.faces.new(front)
	mesh.faces.new(back[::-1])
	for i in range(7):
		mesh.faces.new((back[i], back[(i + 1) % 7], front[(i + 1) % 7], front[i]))
	m.add(mesh, ("8c8890", "cfc9c4"))
	m.beam((0, -0.012, 0.3), (0, -0.012, 0.66), (0.06, 0.03), "6a6670", bevel=0)
	m.beam((-0.11, -0.012, 0.54), (0.11, -0.012, 0.54), (0.03, 0.06), "6a6670", bevel=0)
	for i, c in enumerate(("ff8fb0", "ffe08a", "d8c0ff")):
		m.ball(0.05, (-0.1 + 0.1 * i, -0.14, 0.15 + 0.02 * (i % 2)), c, fine=1)
	m.finish(FOLDER["graves"], reach=0.3, angle=35)


def spoils(name):
	"""What is worth fetching: a sack of coins, a crate and a shield that nobody needs any more."""
	m = Model(name, 1041)
	village.sack(m, 0.0, 0.05, 0, 0.36)
	village.sack(m, 0.52, -0.12, 0, 0.27)
	village.crate(m, -0.58, 0.12, 0, 0.46, 18)
	for i in range(16):
		a, r = i * 2.4, 0.2 + 0.03 * i
		m.lathe([(0.055, 0), (0.055, 0.025)], GOLD, sides=7, at=(0.18 + math.cos(a) * r, -0.4 + math.sin(a) * r * 0.6, 0.0), turn=(12 * (i % 3 - 1), 9 * (i % 2), 0))
	m.lathe([(0.36, 0.0), (0.3, 0.07), (0.1, 0.11)], ("7b2f2e", "c05a44"), sides=14, at=(-0.2, -0.42, 0.22), turn=(62, 0, 12))
	m.ball(0.09, (-0.19, -0.5, 0.27), ("8a90a0", "d0d6e0"), fine=1)
	m.beam((0.3, -0.05, 0.0), (0.62, 0.2, 0.95), (0.07, 0.03), ("9aa0b0", "e4e8f0"))
	m.finish(FOLDER["graves"], reach=0.5, angle=40)


# Buildings of anybody's -------------------------------------------------------------------------------------------------

def cemetery(name):
	"""A low wall round some grass, with a gate, lanterns and an old yew. The stones come with the graves."""
	m = Model(name, 1050)
	stone, pale = ("7c7478", "b4aaa6"), ("948c8c", "d0c6bc")
	m.box((5.5, 5.5, 0.2), (0, 0, 0.0), ("5a7440", "84a452"), bevel=0.0)
	for i in range(7):
		m.lathe([(0.3, 0), (0.28, 0.05)], pale, sides=7, at=(0.1 * math.sin(i * 2), -2.55 + 0.72 * i, 0.09), stretch=(1.2, 0.85), rough=0.05)
	for middle, out, runs in (((0, 2.72), (0, 1), ((-2.85, 2.85),)), ((2.72, 0), (1, 0), ((-2.85, 2.85),)), ((-2.72, 0), (-1, 0), ((-2.85, 2.85),)), ((0, -2.72), (0, -1), ((-2.85, -0.85), (0.85, 2.85)))):
		put = castle.face(middle, out)
		for a, b in runs:
			for i in range(max(2, round((b - a) / 0.62))):
				n = max(2, round((b - a) / 0.62))
				u = a + (b - a) * (i + 0.5) / n
				for j in range(2):
					size = [(b - a) / n - 0.02, 0.32, 0.33]
					if out[0]:
						size = [size[1], size[0], size[2]]
					m.box(size, put(u + (0.1 if j else 0), 0.16 + 0.33 * j, m.dice.uniform(-0.03, 0.03)), stone, bevel=0.16, wobble=0.05)
				cap = [(b - a) / n + 0.02, 0.42, 0.13]
				m.box(cap if not out[0] else [cap[1], cap[0], cap[2]], put(u, 0.72, 0), pale, bevel=0.25)
	for s in (-1, 1):
		for i in range(4):
			m.box((0.46, 0.46, 0.4), (s * 0.85, -2.72, 0.2 + 0.4 * i), pale, turn=(0, 0, 4 * i), bevel=0.14)
		m.lathe([(0.34, 0.0), (0.2, 0.2), (0.02, 0.42)], ("7a3a34", "c06a50"), sides=4, at=(s * 0.85, -2.72, 1.62), turn=(0, 0, 45))
		put = castle.face((s * 0.85, -2.95), (0, -1))
		castle.lantern(m, put, 0.0, 0.85, 0.8)
	for i in range(8):
		a, b = math.pi * i / 8, math.pi * (i + 1) / 8
		m.beam((math.cos(a) * 0.85, -2.72, 1.9 + math.sin(a) * 0.55), (math.cos(b) * 0.85, -2.72, 1.9 + math.sin(b) * 0.55), 0.06, "3a3644", bevel=0)
	m.ball(0.1, (0, -2.72, 2.5), GOLD, fine=1)
	# A yew, and a stone angel under it.
	m.tube([(-1.9, 1.95, 0, 0.3), (-1.85, 1.9, 0.8, 0.2), (-1.95, 1.95, 1.7, 0.16)], ("4a3430", "86604a"), sides=8, rings=6, rough=0.06)
	leaves = lambda at, n: mix(rgb("2c5440"), rgb("7cae58"), rise(1.4, 3.8, at.z) * 0.6 + 0.4 * rise(-0.2, 1.0, n.z))
	m.clump([(-1.9, 1.95, 2.2, 0.85), (-1.45, 1.6, 1.95, 0.55), (-2.3, 2.15, 1.9, 0.5), (-1.95, 1.95, 3.0, 0.55)], leaves, 260, voxel=0.16, rough=0.3, grain=1.8)
	m.lathe([(0.34, 0.0), (0.34, 0.3), (0.28, 0.36)], stone, sides=4, at=(1.95, 2.1, 0.08), turn=(0, 0, 45))
	m.lathe([(0.24, 0.36), (0.16, 0.8), (0.13, 1.05), (0.06, 1.14)], pale, sides=9, at=(1.95, 2.1, 0.08))
	m.ball(0.12, (1.95, 2.05, 1.32), pale, fine=2)
	for s in (-1, 1):
		m.tube([(1.95 + s * 0.06, 2.2, 1.0, 0.07), (1.95 + s * 0.36, 2.28, 1.4, 0.1), (1.95 + s * 0.3, 2.26, 0.75, 0.01)], pale, sides=5, rings=6, flat=0.4)
	castle.pennant(m, 2.3, -2.3, 0.1, 0.8)
	m.finish(FOLDER["graves_of"], reach=0.7, angle=35)


def effigy(name):
	"""What is left of them on a cross of poles, over bones, with a horned skull so that nobody thinks it was meant kindly."""
	m = Model(name, 1051)
	rag = ("4a1c22", "9c3a3a")
	m.tube([(0.05, 0, -0.2, 0.1), (0, 0, 1.4, 0.085), (-0.06, 0, 3.0, 0.05)], WOOD, sides=6, rings=6, rough=0.06)
	m.tube([(-1.0, 0, 1.78, 0.045), (0, -0.05, 2.0, 0.07), (1.0, 0, 2.12, 0.04)], WOOD, sides=6, rings=6, rough=0.06)
	m.clump([(-0.02, 0, 1.35, (0.27, 0.2, 0.42)), (-0.02, 0, 1.75, (0.3, 0.2, 0.25))], lambda at, n: mix(rgb(THATCH[0]), rgb(THATCH[1]), rise(0.9, 2.0, at.z)), 90, voxel=0.09, rough=0.22, grain=3)
	for i in range(13): # Straw that comes out of it.
		a = TAU * i / 13
		m.tube([(math.cos(a) * 0.15, math.sin(a) * 0.12, 1.05, 0.03), (math.cos(a) * 0.3, math.sin(a) * 0.24, 0.72 - 0.1 * (i % 3), 0.003)], THATCH, sides=4, rings=1)
	for s in (-1, 1):
		m.tube([(s * 0.25, -0.02, 1.86, 0.1), (s * 0.62, -0.02, 1.95 + s * 0.08, 0.085), (s * 0.8, -0.02, 1.98 + s * 0.09, 0.1)], rag, sides=6, rings=4, rough=0.1)
		for i in range(3):
			x = s * (0.32 + 0.18 * i)
			m.tube([(x, -0.04, 1.88 + s * 0.05, 0.08), (x + 0.02, -0.06, 1.5 - 0.12 * (i % 2), 0.055), (x - 0.03, -0.04, 1.28 - 0.15 * (i % 2), 0.004)], rag, sides=4, rings=3, flat=0.3, rough=0.1)
			m.tube([(s * (0.85 + 0.05 * i), -0.02, 1.98 + s * 0.1, 0.02), (s * (1.02 + 0.06 * i), -0.06 + 0.05 * i, 1.86 + s * 0.1 + 0.07 * i, 0.003)], THATCH, sides=4, rings=1)
	mesh = bmesh.new()
	rows = [[mesh.verts.new((-0.02 + u * (0.24 + 0.05 * v), -0.22 - 0.02 * math.sin(v * 3), 1.75 - v * (0.95 + 0.16 * (1 if u == 0 else 0)))) for u in (-1, 0, 1)] for v in (0, 0.5, 1)]
	for a, b in zip(rows, rows[1:]):
		for k in range(2):
			mesh.faces.new((b[k], b[k + 1], a[k + 1], a[k]))
			mesh.faces.new([mesh.verts.new(p.co + Vector((0, 0.01, 0))) for p in (a[k], a[k + 1], b[k + 1], b[k])])
	m.add(mesh, rag)
	# The skull.
	m.ball((0.2, 0.19, 0.19), (-0.05, -0.02, 2.36), BONE, fine=2)
	m.ball((0.13, 0.13, 0.11), (-0.05, -0.12, 2.2), BONE, fine=1)
	for s in (-1, 1):
		m.ball((0.055, 0.04, 0.06), (-0.05 + s * 0.08, -0.185, 2.36), "1a1622", fine=1)
		m.ball(0.022, (-0.05 + s * 0.08, -0.205, 2.36), "ff5a3a", fine=1, glow=True)
		m.tube([(-0.05 + s * 0.15, 0, 2.48, 0.055), (-0.05 + s * 0.42, 0.02, 2.55, 0.045), (-0.05 + s * 0.55, 0.0, 2.85, 0.004)], ("4a4048", "a8988c"), sides=6, rings=6)
	for i in range(5):
		m.beam((-0.13 + 0.04 * i, -0.235, 2.12), (-0.13 + 0.04 * i, -0.235, 2.17), 0.025, BONE, bevel=0)
	# Bones, stakes, and candles that somebody keeps burning.
	for x, y, r in ((0.45, -0.42, 0.13), (-0.5, -0.35, 0.11), (0.1, 0.5, 0.12)):
		m.ball((r, r * 1.1, r), (x, y, r * 0.8), BONE, fine=2)
		for s in (-1, 1):
			m.ball((r * 0.26, r * 0.2, r * 0.3), (x + s * r * 0.4, y - r * 0.95, r * 0.9), "1a1622", fine=1)
	for i in range(6):
		a = TAU * i / 6 + 0.4
		m.tube([(math.cos(a) * 0.5, math.sin(a) * 0.5, 0, 0.055), (math.cos(a) * 0.82, math.sin(a) * 0.82, 0.75 + 0.15 * (i % 2), 0.004)], WOOD, sides=5, rings=2)
	for x, y in ((0.2, -0.6), (-0.22, -0.62), (0.32, -0.52)):
		m.lathe([(0.05, 0), (0.042, 0.16)], ("d8c8a8", "fff4d8"), sides=6, at=(x, y, 0))
		m.ball((0.022, 0.022, 0.045), (x, y, 0.21), FLAME, fine=1, glow=True)
	crow(m, (0.72, 0, 2.1), 1.0)
	m.finish(FOLDER["graves_of"], reach=0.5, angle=35)


def aviary(name, kind):
	"""A round tower of wood on a foot of stone, full of holes with birds in them. The better one has room for hawks."""
	m = Model(name, 1060 + kind)
	stone, pale = ("7c7478", "b4aaa6"), ("948c8c", "d0c6bc")
	roof = ("2c5a66", "6ab0ac")
	m.lathe([(1.75, -0.3), (1.65, 0.3), (1.45, 0.6)], stone, sides=12, rough=0.04, dye="stone")
	castle.stones(m, castle.drum(0, 0, 1.35), (-math.pi * 1.35, math.pi * 1.35), (0.4, 2.0), stone, deep=0.1, moss=0.2, skip=lambda u, h: abs(u) < 0.5 and h < 1.95)
	m.lathe([(1.36, 0.3), (1.36, 2.0)], "5b5350", sides=12)
	put = castle.face((0, -1.33), (0, -1))
	village.door(m, put, 0.0, 0.35, 0.75, 1.5, village.TEAL, steps=1)
	top = 5.0 if kind == 1 else 6.4
	m.lathe([(1.52, 0.0), (1.56, 0.14), (1.4, 0.2)], WOOD, sides=12, at=(0, 0, 1.95))
	m.lathe([(1.3, 2.0), (1.3, top)], PLANK, sides=12, dye="wood")
	for i in range(12):
		a = TAU * (i + 0.5) / 12
		m.beam((math.cos(a) * 1.32, math.sin(a) * 1.32, 2.0), (math.cos(a) * 1.32, math.sin(a) * 1.32, top), 0.13, WOOD, dye="wood")
	rows = 3 if kind == 1 else 4
	for j in range(rows):
		z = 2.5 + 0.78 * j
		for i in range(12):
			if (i + j) % 2:
				continue
			a = TAU * i / 12
			c, s = math.cos(a), math.sin(a)
			out = castle.drum(0, 0, 1.3)
			u = (a + math.pi / 2) * 1.3
			mesh = bmesh.new()
			mesh.faces.new([mesh.verts.new(out(u + math.cos(TAU * k / 9) * 0.16, z + math.sin(TAU * k / 9) * 0.18, 0.03)) for k in range(9)])
			m.add(mesh, "2a2430")
			m.beam(out(u - 0.2, z - 0.22, 0.1), out(u + 0.2, z - 0.22, 0.1), 0.07, PLANK)
			if (i * 5 + j * 3) % 4 == 0:
				bird(m, out(u, z - 0.2, 0.14), a, ("e8e4ee", "ffffff") if (i + j) % 3 else ("6a7898", "b0bcd4"))
	castle.cone(m, 0, 0, top, 1.72, 2.4 if kind == 1 else 2.8, roof)
	# A little house for them on the roof, and a perch.
	m.beam((-2.1, 0, top - 0.5), (2.1, 0, top - 0.5), 0.09, WOOD)
	for x in (-1.9, -1.6, 1.75):
		bird(m, (x, 0, top - 0.45), -math.pi / 2 + x, ("e8e4ee", "ffffff"))
	castle.lantern(m, put, 0.72, 1.25, 0.8)
	village.sack(m, 1.5, -1.0, 0, 0.26)
	village.barrel(m, -1.5, -0.95, 0, 0.23, 0.55)
	castle.banner(m, castle.face((0, -1.42), (0, -1)), 0.0, top - 0.25, 0.6, 1.3, 0.16)
	if kind == 2:
		for s in (-1, 1):
			m.tube([(s * 1.1, -1.0, 0, 0.06), (s * 1.9, -1.55, 0.0, 0.06), (s * 1.9, -1.55, 1.1, 0.05)][1:], WOOD, sides=5, rings=2)
			m.beam((s * 1.9 - 0.25, -1.55, 1.1), (s * 1.9 + 0.25, -1.55, 1.1), 0.08, WOOD)
			bird(m, (s * 1.9, -1.55, 1.14), -math.pi / 2, ("6a4630", "c49468"), 1.9)
	m.finish(FOLDER["graves_of"], reach=0.8, angle=35)


def bird(m, at, a, paint, size=1.0):
	x, y, z = at
	c, s = math.cos(a), math.sin(a)
	put = lambda f, h: (x + c * f * size, y + s * f * size, z + h * size)
	m.ball((0.075 * size, 0.075 * size, 0.07 * size), put(0.0, 0.09), paint, fine=1)
	m.ball(0.05 * size, put(0.07, 0.18), paint, fine=1)
	m.tube([(*put(0.11, 0.18), 0.018 * size), (*put(0.17, 0.165), 0.002)], "f0a03c", sides=4, rings=1)
	m.tube([(*put(-0.05, 0.09), 0.045 * size), (*put(-0.2, 0.05), 0.02 * size)], paint, sides=4, rings=1)


MODELS = {"cemetery_1": cemetery, "effigy_1": effigy, "aviary_1": lambda n: aviary(n, 1), "aviary_2": lambda n: aviary(n, 2), "gravestone": gravestone, "spoils": spoils,
	"dread_castle_1": dread_castle, "crypt_1": crypt, "iron_fence": iron_fence, "dread_lamp": dread_lamp, "coffins": coffins}
for _kind in range(3):
	MODELS["dread_house_%d" % (_kind + 1)] = lambda n, k=_kind: dread_house(n, k)
	MODELS["dead_tree_%d" % (_kind + 1)] = lambda n, k=_kind: dead_tree(n, k)
GLOOMY = ("dread", "crypt", "iron", "coffins")

if __name__ == "__main__":
	args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [os.getcwd()]
	# What the buildings of anybody's are made of has to be built before the colours are changed for the others.
	FOLDER = {"gloom": "gloom", "gloomprops": "gloomprops", "graves": "graves", "graves_of": "gloom"}
	FOLDER = {key: os.path.join(args[0], OUT, folder) for key, folder in FOLDER.items()}
	for folder in FOLDER.values():
		os.makedirs(folder, exist_ok=True)
	bpy.ops.wm.read_factory_settings(use_empty=True)
	names = sorted(args[1:] or MODELS, key=lambda n: n.startswith(GLOOMY))
	dark = False
	for name in names:
		if name.startswith(GLOOMY) and not dark:
			darken()
			dark = True
		MODELS[name](name)
