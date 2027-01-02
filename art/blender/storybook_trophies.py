# What hangs in the great hall of whoever won it, in the storybook look: what is left of monsters, and banners. Run like storybook.py:
#   blender -b --python art/blender/storybook_trophies.py -- <folder of the project> [names...]
# It writes to the folder props of art/models/storybook; see TO in tools/bake_storybook.gd. systems/interior.gd hangs them up.
#
# Backs are against y = 0, they face -y (the game's +z), and the middle is about 2.4 m up.
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
	sys.path.insert(0, HERE)

import bpy  # Before bmesh, which comes with it.

from storybook_castle import GOLD, IRON, PLANK, WOOD
from storybook_engines import HIDE, STEEL, TEAM, cloth, rope
from storybook_kit import Model

BONE = ("b8a684", "fbf0d4")
HORN = ("3c3038", "8a7468")
HOLLOW = "241c26"
EMBER = "ffb03c"
MIDDLE = 2.4


def at(u, h, out=0.0):
	"""Along the wall, above the middle, and out of it."""
	return (u, -out, MIDDLE + h)


def board(m, wide=0.34, high=0.42):
	m.ball((wide, 0.06, high), at(0, 0, 0.02), PLANK, fine=2)
	m.ball((wide * 0.84, 0.06, high * 0.84), at(0, 0, 0.05), WOOD, fine=2)
	for s in (-1, 1):
		m.ball(0.03, at(s * wide * 0.6, high * 0.62, 0.1), GOLD, fine=1)


def pair(m, points, paint, sides=6, rings=7, flat=1.0):
	"""The same on either side. Points are (along, above, out, how thick)."""
	for s in (-1, 1):
		m.tube([(*at(s * u, h, o), r) for u, h, o, r in points], paint, sides=sides, rings=rings, flat=flat)


def sockets(m, u, h, out, r, glow=None):
	for s in (-1, 1):
		m.ball((r, r * 0.6, r * 0.8), at(s * u, h, out), HOLLOW, fine=1, turn=(0, s * 18, 0))
		if glow:
			m.ball(r * 0.34, at(s * u, h, out + r * 0.5), glow, fine=1, glow=True)


def teeth(m, wide, h, out, deep, count, size, paint=BONE, up=False):
	"""Around a muzzle that reaches from out to out + deep."""
	for s in (-1, 1):
		for i in range(count):
			t = (i + 0.5) / count
			x, o = s * wide * (1 - 0.55 * t * t), out + deep * t
			long = size * (1.5 if i == count - 1 else 1.0)
			m.tube([(*at(x, h, o), size * 0.28), (*at(x * 0.96, h + (long if up else -long), o), 0.003)], paint, sides=5, rings=2)


def dragon(m):
	board(m, 0.56, 0.5)
	m.clump([(*at(0, 0.12, 0.3), 0.33), (*at(0, 0.06, 0.58), 0.25), (*at(0, 0.0, 0.85), 0.19), (*at(0, -0.03, 1.08), 0.15)], BONE, 620, voxel=0.045, rough=0.02)
	# The jaw: two bones that meet at the chin.
	pair(m, [(0.2, -0.16, 0.26, 0.1), (0.19, -0.36, 0.42, 0.075), (0.15, -0.39, 0.72, 0.065), (0.04, -0.36, 1.0, 0.07)], BONE, 7, 9)
	sockets(m, 0.22, 0.2, 0.54, 0.11, EMBER)
	sockets(m, 0.07, 0.05, 1.2, 0.035)
	teeth(m, 0.2, -0.1, 0.55, 0.6, 6, 0.12)
	teeth(m, 0.14, -0.33, 0.55, 0.45, 5, 0.09, up=True)
	pair(m, [(0.2, 0.34, 0.25, 0.085), (0.48, 0.58, 0.22, 0.075), (0.74, 0.66, 0.3, 0.05), (0.92, 0.9, 0.42, 0.006)], HORN, 7, 10)
	pair(m, [(0.3, 0.12, 0.25, 0.06), (0.56, 0.16, 0.24, 0.045), (0.74, 0.3, 0.3, 0.005)], HORN)
	pair(m, [(0.28, -0.12, 0.28, 0.05), (0.48, -0.2, 0.28, 0.035), (0.62, -0.14, 0.34, 0.004)], HORN)
	for i in range(4):
		m.tube([(*at(0, 0.38 - 0.06 * i, 0.3 + 0.17 * i), 0.045), (*at(0, 0.55 - 0.08 * i, 0.22 + 0.17 * i), 0.004)], HORN, sides=5, rings=3)


def cockatrice(m):
	"""All of its front, wings half open."""
	board(m, 0.3, 0.36)
	feathers, pale = ("6a3a2c", "d08a4c"), ("c89a5c", "ffe4ac")
	m.clump([(*at(0, -0.12, 0.16), 0.17), (*at(0, 0.06, 0.26), 0.13), (*at(0, 0.22, 0.34), 0.09), (*at(0, 0.34, 0.38), 0.1)], feathers, 380, voxel=0.035, rough=0.02)
	m.tube([(*at(0, 0.34, 0.45), 0.055), (*at(0, 0.31, 0.56), 0.035), (*at(0, 0.24, 0.6), 0.004)], GOLD, sides=6, rings=5)
	sockets(m, 0.07, 0.38, 0.45, 0.024, EMBER)
	for i in range(4):
		m.ball((0.02, 0.05, 0.07), at(0, 0.47 + 0.02 * (i % 2), 0.46 - 0.07 * i), ("8a2430", "e0584c"), fine=1)
	m.ball((0.025, 0.02, 0.06), at(0, 0.2, 0.5), ("8a2430", "e0584c"), fine=1)
	for s in (-1, 1):
		for i in range(6):
			a = math.radians(68 - 24 * i)
			long = 0.62 - 0.045 * i
			m.tube([(*at(s * 0.13, 0.0, 0.13), 0.03), (*at(s * (0.13 + math.cos(a) * long * 0.55), math.sin(a) * long * 0.55, 0.15), 0.07), (*at(s * (0.13 + math.cos(a) * long), math.sin(a) * long, 0.1), 0.01)],
				feathers if i % 2 else pale, sides=6, rings=5, flat=0.3)
	m.tube([(*at(0, -0.24, 0.14), 0.08), (*at(0.16, -0.48, 0.16), 0.06), (*at(-0.04, -0.66, 0.2), 0.04), (*at(-0.2, -0.56, 0.24), 0.006)], ("3c5c3c", "8cae5c"), sides=7, rings=12)


def hollow_hart(m):
	board(m, 0.3, 0.4)
	m.clump([(*at(0, 0.1, 0.16), 0.15), (*at(0, 0.02, 0.3), 0.11), (*at(0, -0.12, 0.42), 0.075), (*at(0, -0.24, 0.5), 0.055)], BONE, 300, voxel=0.03, rough=0.01)
	sockets(m, 0.1, 0.08, 0.28, 0.05, "8affc8")
	bark = ("4a3a34", "9a8468")
	pair(m, [(0.07, 0.22, 0.14, 0.045), (0.3, 0.4, 0.16, 0.042), (0.6, 0.58, 0.2, 0.034), (0.62, 0.95, 0.26, 0.005)], bark, 6, 10)
	for u, h, du, dh, r in ((0.2, 0.33, -0.04, 0.34, 0.03), (0.38, 0.46, 0.0, 0.4, 0.028), (0.5, 0.53, 0.28, 0.14, 0.026), (0.61, 0.72, 0.2, 0.2, 0.02)):
		pair(m, [(u, h, 0.17, r), (u + du * 0.6, h + dh * 0.5, 0.24, r * 0.8), (u + du, h + dh, 0.22, 0.004)], bark, 5, 4)
	for i in range(16):
		s, t = -1 if i % 2 else 1, (i // 2) / 7
		m.ball((0.05, 0.02, 0.07), at(s * (0.2 + 0.42 * t), 0.26 + 0.3 * t + 0.05 * (i % 3), 0.18), ("4f7434", "a4c058"), fine=1, turn=(0, 37 * i, 0))


def mossback(m):
	"""Its shell, still green."""
	import random
	dice = random.Random(5)
	m.ball((0.66, 0.24, 0.56), at(0, 0, 0.1), ("5a4a3c", "a08a68"), fine=3)
	for ring, count, size in ((0.0, 1, 0.24), (0.34, 6, 0.19), (0.6, 10, 0.13)):
		for i in range(count):
			a = math.tau * i / count
			u, h = math.cos(a) * ring, math.sin(a) * ring * 0.86
			out = 0.1 + 0.22 * math.sqrt(max(0.0, 1 - ring ** 2 / 0.46)) if ring < 0.6 else 0.15
			m.ball((size, 0.06, size * 0.9), at(u, h, out), ("6e5a48", "c0a47c"), fine=1, turn=(0, 30 * i, 0))
	for i in range(13):
		a, r = dice.uniform(0.3, 2.8), dice.uniform(0.15, 0.5)
		m.ball((dice.uniform(0.09, 0.15), 0.06, dice.uniform(0.07, 0.11)), at(math.cos(a) * r, math.sin(a) * r * 0.8, 0.4 - r * 0.32), ("4c6a38", "a8c85c"), fine=1)
	for u, h in ((-0.2, 0.34), (0.1, 0.42), (0.28, 0.25)):
		m.ball((0.05, 0.05, 0.03), at(u, h, 0.37), ("a03c34", "f08a5c"), fine=1)


def fenwyrm(m):
	board(m, 0.36, 0.4)
	scales, belly = ("2c4a48", "6ca888"), ("8a9468", "e0dca0")
	m.clump([(*at(0, 0.02, 0.14), 0.22), (*at(0, 0.1, 0.36), 0.21), (*at(0, 0.06, 0.6), 0.16), (*at(0, 0.03, 0.8), 0.12)], scales, 460, voxel=0.04, rough=0.015)
	m.clump([(*at(0, -0.16, 0.26), 0.14), (*at(0, -0.2, 0.5), 0.11), (*at(0, -0.18, 0.72), 0.08)], belly, 220, voxel=0.04, rough=0.01)
	m.ball((0.12, 0.26, 0.05), at(0, -0.08, 0.56), ("6a2434", "c05a5c"), fine=2)
	sockets(m, 0.16, 0.2, 0.46, 0.05, "e8ff7a")
	teeth(m, 0.14, -0.03, 0.5, 0.36, 5, 0.09)
	pair(m, [(0.18, 0.12, 0.28, 0.03), (0.42, 0.3, 0.2, 0.14), (0.62, 0.46, 0.14, 0.006)], ("7c3448", "e08a6c"), 6, 6, 0.25)
	pair(m, [(0.2, 0.0, 0.26, 0.03), (0.44, 0.02, 0.18, 0.12), (0.64, 0.04, 0.14, 0.006)], ("7c3448", "e08a6c"), 6, 6, 0.25)
	for i in range(4):
		m.tube([(*at(0, 0.27 - 0.02 * i, 0.2 + 0.13 * i), 0.05), (*at(0, 0.46 - 0.05 * i, 0.12 + 0.13 * i), 0.004)], ("7c3448", "e08a6c"), sides=5, rings=3)


def gaunt(m):
	board(m, 0.28, 0.44)
	m.clump([(*at(0, 0.14, 0.16), 0.17), (*at(0, 0.0, 0.26), 0.12), (*at(0, -0.16, 0.34), 0.085), (*at(0, -0.3, 0.38), 0.06)], BONE, 340, voxel=0.03, rough=0.012)
	sockets(m, 0.09, 0.08, 0.27, 0.065)
	sockets(m, 0.025, -0.12, 0.42, 0.02)
	teeth(m, 0.07, -0.27, 0.3, 0.12, 3, 0.08)
	pair(m, [(0.1, 0.26, 0.12, 0.04), (0.3, 0.42, 0.1, 0.034), (0.34, 0.68, 0.16, 0.024), (0.2, 0.86, 0.22, 0.004)], HORN, 6, 10)
	pair(m, [(0.3, 0.44, 0.1, 0.026), (0.48, 0.52, 0.12, 0.018), (0.54, 0.7, 0.16, 0.003)], HORN, 5, 5)
	# The rags it wore.
	for s in (-1, 1):
		cloth(m, lambda u, v, s=s: at(s * (0.06 + 0.17 * u), -0.28 - 0.5 * (1 - v) * (0.8 + 0.3 * u), 0.1 + 0.03 * math.sin(u * 5 + v * 4)), 2, 4, ("3c3444", "7a6c7c"), "", 0.02)


def spider(m):
	board(m, 0.32, 0.34)
	hair = ("2c2230", "6c5468")
	m.clump([(*at(0, 0.06, 0.14), 0.2), (*at(0, 0.02, 0.28), 0.15)], hair, 260, voxel=0.035, rough=0.03)
	for u, h, r in ((0.05, 0.13, 0.045), (0.14, 0.16, 0.032), (0.13, 0.06, 0.026), (0.04, 0.23, 0.026)):
		for s in (-1, 1):
			m.ball(r, at(s * u, h, 0.36 - u * 0.5), "ff5a4c", fine=1, glow=True)
	pair(m, [(0.08, -0.06, 0.34, 0.065), (0.12, -0.2, 0.42, 0.055), (0.07, -0.36, 0.42, 0.03), (0.02, -0.46, 0.36, 0.004)], ("3a2a30", "a07058"), 7, 8)
	for i in range(3):
		pair(m, [(0.14, 0.02 - 0.08 * i, 0.12, 0.035), (0.48, 0.34 - 0.2 * i, 0.2, 0.032), (0.7, 0.02 - 0.26 * i, 0.14, 0.022), (0.74, -0.3 - 0.16 * i, 0.06, 0.004)], hair, 5, 9)


def werewolf(m):
	board(m, 0.32, 0.42)
	fur, pale = ("3a343e", "8a7c84"), ("7c6c6c", "d4c4b4")
	m.clump([(*at(0, -0.06, 0.12), 0.24), (*at(0, 0.1, 0.26), 0.19), (*at(0, 0.02, 0.42), 0.11), (*at(0, -0.02, 0.56), 0.08)], fur, 440, voxel=0.035, rough=0.03)
	m.clump([(*at(0, -0.14, 0.34), 0.08), (*at(0, -0.17, 0.48), 0.05)], pale, 120, voxel=0.03, rough=0.01)
	m.ball((0.04, 0.03, 0.03), at(0, 0.02, 0.65), HOLLOW, fine=1)
	sockets(m, 0.09, 0.14, 0.4, 0.03, "ffd24c")
	teeth(m, 0.075, -0.06, 0.42, 0.2, 4, 0.06)
	pair(m, [(0.13, 0.22, 0.2, 0.07), (0.2, 0.38, 0.2, 0.05), (0.24, 0.5, 0.18, 0.004)], fur, 6, 5, 0.5)
	for i in range(7):
		a = math.radians(200 + 23 * i)
		m.tube([(*at(math.cos(a) * 0.18, math.sin(a) * 0.18, 0.14), 0.07), (*at(math.cos(a) * 0.36, math.sin(a) * 0.38 - 0.04, 0.1), 0.004)], pale if i % 2 else fur, sides=5, rings=3)


def troll(m):
	board(m, 0.38, 0.42)
	hide, lip = ("4c5c50", "9cb088"), ("6a5a58", "b89a84")
	m.clump([(*at(0, 0.08, 0.18), 0.26), (*at(0, 0.16, 0.34), 0.17), (*at(0, -0.14, 0.34), 0.2)], hide, 420, voxel=0.045, rough=0.025)
	m.clump([(*at(-0.14, 0.17, 0.42), 0.07), (*at(0, 0.19, 0.45), 0.065), (*at(0.14, 0.17, 0.42), 0.07)], hide, 90, voxel=0.035, rough=0.01)
	m.clump([(*at(0, 0.08, 0.48), 0.06), (*at(0, -0.02, 0.56), 0.085)], hide, 90, voxel=0.03, rough=0.01)
	m.ball((0.15, 0.06, 0.035), at(0, -0.15, 0.5), HOLLOW, fine=2)
	m.ball((0.17, 0.07, 0.04), at(0, -0.2, 0.49), lip, fine=2)
	sockets(m, 0.1, 0.1, 0.47, 0.03, EMBER)
	pair(m, [(0.1, -0.2, 0.54, 0.035), (0.12, -0.08, 0.6, 0.028), (0.11, 0.03, 0.6, 0.004)], BONE, 6, 5)
	pair(m, [(0.24, 0.06, 0.2, 0.06), (0.42, 0.14, 0.18, 0.06), (0.54, 0.24, 0.16, 0.004)], hide, 6, 5, 0.45)
	for i in range(7):
		u = (i - 3) * 0.06
		m.tube([(*at(u, 0.3, 0.2), 0.04), (*at(u * 1.8, 0.52 + 0.04 * (i % 2), 0.16), 0.004)], ("3a3430", "7c6a50"), sides=5, rings=3)


def vampire(m):
	"""A cloak with a high collar on its peg, and the ring of its lord."""
	m.beam(at(-0.5, 0.55, 0.09), at(0.5, 0.55, 0.09), 0.06, WOOD)
	for s in (-1, 1):
		m.ball(0.055, at(s * 0.53, 0.55, 0.09), GOLD, fine=1)
	fold = lambda u, v: 0.13 + 0.05 * math.sin(u * math.pi * 7) * (1 - 0.5 * v)
	cloth(m, lambda u, v: at((u - 0.5) * (1.05 - 0.45 * v * v), -1.05 + 1.55 * v - 0.08 * abs(math.sin(u * math.pi * 7)) * (1 - v), fold(u, v)), 14, 6, ("1e1a28", "4c4258"), "", 0.03)
	cloth(m, lambda u, v: at((u - 0.5) * (0.3 - 0.05 * v), -0.95 + 1.42 * v, 0.17 + 0.03 * math.sin(u * 9)), 4, 6, ("6a1424", "d0384c"), "", 0.02)
	pair(m, [(0.1, 0.42, 0.2, 0.09), (0.26, 0.6, 0.18, 0.12), (0.34, 0.86, 0.16, 0.006)], ("5c1222", "c03048"), 6, 6, 0.3)
	m.ball(0.06, at(0, 0.44, 0.24), GOLD, fine=2)
	m.ball(0.035, at(0, 0.44, 0.29), "ff4c5c", fine=1, glow=True)


def barrow_king(m):
	"""A crown on a shelf, with the sword that lay beside it underneath."""
	m.box((0.8, 0.34, 0.06), at(0, -0.1, 0.17), PLANK, bevel=0.2)
	for s in (-1, 1):
		m.beam(at(s * 0.3, -0.34, 0.02), at(s * 0.3, -0.12, 0.28), 0.05, WOOD)
	m.ball((0.24, 0.14, 0.07), at(0, -0.04, 0.17), ("5c1c34", "b8486a"), fine=2)
	gold = ("7c6428", "f4d070")
	x, y, z = at(0, 0.0, 0.17)
	m.lathe([(0.17, 0), (0.175, 0.05), (0.18, 0.1), (0.165, 0.1), (0.155, 0.05), (0.15, 0)], gold, sides=14, at=(x, y, z))
	for i in range(7):
		a = math.tau * i / 7 - math.pi / 2
		c, s = math.cos(a) * 0.172, math.sin(a) * 0.172
		high = 0.3 if i != 4 else 0.19  # One is broken.
		m.tube([(x + c, y + s, z + 0.08, 0.035), (x + c * 1.05, y + s * 1.05, z + high * 0.6, 0.026), (x + c * 1.12, y + s * 1.12, z + high, 0.004)], gold, sides=5, rings=4)
		m.ball(0.022, (x + c * 1.06, y + s * 1.06, z + 0.06), "7ad8ff" if i % 2 == 0 else "c03048", fine=1, glow=i % 2 == 0)
	m.beam(at(-0.48, -0.52, 0.07), at(0.34, -0.52, 0.07), (0.075, 0.02), ("5c6a68", "b0c4b8"))
	m.beam(at(0.36, -0.64, 0.07), at(0.36, -0.4, 0.07), 0.05, gold)
	m.beam(at(0.36, -0.52, 0.07), at(0.56, -0.52, 0.07), 0.045, HIDE)
	m.ball(0.045, at(0.59, -0.52, 0.07), gold, fine=1)


def banner(m):
	"""Torn, on its own broken pole, hung across."""
	m.beam(at(-0.66, 0.62, 0.09), at(0.66, 0.68, 0.09), 0.06, WOOD)
	m.tube([(*at(-0.68, 0.62, 0.09), 0.035), (*at(-0.84, 0.61, 0.09), 0.003)], STEEL, sides=5, rings=2)
	ragged = [0.0, 0.2, 0.05, 0.34, 0.12, 0.5, 0.24, 0.1, 0.3]
	foot = lambda u: ragged[min(int(u * 8.01), 8)]
	cloth(m, lambda u, v: at((u - 0.5) * 1.08, -1.0 + foot(u) * (1 - v) + 1.62 * v, 0.12 + 0.04 * math.sin(u * 11 + v * 3)), 8, 7, TEAM, "team", 0.025)
	for h in (0.42, 0.48):
		cloth(m, lambda u, v, h=h: at((u - 0.5) * 1.09, h + 0.03 * v, 0.155 + 0.04 * math.sin(u * 11 + 2.6)), 8, 1, GOLD, "", 0.01)
	# What it stood for, and the cut through it.
	m.ball((0.2, 0.03, 0.2), at(0, -0.02, 0.17), GOLD, fine=2)
	m.ball((0.13, 0.035, 0.13), at(0, -0.02, 0.185), TEAM, fine=2, dye="team")
	m.beam(at(-0.34, -0.5, 0.18), at(-0.12, -0.28, 0.18), (0.035, 0.02), HOLLOW)
	for u in (-0.5, 0.5):
		rope(m, [at(u, 0.66, 0.1), at(u * 0.5, 0.92, 0.03), at(0, 1.02, 0.03)], 0.014)
	m.ball(0.04, at(0, 1.02, 0.04), IRON, fine=1)


TROPHIES = (dragon, cockatrice, hollow_hart, mossback, fenwyrm, gaunt, spider, werewolf, troll, vampire, barrow_king, banner)


def build(folder, wanted):
	bpy.ops.wm.read_factory_settings(use_empty=True)
	os.makedirs(os.path.join(folder, "art/models/storybook/props"), exist_ok=True)
	for i, make in enumerate(TROPHIES):
		name = "trophy_" + make.__name__
		if wanted and name not in wanted:
			continue
		m = Model(name, 1500 + i)
		make(m)
		m.finish(os.path.join(folder, "art/models/storybook/props"), shade=0.6, reach=0.9, ground=False)


if __name__ == "__main__":
	arguments = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
	build(arguments[0], arguments[1:])
