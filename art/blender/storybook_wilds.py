# What stands outside of towns, in the storybook look: camps, mines and ruins, old stones, traps, doors in the feet of walls, and what
# builders leave lying around. Run like storybook.py:
#   blender -b --python art/blender/storybook_wilds.py -- <folder of the project> [names...]
# It writes to the folders props, graves and village of art/models/storybook; see TO in tools/bake_storybook.gd.
#
# Fronts are towards -y (the game's +z), where nothing else is said.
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
import storybook_vikingr as vikingr
from storybook_castle import FLAME, FOOT, GOLD, HOLLOW, IRON, PALE, PLANK, STONE, WOOD, banner, block, face, ivy, pennant, solid, stones
from storybook_engines import CANVAS, DARK, HIDE, OAK, ROPE, STEEL, TEAM, cloth, log, rope, wheel
from storybook_kit import TAU, Model, mix, rgb, rise

EARTH = ("5a4034", "9a7454")
TURF = ("4c6a38", "93b454")
MOSSY = ("5f6658", "a3aa90")
OLD = ("62646c", "a8aaa8")
ORE = ("5b6fe0", "c6d2ff")
CRYSTAL = ("6a4cc0", "d6b4ff")
BEAM = ("4a3430", "7e5a46")
FRESH = ("b0824e", "ecc48c")
LEAF = ("4f7434", "a4c058")
STRAW = ("a87c34", "ffd978")
RED = ("8a2f3a", "cf5a50")
GREEN = ("3c5c3c", "7ca05c")
RUNE = vikingr.RUNE
BLACK = "1c1822"


# Parts ------------------------------------------------------------------------------------------------------------------

def tent(m, x, y, wide, deep, high, turn=0.0, paint=CANVAS, stripe=None, bed=RED):
	"""Canvas over a ridge, held out by ropes, its front drawn back. Opens towards -y before it is turned."""
	c, s = math.cos(math.radians(turn)), math.sin(math.radians(turn))
	at = lambda u, v, h: Vector((x + u * c - v * s, y + u * s + v * c, h))
	half = wide / 2
	n = 5
	for side in (-1, 1):
		for i in range(n):
			a, b = -deep / 2 + deep * i / n, -deep / 2 + deep * (i + 1) / n
			own = stripe if stripe and i % 2 else paint
			cloth(m, lambda u, t, side=side, a=a, b=b: at(side * half * ((1 - t) - 0.16 * math.sin(math.pi * t) + 0.1 * max(0, 0.2 - t) * 5), a + (b - a) * u,
				high * t + 0.05 * math.sin(a * 3) * (1 - t) * t - 0.08 * math.cos((a + (b - a) * u) / deep * math.pi) * t), 2, 5, own, "team" if own is TEAM else "", 0.035)
		for v in (-deep / 2, 0.0, deep / 2):
			foot = at(side * (half + 0.42), v * 1.06, 0.0)
			rope(m, [at(side * half * 0.72, v * 0.98, high * 0.26), foot], 0.016)
			m.beam(foot - Vector((0, 0, 0.06)), foot + Vector((0, 0, 0.13)), 0.05, WOOD)
		# The flap, tied back.
		cloth(m, lambda u, t, side=side: at(side * half * (1 - t) * (1 - 0.34 * u), -deep / 2 - 0.04 - 0.16 * u * (1 - t), high * t * 0.97), 2, 4, paint, "", 0.03)
	mesh = bmesh.new()
	mesh.faces.new([mesh.verts.new(at(u, deep / 2 - 0.03, h)) for u, h in ((half * 0.95, 0), (-half * 0.95, 0), (0, high * 0.96))])
	mesh.faces.new([mesh.verts.new(at(u, deep / 2, h)) for u, h in ((-half, 0), (half, 0), (0, high))])
	m.add(mesh, ("8a7454", "c8b084"))
	for v in (-deep / 2 - 0.05, deep / 2 + 0.03):
		m.beam(at(0, v, 0), at(0, v, high + 0.16), 0.08, BEAM)
		m.ball(0.06, at(0, v, high + 0.19), GOLD, fine=1)
	rope(m, [at(0, -deep / 2, high), at(0, -deep / 2 - 0.75, 0)], 0.016)
	if bed:
		bedroll(m, *at(0, -deep * 0.08, 0).xy, turn, bed)


def bedroll(m, x, y, turn, paint):
	c, s = math.cos(math.radians(turn)), math.sin(math.radians(turn))
	at = lambda u, v, h: (x + u * c - v * s, y + u * s + v * c, h)
	m.box((0.56, 1.25, 0.1), at(0, 0, 0.06), paint, turn=(0, 0, turn), bevel=0.35)
	m.box((0.6, 0.5, 0.06), at(0, -0.3, 0.12), CANVAS, turn=(0, 0, turn), bevel=0.3)
	m.ball((0.22, 0.13, 0.09), at(0, 0.5, 0.15), ("d8cbb0", "fff4dc"), fine=1, turn=(0, 0, turn))


def pavilion(m, x, y, r, wall, high):
	"""Round, in stripes of the colour of its owner."""
	n = 12
	for i in range(n):
		a, b = TAU * (i + 0.5) / n - math.pi / 2, TAU * (i + 1.5) / n - math.pi / 2
		paint = TEAM if i % 2 else CANVAS
		dye = "team" if i % 2 else ""
		if i != n - 1:
			cloth(m, lambda u, v: (x + math.cos(a + (b - a) * u) * r * (1 + 0.1 * (1 - v)), y + math.sin(a + (b - a) * u) * r * (1 + 0.1 * (1 - v)), wall * v), 1, 2, paint, dye, 0.03)
		cloth(m, lambda u, v: (x + math.cos(a + (b - a) * u) * (r + 0.14) * (1 - v) ** 1.25, y + math.sin(a + (b - a) * u) * (r + 0.14) * (1 - v) ** 1.25, wall + (high - wall) * v), 1, 5, paint, dye, 0.03)
		cloth(m, lambda u, v: (x + math.cos(a + (b - a) * u) * (r + 0.15), y + math.sin(a + (b - a) * u) * (r + 0.15), wall - 0.17 * math.sin(math.pi * u) * v - 0.06 * v + 0.02), 3, 1, CANVAS if i % 2 else TEAM, "" if i % 2 else "team", 0.03)
	m.lathe([(r * 0.95, 0.02), (r * 0.94, 0.05)], ("6a4a3a", "8a6450"), sides=12, at=(x, y, 0))
	m.beam((x, y, high - 0.2), (x, y, high + 0.35), 0.07, BEAM)
	pennant(m, x, y, high - 0.1, 0.6, 20)


def heap(m, x, y, r, high, paint=EARTH, triangles=90):
	"""Of what somebody has dug out."""
	tone = lambda at, normal: mix(rgb(paint[0]), rgb(paint[1]), 0.35 + 0.5 * normal.z)
	m.clump([(x, y, 0.0, (r, r * 0.9, high)), (x + r * 0.35, y - r * 0.2, 0.0, (r * 0.6, r * 0.55, high * 0.6))], tone, triangles, voxel=max(0.06, r * 0.12), rough=r * 0.25, grain=2.0, floor=-0.12, jitter=0.08)
	for i in range(5):
		a = m.dice.uniform(0, TAU)
		m.ball(m.dice.uniform(0.05, 0.1), (x + math.cos(a) * r * 1.02, y + math.sin(a) * r * 0.95, 0.03), OLD, fine=1, rough=0.3)


def shovel(m, at, lean=(20, 12, 0), long=1.15):
	"""Stuck in something."""
	from storybook_kit import _turned
	turn = _turned(lean)
	p = lambda h, u=0.0: Vector(at) + turn @ Vector((u, 0, h))
	m.beam(p(0.05), p(long), 0.055, FRESH)
	m.beam(p(long, -0.11), p(long, 0.11), 0.06, FRESH)
	m.box((0.26, 0.05, 0.34), p(-0.02), STEEL, turn=lean, bevel=0.25)


def pick(m, a, b):
	a, b = Vector(a), Vector(b)
	m.beam(a, b, 0.055, FRESH)
	side = (b - a).cross(Vector((0, 0, 1))).normalized()
	m.tube([(*(b - side * 0.38 - Vector((0, 0, 0.1))), 0.012), (*(b - side * 0.18), 0.04), (*b, 0.05), (*(b + side * 0.18), 0.04), (*(b + side * 0.38 - Vector((0, 0, 0.1))), 0.012)], STEEL, sides=5, rings=6)


def stone(m, x, y, tall, wide, turn=0.0, lean=(0, 0), paint=MOSSY, deep=0.6, runes=0, moss=True):
	"""Put up by somebody, long ago, and grown over since."""
	def rock(at, normal):
		base = mix(rgb(paint[0]), rgb(paint[1]), 0.35 + 0.35 * at.z / tall + 0.2 * normal.z)
		return mix(base, rgb("86a050"), 0.75) if moss and (normal.z > 0.6 or at.z < 0.25 * tall and normal.z > -0.2 and m.dice.random() < 0.35) else base
	c, s = math.cos(math.radians(turn)), math.sin(math.radians(turn))
	mesh = bmesh.new()
	rings = []
	for h, w in ((-0.3, 1.04), (tall * 0.35, 1.0), (tall * 0.72, 0.9), (tall * 0.93, 0.74), (tall, 0.45)):
		ring = []
		for a, b in ((-0.5, -0.32), (-0.3, -0.5), (0.3, -0.5), (0.5, -0.3), (0.5, 0.3), (0.28, 0.5), (-0.32, 0.5), (-0.5, 0.3)):
			u, v = a * wide * w * m.dice.uniform(0.92, 1.06), b * wide * deep * w * m.dice.uniform(0.92, 1.06)
			ring.append(mesh.verts.new((x + u * c - v * s + lean[0] * h, y + u * s + v * c + lean[1] * h, h + 0.1 * tall * 0.3 * m.dice.uniform(-1, 1) * (h > 0))))
		rings.append(ring)
	for a, b in zip(rings, rings[1:]):
		for k in range(8):
			mesh.faces.new((a[k], a[(k + 1) % 8], b[(k + 1) % 8], b[k]))
	mesh.faces.new(rings[-1])
	m.add(mesh, rock, dye="stone")
	put = lambda u, h, d=0.0: Vector((x + c * u + s * (wide * deep * 0.5 + d) + lean[0] * h, y + s * u - c * (wide * deep * 0.5 + d) + lean[1] * h, h))
	for i in range(runes):
		h = tall * (0.3 + 0.16 * i)
		w = wide * 0.14
		m.beam(put(0, h - 0.1, 0.01), put(0, h + 0.12, 0.0), 0.035, RUNE, bevel=0, glow=True)
		m.beam(put(0, h + 0.06 - 0.06 * (i % 2), 0.01), put(w * (1 if i % 2 else -1), h + 0.11 * (i % 3) - 0.05, 0.0), 0.03, RUNE, bevel=0, glow=True)


def ferns(m, x, y, r=0.28, n=7):
	for i in range(n):
		a = TAU * i / n + m.dice.uniform(-0.3, 0.3)
		far = r * m.dice.uniform(0.8, 1.2)
		tip = Vector((x + math.cos(a) * far, y + math.sin(a) * far, far * 0.35))
		mid = Vector((x + math.cos(a) * far * 0.5, y + math.sin(a) * far * 0.5, far * 0.75))
		side = Vector((-math.sin(a), math.cos(a), 0)) * far * 0.2
		mesh = bmesh.new()
		for q in ((Vector((x, y, 0)), mid - side, tip), (Vector((x, y, 0)), tip, mid + side)):
			mesh.faces.new([mesh.verts.new(p) for p in q])
			mesh.faces.new([mesh.verts.new(p) for p in q[::-1]])
		m.add(mesh, LEAF, jitter=0.1)


def column(m, x, y, high, r=0.27, whole=False):
	block(m, (r * 2.9, r * 2.9, 0.22), (x, y, 0.1), PALE, bevel=0.2)
	n = max(1, round(high / 0.55))
	for i in range(n):
		a = 0.2 + (high - 0.2) * i / n
		b = 0.2 + (high - 0.2) * (i + 1) / n - 0.025
		off = m.dice.uniform(-0.025, 0.025)
		broken = i == n - 1 and not whole
		m.lathe([(r, a), (r * 0.99, b - (0.1 if broken else 0)), (r * (0.55 if broken else 0.97), b)], PALE, sides=9, at=(x + off, y - off, 0), turn=(0, 0, 20 * i), rough=0.03 if not broken else 0.1, dye="stone")
	if whole:
		block(m, (r * 2.7, r * 2.7, 0.2), (x, y, high + 0.08), PALE, bevel=0.25)


def timbers(m, y0, half, high, deep=3, step=0.55, lean=0.06):
	"""What holds the roof of a mine: frame after frame, away from y0 by step."""
	for i in range(deep):
		y = y0 + step * i
		for s in (-1, 1):
			m.beam((s * (half + lean), y, -0.15), (s * half, y, high), 0.22, BEAM, dye="wood")
		m.beam((-half - 0.28, y, high + 0.08), (half + 0.28, y, high + 0.08), 0.25, BEAM, dye="wood")
	for s in (-1, 1):
		m.beam((s * half, y0 - 0.02, high - 0.5), (s * (half - 0.4), y0 - 0.02, high), 0.13, BEAM, dye="wood")


def rails(m, y0, y1, gap=0.3):
	for s in (-1, 1):
		m.beam((s * gap, y0, 0.08), (s * gap, y1, 0.08), 0.06, ("5a5668", "9a97a8"))
	n = max(2, round(abs(y1 - y0) / 0.36))
	for i in range(n):
		y = y0 + (y1 - y0) * (i + 0.5) / n
		m.beam((-gap - 0.18, y, 0.03), (gap + 0.18, y, 0.03), (0.13, 0.07), WOOD)


def cart(m, x, y, z=0.0, turn=0.0, tip=0.0, full=ORE):
	c, s = math.cos(math.radians(turn)), math.sin(math.radians(turn))
	at = lambda u, v, h: (x + u * c - v * s, y + u * s + v * c, z + h + u * math.tan(math.radians(-tip)))
	m.box((0.68, 0.9, 0.44), at(0, 0, 0.44), PLANK, turn=(0, tip, turn), bevel=0.08)
	for k in (-1, 1):
		m.box((0.74, 0.08, 0.5), at(0, k * 0.38, 0.45), IRON, turn=(0, tip, turn), bevel=0.1)
		for v in (-0.26, 0.26):
			m.lathe([(0.15, -0.03), (0.15, 0.03)], IRON, sides=9, at=at(k * 0.34, v, 0.16), turn=(0, 90, turn))
	for i in range(9 if full else 0):
		m.ball(0.14, at(m.dice.uniform(-0.2, 0.2), m.dice.uniform(-0.28, 0.28), 0.68 + 0.07 * (i % 2)), (OLD, full, OLD, full, GOLD)[i % 5], fine=1, rough=0.35)


def crystals(m, x, y, z, way, size=1.0, count=3, paint=ORE, face_=-1):
	for i in range(count):
		m.lathe([(0.08 * size, -0.2), (0.11 * size, 0.2 * size), (0.01, 0.55 * size * (1 - 0.25 * (i % 2)))], paint, sides=5, at=(x + 0.13 * size * (i - (count - 1) / 2), y, z), turn=(-face_ * 32, way + 22 * (i - (count - 1) / 2), 0))


def hill(m, balls, triangles, high, floor=-0.8):
	"""Coloured rock with grass on it, as around the mines of villages."""
	def rock(at, normal):
		tone = mix(rgb("7a6a74"), rgb("bc9a86"), 0.5 + 0.35 * math.sin(at.z * 3.6 + 0.9 * math.sin(at.x * 1.1)))
		return mix(tone, rgb("7fa24a"), 0.85 if normal.z > 0.66 else 0.3 * rise(high * 0.6, high, at.z))
	m.clump(balls, rock, triangles, voxel=0.17, rough=0.5, grain=1.0, floor=floor, jitter=0.07)


def wagon(m, x, y):
	"""A covered wagon that waits for its ox, which would stand towards -y."""
	for s in (-1, 1):
		for v in (-0.72, 0.75):
			wheel(m, x + s * 0.72, y + v, 0.44 if v > 0 else 0.38, 0.13, 8, False)
		for j in range(2):
			m.box((0.09, 2.3, 0.19), (x + s * 0.6, y, 0.76 + 0.2 * j), (OAK, TEAM)[j], bevel=0.15, dye=("", "team")[j])
		m.beam((x + s * 0.22, y - 1.15, 0.6), (x + s * 0.26, y - 2.55, 0.3), 0.085, OAK)
	for i in range(8):
		m.box((1.2, 0.27, 0.07), (x, y - 1.0 + 0.285 * i, 0.64), FRESH if i % 2 else PLANK, bevel=0.12)
	for v in (-1.12, 1.12):
		m.box((1.2, 0.09, 0.3), (x, y + v, 0.8), OAK, bevel=0.15)
	m.beam((x - 0.4, y - 2.5, 0.32), (x + 0.4, y - 2.5, 0.32), 0.1, DARK)
	hoop = lambda a, v: (x + math.cos(a) * 0.66, y + v, 0.95 + math.sin(a) * 0.72)
	for i in range(4):
		lo, hi = -0.95 + 0.475 * i, -0.95 + 0.475 * (i + 1)
		cloth(m, lambda u, t: hoop(math.pi * t, lo + (hi - lo) * u), 1, 9, CANVAS, "", 0.03)
	for i in range(5):
		m.tube([(*hoop(math.pi * k / 8, -0.97 + 0.485 * i), 0.035) for k in range(9)], PLANK, sides=5, rings=10)


def doorway(m, w, h, depth=0.24, paint=STONE, pale=PALE):
	"""Blocks around an opening in a wall, which has its face at y = 0. Gives back how high the arch goes."""
	r = w / 2
	for s in (-1, 1):
		n = max(1, round((h - r * 0.9) / 0.34))
		for i in range(n):
			tall = (h - r * 0.9) / n
			block(m, (0.34 if i % 2 else 0.26, depth * 2, tall - 0.02), (s * (r + 0.12), 0, tall * (i + 0.5)), paint, bevel=0.14)
	n = 9
	spring = h - r * 0.9
	for i in range(n):
		a = math.pi * (i + 0.5) / n
		at = (math.cos(a) * (r + 0.14), 0, spring + math.sin(a) * (r + 0.14))
		block(m, (0.32, depth * 2.2 if i == n // 2 else depth * 2, math.pi * (r + 0.14) / n - 0.015), at, pale if i == n // 2 or i % 2 else paint, turn=(0, -math.degrees(a), 0), bevel=0.14)
	return spring + r


def opening(w, h, n=8):
	"""The outline of what such a doorway leaves open."""
	r = w / 2
	spring = h - r * 0.9
	return [(-r, 0), (r, 0)] + [(math.cos(math.pi * i / n) * r, spring + math.sin(math.pi * i / n) * r) for i in range(n + 1)]


def panel(m, w, h, y, paint):
	mesh = bmesh.new()
	mesh.faces.new([mesh.verts.new((a, y, b)) for a, b in opening(w, h)])
	m.add(mesh, paint)


# Camps ------------------------------------------------------------------------------------------------------------------

def camp(m):
	"""For a night: a tent for whoever leads, one for the rest, a pot on the fire and logs to sit on."""
	tent(m, -1.15, 0.75, 1.5, 1.9, 1.5, 10, TEAM, CANVAS, None)
	tent(m, 1.3, 0.85, 1.35, 1.75, 1.3, -12)
	vikingr.fire(m, 0.0, -1.0, pot=True)
	log(m, (-1.5, -0.95, 0.16), (-0.85, -1.85, 0.16), 0.16, PLANK)
	log(m, (1.0, -1.75, 0.15), (1.6, -1.0, 0.15), 0.15, PLANK)
	village.crate(m, 2.15, -0.35, 0, 0.45, 15)
	village.barrel(m, -2.05, -0.5, 0, 0.23, 0.55)
	m.ball((0.24, 0.2, 0.22), (-1.75, -0.95, 0.18), HIDE, fine=1, rough=0.2)
	for i in range(3):
		m.beam((1.95 + 0.06 * i, -1.35 - 0.12 * i, 0), (1.85, -1.15 - 0.08 * i, 1.35), 0.045, FRESH, bevel=0)
		m.lathe([(0.07, 0), (0.0, 0.24)], STEEL, sides=4, at=(1.85, -1.15 - 0.08 * i, 1.35))
	ferns(m, -2.2, 1.9)


def dig_camp(m):
	"""A shaft under a tripod, what came out of it, and tents for those who will be here for weeks."""
	pavilion(m, -1.7, 1.55, 1.05, 1.15, 2.3)
	tent(m, 1.5, 1.75, 1.5, 1.9, 1.4, -10)
	vikingr.fire(m, 0.05, 0.1, 0, 0.9, True)
	x, y = 1.55, -1.55
	m.box((1.75, 1.75, 0.1), (x, y, 0.02), BLACK, bevel=0)
	for s in (-1, 1):
		m.beam((x - 1.08, y + s * 0.9, 0.12), (x + 1.08, y + s * 0.9, 0.12), 0.26, BEAM, dye="wood")
		m.beam((x + s * 0.9, y - 1.08, 0.2), (x + s * 0.9, y + 1.08, 0.2), 0.24, BEAM, dye="wood")
	for i in range(3):
		a = TAU * i / 3 + 0.5
		m.beam((x + math.cos(a) * 1.05, y + math.sin(a) * 1.05, 0.1), (x - math.cos(a) * 0.1, y - math.sin(a) * 0.1, 3.0), 0.14, PLANK)
	m.lathe([(0.17, -0.08), (0.2, 0.0), (0.17, 0.08)], DARK, sides=10, at=(x, y, 2.55), turn=(90, 0, 0))
	rope(m, [(x, y, 2.5), (x, y, 1.15)], 0.03)
	rope(m, [(x, y + 0.1, 2.6), (x - 0.95, y + 1.0, 0.3)], 0.025)
	m.lathe([(0.2, 0.0), (0.28, 0.34), (0.25, 0.34)], PLANK, sides=9, at=(x, y, 0.75))
	m.lathe([(0.27, 0.0), (0.285, 0.06)], IRON, sides=9, at=(x, y, 0.95), close=(False, False))
	m.ball((0.22, 0.22, 0.12), (x, y, 1.07), EARTH, fine=1, rough=0.3)
	for s in (-1, 1):
		m.beam((x - 0.5 + s * 0.17, y + 0.75, -0.1), (x - 0.5 + s * 0.17, y + 0.95, 0.85), 0.06, FRESH)
	for h in (0.25, 0.5, 0.75):
		m.beam((x - 0.7, y + 0.78 + h * 0.2, h), (x - 0.3, y + 0.78 + h * 0.2, h), 0.05, FRESH, bevel=0)
	heap(m, -1.75, -1.8, 0.95, 0.85, triangles=120)
	heap(m, -0.65, -2.35, 0.55, 0.5)
	shovel(m, (-1.7, -1.75, 0.85), (18, -14, 20))
	# What was found so far, on a cloth.
	m.box((1.15, 0.75, 0.05), (-2.35, -0.4, 0.04), ("6a3a3c", "a86058"), bevel=0.2, turn=(0, 0, 10))
	m.lathe([(0.09, 0), (0.15, 0.12), (0.07, 0.26), (0.1, 0.32)], ("a85a34", "e0986a"), sides=8, at=(-2.6, -0.35, 0.06))
	m.ball((0.13, 0.15, 0.13), (-2.25, -0.45, 0.17), ("c8b48c", "f2e6c8"), fine=1)
	m.lathe([(0.1, 0), (0.1, 0.03)], GOLD, sides=8, at=(-2.0, -0.3, 0.07))
	village.crate(m, -2.75, 0.5, 0, 0.5, 14, ("c8b48c", "f2e6c8"))
	m.beam((2.75, 0.15, 0), (2.75, 0.15, 2.2), 0.1, BEAM)
	pennant(m, 2.75, 0.15, 2.0, 0.8, 20)
	pick(m, (0.25, -2.6, 0.0), (0.5, -2.4, 0.95))


def friend_camp(m):
	"""Where an old friend waits: a tent with the outlaw's old colours inside, a fire with a pot, and packs."""
	tent(m, 0.0, 1.25, 1.9, 2.1, 1.75, 0, CANVAS, None, GREEN)
	banner(m, face((0.0, 2.1), (0, -1)), 0.0, 1.3, 0.5, 0.85, 0.02)
	vikingr.fire(m, 0, -1.0, pot=True)
	log(m, (-1.4, -1.7, 0.17), (-1.4, -0.7, 0.17), 0.17, PLANK)
	log(m, (1.35, -1.1, 0.16), (1.35, -0.1, 0.16), 0.16, PLANK)
	m.lathe([(0.24, 0), (0.21, 0.4)], FRESH, sides=8, at=(0.85, -2.05, 0))
	m.ball((0.27, 0.22, 0.28), (1.5, 0.75, 0.24), HIDE, fine=2, rough=0.15)
	m.ball((0.22, 0.2, 0.24), (1.72, 0.35, 0.2), GREEN, fine=2, rough=0.15)
	m.tube([(1.28, 0.75, 0.52, 0.07), (1.72, 0.75, 0.52, 0.07)], RED, sides=7, rings=1)
	village.crate(m, -1.65, 0.6, 0, 0.48, 8)
	m.beam((-1.95, 0.1, 0), (-1.95, 0.1, 1.5), 0.08, BEAM)
	castle.lantern(m, face((-1.95, 0.08), (0, -1)), 0, 0.95, 0.8)
	ferns(m, 1.75, 1.95, 0.3)
	ferns(m, -1.9, 1.7, 0.26)


def camp_wagon(m):
	"""For the friend who brings a wagon: it stands ready, with harness on a trestle and the ox's feed."""
	wagon(m, 0, 0.1)
	for v in (-0.4, 0.5):
		for s in (-1, 1):
			m.beam((1.62 + s * 0.22, v, 0), (1.62, v, 0.95), 0.07, BEAM)
	m.beam((1.62, -0.6, 0.95), (1.62, 0.7, 0.95), 0.1, BEAM)
	m.tube([(1.62 + math.cos(TAU * i / 10) * 0.12, 0.05 + math.sin(TAU * i / 10) * 0.24, 0.83 + 0.3 * math.cos(TAU * i / 10), 0.07) for i in range(11)], ("5c3c34", "94604a"), sides=6, rings=14)
	rope(m, [(1.66, 0.35, 1.0), (1.74, 0.38, 0.5), (1.66, 0.42, 1.0)], 0.03)
	village.sack(m, 1.5, -1.05, 0, 0.3)
	m.lathe([(0.15, 0), (0.19, 0.3), (0.17, 0.3)], PLANK, sides=9, at=(1.95, -0.65, 0))
	m.lathe([(0.17, 0), (0.17, 0.01)], ("3c84a0", "8ad0dc"), sides=9, at=(1.95, -0.65, 0.25))
	m.ball((0.45, 0.34, 0.24), (1.35, -1.75, 0.08), STRAW, fine=2, rough=0.4, grain=4)


def camp_scout(m):
	"""For the friend who knows where a wagon is: a shelter of branches, a board with a map and strings, and a bow."""
	for s in (-1, 1):
		m.beam((s * 0.95, 0, 0), (s * 0.95, 0, 1.55), 0.09, BEAM)
		m.beam((s * 0.95, 1.3, 0), (s * 0.95, -0.05, 1.6), 0.08, BEAM)
	m.beam((-1.1, 0, 1.55), (1.1, 0, 1.55), 0.1, BEAM)
	cloth(m, lambda u, v: (-1.02 + 2.04 * u, 1.3 - 1.32 * v, 1.6 * v + 0.03 - 0.1 * math.sin(math.pi * u) * math.sin(math.pi * v)), 6, 5, HIDE, "", 0.04)
	for k in range(6):
		ferns(m, -0.95 + k * 0.38, 1.25, 0.34, 6)
	bedroll(m, -0.2, 0.5, 90, ("5c3c34", "94604a"))
	for s in (-1, 1):
		m.beam((1.35 + s * 0.3, -0.25, 0), (1.35 + s * 0.3, -0.3, 1.25), 0.06, BEAM)
	m.box((0.82, 0.06, 0.62), (1.35, -0.34, 0.95), PLANK, turn=(10, 0, 0), bevel=0.1)
	m.box((0.68, 0.02, 0.48), (1.35, -0.385, 0.96), village.PAPER, turn=(10, 0, 0), bevel=0)
	for a, b in (((1.12, 1.08), (1.42, 0.84)), ((1.42, 0.84), (1.58, 1.06))):
		m.beam((a[0], -0.42, a[1]), (b[0], -0.42, b[1]), 0.016, RED, bevel=0)
	for a, h in ((1.12, 1.08), (1.42, 0.84), (1.58, 1.06)):
		m.ball(0.028, (a, -0.42, h), RED, fine=1)
	m.tube([(-1.28, -0.2, 0.02, 0.015), (-1.42, -0.15, 0.35, 0.03), (-1.36, -0.1, 0.72, 0.034), (-1.42, -0.06, 1.1, 0.03), (-1.26, -0.01, 1.42, 0.014)], ("7c4a2c", "c8884c"), sides=5, rings=10)
	rope(m, [(-1.28, -0.2, 0.03), (-1.26, -0.01, 1.41)], 0.007)
	m.lathe([(0.08, 0), (0.1, 0.5), (0.085, 0.5)], ("5c3c34", "94604a"), sides=8, at=(-1.35, 0.25, 0), turn=(0, 0, 0))
	for k in range(5):
		a = TAU * k / 5
		m.beam((-1.35 + math.cos(a) * 0.03, 0.25 + math.sin(a) * 0.03, 0.3), (-1.35 + math.cos(a) * 0.06, 0.25 + math.sin(a) * 0.06, 0.72), 0.018, FRESH, bevel=0)
		m.box((0.05, 0.012, 0.1), (-1.35 + math.cos(a) * 0.06, 0.25 + math.sin(a) * 0.06, 0.7), CANVAS, turn=(0, 0, 70 * k), bevel=0)
	m.beam((0.75, -1.1, 0), (0.7, -1.1, 1.1), 0.06, BEAM)
	m.beam((0.5, -1.1, 1.05), (1.0, -1.1, 1.05), 0.05, BEAM)
	for x in (0.58, 0.9):
		rope(m, [(x, -1.1, 1.05), (x, -1.1, 0.86)], 0.012)
		m.ball((0.07, 0.06, 0.15), (x, -1.1, 0.72), ("8a6a50", "c8a888"), fine=1)
		for s in (-1, 1):
			m.ball((0.018, 0.018, 0.07), (x + s * 0.03, -1.1, 0.55), ("8a6a50", "c8a888"), fine=1)


def camp_muster(m):
	"""For the friend who gathers men: two tents, a rack of spears and shields, and a banner in the old colours."""
	tent(m, -1.6, 0.75, 1.6, 1.9, 1.5, 6, CANVAS, None, GREEN)
	tent(m, 1.55, 0.95, 1.6, 1.9, 1.5, -8, ("b89a6c", "e0c492"), None, RED)
	m.beam((0, 1.75, 0), (0, 1.75, 2.9), 0.11, BEAM)
	m.ball(0.09, (0, 1.75, 2.95), GOLD, fine=1)
	banner(m, face((0, 1.7), (0, -1)), 0, 2.7, 0.72, 1.35, 0.1)
	for x in (-1.25, 1.05):
		m.beam((x, -1.9, 0), (x, -1.9, 1.3), 0.1, BEAM)
	m.beam((-1.4, -1.9, 1.15), (1.2, -1.9, 1.15), 0.09, BEAM)
	for k in range(5):
		x = -0.95 + k * 0.42
		m.beam((x, -2.05, 0), (x + 0.05, -1.84, 1.95), 0.05, FRESH, bevel=0)
		m.lathe([(0.07, 0), (0.09, 0.06), (0.0, 0.3)], STEEL, sides=4, at=(x + 0.05, -1.84, 1.94))
	from storybook_engines import shield
	for k in range(3):
		shield(m, (-0.72 + k * 0.62, -2.05, 0.42), (0, -1, 0), 0.3)
	bedroll(m, 2.1, -1.0, 70, RED)
	bedroll(m, -2.25, -1.0, -65, GREEN)
	log(m, (-0.5, -0.55, 0.15), (0.5, -0.45, 0.15), 0.15, PLANK)
	village.barrel(m, 2.75, -0.1)
	village.crate(m, 2.7, 0.55, 0, 0.5, 8)
	m.ball((0.26, 0.22, 0.26), (-2.75, 0.2, 0.22), HIDE, fine=2, rough=0.15)


# Doors in the feet of walls ---------------------------------------------------------------------------------------------

def wall_door(m):
	"""Of oak, low and barred, under an arch with a lantern."""
	w, h = 1.1, 2.1
	doorway(m, w, h, 0.27)
	panel(m, w, h, -0.04, HOLLOW)
	n = 5
	for i in range(n):
		x = -w / 2 + w * (i + 0.5) / n
		top = max(b for a, b in opening(w, h, 40) if abs(a - x) < 0.12 and b > 1) - 0.05
		m.beam((x, -0.11, 0.1), (x, -0.11, top), (w / n - 0.015, 0.1), PLANK, bevel=0.12)
	for z in (0.45, 1.5):
		m.beam((-w / 2 + 0.03, -0.18, z), (w / 2 - 0.12, -0.18, z), (0.06, 0.1), IRON, bevel=0.15)
		for x in (-0.36, 0.0, 0.3):
			m.ball(0.035, (x, -0.22, z), ("6a6474", "a8a4b4"), fine=1)
	m.beam((-0.62, -0.22, 1.02), (0.62, -0.22, 1.02), 0.13, OAK)
	for s in (-1, 1):
		m.box((0.1, 0.2, 0.26), (s * 0.44, -0.19, 1.0), IRON, bevel=0.2)
	block(m, (1.7, 0.62, 0.14), (0, -0.28, 0.05), PALE, bevel=0.15)
	m.beam((0, -0.2, h + 0.55), (0, -0.48, h + 0.6), 0.06, IRON)
	m.lathe([(0.17, 0.0), (0.05, 0.14), (0.02, 0.2)], IRON, sides=6, at=(0, -0.45, h + 0.36))
	m.lathe([(0.1, 0.0), (0.13, 0.12), (0.1, 0.24)], FLAME, sides=6, at=(0, -0.45, h + 0.12), glow=True)
	m.lathe([(0.06, -0.06), (0.13, 0.0), (0.1, 0.03)], IRON, sides=6, at=(0, -0.45, h + 0.11))


def sealed_door(m):
	"""Walled up with whatever was at hand. Somebody should have been more careful."""
	w, h = 1.25, 2.15
	doorway(m, w, h, 0.2, OLD)
	panel(m, w, h, 0.0, HOLLOW)
	hole = lambda u, z: not (abs(u) < 0.56 and z < 2.05 and not (u > 0.2 and 1.2 < z < 1.65))
	stones(m, face((0, 0.0), (0, -1)), (-0.6, 0.6), (0.0, 2.3), STONE, tall=0.3, long=0.44, deep=0.13, gap=0.03, skip=hole, moss=0.5)
	block(m, (0.3, 0.26, 0.2), (0.35, -0.38, 0.09), STONE, turn=(0, 8, 30))
	block(m, (0.2, 0.2, 0.16), (0.05, -0.33, 0.07), STONE, turn=(6, 0, 10))
	for x in (-0.16, 0.16):
		block(m, (0.13, 0.26, 0.7), (x, -0.04, h + 1.05), OLD, bevel=0.15)
	m.box((0.2, 0.08, 0.6), (0, -0.01, h + 1.05), HOLLOW, bevel=0)
	m.beam((0, -0.08, h + 0.75), (0, -0.08, h + 1.35), 0.04, IRON, bevel=0)
	ivy(m, face((0, -0.14), (0, -1)), -0.5, 0.0, 2.9, 0.3)
	ferns(m, -0.5, -0.25, 0.22)


def wall_grate(m):
	"""Where the water of a town goes out. Things live in it."""
	w, h = 0.92, 1.0
	doorway(m, w, h, 0.26, OLD)
	panel(m, w, h, -0.02, BLACK)
	for k in range(5):
		x = -0.34 + k * 0.17
		if k == 3:
			m.tube([(x, -0.14, 0, 0.03), (x + 0.02, -0.16, 0.4, 0.03), (x + 0.13, -0.26, 0.55, 0.028)], IRON, sides=5, rings=5)
			continue
		m.beam((x, -0.14, 0), (x, -0.14, 0.86 if k in (1, 2) else 0.74), 0.055, IRON, bevel=0)
	for z in (0.28, 0.66):
		m.beam((-w / 2, -0.14, z), (w / 2, -0.14, z), 0.055, IRON, bevel=0)
	mesh = bmesh.new()
	line = [(-0.36, 0.0), (0.36, 0.0), (0.4, -0.5), (0.34, -1.0), (0.1, -1.2), (-0.2, -1.15), (-0.42, -0.8), (-0.33, -0.4)]
	mesh.faces.new([mesh.verts.new((x, y, 0.03)) for x, y in line[::-1]])
	m.add(mesh, ("3c5a4c", "4c7460"))
	for i in range(9):
		a = -0.15 - 0.13 * i
		for s in (-1, 1):
			if (i + (s > 0)) % 2:
				m.ball((0.11, 0.1, 0.08), (s * (0.44 + 0.05 * (i % 3)), a, 0.03), OLD, fine=1, rough=0.25, dye="stone")
	ferns(m, 0.6, -0.35, 0.22)
	m.ball((0.1, 0.09, 0.06), (-0.1, -0.16, 0.05), LEAF, fine=1, rough=0.3)


def cellar_hatch(m):
	"""Two leaves of oak at the foot of a wall, chained."""
	for s in (-1, 1):
		block(m, (0.2, 1.12, 0.3), (s * 0.76, -0.55, 0.13), PALE, turn=(-8, 0, 0), bevel=0.15)
		for i in range(3):
			x = s * (0.13 + 0.22 * i)
			m.beam((x, -1.04, 0.2), (x, -0.06, 0.5), (0.205, 0.09), PLANK, bevel=0.14)
		for v in (0.22, 0.78):
			y, z = -1.04 + 0.98 * v, 0.2 + 0.3 * v + 0.06
			m.beam((s * 0.08, y, z), (s * 0.64, y, z), (0.1, 0.05), IRON, bevel=0.15)
	block(m, (1.72, 0.2, 0.2), (0, -1.1, 0.07), PALE, bevel=0.15)
	block(m, (1.72, 0.18, 0.28), (0, -0.05, 0.46), PALE, bevel=0.15)
	for s in (-1, 1):
		m.tube([(s * 0.13 + math.cos(TAU * i / 8) * 0.07, -0.55, 0.43 + math.sin(TAU * i / 8) * 0.07, 0.018) for i in range(9)], IRON, sides=5, rings=9)
	rope(m, [(-0.13, -0.56, 0.42), (0, -0.6, 0.4), (0.13, -0.56, 0.42)], 0.025)
	m.box((0.13, 0.07, 0.15), (0, -0.66, 0.36), GOLD, bevel=0.2)
	ferns(m, 0.85, -1.0, 0.18, 5)


# Roads, and what is under way -------------------------------------------------------------------------------------------

def bridge(m):
	"""One piece. The planks are at the height of the origin and the posts go down into the water."""
	for i in range(7):
		x = -1 + 2 * (i + 0.5) / 7
		m.box((2 / 7 - 0.025, 2.0 + m.dice.uniform(-0.03, 0.03), 0.13), (x, 0, -0.065 - 0.008 * (i % 2)), (PLANK, OAK, FRESH)[(i * 5) % 3], bevel=0.12, turn=(0, 0, m.dice.uniform(-0.6, 0.6)), dye="wood")
	for s in (-1, 1):
		m.beam((-1, s * 0.72, -0.27), (1, s * 0.72, -0.27), (0.24, 0.24), BEAM, dye="wood")
		m.tube([(0, s * 0.78, -3.2, 0.19), (0, s * 0.72, -0.36, 0.16)], BEAM, sides=8, rings=3, rough=0.04, dye="wood")
		m.beam((0, s * 0.72, -1.2), (-0.7, s * 0.72, -0.36), 0.13, BEAM)
		m.beam((0, s * 0.72, -1.2), (0.7, s * 0.72, -0.36), 0.13, BEAM)
		m.lathe([(0.19, -0.05), (0.22, 0.0), (0.19, 0.05)], ROPE, sides=8, at=(0, s * 0.72, -0.62))
	m.beam((0, -0.75, -1.9), (0, 0.75, -0.8), 0.12, BEAM)


def road(m):
	"""Only seen while it is being built, and on its button."""
	m.box((1.98, 1.98, 0.08), (0, 0, 0.03), ("6a5848", "8c7660"), bevel=0.1)
	d = m.dice
	for j in range(4):
		x = -0.97
		y = -0.72 + 0.48 * j
		while x < 0.9:
			wide = min(d.uniform(0.36, 0.62), 0.97 - x)
			wide = 0.97 - x if 0.97 - x - wide < 0.25 else wide
			colour = mix(rgb("93887c"), rgb("d3c6ae"), d.random())
			m.box((wide - 0.035, 0.445, 0.14), (x + wide / 2, y + d.uniform(-0.01, 0.01), 0.07 + d.uniform(-0.01, 0.012)), lambda a, n, c=colour: c, bevel=0.22, turn=(0, 0, d.uniform(-2, 2)), wobble=0.03, dye="stone")
			x += wide
	for i in range(6):
		m.ball(0.06, (d.uniform(-0.9, 0.9), -0.48 + 0.48 * (i % 3), 0.12), LEAF, fine=1, rough=0.4)


def earthwork(m):
	"""A heap of earth, with what it takes to move it."""
	heap(m, -0.35, 0.2, 1.3, 0.95, triangles=190)
	heap(m, 1.0, -0.8, 0.7, 0.5)
	for x, y in ((-1.75, -1.75), (1.75, -1.75), (-1.75, 1.75), (1.75, 1.75)):
		m.beam((x, y, -0.1), (x, y, 0.8), 0.11, FRESH)
		m.beam((x, y, 0.62), (x, y, 0.72), 0.14, RED)
	for a, b in (((-1.75, -1.75), (1.75, -1.75)), ((1.75, -1.75), (1.75, 1.75)), ((1.75, 1.75), (-1.75, 1.75)), ((-1.75, 1.75), (-1.75, -1.75))):
		rope(m, [(*a, 0.66), ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, 0.55), (*b, 0.66)], 0.016)
	shovel(m, (-0.3, 0.0, 1.0), (22, 14, 10))
	m.beam((-1.45, -1.3, 0.05), (-0.45, -0.1, 0.9), (0.34, 0.07), PLANK)
	pick(m, (0.95, 0.9, 0.0), (1.2, 1.05, 1.0))
	village.barrel(m, 1.35, 0.25, 0, 0.24, 0.55)


def old_mine(m):
	"""Somebody else's, with a better vein than most."""
	hill(m, [(-0.5, 0.85, 0.0, (1.55, 1.05, 2.9)), (1.25, 0.9, 0.0, (1.05, 0.85, 2.1)), (-1.95, 0.1, 0.0, (0.6, 0.85, 1.35)), (2.15, 0.3, 0.0, (0.45, 0.6, 0.9))], 620, 2.9)
	m.box((1.2, 1.0, 1.75), (-0.4, -0.25, 0.78), BLACK, bevel=0)
	keep = len(m.points)
	timbers(m, -0.85, 0.64, 1.6, 2, 0.5)
	rails(m, -1.95, -0.4)
	for p in m.points[keep:]:
		p.x -= 0.4
	cart(m, 1.25, -1.15, 0, 22)
	for x, y, z, way in ((-1.5, -0.35, 0.95, -18), (0.75, -0.25, 1.0, 14), (-1.05, -0.15, 2.0, -8), (1.9, -0.3, 0.55, 20)):
		crystals(m, x, y, z, way, 1.05)
	castle.lantern(m, face((0.28, -0.98), (0, -1)), 0, 0.95, 0.8)
	m.beam((2.45, -1.35, 0), (2.45, -1.35, 2.4), 0.1, BEAM)
	banner(m, face((2.45, -1.4), (0, -1)), 0, 2.25, 0.6, 1.1, 0.06)
	village.crate(m, -1.85, -1.3, 0, 0.5, 16, ORE)
	pick(m, (-1.25, -1.5, 0), (-1.35, -1.05, 0.9))


def siege_works(m, kind):
	"""A yard for what breaks walls: a great shed, timber for a year, a crane, and something half finished that everybody is proud of."""
	x0, x1, y0, y1 = -2.9, 2.9 if kind < 3 else 0.9, 0.55, 2.8
	eaves, ridge = (2.3, 3.7) if kind == 1 else (2.6, 4.2)
	posts = 4 if kind < 3 else 3
	for i in range(posts):
		x = x0 + 0.15 + (x1 - x0 - 0.3) * i / (posts - 1)
		for y in (y0 + 0.1, y1 - 0.15):
			block(m, (0.4, 0.4, 0.3), (x, y, 0.1), FOOT)
			m.beam((x, y, 0.2), (x, y, eaves), 0.22, BEAM, dye="wood")
		for s in (-1, 1):
			if x0 < x + s * 0.6 < x1:
				m.beam((x, y0 + 0.1, eaves - 0.6), (x + s * 0.55, y0 + 0.1, eaves - 0.05), 0.13, BEAM)
		m.beam((x, y0 + 0.1, eaves), (x, y1 - 0.1, eaves), 0.17, BEAM)
	m.beam((x0, y0 + 0.1, eaves), (x1, y0 + 0.1, eaves), 0.2, BEAM, dye="wood")
	stones(m, face(((x0 + x1) / 2, y1 - 0.15), (0, -1)), (-(x1 - x0) / 2, (x1 - x0) / 2), (0, 1.0), STONE)
	for i in range(round((x1 - x0) / 0.3)):
		x = x0 + 0.15 + 0.3 * i
		m.beam((x, y1 - 0.1, 0.0), (x, y1 - 0.1, eaves + 0.1), (0.28, 0.12), PLANK, bevel=0.1, dye="wood")
	castle.gable(m, x0, x1, (y1 - y0) / 2, eaves, ridge, (village.ROSE, castle.TILES, castle.TILES)[kind - 1], 0.22, middle=(y0 + y1) / 2)
	for x, way in ((x0, -1), (x1, 1)):
		put = face((x, (y0 + y1) / 2), (way, 0))
		for i in range(7):
			u = -0.96 + 0.32 * i
			top = eaves + (ridge - eaves) * (1 - abs(u) / 1.13)
			m.beam(put(u, eaves, 0), put(u, top - 0.06, 0), village.flat(put, 0.3, 0.1), PLANK, bevel=0.1)
	# Under the roof: a bench with tools, and wheels against the wall.
	m.box((1.9, 0.6, 0.11), (-1.75, 1.85, 0.85), PLANK, bevel=0.1)
	for x in (-2.5, -1.0):
		m.box((0.12, 0.5, 0.82), (x, 1.85, 0.42), BEAM, bevel=0.1)
	m.box((0.5, 0.06, 0.16), (-1.6, 1.75, 0.96), STEEL, turn=(80, 0, 20), bevel=0.1)
	m.beam((-2.3, 1.65, 0.95), (-1.95, 1.95, 0.95), 0.05, FRESH)
	m.box((0.12, 0.26, 0.13), (-1.95, 1.95, 0.97), IRON, turn=(0, 0, 40))
	wheel(m, 0.2, 2.15, 0.6, 0.15, 8, False)
	# Timber: whole, and sawn.
	for j, count in enumerate((4, 3, 2)):
		for i in range(count):
			y = -2.75 + 0.4 * i + 0.2 * j
			log(m, (-2.95, y, 0.2 + 0.34 * j), (-1.05, y, 0.2 + 0.34 * j), 0.19, ("6a4a40", "a47c58"))
			for x, way in ((-2.95, -1), (-1.05, 1)):
				m.lathe([(0.17, 0), (0.1, 0.012), (0.01, 0.014)], ("e0b47a", "f6d8a0"), sides=8, at=(x, y, 0.2 + 0.34 * j), turn=(0, 90 * way, 0))
	for j in range(5):
		for i in range(3):
			m.box((1.6, 0.25, 0.07), (-1.95 + 0.04 * (j % 2), -0.85 + 0.27 * i, 0.08 + 0.085 * j), FRESH if (i + j) % 2 else PLANK, bevel=0.1)
	# In the yard, the frame of a tower on its wheels.
	x, y = 1.35, -1.35
	high = (1.9, 2.5, 3.4)[kind - 1]
	for sx in (-1, 1):
		for sy in (-1, 1):
			m.beam((x + sx * 0.72, y + sy * 0.8, 0.45), (x + sx * 0.58, y + sy * 0.64, high), 0.17, OAK, dye="wood")
		m.beam((x + sx * 0.72, y - 1.1, 0.5), (x + sx * 0.72, y + 1.1, 0.5), 0.2, OAK, dye="wood")
		for v in (-0.75, 0.75):
			wheel(m, x + sx * 0.92, y + v, 0.42, 0.15, 6, False)
		m.beam((x + sx * 0.7, y - 0.76, 0.65), (x + sx * 0.62, y + 0.7, min(high, 1.9) - 0.1), 0.11, OAK)
	for h in [0.55] + [1.1 + 0.7 * i for i in range(kind + 1) if 1.1 + 0.7 * i < high]:
		t = 1 - 0.19 * (h - 0.45) / (high - 0.45)
		for s in (-1, 1):
			m.beam((x - 0.8 * t, y + s * 0.8 * t, h), (x + 0.8 * t, y + s * 0.8 * t, h), 0.13, OAK)
	for i in range(4):
		m.box((1.3, 0.3, 0.08), (x, y - 0.52 + 0.34 * i, 1.16), FRESH, bevel=0.12)
	for i in range((0, 2, 4)[kind - 1]):
		m.beam((x - 0.5 + 0.34 * i, y - 0.8, 0.6), (x - 0.5 + 0.34 * i, y - 0.72, 1.65), (0.31, 0.08), PLANK, bevel=0.1)
	# The crane: three poles, or a wheel that somebody walks in.
	if kind < 3:
		top = Vector((x - 0.1, y + 0.1, high + 1.25))
		for a in (0.4, 2.3, 4.6):
			m.beam((x + math.cos(a) * 1.45 - 0.1, y + math.sin(a) * 1.25 + 0.1, 0), top, 0.14, BEAM)
		m.lathe([(0.17, -0.08), (0.2, 0.0), (0.17, 0.08)], IRON, sides=10, at=top - Vector((0, 0, 0.3)), turn=(90, 0, 0))
		hang = top - Vector((0, 0, 0.35))
	else:
		cx, cy, r = 2.05, 1.75, 1.15
		for s in (-1, 1):
			for v in (-0.85, 0.85):
				m.beam((cx + s * 0.62, cy + v, 0), (cx + s * 0.5, cy, r + 0.5), 0.17, BEAM)
			for k in range(14):
				a, b = TAU * k / 14, TAU * (k + 1) / 14
				p = lambda t, f=r: (cx + s * 0.34, cy + math.cos(t) * f, r + 0.25 + math.sin(t) * f)
				m.beam(p(a), p(b), (0.12, 0.15), OAK)
				if k % 2 == 0:
					m.beam(p(a, 0.1), p(a), 0.09, FRESH)
		for k in range(14):
			a = TAU * k / 14
			m.beam((cx - 0.34, cy + math.cos(a) * r * 0.97, r + 0.25 + math.sin(a) * r * 0.97), (cx + 0.34, cy + math.cos(a) * r * 0.97, r + 0.25 + math.sin(a) * r * 0.97), 0.1, PLANK)
		m.lathe([(0.16, -0.75), (0.16, 0.75)], IRON, sides=8, at=(cx, cy, r + 0.25), turn=(0, 90, 0))
		m.beam((cx - 0.3, cy + 0.6, 0.0), (cx - 0.35, cy + 0.2, 4.2), 0.22, BEAM)
		tip = Vector((x, y, high + 1.7))
		m.beam((cx - 0.35, cy + 0.5, 3.6), tip, 0.2, BEAM)
		m.beam((cx - 0.34, cy + 0.3, 3.0), (cx - 0.5, cy - 1.1, 4.25), 0.12, BEAM)
		hang = tip
	rope(m, [hang, (x, y, high + 0.35)], 0.03)
	log(m, (x - 0.9, y - 0.1, high + 0.18), (x + 0.9, y + 0.1, high + 0.24), 0.12, FRESH)
	for s in (-1, 1):
		rope(m, [(x, y, high + 0.5), (x + s * 0.4, y, high + 0.3)], 0.022)
	# Stones to throw, and a mark of whose they are.
	for i in range(3 + 3 * (kind > 1)):
		m.ball(0.2, (0.05 + 0.36 * (i % 3) - 0.1, -2.75 + 0.18 * (i // 3) + 0.1, 0.18 + 0.3 * (i // 3)), OLD, fine=2, rough=0.12, dye="stone")
	village.barrel(m, -0.45, -2.3)
	village.barrel(m, -0.35, -1.65, 0, 0.24, 0.6)
	for s in (-1, 1) if kind > 1 else (-1,):
		px = s * 2.95
		if s > 0 and kind == 3:
			px = 2.95
		m.beam((px, -0.15 if s < 0 else -3.0, 0), (px, -0.15 if s < 0 else -3.0, 2.9), 0.1, BEAM)
		banner(m, face((px, -0.2 if s < 0 else -3.03), (0, -1)), 0, 2.75, 0.6, 1.3, 0.06)


# Old places -------------------------------------------------------------------------------------------------------------

def barrow(m):
	"""A hill that somebody made, for somebody they wanted to stay in it."""
	grass = lambda at, normal: mix(mix(rgb(TURF[0]), rgb(TURF[1]), 0.25 + 0.45 * normal.z + 0.08 * math.sin(at.x * 2)), rgb("7a5a44"), 0.75 if normal.z < 0.3 else 0.0)
	m.clump([(0, 0.35, -0.4, (3.35, 3.0, 2.6)), (0.5, 0.8, 0.0, (2.0, 1.9, 2.45)), (0, -1.5, -0.3, (1.7, 1.2, 1.75))], grass, 620, voxel=0.22, rough=0.25, grain=0.9, floor=-0.4, jitter=0.07)
	for s in (-1, 1):
		for i in range(3):
			stone(m, s * (0.92 + 0.02 * i), -2.9 + 0.5 * i, 1.75 + 0.1 * (i % 2), 0.55, 90, (-s * 0.04, 0), OLD, 0.8, 0)
		stone(m, s * 1.7, -3.05, 1.35 - 0.25 * (s > 0), 0.62, 12 * s, (s * 0.06, -0.03), MOSSY, 0.6, 3)
	m.box((1.35, 1.4, 1.75), (0, -2.0, 0.85), BLACK, bevel=0)
	slab = lambda at, normal: mix(mix(rgb(OLD[0]), rgb(OLD[1]), 0.5), rgb("86a050"), 0.8 if normal.z > 0.7 else 0.0)
	m.box((2.75, 0.95, 0.46), (0, -2.85, 2.0), slab, turn=(3, 1.5, 0), bevel=0.2, wobble=0.05, dye="stone")
	m.box((2.3, 0.85, 0.34), (0.05, -2.3, 2.3), slab, turn=(-2, -2, 2), bevel=0.2, wobble=0.05, dye="stone")
	for i in range(5):
		x = -0.8 + 0.4 * i
		m.beam((x, -3.34, 1.9), (x, -3.34, 2.12), 0.04, RUNE, bevel=0, glow=True)
		m.beam((x, -3.34, 2.02), (x + 0.12, -3.34, 2.1 - 0.16 * (i % 2)), 0.035, RUNE, bevel=0, glow=True)
	# The door has been moved, from inside.
	m.box((1.05, 0.2, 1.5), (0.2, -2.72, 0.7), ("4f515a", "84868a"), turn=(-9, 5, 8), bevel=0.12, wobble=0.04, dye="stone")
	for i in range(11):
		a = TAU * (i + 1) / 12 - math.pi / 2
		stone(m, math.cos(a) * 3.35, 0.15 + math.sin(a) * 3.2, 0.6 + 0.35 * ((i * 5) % 3), 0.55, math.degrees(a) + 90, (math.cos(a) * 0.08, math.sin(a) * 0.08), MOSSY, 0.65)
	m.ball((0.14, 0.15, 0.13), (-0.75, -3.35, 0.1), ("c8b48c", "f2e6c8"), fine=1)
	m.beam((-1.05, -3.45, 0.04), (-0.8, -3.6, 0.04), 0.05, ("c8b48c", "f2e6c8"))
	for x, y in ((-2.3, -2.9), (2.45, -2.7), (1.1, -3.5)):
		ferns(m, x, y)


def ruins(m):
	"""What is left of a hall that sank into the ground. The stairs still go down."""
	m.box((6.3, 6.3, 0.3), (0, 0, -0.1), ("5f6a50", "7c8a60"), bevel=0.05)
	castle.slabs(m, -3.1, 3.1, -3.1, 3.1, 0.09, 0.78, OLD)
	hole = (-0.7, 1.3, -2.15, 1.25)
	m.box((hole[1] - hole[0], hole[3] - hole[2], 0.12), ((hole[0] + hole[1]) / 2, (hole[2] + hole[3]) / 2, 0.06), BLACK, bevel=0)
	for i in range(5):
		shade = 0.15 + 0.17 * i
		m.box((1.95, 0.42, 0.1), (0.3, -0.25 - 0.42 * i, 0.09 + 0.02 * i), tuple("%02x%02x%02x" % tuple(round(255 * k) for k in mix(rgb(BLACK), rgb(c), shade)) for c in OLD), bevel=0.1)
	for s in (-1, 1):
		for i in range(5):
			block(m, (0.36, 0.66, 0.62 - 0.07 * ((i * 3) % 4)), (0.3 + s * 1.18, -1.85 + 0.68 * i, 0.3), STONE if (i + s) % 3 else MOSSY)
	for i in range(4):
		block(m, (0.66, 0.38, 0.8 - 0.12 * (i % 3)), (-0.7 + 0.67 * i, 1.35, 0.38), STONE)
	# An arch over the way down.
	kept = len(m.points)
	doorway(m, 1.5, 2.35, 0.26, STONE)
	for p in m.points[kept:]:
		p.x += 0.3
		p.y -= 2.3
	# Corners that still stand.
	for x, y, high, long in ((-2.85, 2.85, 2.9, 2.0), (2.85, 2.85, 1.9, 1.4), (-2.85, -2.85, 1.2, 1.3)):
		for out, along in (((0, -math.copysign(1, y)), 0), ((-math.copysign(1, x), 0), 1)):
			for way in (1, -1):
				o = (out[0] * way, out[1] * way)
				mid = (x - math.copysign(long / 2 - 0.2, x), y + o[1] * 0.2) if along == 0 else (x + o[0] * 0.2, y - math.copysign(long / 2 - 0.2, y))
				put = face(mid, o)
				stones(m, put, (-long / 2, long / 2), (0, high), STONE, tall=0.38, long=0.6, deep=0.05, moss=0.35,
					skip=lambda u, h, mid=mid, o=o: h > high * (1.02 - 0.55 * ((Vector((mid[0] - o[1] * u, mid[1] + o[0] * u)) - Vector((x, y))).length / long) ** 1.2))
				mesh = bmesh.new()
				line = [(-long / 2 + long * k / 5) for k in range(6)]
				tops = [max(0.1, high * (1.0 - 0.55 * ((Vector((mid[0] - o[1] * u, mid[1] + o[0] * u)) - Vector((x, y))).length / long) ** 1.2) - 0.16) for u in line]
				for a, b, c, e in zip(line, line[1:], tops, tops[1:]):
					mesh.faces.new([mesh.verts.new(put(u, h, 0.0)) for u, h in ((a, 0), (b, 0), (b, e), (a, c))])
				m.add(mesh, castle.MORTAR, dye="stone")
	castle.window(m, face((-2.0, 2.66), (0, -1)), 0.15, 0.9, 0.5, 1.15, False)
	column(m, 2.35, -1.0, 2.6, whole=True)
	column(m, 2.35, -2.65, 1.0)
	column(m, -1.85, -0.6, 1.6)
	m.lathe([(0.26, 0), (0.27, 1.0), (0.25, 1.9)], PALE, sides=9, at=(-2.75, -0.9, 0.35), turn=(90, 0, 28), rough=0.03, dye="stone")
	m.lathe([(0.27, 0), (0.25, 0.35)], PALE, sides=9, at=(-2.0, -2.3, 0.3), turn=(80, 0, 60), dye="stone")
	ivy(m, face((-2.62, 2.0), (1, 0)), 0.0, 0.0, 1.9, 0.4)
	ivy(m, face((2.35, -1.28), (0, -1)), 0.0, 0.0, 1.6, 0.2)
	for x, y in ((-1.4, 1.9), (1.9, 1.9), (-2.4, -1.9), (1.75, -2.8), (-0.9, -2.9)):
		ferns(m, x, y, 0.3)
	block(m, (0.5, 0.36, 0.3), (1.9, 0.6, 0.2), STONE, turn=(10, 20, 35))
	block(m, (0.4, 0.36, 0.3), (-1.3, 2.2, 0.2), STONE, turn=(20, 5, 70))


def standing_stones(m):
	"""Nine of them around an altar. On some nights they hum."""
	for i, tall in enumerate((2.8, 2.3, 3.1, 1.2, 2.6, 2.9, 2.2, 3.0, 0.8)):
		a = TAU * i / 9 - math.pi / 2
		stone(m, math.cos(a) * 3.25, math.sin(a) * 3.25, tall, 0.95, math.degrees(a) - 90, (math.cos(a) * ((i % 3) * 0.05 - 0.04), math.sin(a) * ((i % 3) * 0.05 - 0.04)), MOSSY if i % 3 else OLD, 0.62, 4 if tall > 2.5 else 0)
		if i % 2:
			ferns(m, math.cos(a) * 2.75, math.sin(a) * 2.75, 0.28)
	# One pair still carries its lintel.
	a, b = (TAU * i / 9 - math.pi / 2 for i in (4, 5))
	middle = Vector(((math.cos(a) + math.cos(b)) * 1.62, (math.sin(a) + math.sin(b)) * 1.62, 2.86))
	slab = lambda at, normal: mix(mix(rgb(MOSSY[0]), rgb(MOSSY[1]), 0.5), rgb("86a050"), 0.85 if normal.z > 0.7 else 0.0)
	m.box((3.0, 0.68, 0.42), middle, slab, turn=(0, 3, math.degrees((a + b) / 2) + 90), bevel=0.2, wobble=0.04, dye="stone")
	for s in (-1, 1):
		block(m, (0.5, 0.95, 0.42), (s * 0.7 * 0.9, s * 0.33, 0.18), OLD, turn=(0, 0, 25), bevel=0.15)
	m.box((2.35, 1.2, 0.3), (0, 0, 0.53), slab, turn=(0, 1, 25), bevel=0.15, wobble=0.04, dye="stone")
	for i in range(5):
		c = math.radians(25)
		u = -0.8 + 0.4 * i
		p = Vector((u * math.cos(c) + 0.61 * math.sin(c), u * math.sin(c) - 0.61 * math.cos(c), 0.53))
		m.beam(p - Vector((0, 0, 0.09)), p + Vector((0, 0, 0.09)), 0.035, RUNE, bevel=0, glow=True)
	for i, (u, v) in enumerate(((-0.8, 0.1), (-0.65, -0.2), (0.75, 0.2))):
		m.lathe([(0.05, 0), (0.045, 0.1 + 0.05 * i)], ("d8cbb0", "fff4dc"), sides=6, at=(u, v + u * 0.4, 0.7))
		m.ball((0.025, 0.025, 0.05), (u, v + u * 0.4, 0.84 + 0.05 * i), FLAME, fine=1, glow=True)


def dig_pit(m):
	"""Next to a site that somebody has dug at, in front of it."""
	heap(m, 2.4, -4.1, 0.9, 0.75, triangles=120)
	heap(m, 1.45, -4.6, 0.5, 0.4)
	heap(m, -1.95, -4.15, 0.7, 0.55)
	for s in (-1, 1):
		m.beam((s * 0.78, -3.4, -0.1), (s * 0.72, -3.4, 1.9), 0.16, FRESH, dye="wood")
		m.beam((s * 0.72, -3.4, 1.45), (s * 0.34, -3.4, 1.88), 0.1, FRESH)
		m.beam((s * 0.3, -4.85, 0.06), (s * 0.3, -3.1, 0.06), (0.26, 0.07), PLANK)
	m.beam((-0.98, -3.4, 1.97), (0.98, -3.4, 1.97), 0.19, FRESH, dye="wood")
	castle.lantern(m, face((0.78, -3.47), (0, -1)), 0, 1.05, 0.8)
	shovel(m, (2.35, -4.05, 0.72), (16, 16, 0))
	pick(m, (-1.15, -4.2, 0.0), (-0.9, -3.95, 0.95))
	village.crate(m, -1.25, -4.75, 0, 0.42, 20)


def tome(m):
	"""An open book on a lectern among old stones. Its pages glow."""
	m.lathe([(1.62, -0.25), (1.58, 0.1), (1.45, 0.16)], MOSSY, sides=10, rough=0.03, dye="stone")
	m.lathe([(0.9, 0.12), (0.86, 0.27), (0.78, 0.3)], OLD, sides=8, rough=0.02, dye="stone")
	for i, tall in enumerate((1.6, 0.85, 2.0, 1.2, 0.65)):
		a = TAU * i / 5 + 1.15
		stone(m, math.cos(a) * 1.32, math.sin(a) * 1.32, tall, 0.5, math.degrees(a) - 90, (math.cos(a) * 0.05, math.sin(a) * 0.05), MOSSY, 0.65, 3 if tall > 1.1 else 0)
	m.lathe([(0.36, 0.28), (0.24, 0.42), (0.19, 0.8), (0.3, 1.0)], PALE, sides=7, rough=0.02, dye="stone")
	m.box((1.1, 0.8, 0.1), (0, 0, 1.06), ("5c2c30", "a04a44"), turn=(20, 0, 0), bevel=0.15)
	slope = math.tan(math.radians(20))
	for s in (-1, 1):
		for layer in range(3):
			cloth(m, lambda u, v: (s * (0.01 + (0.5 - 0.02 * layer) * u), -0.33 + 0.66 * v, 1.13 + 0.03 * layer + (-0.33 + 0.66 * v) * slope + 0.1 * math.sin(math.pi * min(u * 1.25, 1)) * (1 - 0.35 * u)), 5, 2, ("ecd9a8", "fff2cc"), "", 0.02)
		mesh = bmesh.new()
		rows = [[mesh.verts.new((s * (0.05 + 0.4 * u), -0.28 + 0.56 * v, 1.215 + (-0.28 + 0.56 * v) * slope + 0.1 * math.sin(math.pi * min(u * 1.25, 1)) * (1 - 0.35 * u))) for v in (0, 1)] for u in (0, 0.25, 0.5, 0.75, 1)]
		for a, b in zip(rows, rows[1:]):
			q = (a[0], b[0], b[1], a[1])
			mesh.faces.new(q if s > 0 else q[::-1])
		m.add(mesh, "ffcf6a", glow=True)
		for k in range(4):
			m.beam((s * 0.12, -0.2 + 0.13 * k, 1.325 + (-0.2 + 0.13 * k) * slope), (s * (0.4 - 0.07 * (k % 2)), -0.2 + 0.13 * k, 1.325 + (-0.2 + 0.13 * k) * slope - 0.02), 0.018, "7a4a20", bevel=0)
	m.box((0.07, 0.9, 0.02), (0.02, -0.06, 1.24 - 0.06 * slope), RED, turn=(20, 0, 0), bevel=0)
	for i in range(5):
		# What escapes from between them.
		a = i * 2.4
		m.lathe([(0.0, -0.05), (0.03, 0.0), (0.0, 0.05)], RUNE, sides=4, at=(math.cos(a) * 0.3, math.sin(a) * 0.25, 1.55 + 0.14 * i), glow=True)
	for a in (0.3, 2.9, 5.2):
		m.lathe([(0.055, 0), (0.05, 0.16)], ("d8cbb0", "fff4dc"), sides=6, at=(math.cos(a) * 0.7, math.sin(a) * 0.7, 0.3))
		m.ball((0.028, 0.028, 0.06), (math.cos(a) * 0.7, math.sin(a) * 0.7, 0.52), FLAME, fine=1, glow=True)
	ferns(m, -1.25, -0.7, 0.24)


def forgotten_shrine(m):
	"""Older than anybody's gods, and still worth having."""
	m.lathe([(1.92, -0.3), (1.88, 0.12), (1.74, 0.2)], MOSSY, sides=12, rough=0.03, dye="stone")
	m.lathe([(1.2, 0.15), (1.16, 0.34), (1.05, 0.38)], OLD, sides=10, rough=0.02, dye="stone")
	for i, tall in enumerate((3.0, 2.2, 2.7, 1.1, 3.1, 2.4)):
		a = TAU * (i + 0.5) / 6 + math.pi / 2 - TAU / 12
		x, y = math.cos(a) * 1.55, math.sin(a) * 1.55
		stone(m, x, y, tall, 0.56, math.degrees(a) - 90, (-x * 0.05, -y * 0.05), MOSSY if i % 2 else OLD, 0.75, 4 if tall > 2.3 else 0)
	m.lathe([(0.66, 0.35), (0.48, 0.6), (0.5, 0.95), (0.64, 1.1)], OLD, sides=7, rough=0.03, dye="stone")
	for i, (x, y, r, high, t) in enumerate(((0, 0, 0.3, 2.3, (4, 5)), (-0.3, -0.05, 0.17, 1.2, (8, -18)), (0.3, 0.08, 0.19, 1.45, (-6, 20)), (0.05, -0.3, 0.13, 0.85, (24, 4)), (0.1, 0.3, 0.14, 0.95, (-22, 8)))):
		m.lathe([(r * 0.7, -0.1), (r, high * 0.3), (r * 0.8, high * 0.75), (0.01, high)], CRYSTAL, sides=6, at=(x, y, 1.05), turn=(t[0], t[1], 0))
	m.box((0.95, 0.6, 0.06), (0, -1.02, 0.42), ("d8d8d8", "ffffff"), bevel=0.15, dye="team")
	for x in (-0.3, 0.0, 0.28):
		m.lathe([(0.05, 0), (0.045, 0.14)], ("d8cbb0", "fff4dc"), sides=6, at=(x, -1.05, 0.45))
		m.ball((0.028, 0.028, 0.06), (x, -1.05, 0.65), FLAME, fine=1, glow=True)
	m.ball((0.12, 0.12, 0.08), (0.3, -0.9, 0.5), ("c83c48", "f08a6a"), fine=1)
	ferns(m, 1.05, -1.25, 0.26)
	ferns(m, -1.3, -0.95, 0.24)


def mine_door(m):
	"""Into a mountain that has been empty for a long time, or not quite. Its front is towards +y, the game's -z."""
	hill(m, [(-2.2, 1.5, 0.0, (1.35, 1.5, 2.2)), (2.15, 1.5, 0.0, (1.25, 1.5, 2.6)), (0.1, 2.5, 0.0, (2.2, 1.9, 4.1)), (-0.4, 4.0, 0.0, (2.4, 1.9, 3.2)), (1.7, 3.4, 0.0, (1.5, 1.8, 3.4))], 900, 4.1)
	m.box((1.75, 1.6, 2.15), (0, 0.9, 1.0), BLACK, bevel=0)
	timbers(m, 0.0, 0.98, 2.1, 3, 0.45, 0.05)
	m.beam((-1.45, -0.1, 2.42), (1.4, -0.1, 2.34), (0.3, 0.16), BEAM)
	# Nailed shut, and opened again.
	for a, b in (((-0.95, 0.35), (0.75, 1.1)), ((-0.9, 1.75), (0.35, 1.2))):
		m.beam((a[0], -0.16, a[1]), (b[0], -0.16, b[1]), (0.24, 0.08), PLANK)
		m.ball(0.035, (a[0] + 0.08, -0.22, a[1] + 0.03), IRON, fine=1)
	m.beam((0.55, -0.45, 0.05), (1.15, -0.25, 0.95), (0.24, 0.08), PLANK)
	rails(m, -1.9, 0.2)
	cart(m, -1.9, -0.95, 0, -30, 9)
	heap(m, 1.9, -0.55, 0.6, 0.45, OLD)
	for x, y, z, way in ((-1.55, 0.05, 1.2, -16), (1.5, 0.15, 1.55, 14), (-1.2, 0.45, 2.75, -6), (1.1, 0.5, 2.9, 10)):
		crystals(m, x, y, z, way, 0.95, 3, CRYSTAL if x > 0 else ORE)
	m.ball((0.15, 0.16, 0.14), (0.72, -0.85, 0.12), ("c8b48c", "f2e6c8"), fine=2)
	for s in (-1, 1):
		m.ball(0.035, (0.72 + s * 0.055, -1.0, 0.14), BLACK, fine=1)
	castle.lantern(m, face((-0.98, -0.12), (0, -1)), 0, 1.25, 0.85)
	ferns(m, 2.6, -0.3, 0.32)
	ferns(m, -2.7, -0.35, 0.3)
	for p in m.points:
		# Turned around as a whole.
		p.x, p.y = -p.x, -p.y


# Traps, and other surprises ---------------------------------------------------------------------------------------------

def pit_trap(m):
	"""Stakes in the dark under branches that carry leaves and nothing else."""
	mesh = bmesh.new()
	edge = [Vector((math.cos(TAU * i / 14) * m.dice.uniform(0.88, 1.0), math.sin(TAU * i / 14) * m.dice.uniform(0.84, 0.96), 0.02)) for i in range(14)]
	mesh.faces.new([mesh.verts.new(p) for p in edge])
	m.add(mesh, BLACK)
	for i, p in enumerate(edge):
		q = edge[(i + 1) % 14]
		m.ball((0.17, 0.13, 0.08), p.lerp(q, 0.5) * 1.06, EARTH, fine=1, rough=0.4)
	for i in range(9):
		a, r = i * 2.4, 0.22 * math.sqrt(i)
		m.lathe([(0.055, 0.0), (0.05, 0.3), (0.0, 0.46)], FRESH, sides=5, at=(math.cos(a) * r, math.sin(a) * r, 0), turn=(m.dice.uniform(-9, 9), m.dice.uniform(-9, 9), 0))
	for i in range(4):
		y = -0.66 + 0.42 * i
		half = math.sqrt(max(0.1, 1.2 - y * y))
		if i == 2:
			m.beam((-half, y, 0.13), (-0.2, y + 0.05, 0.02), 0.05, PLANK, bevel=0)
			continue
		m.tube([(-half, y, 0.1, 0.035), (0, y + 0.05, 0.13, 0.03), (half, y, 0.1, 0.025)], PLANK, sides=5, rings=4)
	for i in range(3):
		x = -0.6 + 0.55 * i
		m.tube([(x, -1.0, 0.13, 0.025), (x + 0.06, 0.0, 0.17, 0.022), (x, 0.95, 0.12, 0.018)], PLANK, sides=5, rings=4)
	for i in range(26):
		a, r = m.dice.uniform(0, TAU), 1.05 * math.sqrt(m.dice.random())
		if 0.05 < math.sin(a) * r < 0.6 and math.cos(a) * r > -0.3:
			continue
		m.ball((0.13, 0.09, 0.018), (math.cos(a) * r, math.sin(a) * r, 0.19), (LEAF, ("8a5a2c", "d89a4c"), LEAF)[i % 3], fine=1, turn=(m.dice.uniform(-20, 20), m.dice.uniform(-20, 20), math.degrees(a)))
	cloth(m, lambda u, v: (1.0 + 0.02 * math.sin(u * 4), 0.2 + 0.2 * u, 0.46 - 0.13 * v - 0.05 * u * u), 2, 1)
	m.beam((1.0, 0.2, 0), (1.0, 0.2, 0.5), 0.035, PLANK, bevel=0)


def trip_line(m):
	"""A cord from x = -1 to 1, with a tag in the colour of its owner."""
	m.tube([(x, 0, 0.3 - 0.07 * (1 - x * x), 0.014) for x in (-1.0, -0.6, -0.2, 0.2, 0.6, 1.0)], ROPE, sides=4, rings=10)
	m.box((0.05, 0.014, 0.15), (0.45, 0, 0.16), TEAM, bevel=0.1, dye="team")
	for k, x in enumerate((-0.45, 0.0, 0.72)):
		m.ball((0.05, 0.075, 0.012), (x, 0.03, 0.3 - 0.07 * (1 - x * x) + 0.015), (LEAF, ("8a5a2c", "d89a4c"))[k % 2], fine=1, turn=(20 - 15 * k, 0, 30 * k))


def hanging_log(m):
	"""Along x with its middle at the origin; its ropes go up 3.4 m (TrapSystem.ROPE)."""
	m.tube([(-0.92, 0, 0, 0.2), (-0.3, 0.01, 0.0, 0.215), (0.4, -0.01, 0, 0.2), (0.92, 0, 0, 0.19)], ("5a4038", "94705a"), sides=9, rings=6, rough=0.05)
	for s in (-1, 1):
		m.lathe([(0.18, 0), (0.1, 0.012), (0.01, 0.014)], ("e0b47a", "f6d8a0"), sides=9, at=(s * 0.92, 0, 0), turn=(0, 90 * s, 0))
		m.lathe([(0.22, -0.06), (0.235, -0.03), (0.235, 0.03), (0.22, 0.06)], IRON, sides=9, at=(s * 0.55, 0, 0), turn=(0, 90, 0))
		rope(m, [(s * 0.55, 0, 0.2), (s * 0.17, 0, 3.4)], 0.024)
	m.tube([(-0.2, 0, 3.39, 0.04), (0.2, 0, 3.39, 0.04)], ROPE, sides=5, rings=2)
	for i in range(26):
		a = i * 2.4
		x = -0.78 + i * 0.062
		if abs(abs(x) - 0.55) < 0.09:
			continue
		m.beam((x, math.cos(a) * 0.17, math.sin(a) * 0.17), (x, math.cos(a) * 0.3, math.sin(a) * 0.3), 0.065, FRESH, bevel=0)
		way = Vector((0, math.cos(a), math.sin(a)))
		mesh = bmesh.new()
		side, up = Vector((1, 0, 0)) * 0.035, way.cross(Vector((1, 0, 0))) * 0.035
		tip = mesh.verts.new(Vector((x, 0, 0)) + way * 0.45)
		ring = [mesh.verts.new(Vector((x, 0, 0)) + way * 0.3 + p) for p in (side + up, up - side, -side - up, side - up)]
		for k in range(4):
			mesh.faces.new((ring[k], ring[(k + 1) % 4], tip))
		bmesh.ops.recalc_face_normals(mesh, faces=mesh.faces[:])
		m.add(mesh, FRESH)


def keg(m, x, y, z, s=1.0):
	m.lathe([(0.24 * s, 0), (0.3 * s, 0.22 * s), (0.31 * s, 0.4 * s), (0.3 * s, 0.58 * s), (0.24 * s, 0.8 * s)], PLANK, sides=10, at=(x, y, z))
	for h in (0.12, 0.6):
		m.lathe([(0.285 * s, 0), (0.315 * s, 0.04 * s), (0.3 * s, 0.1 * s)], IRON, sides=10, at=(x, y, z + h * s))
	m.lathe([(0.2 * s, 0), (0.19 * s, 0.015)], ("3c3034", "5a4a4a"), sides=10, at=(x, y, z + 0.79 * s))


def powder_charge(m):
	"""Three kegs and a fuse. Stand back."""
	keg(m, -0.32, 0, 0, 1.0)
	keg(m, 0.32, -0.07, 0, 1.0)
	keg(m, 0, -0.03, 0.8, 0.92)
	m.lathe([(0.3, 0.0), (0.31, 0.1), (0.3, 0.2)], TEAM, sides=10, at=(0, -0.03, 1.08), dye="team")
	m.ball((0.1, 0.05, 0.1), (0, -0.32, 1.18), GOLD, fine=1)
	rope(m, [(0, -0.03, 1.53), (0.06, -0.06, 1.66), (0.17, -0.1, 1.72)], 0.025)
	m.lathe([(0.0, -0.07), (0.07, 0.0), (0.0, 0.14)], FLAME, sides=6, at=(0.18, -0.1, 1.74), glow=True)
	rope(m, [(-0.62, -0.1, 0.35), (0, -0.4, 0.36), (0.62, -0.17, 0.35)], 0.028)


def buried_keg(m):
	"""All one sees of it, if one looks."""
	for i in range(11):
		a = TAU * i / 11
		m.ball((0.2, 0.15, 0.07), (math.cos(a) * 0.52, math.sin(a) * 0.5, 0.02), EARTH, fine=1, rough=0.4, turn=(0, 0, math.degrees(a) + 90))
	m.lathe([(0.44, 0.0), (0.44, 0.03)], ("4a3428", "6a4c3a"), sides=11)
	m.lathe([(0.33, 0.0), (0.34, 0.09), (0.3, 0.11)], IRON, sides=10)
	m.lathe([(0.29, 0.1), (0.28, 0.125)], PLANK, sides=10)
	m.box((0.18, 0.1, 0.06), (0, 0, 0.14), STEEL, bevel=0.2)
	rope(m, [(0.05, 0, 0.15), (0.3, -0.12, 0.1), (0.62, -0.2, 0.05)], 0.018)
	m.box((0.05, 0.24, 0.025), (0.6, -0.26, 0.07), TEAM, bevel=0.1, dye="team")
	for i in range(5):
		m.ball((0.11, 0.07, 0.015), (math.cos(i * 1.9) * 0.45, math.sin(i * 1.9) * 0.42, 0.1), (LEAF, ("8a5a2c", "d89a4c"))[i % 2], fine=1, turn=(10, -12, 70 * i))


# Fields and water -------------------------------------------------------------------------------------------------------

def wheat(m):
	"""One cell of a field. There are hundreds, so each stalk is only a few triangles. How much they bend is in the swing of what
	moves; see shaders/foliage.gdshader."""
	d = m.dice
	m.box((2.0, 2.0, 0.34), (0, 0, -0.14), ("6a4a38", "8a6448"), bevel=0)
	for row in range(4):
		x = -0.75 + 0.5 * row
		mesh = bmesh.new()
		a, b, c, e, t, u = (mesh.verts.new(p) for p in ((x - 0.2, -1, 0.02), (x + 0.2, -1, 0.02), (x - 0.2, 1, 0.02), (x + 0.2, 1, 0.02), (x, -1, 0.11), (x, 1, 0.11)))
		mesh.faces.new((a, t, u, c))
		mesh.faces.new((t, b, e, u))
		m.add(mesh, ("7a5640", "a87e58"))
	m.moving("LEG_A", 0, 0, 0.2)
	dark, light = rgb(STRAW[0]), rgb(STRAW[1])
	for row in range(4):
		for i in range(11):
			x, y = -0.75 + 0.5 * row + d.uniform(-0.1, 0.1), -0.91 + 0.182 * i + d.uniform(-0.05, 0.05)
			high = d.uniform(0.5, 0.64)
			a = d.uniform(0, TAU)
			lean = Vector((math.cos(a), math.sin(a), 0)) * d.uniform(0.02, 0.1)
			side = Vector((-math.sin(a), math.cos(a), 0))
			foot, top = Vector((x, y, 0.04)), Vector((x, y, high)) + lean
			mesh = bmesh.new()
			mesh.faces.new([mesh.verts.new(p) for p in (foot - side * 0.022, foot + side * 0.022, top)])
			# A leaf that hangs over.
			at = foot.lerp(top, 0.45)
			mesh.faces.new([mesh.verts.new(p) for p in (at, at + side * 0.1 + Vector((0, 0, 0.16)), at + side * 0.26 + lean)])
			m.add(mesh, ("a89040", "e0bc60"), jitter=0.1)
			mesh = bmesh.new()
			ring = [mesh.verts.new(top + Vector((math.cos(a + TAU * k / 3) * 0.05, math.sin(a + TAU * k / 3) * 0.05, 0.05))) for k in range(3)]
			low, tip = mesh.verts.new(top - Vector((0, 0, 0.05))), mesh.verts.new(top + lean * 0.7 + Vector((0, 0, 0.27)))
			for k in range(3):
				mesh.faces.new((ring[k], ring[(k + 1) % 3], tip))
				mesh.faces.new((ring[(k + 1) % 3], ring[k], low))
			tone = mix(dark, light, d.uniform(0.45, 1.0))
			m.add(mesh, lambda p, n, c=tone: c, jitter=0.06)
	m.moving()


def fish(m):
	"""Leaps in shaders/fish.gdshader. Its nose points along +y, the game's -z."""
	tone = lambda at, n: mix(rgb("dceaf0"), rgb("5f88a8"), rise(-0.05, 0.08, at.z))
	m.ball((0.075, 0.32, 0.125), (0, 0.04, 0), tone, fine=2)
	for s in (-1, 1):
		mesh = bmesh.new()
		for q in (((0, -0.24, 0), (0, -0.48, 0.16 * s), (0, -0.38, 0.0)),):
			mesh.faces.new([mesh.verts.new(p) for p in q])
		m.add(mesh, ("e8865a", "ffc08a"))
		m.ball(0.02, (s * 0.055, 0.24, 0.03), BLACK, fine=1)
		mesh = bmesh.new()
		mesh.faces.new([mesh.verts.new(p) for p in ((s * 0.06, 0.12, -0.03), (s * 0.17, -0.02, -0.09), (s * 0.06, 0.03, -0.05))])
		m.add(mesh, ("e8865a", "ffc08a"))
	mesh = bmesh.new()
	mesh.faces.new([mesh.verts.new(p) for p in ((0, 0.14, 0.11), (0, -0.02, 0.21), (0, -0.12, 0.09))])
	m.add(mesh, ("e8865a", "ffc08a"))


GROUPS = {
	"props": (camp_muster, camp_scout, camp_wagon, friend_camp, cellar_hatch, sealed_door, wall_door, wall_grate),
	"graves": (barrow, buried_keg, dig_pit, fish, hanging_log, mine_door, pit_trap, powder_charge, ruins, standing_stones, tome, trip_line, wheat),
	"village": (bridge, camp, dig_camp, earthwork, forgotten_shrine, old_mine, road),
}
MODELS = {}
for folder, builds in GROUPS.items():
	for build in builds:
		MODELS[build.__name__ + ("_1" if folder == "village" else "")] = (folder, build)
for kind in (1, 2, 3):
	MODELS["siege_works_%d" % kind] = ("village", lambda m, k=kind: siege_works(m, k))
# Without the ground below them, or what is under it would be dark.
HANGS = ("bridge_1", "hanging_log", "fish", "trip_line")


def make(name):
	folder, build = MODELS[name]
	m = Model(name, 2000 + list(MODELS).index(name))
	build(m)
	m.finish(os.path.join(ROOT, "art/models/storybook", folder), reach=0.8, angle=33, ground=name not in HANGS)


if __name__ == "__main__":
	args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [os.getcwd()]
	ROOT = args[0]
	bpy.ops.wm.read_factory_settings(use_empty=True)
	for name in args[1:] or MODELS:
		make(name)
