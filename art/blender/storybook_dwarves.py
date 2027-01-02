# The buildings of the Dwarves in the storybook look: half of them mountain, half of them built, of heavy blocks that lean inwards, under
# roofs of slate with bronze on the ridge, with round doors, angular patterns and stone guardians who lean on their hammers. Run like storybook.py:
#   blender -b --python art/blender/storybook_dwarves.py -- <folder of the project> [names...]
# It writes art/models/storybook/dwarves/<name>.glb, which tools/bake_storybook.gd turns into the meshes of art/models/buildings.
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
from storybook_castle import FLAME, HOLLOW, SIDES, banner, block, face, pennant, solid, stones
from storybook_kit import TAU, Model, mix, rgb, rise

ROCK = ("56596c", "9a9aa8")
PALE = ("7c7c88", "c4c0bc")
FOOT = ("3f4152", "6c6e80")
MORTAR = "3c3c4a"
SLATE = ("343a58", "6f7ca4")
BRONZE = ("8a4f26", "e6a252")
COPPER = ("7c3c2a", "c87850")
GOLD = ("c8862c", "ffd872")
IRON = ("343a48", "687284")
TIMBER = ("3c2c30", "6e5048")
PLANK = ("6b4638", "a8785a")
LEATHER = ("5c3c34", "9a6a50")
HIDE = ("7a5a48", "c09a74")
ORE = ("5b6fe0", "c6d2ff")
EMBER = "ff9a3c"
OUT = "art/models/storybook/dwarves"


# Parts ------------------------------------------------------------------------------------------------------------------

def crag(m, balls, triangles, snow=99.0, rough=0.5, voxel=0.17, turf=True, seams=True):
	"""The mountain itself: in layers, green where it is flat and white where it is high."""
	def rock(at, normal):
		layer = math.sin(at.z * 3.4 + 0.9 * math.sin(at.x * 0.9) + 0.5 * math.sin(at.y * 1.3))
		tone = mix(rgb("50526a"), rgb("a3a0ac"), 0.48 + 0.3 * layer + 0.15 * normal.z)
		if seams and abs(layer - 0.55) < 0.07 and normal.z < 0.5:
			tone = mix(tone, rgb("d89a50"), 0.5)
		if normal.z > 0.55:
			tone = mix(tone, rgb("eef2fb") if at.z > snow else rgb("6f9148"), 0.9 if at.z > snow else 0.75 * turf)
		return mix(tone, rgb("eef2fb"), 0.4 * rise(snow, snow + 1.5, at.z))
	m.clump(balls, rock, triangles, voxel=voxel, rough=rough, grain=0.95, floor=-1.2, jitter=0.06)


def tier(m, x0, x1, y0, y1, z0, z1, slant=0.05, paint=ROCK, sides=(0, 1, 2, 3), skip=None, upright=(False, False), edge=True, tall=0.5, long=0.78):
	"""A block of a building whose walls lean in by slant for every metre. upright: whether its ends in x don't, where the next house begins.
	Gives back what puts things on each of its sides."""
	def bounds(h):
		s = slant * (h - z0)
		return x0 + s * (not upright[0]), x1 - s * (not upright[1]), y0 + s, y1 - s
	mesh = bmesh.new()
	rings = []
	for h in (z0 - 0.15, z1):
		a, b, c, e = bounds(h)
		rings.append([mesh.verts.new((x, y, h)) for x, y in ((a, c), (b, c), (b, e), (a, e))])
	for k in range(4):
		mesh.faces.new((rings[0][k], rings[0][(k + 1) % 4], rings[1][(k + 1) % 4], rings[1][k]))
	mesh.faces.new(rings[1])
	m.add(mesh, MORTAR, dye="stone")
	found = {}
	for i in sides:
		out = SIDES[i]
		half = (x1 - x0) / 2 if out[0] == 0 else (y1 - y0) / 2

		def put(u, h, d, out=out, half=half):
			a, b, c, e = bounds(h)
			t = (u / half + 1) / 2
			if out[0] == 0:
				t = t if out[1] < 0 else 1 - t
				return Vector((a + (b - a) * t, (e if out[1] > 0 else c) + out[1] * d, h))
			t = t if out[0] > 0 else 1 - t
			return Vector(((b if out[0] > 0 else a) + out[0] * d, c + (e - c) * t, h))
		stones(m, put, (-half, half), (z0, z1), paint, tall=tall, long=long, deep=0.06, skip=skip if i == 2 else None)
		found[i] = put
	# Corners of bigger blocks.
	rows = max(1, round((z1 - z0) / (tall * 1.15)))
	for x, i in ((0, 1), (1, 0)):
		for y in (2, 3):
			if i not in sides or y not in sides:
				continue
			for j in range(rows):
				h = z0 + (z1 - z0) * (j + 0.5) / rows
				p = bounds(h)
				wide = (0.5, 0.34) if j % 2 else (0.34, 0.5)
				block(m, (*wide, (z1 - z0) / rows - 0.03), (p[x] + (0.1 if x == 0 else -0.1), p[y] + (0.1 if y == 2 else -0.1), h), PALE, bevel=0.16)
	if edge:
		a, b, c, e = bounds(z1)
		cornice(m, a, b, c, e, z1, upright, sides)
	return found


def cornice(m, x0, x1, y0, y1, z, upright=(False, False), sides=(0, 1, 2, 3)):
	"""A ledge of pale stone with bronze below it."""
	o = 0.14
	a, b = x0 - (0 if upright[0] else o), x1 + (0 if upright[1] else o)
	block(m, (b - a, y1 - y0 + 2 * o, 0.24), ((a + b) / 2, (y0 + y1) / 2, z + 0.1), PALE, bevel=0.2)
	for i in sides:
		out = SIDES[i]
		put = face(((x0 + x1) / 2 if out[0] == 0 else (x1 if out[0] > 0 else x0), (y0 + y1) / 2 if out[1] == 0 else (y1 if out[1] > 0 else y0)), out)
		half = (x1 - x0) / 2 if out[0] == 0 else (y1 - y0) / 2
		m.beam(put(-half, z - 0.1, 0.07), put(half, z - 0.1, 0.07), (0.09, 0.12) if out[0] == 0 else (0.12, 0.09), BRONZE, bevel=0.15)


def knot(m, put, u0, u1, h, tall=0.3, out=0.1, paint=BRONZE):
	"""Two zigzags that run through each other."""
	n = max(1, round((u1 - u0) / (tall * 1.3)))
	for i in range(n):
		a, b = u0 + (u1 - u0) * i / n, u0 + (u1 - u0) * (i + 1) / n
		for s in (-1, 1):
			middle = (a + b) / 2
			m.beam(put(a, h, out), put(middle, h + s * tall / 2, out), 0.055, paint, bevel=0)
			m.beam(put(middle, h + s * tall / 2, out), put(b, h, out), 0.055, paint, bevel=0)
		m.ball(0.05, put((a + b) / 2, h, out), GOLD, fine=1)


def window(m, put, u, h, wide=0.5, tall=0.62):
	"""With its corners cut off, deep in the wall, and a fire behind it."""
	half = wide / 2
	outline = [(-half, 0), (half, 0), (half, tall * 0.68), (half * 0.5, tall), (-half * 0.5, tall), (-half, tall * 0.68)]
	mesh = bmesh.new()
	mesh.faces.new([mesh.verts.new(put(u + a, h + b, 0.075)) for a, b in outline])
	m.add(mesh, castle.PANE, glow=True)
	for a, b in zip(outline, outline[1:] + outline[:1]):
		m.beam(put(u + a[0] * 1.16, h + a[1] - (0.03 if a[1] == 0 else -0.03), 0.09), put(u + b[0] * 1.16, h + b[1] - (0.03 if b[1] == 0 else -0.03), 0.09), 0.14, PALE, bevel=0.15, dye="stone")
	m.beam(put(u, h, 0.09), put(u, h + tall, 0.09), 0.045, IRON, bevel=0)
	m.beam(put(u - half, h + tall * 0.42, 0.09), put(u + half, h + tall * 0.42, 0.09), 0.045, IRON, bevel=0)


def round_door(m, put, u, sill, r=0.72, paint=PLANK, step=True):
	"""Like the lid of a barrel, in a ring of stones."""
	middle = sill + r * 0.92
	n = 12
	mesh = bmesh.new()
	mesh.faces.new([mesh.verts.new(put(u + math.cos(TAU * i / 18) * r, middle + math.sin(TAU * i / 18) * r, 0.07)) for i in range(18)])
	m.add(mesh, HOLLOW)
	boards = 6
	for i in range(boards):
		a = -r + 2 * r * (i + 0.5) / boards
		high = math.sqrt(max(0.02, r * r - a * a)) * 0.95
		m.beam(put(u + a, middle - high, 0.11), put(u + a, middle + high, 0.11), village.flat(put, 2 * r / boards - 0.02, 0.1), paint, bevel=0.12)
	for i in range(n):
		a, b = TAU * (i + 0.06) / n, TAU * (i + 0.94) / n
		far = r * 1.13
		m.beam(put(u + math.cos(a) * far, middle + math.sin(a) * far, 0.1), put(u + math.cos(b) * far, middle + math.sin(b) * far, 0.1), 0.26, PALE if i % 3 else BRONZE, bevel=0.16, dye="stone" if i % 3 else "")
	for s in (-1, 1):
		h = middle + s * r * 0.45
		wide = math.sqrt(r * r - (r * 0.45) ** 2) * 0.95
		m.beam(put(u - wide, h, 0.17), put(u + wide * 0.55, h, 0.17), 0.085, BRONZE, bevel=0.15)
		m.ball(0.075, put(u + wide * 0.55, h, 0.18), BRONZE, fine=1)
	m.lathe([(0.12, 0), (0.1, 0.05), (0.05, 0.09)], GOLD, sides=8, at=put(u + r * 0.42, middle, 0.13), turn=(90, 0, 0) if village.flat(put, 1, 0)[0] else (0, 90, 0))
	if step:
		at = put(u, sill * 0.5, 0.3)
		block(m, (r * 1.9, 0.5, max(sill, 0.1)) if village.flat(put, 1, 0)[0] else (0.5, r * 1.9, max(sill, 0.1)), at, PALE, bevel=0.15)


def great_gate(m, put, u, sill, wide=1.7, tall=2.6, leaves=COPPER):
	"""Doors of beaten copper under an arch of three straight stones."""
	half = wide / 2
	shape = [(-half, 0), (half, 0), (half, tall * 0.68), (half * 0.45, tall), (-half * 0.45, tall), (-half, tall * 0.68)]
	mesh = bmesh.new()
	mesh.faces.new([mesh.verts.new(put(u + a, sill + h, 0.08)) for a, h in shape])
	m.add(mesh, HOLLOW)
	for s in (-1, 1):
		mesh = bmesh.new()
		corners = [(0.03, 0.03), (half - 0.04, 0.03), (half - 0.04, tall * 0.67), (half * 0.45, tall - 0.05), (0.03, tall - 0.05)]
		near = [mesh.verts.new(put(u + s * a, sill + h, 0.16)) for a, h in corners]
		mesh.faces.new(near if s > 0 else near[::-1])
		m.add(mesh, leaves)
		for h in (0.16, 0.42, 0.66):
			m.beam(put(u + s * 0.05, sill + tall * h, 0.18), put(u + s * (half - 0.06), sill + tall * h, 0.18), 0.09, BRONZE, bevel=0.15)
			for a in (0.25, 0.75):
				m.ball(0.05, put(u + s * half * a, sill + tall * h, 0.23), GOLD, fine=1)
		m.beam(put(u + s * 0.06, sill, 0.18), put(u + s * 0.06, sill + tall - 0.06, 0.18), 0.08, BRONZE, bevel=0.15)
		# A hammer across both leaves.
		m.beam(put(u + s * half * 0.5, sill + tall * 0.47, 0.2), put(u + s * half * 0.5, sill + tall * 0.61, 0.2), 0.055, GOLD, bevel=0)
		m.beam(put(u + s * half * 0.3, sill + tall * 0.59, 0.21), put(u + s * half * 0.7, sill + tall * 0.59, 0.21), 0.11, GOLD, bevel=0.15)
	for a, b in ((shape[0], shape[5]), (shape[1], shape[2]), (shape[2], shape[3]), (shape[4], shape[5]), (shape[3], shape[4])):
		k = 1.16
		m.beam(put(u + a[0] * k, sill + a[1] + 0.1 * (a[1] > 0), 0.14), put(u + b[0] * k, sill + b[1] + 0.1 * (b[1] > 0), 0.14), 0.36, PALE, bevel=0.14, dye="stone")
	block(m, (0.46, 0.5, 0.56), put(u, sill + tall + 0.16, 0.12), PALE, bevel=0.18)
	m.ball((0.13, 0.08, 0.13), put(u, sill + tall + 0.18, 0.38), EMBER, fine=1, glow=True)


def guardian(m, x, y, z, s=1.0, turn=0.0, paint=("6a6a7a", "b4b2b8")):
	"""Of stone, with a beard to his belt, leaning on a hammer as tall as his chest. He looks to -y."""
	a = math.radians(turn)
	def at(u, v, h):
		return Vector((x + (u * math.cos(a) - v * math.sin(a)) * s, y + (u * math.sin(a) + v * math.cos(a)) * s, z + h * s))
	def part(size, where, lean=0.0, colour=paint, bevel=0.18):
		m.box([k * s for k in size], at(*where), colour, turn=(lean, 0, turn), bevel=bevel, dye="stone" if colour is paint else "")
	part((1.15, 1.0, 0.3), (0, 0, 0.15), colour=PALE)
	for k in (-1, 1):
		part((0.34, 0.5, 0.5), (k * 0.24, -0.02, 0.52))
		part((0.36, 0.42, 0.34), (k * 0.62, 0.02, 1.62))  # Shoulders.
		part((0.26, 0.3, 0.55), (k * 0.58, -0.1, 1.28), -14)
		part((0.24, 0.42, 0.22), (k * 0.3, -0.34, 1.1))  # Hands on the hammer.
		part((0.12, 0.2, 0.3), (k * 0.29, -0.06, 2.12), colour=BRONZE)  # Cheeks of the helmet.
	part((0.92, 0.56, 0.95), (0, 0.06, 1.2))
	part((0.98, 0.6, 0.12), (0, 0.05, 0.9), colour=BRONZE)
	part((0.48, 0.46, 0.5), (0, 0.0, 2.0))
	for i, (wide, h, d) in enumerate(((0.5, 1.86, -0.27), (0.42, 1.66, -0.33), (0.3, 1.47, -0.37), (0.18, 1.31, -0.4))):
		part((wide, 0.17, 0.25), (0, d, h), 8, ("8a8894", "d0ccca"))
	part((0.1, 0.14, 0.16), (0, -0.28, 2.06))
	for k in (-1, 1):
		m.ball(0.035 * s, at(k * 0.12, -0.245, 2.11), EMBER, fine=1, glow=True)
	m.lathe([(0.34 * s, 0.0), (0.33 * s, 0.14 * s), (0.2 * s, 0.34 * s), (0.02, 0.44 * s)], BRONZE, sides=8, at=at(0, 0.0, 2.2))
	m.beam(at(0, 0.1, 2.68), at(0, -0.28, 2.42), 0.09 * s, GOLD, bevel=0.2)
	m.beam(at(0, -0.5, 0.3), at(0, -0.46, 1.3), 0.1 * s, TIMBER)
	part((0.66, 0.32, 0.36), (0, -0.5, 0.48), colour=BRONZE)
	for k in (-1, 1):
		part((0.08, 0.38, 0.42), (k * 0.3, -0.5, 0.48), colour=GOLD)


def bowl(m, x, y, z, high=0.7, r=0.3):
	"""A fire on a post of stone."""
	block(m, (r * 1.3, r * 1.3, high), (x, y, z + high / 2), ROCK, bevel=0.12)
	block(m, (r * 1.7, r * 1.7, 0.12), (x, y, z + high), PALE, bevel=0.25)
	m.lathe([(r * 0.5, 0.04), (r * 1.05, 0.16), (r * 1.15, 0.3), (r * 0.95, 0.3)], BRONZE, sides=8, at=(x, y, z + high))
	m.lathe([(r * 0.75, 0.24), (r * 0.85, 0.42), (r * 0.42, 0.68), (0.01, 0.95)], FLAME, sides=6, at=(x, y, z + high), glow=True)


def flue(m, x, y, low, high, r=0.2):
	"""A chimney of copper with rings around it, and the glow of what burns below."""
	m.lathe([(r * 1.25, low), (r, low + 0.3), (r * 0.92, high - 0.25), (r * 1.3, high - 0.15), (r * 1.3, high)], COPPER, sides=9, at=(x, y, 0))
	for t in (0.35, 0.65):
		m.lathe([(r * 1.0, -0.05), (r * 1.18, 0.0), (r * 1.0, 0.05)], BRONZE, sides=9, at=(x, y, low + (high - low) * t))
	m.lathe([(r * 0.95, 0), (r * 0.9, 0.03)], EMBER, sides=9, at=(x, y, high), glow=True)
	for i in range(3):
		m.ball((0.15 + 0.06 * i, 0.14 + 0.05 * i, 0.12 + 0.04 * i), (x + 0.07 * i, y + 0.03 * i, high + 0.22 + 0.24 * i), ("aeaec0", "ecebf4"), fine=1, rough=0.2)


def slates(m, x0, x1, half, eaves, ridge, over=0.24, along_y=False, middle=0.0, boards=(True, True), paint=SLATE):
	"""A roof of thick slate; where it ends, pale stones go up in steps, and bronze lies along the ridge."""
	kept = castle.WOOD, castle.TILES
	castle.WOOD, castle.TILES = BRONZE, BRONZE
	castle.gable(m, x0, x1, half, eaves, ridge, paint, over, along_y, middle, boards)
	castle.WOOD, castle.TILES = kept
	for x, there, way in ((x0 - over, boards[0], -1), (x1 + over, boards[1], 1)):
		if there:
			at = (middle, x + way * 0.02, ridge + 0.16) if along_y else (x + way * 0.02, middle, ridge + 0.16)
			block(m, (0.34, 0.34, 0.4), at, BRONZE, bevel=0.22, dye="")
			m.ball(0.11, Vector(at) + Vector((0, 0, 0.28)), GOLD, fine=1)


def gable_end(m, x, half, eaves, ridge, way, along_y=False, middle=0.0):
	put = face((middle, x) if along_y else (x, middle), (0, way) if along_y else (way, 0))
	mesh = bmesh.new()
	mesh.faces.new([mesh.verts.new(put(u, h, 0)) for u, h in ((-half, eaves), (half, eaves), (0, ridge))])
	m.add(mesh, MORTAR, dye="stone")
	stones(m, put, (-half, half), (eaves, ridge - 0.1), ROCK, tall=0.42, long=0.6, skip=lambda u, h: abs(u) > half * (ridge - h) / (ridge - eaves) - 0.14)
	return put


def capped(m, x, y, half, low, high, steps=3, paint=SLATE):
	"""A roof of steps, each smaller and steeper than the last, with gold on top."""
	for i in range(steps):
		t = i / steps
		w = (half + 0.2) * (1 - t) + 0.06
		z = low + (high - low) * t
		tall = (high - low) / steps
		mesh = bmesh.new()
		rings = [[mesh.verts.new((x + a * r, y + b * r, h)) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
			for r, h in ((w, z), (w, z + 0.1), (w - (half + 0.2) / steps * 0.9, z + tall))]
		for a, b in zip(rings, rings[1:]):
			for k in range(4):
				mesh.faces.new((a[k], a[(k + 1) % 4], b[(k + 1) % 4], b[k]))
		mesh.faces.new(rings[-1])
		mesh.faces.new(rings[0][::-1])
		m.add(mesh, paint)
		for k in range(4):
			a, b = ((-1, -1), (1, -1), (1, 1), (-1, 1))[k], ((1, -1), (1, 1), (-1, 1), (-1, -1))[k]
			m.beam((x + a[0] * w, y + a[1] * w, z + 0.05), (x + b[0] * w, y + b[1] * w, z + 0.05), 0.11, BRONZE, bevel=0.15)
			r = w - (half + 0.2) / steps * 0.9
			m.beam((x + a[0] * w, y + a[1] * w, z + 0.1), (x + a[0] * r, y + a[1] * r, z + tall), 0.08, BRONZE, bevel=0)
	m.lathe([(0.1, -0.05), (0.15, 0.06), (0.06, 0.18), (0.11, 0.34), (0.01, 0.8)], GOLD, sides=6, at=(x, y, high))


def battlements(m, x0, x1, y0, y1, z, sides=(0, 1, 2, 3), high=0.42):
	"""Broad teeth with their shoulders cut off."""
	for i in sides:
		out = SIDES[i]
		half = (x1 - x0) / 2 if out[0] == 0 else (y1 - y0) / 2
		put = face(((x0 + x1) / 2 if out[0] == 0 else (x1 if out[0] > 0 else x0), (y0 + y1) / 2 if out[1] == 0 else (y1 if out[1] > 0 else y0)), out)
		n = max(2, round(half * 2 / 0.72))
		for k in range(n):
			u = -half + 2 * half * (k + 0.5) / n
			wide = 2 * half / n * 0.62
			block(m, (wide, 0.24, high) if out[0] == 0 else (0.24, wide, high), put(u, z + high / 2, -0.06), ROCK, bevel=0.3)


def cart(m, x, y, z=0.0, full=ORE):
	m.box((0.62, 0.82, 0.4), (x, y, z + 0.42), COPPER, bevel=0.14)
	for s in (-1, 1):
		m.box((0.7, 0.07, 0.46), (x, y + s * 0.34, z + 0.43), BRONZE, bevel=0.15)
		for k in (-0.25, 0.25):
			m.lathe([(0.15, -0.035), (0.15, 0.035)], IRON, sides=9, at=(x + s * 0.33, y + k, z + 0.16), turn=(0, 90, 0))
	for i in range(9):
		m.ball(0.14, (x + m.dice.uniform(-0.18, 0.18), y + m.dice.uniform(-0.26, 0.26), z + 0.66 + 0.08 * (i % 2)), (ROCK, GOLD, full)[i % 3], fine=1, rough=0.35)


def crystals(m, x, y, z, way, size=1.0, count=3, paint=ORE):
	for i in range(count):
		tilt = (i - (count - 1) / 2) * 24
		m.lathe([(0.09 * size, -0.15), (0.12 * size, 0.18 * size), (0.01, 0.5 * size * (1 - 0.2 * (i % 2)))], paint, sides=5, at=(x + 0.12 * size * (i - 1), y, z), turn=(30, tilt + way, 0))


def anvil(m, x, y, z=0.0, s=1.0, paint=IRON):
	m.box((0.5 * s, 0.34 * s, 0.14 * s), (x, y, z + 0.07 * s), paint, bevel=0.2)
	m.box((0.28 * s, 0.22 * s, 0.24 * s), (x, y, z + 0.24 * s), paint, bevel=0.15)
	m.box((0.72 * s, 0.34 * s, 0.2 * s), (x + 0.03 * s, y, z + 0.44 * s), paint, bevel=0.15)
	m.tube([(x - 0.3 * s, y, z + 0.46 * s, 0.13 * s), (x - 0.52 * s, y, z + 0.48 * s, 0.08 * s), (x - 0.72 * s, y, z + 0.51 * s, 0.02 * s)], paint, sides=7, rings=4)


def tuft(m, x, y, r=0.2):
	m.ball((r, r, r * 0.7), (x, y, r * 0.35), ("4a6a40", "8fac58"), fine=2, rough=0.4, grain=2.5)


# Buildings --------------------------------------------------------------------------------------------------------------

def house(name, kind, joined):
	"""joined: 1 if the row goes on towards -x, 2 towards +x; there its walls and roof run to the edge of its cells."""
	m = Model(name, 1700 + kind * 4 + joined)
	left, right = bool(joined & 1), bool(joined & 2)
	x0, x1 = -2.0 if left else -1.6, 2.0 if right else 1.6
	y0, y1 = -1.3, 1.15
	sides = [i for i in range(4) if not (i == 0 and right or i == 1 and left)]
	# What it was cut out of.
	high = 4.9 if kind == 1 else 6.6
	balls = [(0.45, 1.42, 0.0, (1.3, 0.52, high)), (-0.9, 1.45, 0.0, (0.95, 0.48, high * 0.7))]
	if not right:
		balls += [(1.5, 0.95, 0.0, (0.5, 0.85, high * 0.7)), (1.66, 0.1, 0.0, (0.36, 0.7, high * 0.36))]
	if not left:
		balls += [(-1.5, 1.05, 0.1, (0.48, 0.8, high * 0.46))]
	crag(m, balls, 620, rough=0.34, voxel=0.13)
	middle = (x0 + x1) / 2
	u = -0.5 - middle
	low = 2.0
	put = tier(m, x0, x1, y0, y1, 0.0, low, 0.06, sides=sides, upright=(left, right), skip=lambda a, h: math.hypot(a - u, h - 0.82) < 0.8)
	round_door(m, put[2], u, 0.16, 0.7, (PLANK, ("3a4a6a", "6a84ac"), ("6a2e2c", "b0584a"), PLANK)[(joined + kind) % 4])
	window(m, put[2], 0.85 - middle, 0.85, 0.56, 0.62)
	knot(m, put[2], 0.35 - middle, (1.45 if not right else 1.85) - middle, 1.68, 0.18)
	m.ball((0.11, 0.07, 0.11), put[2](u, 1.72, 0.14), EMBER, fine=1, glow=True)
	eaves = low + 0.2
	if kind == 2:
		up = tier(m, x0 + (0 if left else 0.2), x1 - (0 if right else 0.2), y0 + 0.2, y1, low + 0.2, 3.7, 0.05, PALE, sides, upright=(left, right))
		for a in (-0.95, 0.0, 0.95):
			window(m, up[2], a, 2.65, 0.44, 0.6)
		eaves = 3.9
		y0 += 0.2
	mid, half = (y0 + y1) / 2, (y1 - y0) / 2 - 0.05
	a, b = (x0 if left else x0 + 0.3), (x1 if right else x1 - 0.3)
	slates(m, a + (0.24 if left else 0), b - (0.24 if right else 0), half, eaves, eaves + 1.15, middle=mid, boards=(not left, not right))
	for x, way, there in ((a, -1, not left), (b, 1, not right)):
		if there:
			gable_end(m, x, half, eaves, eaves + 1.1, way, middle=mid)
	flue(m, 0.95, 0.35, eaves + 0.3, eaves + 1.9, 0.17)
	if not left:
		village.barrel(m, -1.68, -1.6)
	if right:
		anvil(m, 1.1, -1.65, 0.0, 0.75)
	else:
		crystals(m, 1.62, -1.55, 0.05, 8, 0.7)
		tuft(m, 1.25, -1.72, 0.16)
	castle.lantern(m, put[2], 0.3 - middle, 1.1, 0.62)
	m.finish(FOLDER, reach=0.9, angle=33)


def keep(name, kind):
	"""A mountain with a gate in it, and every step up another storey cut out of it."""
	m = Model(name, 1720 + kind)
	peak = (10.6, 12.6, 14.6)[kind - 1]
	crag(m, [(0.9, 2.75, 0.0, (2.3, 1.2, peak)), (-2.3, 2.5, 0.0, (1.55, 1.4, peak * 0.68)), (2.7, 2.2, 0.0, (1.2, 1.6, peak * 0.8)), (-3.2, 0.9, 0.0, (0.8, 1.4, peak * 0.36)),
		(3.3, 0.7, 0.0, (0.72, 1.4, peak * 0.46)), (-1.0, 3.0, 0.5, (1.2, 0.95, peak * 0.86))], 1700, snow=peak * 0.66, rough=0.75, voxel=0.24)
	stones(m, face((0, -3.85), (0, -1)), (-3.8, 3.8), (-0.3, 0.32), FOOT, tall=0.62, long=0.9, deep=0.1)
	solid(m, (-3.8, -3.84, -0.3), (3.8, 2.2, 0.3))
	castle.slabs(m, -3.8, 3.8, -3.84, -2.4, 0.33, 0.7, ROCK)
	for i in range(2):
		block(m, (2.3, 0.36, 0.17), (0, -3.98 + 0.2 * i, 0.08 + 0.17 * i), PALE, bevel=0.15)
	base = 0.34
	x, y0, y1 = 2.35, -2.55, 1.9
	low = base + 3.9
	put = tier(m, -x, x, y0, y1, base, low, 0.055, skip=lambda u, h: abs(u) < 0.95 and h < base + 2.7, tall=0.56, long=0.95)
	great_gate(m, put[2], 0, base, 1.7, 2.6)
	knot(m, put[2], -2.0, 2.0, low - 0.42, 0.34)
	for s in (-1, 1):
		window(m, put[2], s * 1.6, base + 1.9, 0.5, 0.75)
		guardian(m, s * 1.62, -3.1, base, 0.93, s * -6)
		for k in (-1.1, 0.4):
			window(m, put[0 if s > 0 else 1], s * k, base + 1.7, 0.5, 0.75)
		bowl(m, s * 3.35, -3.35, base, 0.75, 0.3)
	battlements(m, -x + 0.15, x - 0.15, y0 + 0.15, y1, low + 0.22, (0, 1, 2), 0.36)
	z = low + 0.22
	wide, front = 1.72, -1.65
	for step in range(kind):
		tall = (2.1, 1.9, 1.75)[step]
		t = tier(m, -wide, wide, front, 1.9, z, z + tall, 0.06, ROCK if step % 2 else PALE)
		count = 3 if step < 2 else 2
		for k in range(count):
			window(m, t[2], (k - (count - 1) / 2) * wide * 0.66, z + 0.55, 0.42, 0.8)
		knot(m, t[2], -wide * 0.86, wide * 0.86, z + tall - 0.3, 0.22)
		for s in (-1, 1):
			window(m, t[0 if s > 0 else 1], s * -0.9, z + 0.55, 0.42, 0.8)
			if step == 0:
				banner(m, t[2], s * wide * 0.83, z + 1.55, 0.36, 1.25, 0.12)
		z += tall + 0.22
		wide -= 0.38
		front += 0.5
	capped(m, 0, (front + 1.5) / 2 - 0.1, wide + 0.1, z - 0.02, z + 1.7, 3)
	pennant(m, 0, (front + 1.5) / 2 - 0.1, z + 2.1, 1.0, 20)
	for s in (-1, 1):
		flue(m, s * 2.35, 1.5, peak * 0.46, peak * 0.46 + 2.2, 0.24)
	if kind > 1:
		# Bastions beside the gate.
		for s in (-1, 1):
			cx, high = s * 3.12, (3.3, 4.6)[kind - 2]
			b = tier(m, cx - 0.72, cx + 0.72, -2.3, -0.8, base, base + high, 0.05)
			for h in ((2.0,), (1.7, 3.2))[kind - 2]:
				window(m, b[2], 0, base + h, 0.38, 0.62)
				window(m, b[0 if s > 0 else 1], 0, base + h, 0.38, 0.62)
			if kind == 2:
				battlements(m, cx - 0.6, cx + 0.6, -2.18, -0.92, base + high + 0.22, high=0.36)
				bowl(m, cx, -1.55, base + high + 0.2, 0.3, 0.26)
			else:
				capped(m, cx, -1.55, 0.58, base + high + 0.22, base + high + 1.5, 2)
			banner(m, b[2], 0, base + 1.55, 0.5, 1.15, 0.14)
	else:
		for s in (-1, 1):
			pennant(m, s * 2.95, -2.3, base + 1.3, 0.8, 20)
			m.beam((s * 2.95, -2.3, base), (s * 2.95, -2.3, base + 1.5), 0.1, TIMBER)
		anvil(m, 2.95, -1.2, base, 1.0)
		village.barrel(m, -3.0, -1.3, base)
		village.barrel(m, -3.3, -0.75, base)
	crystals(m, -3.55, -2.6, base, -8, 0.9)
	crystals(m, 3.6, -2.5, base, 8, 0.7)
	m.finish(FOLDER, reach=1.1, angle=33)


def hall(name, kind):
	"""Where a village meets: a hall with a stepped front, a great anvil before it that is rung for news, and ore for sale."""
	m = Model(name, 1740 + kind)
	crag(m, [(0.9, 2.2, 0.0, (1.6, 0.75, 5.2 + 1.9 * kind)), (-1.3, 2.3, 0.0, (1.2, 0.6, 3.4 + 1.2 * kind)), (2.35, 1.4, 0.0, (0.6, 1.2, 3.0 + 0.8 * kind)), (-2.45, 1.7, 0.0, (0.55, 0.9, 2.3))], 1000, rough=0.5, voxel=0.17)
	x0, x1, y0, y1 = -2.2, 2.0, -0.6, 1.9
	low = 2.5
	u = -0.5
	put = tier(m, x0, x1, y0, y1, 0.0, low, 0.055, skip=lambda a, h: abs(a - u) < 0.68 and h < 2.0)
	great_gate(m, put[2], u, 0.1, 1.15, 1.85, PLANK)
	block(m, (1.7, 0.5, 0.12), put[2](u, 0.05, 0.35), PALE, bevel=0.15)
	for a in (-1.65, 0.75, 1.55):
		window(m, put[2], a, 0.95, 0.46, 0.68)
	knot(m, put[2], -1.95, 1.95, low - 0.32, 0.22)
	for i in (0, 1):
		window(m, put[i], 0, 1.0, 0.5, 0.7)
	z = low + 0.22
	a, b = x0 + 0.3, x1 - 0.3
	if kind == 2:
		t = tier(m, a, b, y0 + 0.3, y1, z, z + 1.6, 0.05, PALE)
		for k in (-1.3, -0.45, 0.45, 1.3):
			window(m, t[2], k, z + 0.5, 0.42, 0.66)
		z += 1.82
		y0 += 0.3
		a, b = a + 0.15, b - 0.15
	mid, half = (y0 + y1) / 2 + 0.05, (y1 - y0) / 2 - 0.15
	slates(m, a, b, half, z, z + 1.5, middle=mid)
	for x, way in ((a, -1), (b, 1)):
		gable_end(m, x, half, z, z + 1.45, way, middle=mid)
	# A bell in a little tower.
	tx, tz = -1.15, z + 0.5
	t = tier(m, tx - 0.5, tx + 0.5, mid - 0.5, mid + 0.5, tz, tz + 1.35, 0.04, edge=False)
	for sx in (-1, 1):
		for sy in (-1, 1):
			block(m, (0.18, 0.18, 0.75), (tx + sx * 0.36, mid + sy * 0.36, tz + 1.7), PALE, bevel=0.15)
	m.lathe([(0.24, 0.0), (0.2, 0.1), (0.14, 0.3), (0.04, 0.36)], BRONZE, sides=10, at=(tx, mid, tz + 1.5))
	capped(m, tx, mid, 0.44, tz + 2.05, tz + 3.0, 2)
	flue(m, 1.2, mid + 0.2, z + 0.5, z + 2.4, 0.2)
	# In front of it.
	m.lathe([(0.85, 0), (0.8, 0.14), (0.62, 0.16), (0.58, 0.34)], PALE, sides=8, at=(-1.55, -1.85, 0), dye="stone")
	anvil(m, -1.5, -1.85, 0.34, 1.5, BRONZE)
	m.beam((-0.95, -2.35, 0.0), (-1.15, -2.0, 1.05), 0.08, PLANK)
	m.box((0.5, 0.26, 0.28), (-1.17, -1.97, 1.1), IRON, turn=(20, 0, 30), bevel=0.18)
	for x in (0.95, 2.45):
		for y in (-2.35, -1.45):
			m.beam((x, y, 0), (x, y, 1.75 + 0.25 * (y > -2)), 0.11, TIMBER)
	village_awning(m, 0.8, 2.6, -2.6, -1.3, 1.72, 2.05)
	m.box((1.6, 0.6, 0.1), (1.7, -2.1, 0.72), PLANK, bevel=0.1)
	for x in (1.05, 2.35):
		m.box((0.12, 0.5, 0.7), (x, -2.1, 0.35), TIMBER, bevel=0.1)
	for i in range(6):
		m.ball(0.11, (1.1 + 0.24 * i, -2.1 + 0.1 * (i % 2), 0.85), (ORE, GOLD, ROCK, ("a84a5c", "f09aa0"))[i % 4], fine=1, rough=0.35)
	village.crate(m, 2.55, -0.75, 0, 0.5, 10, GOLD)
	village.barrel(m, -2.6, -0.6)
	bowl(m, 0.35, -1.45, 0.0, 0.6, 0.24)
	tuft(m, -2.7, -2.4)
	if kind == 2:
		guardian(m, -2.35, 0.2 - 1.3, 0.0, 0.62)
		pennant(m, tx, mid, tz + 3.5, 0.9)
	m.finish(FOLDER, reach=1.0, angle=33)


def village_awning(m, x0, x1, y0, y1, low, high):
	"""Of leather, striped with the colour of its owner."""
	from storybook_engines import cloth
	n = 6
	for i in range(n):
		a, b = x0 + (x1 - x0) * i / n, x0 + (x1 - x0) * (i + 1) / n
		cloth(m, lambda u, v, a=a, b=b: (a + (b - a) * u, y0 + (y1 - y0) * v, low + (high - low) * v - 0.08 * math.sin(math.pi * v)), 1, 4, ("d0d0d0", "f4f4f4") if i % 2 else HIDE, "team" if i % 2 else "")


def watchtower(name, kind):
	m = Model(name, 1760 + kind)
	top = 3.7 if kind == 1 else 4.1
	stone = top if kind == 2 else 1.9
	crag(m, [(-0.75, 0.85, 0.0, (0.5, 0.45, 1.5)), (0.85, 0.8, 0.0, (0.42, 0.45, 1.0)), (-0.95, -0.3, 0.0, (0.3, 0.5, 0.7))], 220, rough=0.25, voxel=0.11)
	put = tier(m, -1.0, 1.0, -1.0, 1.0, 0.0, stone, 0.045, skip=lambda a, h: math.hypot(a, h - 0.72) < 0.66, edge=kind == 1)
	round_door(m, put[2], 0, 0.1, 0.58)
	half = 0.92
	if kind == 1:
		for sx in (-1, 1):
			for sy in (-1, 1):
				m.beam((sx * 0.72, sy * 0.72, stone), (sx * 0.72, sy * 0.72, top), 0.2, TIMBER)
				m.beam((sx * 0.72, sy * 0.72, stone + 0.9), (sx * 0.12, sy * 0.72, top - 0.08), 0.1, TIMBER)
				m.beam((sx * 0.72, sy * 0.72, stone + 0.9), (sx * 0.72, sy * 0.12, top - 0.08), 0.1, TIMBER)
		for i in range(6):
			m.beam((-0.22, -0.85, stone + 0.25 + 0.3 * i), (0.22, -0.85, stone + 0.25 + 0.3 * i), 0.055, BRONZE, bevel=0)
		for s in (-1, 1):
			m.beam((s * 0.24, -0.86, stone), (s * 0.24, -0.86, top), 0.065, TIMBER)
	else:
		for i in range(4):
			window(m, put[i], 0, 2.3, 0.36, 0.7)
			knot(m, put[i], -0.75, 0.75, 3.5, 0.24)
	block(m, (half * 2 + 0.5, half * 2 + 0.5, 0.22), (0, 0, top + 0.02), PALE, bevel=0.2)
	for i, out in enumerate(SIDES):
		p = face((out[0] * 1.0, out[1] * 1.0), out)
		for u in (-0.6, 0.0, 0.6):
			block(m, (0.18, 0.3, 0.26) if out[0] == 0 else (0.3, 0.18, 0.26), p(u, top - 0.2, 0.02), BRONZE if u == 0 else ROCK, bevel=0.2, dye="")
	battlements(m, -1.12, 1.12, -1.12, 1.12, top + 0.12, high=0.5)
	for sx in (-1, 1):
		for sy in (-1, 1):
			block(m, (0.24, 0.24, 1.5), (sx * 0.9, sy * 0.9, top + 0.85), PALE, bevel=0.15)
			m.box((0.3, 0.3, 0.1), (sx * 0.9, sy * 0.9, top + 1.55), BRONZE, bevel=0.2)
	capped(m, 0, 0, 1.0, top + 1.62, top + 3.0 + 0.3 * kind, 3)
	# A horn for the alarm, and a fire to see by.
	m.tube([(-0.35, -0.75, top + 0.75, 0.05), (-0.1, -0.95, top + 0.85, 0.09), (0.15, -1.1, top + 1.08, 0.18)], BRONZE, sides=8, rings=5)
	m.lathe([(0.1, 0.1), (0.24, 0.24), (0.26, 0.4), (0.2, 0.4)], BRONZE, sides=8, at=(0, 0.2, top + 0.1))
	m.lathe([(0.17, 0.35), (0.19, 0.5), (0.09, 0.75), (0.01, 0.95)], FLAME, sides=6, at=(0, 0.2, top + 0.1), glow=True)
	banner(m, face((0, -1.02), (0, -1)), 0, top - 0.05, 0.5, 0.95, 0.26)
	m.finish(FOLDER, reach=0.8, angle=33, scale=0.925)


def mine(name, kind):
	"""The mountain opened with a proper gate: rails and a full cart out of it, and veins that still shine."""
	m = Model(name, 1770 + kind)
	tall = 2.7 if kind == 1 else 3.5
	crag(m, [(-0.3, 1.0, 0.2, (1.55, 0.8, tall * 0.92)), (0.95, 0.9, 0.1, (0.95, 0.9, tall * 0.7)), (-1.45, 0.5, 0.0, (0.5, 1.1, tall * 0.55)), (1.6, 0.2, 0.0, (0.35, 0.9, tall * 0.34))], 620, rough=0.42, voxel=0.14)
	put = tier(m, -1.05, 1.05, -0.75, 0.8, 0.0, 2.1, 0.07, sides=(0, 1, 2), skip=lambda a, h: abs(a) < 0.62 and h < 1.75)
	# The way in: open, with the light of lamps far inside.
	half, high = 0.58, 1.6
	mesh = bmesh.new()
	mesh.faces.new([mesh.verts.new(put[2](a, h, 0.03)) for a, h in ((-half, 0), (half, 0), (half, high * 0.68), (half * 0.45, high), (-half * 0.45, high), (-half, high * 0.68))])
	m.add(mesh, "191622")
	m.ball((0.07, 0.03, 0.1), put[2](0.2, 0.95, 0.06), EMBER, fine=1, glow=True)
	m.ball((0.04, 0.03, 0.06), put[2](-0.08, 0.85, 0.06), EMBER, fine=1, glow=True)
	for a, b in (((-half, -0.05), (-half, high * 0.68)), ((half, -0.05), (half, high * 0.68)), ((half, high * 0.68), (half * 0.45, high)), ((-half * 0.45, high), (-half, high * 0.68)), ((half * 0.45, high), (-half * 0.45, high))):
		m.beam(put[2](a[0] * 1.2, a[1] + 0.08, 0.1), put[2](b[0] * 1.2, b[1] + 0.08, 0.1), 0.28, PALE, bevel=0.15, dye="stone")
	knot(m, put[2], -0.85, 0.85, 1.9, 0.16)
	for s in (-1, 1):
		m.beam((s * 0.28, -1.95, 0.08), (s * 0.28, -0.6, 0.08), 0.06, IRON)
		castle.lantern(m, put[2], s * 0.9, 0.95, 0.62)
	for i in range(5):
		m.beam((-0.46, -1.85 + 0.3 * i, 0.03), (0.46, -1.85 + 0.3 * i, 0.03), (0.13, 0.07), TIMBER)
	cart(m, 0, -1.42, 0.03)
	for i, (x, y, z, way) in enumerate(((-1.5, -0.45, 0.7, -25), (1.55, -0.4, 0.45, 25), (-1.2, 0.2, 1.7, -15), (1.3, 0.2, 1.5, 20))[:2 + kind]):
		crystals(m, x, y, z, way, 0.9)
	if kind == 2:
		# A winding gear of bronze.
		x = 1.3
		for s in (-1, 1):
			for y in (-0.95, 0.35):
				m.beam((x + s * 0.34, y, 0), (x + s * 0.1, -0.3, 3.3), 0.13, COPPER)
		for s in (-1, 1):
			for i in range(12):
				a, b = TAU * i / 12, TAU * (i + 1) / 12
				m.beam((x + s * 0.06, -0.3 + math.cos(a) * 0.55, 3.2 + math.sin(a) * 0.55), (x + s * 0.06, -0.3 + math.cos(b) * 0.55, 3.2 + math.sin(b) * 0.55), 0.09, BRONZE, bevel=0.1)
		for i in range(6):
			a = TAU * i / 6
			m.beam((x, -0.3, 3.2), (x, -0.3 + math.cos(a) * 0.52, 3.2 + math.sin(a) * 0.52), 0.06, BRONZE, bevel=0)
		m.ball(0.14, (x, -0.3, 3.2), GOLD, fine=1)
		m.beam((x, -0.85, 3.2), (x, -0.85, 0.9), 0.03, ("a88a54", "e4cc90"), bevel=0)
		m.lathe([(0.17, 0), (0.22, 0.34)], COPPER, sides=8, at=(x, -0.85, 0.6))
	else:
		village.barrel(m, 1.5, -1.3)
	village.crate(m, -1.4, -1.4, 0, 0.5, 12, ORE)
	m.finish(FOLDER, reach=0.9, angle=28)


def shrine(name, kind):
	"""The first anvil, and a fire below it that has never gone out."""
	m = Model(name, 1780 + kind)
	for r, z in ((1.85, 0.0), (1.55, 0.2)):
		m.lathe([(r, z - (0.3 if z == 0 else 0)), (r - 0.02, z + 0.16), (r - 0.07, z + 0.2)], PALE if z else ROCK, sides=8, rough=0.01, dye="stone")
	n = 6
	high = 2.3
	for i in range(n):
		a = TAU * (i + 0.5) / n
		x, y = math.cos(a) * 1.3, math.sin(a) * 1.3
		block(m, (0.44, 0.44, 0.24), (x, y, 0.5), PALE, turn=(0, 0, math.degrees(a)), bevel=0.2)
		m.lathe([(0.19, 0.5), (0.15, high)], ROCK, sides=6, at=(x, y, 0), dye="stone")
		for h in (0.72, high - 0.25):
			m.lathe([(0.19, -0.05), (0.22, 0.0), (0.19, 0.05)], BRONZE, sides=6, at=(x, y, h))
		block(m, (0.42, 0.42, 0.2), (x, y, high), PALE, turn=(0, 0, math.degrees(a)), bevel=0.25)
		b = TAU * (i + 1.5) / n
		m.beam((x, y, high + 0.24), (math.cos(b) * 1.3, math.sin(b) * 1.3, high + 0.24), 0.34, PALE, bevel=0.14, dye="stone")
		m.beam((x * 1.12, y * 1.12, high + 0.26), (math.cos(b) * 1.3 * 1.12, math.sin(b) * 1.3 * 1.12, high + 0.26), 0.09, BRONZE, bevel=0.15)
	m.lathe([(0.66, 0.38), (0.56, 0.85), (0.62, 0.95)], ROCK, sides=8, rough=0.02, dye="stone")
	for i in range(4):
		a = TAU * i / 4 + math.pi / 4
		m.ball((0.12, 0.12, 0.17), (math.cos(a) * 0.57, math.sin(a) * 0.57, 0.62), EMBER, fine=1, glow=True)
	anvil(m, 0.05, 0, 0.95, 1.25, GOLD)
	m.beam((0.02, -0.02, 1.6), (0.02, -0.02, 2.2), 0.07, TIMBER) if kind == 1 else None
	m.box((0.5, 0.24, 0.26), (0.02, -0.02, 1.72), IRON, bevel=0.18)
	if kind == 2:
		# A dome of copper over it, open at the top for the smoke.
		for i in range(5):
			t0, t1 = i / 5, (i + 1) / 5
			r0, r1 = 1.5 * math.cos(t0 * 1.35), 1.5 * math.cos(t1 * 1.35)
			z0, z1 = high + 0.4 + 1.25 * math.sin(t0 * 1.35), high + 0.4 + 1.25 * math.sin(t1 * 1.35)
			m.lathe([(r0 + 0.05, z0), (r0 + 0.04, z0 + 0.06), (r1 + 0.02, z1)], COPPER, sides=12, close=(i == 0, True))
			m.lathe([(r0 + 0.05, z0 - 0.02), (r0 + 0.08, z0 + 0.02), (r0 + 0.04, z0 + 0.07)], BRONZE, sides=12, close=(False, False))
		m.lathe([(0.3, 0.0), (0.34, 0.2), (0.24, 0.24), (0.1, 0.5), (0.01, 0.95)], GOLD, sides=8, at=(0, 0, high + 1.6))
	for s in (-1, 1):
		guardian(m, s * 0.85, -1.42, 0.16, 0.42)
	m.finish(FOLDER, reach=0.8, angle=33)


def tent(m, x, y, high, half, deep, turn=0.0, open_=True):
	"""Hides over a frame, low against the wind, weighed down with stones."""
	a = math.radians(turn)
	at = lambda u, v, h: Vector((x + u * math.cos(a) - v * math.sin(a), y + u * math.sin(a) + v * math.cos(a), h))
	from storybook_engines import cloth
	for s in (-1, 1):
		for i in range(3):
			v0, v1 = -deep / 2 + deep * i / 3, -deep / 2 + deep * (i + 1) / 3
			cloth(m, lambda u, t, s=s, v0=v0, v1=v1: at(s * half * (1 - t) * (1 + 0.15 * (1 - t)) * (0.94 + 0.06 * math.cos(t * 9)), v0 + (v1 - v0) * u, high * (1 - (1 - t) ** 1.25)), 2, 5, HIDE if (i + (s > 0)) % 2 else LEATHER, "")
		for v in (-deep / 2, deep / 2):
			m.beam(at(s * (half * 1.16), v, 0), at(-s * 0.14, v, high + 0.24), 0.085, TIMBER)
			m.ball(0.06, at(-s * 0.14, v, high + 0.26), BRONZE, fine=1)
		for v in (-0.35, 0.3):
			m.ball((0.17, 0.14, 0.13), at(s * half * 1.2, v * deep, 0.07), ROCK, fine=1, rough=0.25)
	mesh = bmesh.new()
	mesh.faces.new([mesh.verts.new(at(u, deep * 0.42, h)) for u, h in ((half, 0), (-half, 0), (0, high))])
	mesh.faces.new([mesh.verts.new(at(u, deep * 0.1, h)) for u, h in ((-half * 0.95, 0), (half * 0.95, 0), (0, high * 0.95))])
	m.add(mesh, "241c26")
	m.beam(at(0, -deep / 2 - 0.1, high), at(0, deep / 2 + 0.1, high), 0.08, TIMBER)
	m.box((half * 0.8, deep * 0.55, 0.1), at(0, -deep * 0.25, 0.06), ("6a2e2c", "b0584a"), turn=(0, 0, turn), bevel=0.2)


def camp(name):
	m = Model(name, 1790)
	tent(m, -1.2, 0.75, 1.5, 0.85, 1.75, 8)
	tent(m, 1.15, 0.85, 1.35, 0.8, 1.6, -10)
	import storybook_vikingr as vikingr
	vikingr.fire(m, 0, -0.95, pot=True)
	anvil(m, 1.35, -1.0, 0.18, 0.9)
	m.lathe([(0.3, 0), (0.27, 0.18)], PLANK, sides=8, at=(1.37, -1.0, 0))
	m.beam((-1.15, -1.45, 0.17), (-1.15, -0.55, 0.17), 0.3, PLANK)
	village.barrel(m, -1.85, -0.65, 0, 0.24, 0.55)
	pennant(m, 0.0, 1.3, 0.9, 0.7)
	m.beam((0, 1.3, 0), (0, 1.3, 1.0), 0.07, TIMBER)
	for i in range(3):
		m.beam((1.9 + 0.05 * i, -0.55 - 0.16 * i, 0), (1.72, -0.35 - 0.12 * i, 1.0), 0.05, PLANK, bevel=0)
		m.box((0.34, 0.1, 0.12), (1.72, -0.35 - 0.12 * i, 1.0), IRON, turn=(0, 20, 15), bevel=0.2)
	m.finish(FOLDER, reach=0.8, angle=33)


def harbour(name, kind):
	"""A boathouse of stone, a jetty, and a crane, since nobody here likes to get wet."""
	m = Model(name, 1800 + kind)
	for x, y in [(a, b) for a in (-2.1, 0, 2.1) for b in (-1.6, 0.4, 2.2)] + [(a, b) for a in (-2.0, -0.35) for b in (-5.2, -3.8, -2.6)]:
		block(m, (0.46, 0.46, 3.7), (x, y, -1.6), FOOT, bevel=0.15)
		if y < -2:
			block(m, (0.34, 0.34, 0.75), (x, y, 0.6), PALE, bevel=0.2)
			m.box((0.4, 0.4, 0.1), (x, y, 0.95), BRONZE, bevel=0.25)
	castle.slabs(m, -2.55, 2.55, -2.3, 2.5, 0.36, 0.62, ROCK)
	solid(m, (-2.5, -2.25, 0.05), (2.5, 2.45, 0.32))
	castle.slabs(m, -2.1, -0.25, -5.5, -2.3, 0.36, 0.6, ROCK)
	solid(m, (-2.05, -5.45, 0.05), (-0.3, -2.3, 0.32))
	x0, x1, y0, y1 = -2.3, 2.3, -0.5, 2.35
	low = 2.5 if kind == 1 else 2.9
	put = tier(m, x0, x1, y0, y1, 0.35, low, 0.05, skip=lambda a, h: abs(a - 0.75) < 1.1 and h < 2.15)
	mesh = bmesh.new()
	mesh.faces.new([mesh.verts.new(put[2](0.75 + a, h, 0.04)) for a, h in ((-1.05, 0.36), (1.05, 0.36), (1.05, 1.55), (0.55, 2.1), (-0.55, 2.1), (-1.05, 1.55))])
	m.add(mesh, "191622")
	for a, b in (((-1.15, 0.36), (-1.15, 1.6)), ((1.15, 0.36), (1.15, 1.6)), ((1.15, 1.6), (0.6, 2.2)), ((-0.6, 2.2), (-1.15, 1.6)), ((0.6, 2.2), (-0.6, 2.2))):
		m.beam(put[2](0.75 + a[0], a[1], 0.1), put[2](0.75 + b[0], b[1], 0.1), 0.26, PALE, bevel=0.15, dye="stone")
	# The bow of a barge, plated with copper.
	for s in (-1, 1):
		for j in range(3):
			m.tube([(0.75 + s * (0.5 + 0.1 * j), y0 + 0.1, 0.55 + 0.26 * j, 0.11), (0.75 + s * (0.38 + 0.1 * j), y0 - 0.5, 0.58 + 0.27 * j, 0.1), (0.75, y0 - 0.95, 0.72 + 0.3 * j, 0.08)], (PLANK, COPPER, BRONZE)[j], sides=5, rings=5)
	window(m, put[2], -1.35, 1.1, 0.5, 0.72)
	knot(m, put[2], -2.05, 2.05, low - 0.24, 0.17)
	for i in (0, 1):
		for k in (-0.6, 0.6):
			window(m, put[i], k, 1.15, 0.44, 0.66)
	z = low + 0.22
	slates(m, y0 + 0.2, y1 - 0.15, 2.05, z, z + (1.9 if kind == 1 else 2.2), along_y=True)
	e = gable_end(m, y0 + 0.2, 2.05, z, z + 1.85, -1, along_y=True)
	gable_end(m, y1 - 0.15, 2.05, z, z + 1.85, 1, along_y=True)
	window(m, e, 0, z + 0.4, 0.5, 0.72)
	flue(m, 1.35, 1.4, z + 0.5, z + 2.3, 0.18)
	# The crane.
	cx, cy, cz = 1.75, -1.75, 0.36
	m.lathe([(0.34, 0), (0.3, 0.26)], PALE, sides=8, at=(cx, cy, cz), dye="stone")
	m.beam((cx, cy, cz), (cx, cy, cz + 2.0), 0.2, TIMBER)
	m.beam((cx, cy + 0.35, cz + 1.65), (cx, cy - 1.15, cz + 2.35), 0.15, TIMBER)
	m.beam((cx, cy, cz + 1.1), (cx, cy - 0.6, cz + 2.0), 0.1, BRONZE)
	m.beam((cx, cy - 1.1, cz + 2.3), (cx, cy - 1.1, cz + 1.0), 0.03, ("a88a54", "e4cc90"), bevel=0)
	m.box((0.5, 0.5, 0.42), (cx, cy - 1.1, cz + 0.8), PLANK, bevel=0.08)
	for s in (-1, 1):
		m.box((0.54, 0.07, 0.46), (cx, cy - 1.1 + s * 0.16, cz + 0.8), BRONZE, bevel=0.15)
	village.barrel(m, 2.3, -0.95, 0.36)
	village.crate(m, -0.75, -4.7, 0.36, 0.5, 12, ("7f9fb8", "dbe8f0"))
	bowl(m, -1.95, -5.2, 0.3, 0.75, 0.22)
	if kind == 2:
		pennant(m, 0, 1.0, z + 2.5, 1.0)
		guardian(m, -2.0, -1.45, 0.36, 0.72)
	m.finish(FOLDER, reach=1.0, angle=33, ground=False)


def in_their_way(build):
	"""What the trades need is the same for everybody: the workshop of a village, as Dwarves would build it."""
	def made(name):
		kept = {part: dict(vars(part)) for part in (castle, village)}
		gable, cone, daub, tiled = castle.gable, castle.cone, village.daub, castle.TILES
		roof = lambda m, x0, x1, half, eaves, ridge, paint=tiled, over=0.3, along_y=False, middle=0.0, boards=(True, True): gable(
			m, x0, x1, half, eaves, ridge, paint if paint in (HIDE,) else SLATE, over, along_y, middle, boards)
		roofs = lambda m, x, y, z, r, high, paint=tiled, sides=12, tip=1.0: cone(m, x, y, z, r, high, COPPER, 8, tip)

		def walled(m, mesh, out, plaster):
			daub(m, mesh, out, ("6c6e80", "aaa8b2"))
		village.daub = walled
		for part in (castle, village):
			part.gable, part.cone = roof, roofs
			part.STONE, part.PALE, part.FOOT, part.WOOD, part.PLANK, part.MORTAR, part.IRON, part.GOLD = ROCK, PALE, FOOT, TIMBER, PLANK, MORTAR, "343a48", GOLD
			part.TILES = SLATE
		village.PLUM = village.MOSSY = village.ROSE = village.ROOFING = SLATE
		village.TIMBER = ("4a342c", "94694a")
		village.VILLAGE = FOLDER
		build(name)
		for part, before in kept.items():
			vars(part).update(before)
	return made


MODELS = {"dwarves_camp_1": camp, "dwarves_lumber_yard_1": in_their_way(lambda n: village.lumber_yard(n)), "dwarves_lodge_1": in_their_way(lambda n: village.lodge(n))}
for name, build in village.MODELS.items():
	if name.rsplit("_", 1)[0] in ("tavern", "market", "mill", "barracks", "smithy", "archery_range", "stable"):
		MODELS["dwarves_" + name] = in_their_way(lambda n, b=build: b(n))
for kind in (1, 2, 3):
	MODELS["dwarves_keep_%d" % kind] = lambda n, k=kind: keep(n, k)
for kind in (1, 2):
	MODELS["dwarves_house_%d" % kind] = lambda n, k=kind: house(n, k, 0)
	for joined in (1, 2, 3):
		MODELS["joined/dwarves_house_%d_%d" % (kind, joined)] = lambda n, k=kind, j=joined: house(n, k, j)
	for name, build in (("village", hall), ("watchtower", watchtower), ("shrine", shrine), ("boathouse", harbour), ("mine", mine)):
		MODELS["dwarves_%s_%d" % (name, kind)] = lambda n, k=kind, b=build: b(n, k)

if __name__ == "__main__":
	args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [os.getcwd()]
	FOLDER = os.path.join(args[0], OUT)
	os.makedirs(os.path.join(FOLDER, "joined"), exist_ok=True)
	bpy.ops.wm.read_factory_settings(use_empty=True)
	for name in args[1:] or MODELS:
		MODELS[name](name)
