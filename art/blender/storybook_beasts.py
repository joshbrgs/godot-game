# Animals, mounts and monsters without a human shape, in the storybook look. Run like storybook.py:
#   blender -b --python art/blender/storybook_beasts.py -- <folder of the project> [names...]
# It writes art/models/storybook/beasts/<name>.glb, and mounts/ for those that carry somebody, which tools/bake_storybook.gd turns into the
# meshes of art/models/units and art/models/mounts. tools/bake_riders.gd then puts riders onto the mounts.
#
# They look along +y (the game's -z), the way units walk. Bodies are balls grown together; legs swing from the hip.
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
	sys.path.insert(0, HERE)

import bpy  # Before bmesh, which comes with it.
import bmesh
from mathutils import Vector

from storybook_kit import TAU, Model, mix, rgb, rise
from storybook_engines import BRONZE, DARKNESS, FLAME, GOLD, HIDE, IRON, STEEL, TEAM, cloth

OUT = "art/models/storybook"
HOOF = ("2e2630", "5c4c50")
ANTLER = ("b89c74", "f4e4c0")
BONE = ("cfc0a0", "fff6e0")


def coat(low, high, belly=None, z0=0.5, z1=1.4, back=None):
	"""Darker below, lighter above; the belly and the throat may have a colour of their own, and the line of the back."""
	def paint(middle, normal):
		colour = mix(rgb(low), rgb(high), (middle.z - z0) / (z1 - z0))
		if belly:
			colour = mix(colour, rgb(belly), rise(0.25, 0.75, -normal.z))
		if back:
			colour = mix(colour, rgb(back), rise(0.72, 0.96, normal.z) * 0.8)
		return colour
	return paint


def legs(m, hip, fore, back, apart, thick, paint, foot, paws=False, bend=0.06):
	"""Four of them, in diagonal pairs. fore and back are where they start along y."""
	for x, y, part in ((-1, fore, "LEG_A"), (1, fore, "LEG_B"), (-1, back, "LEG_B"), (1, back, "LEG_A")):
		m.moving(part, hip, y, 0.6)
		hind = y == back
		x *= apart
		k = -bend if hind else bend * 0.3
		top = hip * 1.14
		path = [(x * 0.82, y - k * 0.6, top, thick * (2.1 if hind else 1.7)), (x, y - k * 0.3, hip * 0.72, thick * (1.45 if hind else 1.2)), (x, y + k * 1.5, hip * 0.44, thick * 0.84), (x, y + k * 0.5, hip * 0.2, thick * 0.66), (x, y, hip * 0.08, thick * 0.8)]
		m.tube(path, paint, sides=8, rings=9)
		if paws:
			m.ball((thick * 1.05, thick * 1.45, thick * 0.62), (x, y + thick * 0.45, thick * 0.55), foot, fine=1)
		else:
			m.lathe([(thick * 1.12, 0.0), (thick * 0.8, hip * 0.13)], foot, sides=8, at=(x, y + 0.01, 0))
	m.moving()


def eyes(m, x, y, z, r, colour=DARKNESS, glow=False):
	for s in (-1, 1):
		m.ball(r, (s * x, y, z), colour, fine=1, glow=glow)
		if not glow:
			m.ball(r * 0.36, (s * (x + r * 0.55), y + r * 0.45, z + r * 0.5), "ffffff", fine=1)


def ears(m, x, y, z, tall, wide, paint, inside, lean=12, back=0.0):
	for s in (-1, 1):
		tip = (s * (x + math.sin(math.radians(lean)) * tall), y - back * tall, z + math.cos(math.radians(lean)) * tall)
		m.tube([(s * x, y, z, wide), (*Vector((s * x, y, z)).lerp(Vector(tip), 0.45), wide * 0.95), (*tip, 0.005)], paint, sides=6, rings=4, flat=0.55)
		m.tube([(s * x, y + wide * 0.35, z + 0.01, wide * 0.6), (*(Vector((s * x, y + wide * 0.4, z)).lerp(Vector(tip), 0.75)), 0.004)], inside, sides=5, rings=2, flat=0.5)


def tuft(m, points, paint, sides=6, rings=7):
	m.tube(points, paint, sides=sides, rings=rings, rough=0.1)


# Mounts -----------------------------------------------------------------------------------------------------------------

def horse(name, charger=False):
	"""Round and strong, with a mane that falls to one side. Armoured, it goes in a cloth down to its knees."""
	m = Model(name, 930 + charger)
	skin = coat("8a4a2c", "c8844c", "a8704c", 0.6, 1.5) if not charger else coat("8c8aa0", "e8e6ee", "b4b2c4", 0.6, 1.5)
	mane = ("4a2a20", "8c5434") if not charger else ("5c6078", "a8acc0")
	legs(m, 0.75, 0.52, -0.52, 0.19, 0.085, (("3c2620", "a8683e") if not charger else ("6a6a7c", "d0ced8")), HOOF)
	m.clump([(0, -0.56, 0.98, 0.31), (0, -0.3, 0.93, 0.29), (0, 0.05, 0.91, 0.295), (0, 0.38, 0.95, 0.31), (0, 0.6, 1.02, 0.27), (0, 0.74, 1.2, 0.2), (0, 0.86, 1.38, 0.165), (0, 0.97, 1.54, 0.145)], skin, 560, voxel=0.05, rough=0.02, grain=3)
	m.clump([(0, 1.0, 1.6, 0.145), (0, 1.13, 1.52, 0.115), (0, 1.26, 1.42, 0.095), (0, 1.35, 1.35, 0.088)], skin, 200, voxel=0.035, rough=0.01)
	m.ball((0.085, 0.07, 0.075), (0, 1.385, 1.335), ("6a4438", "b48878") if not charger else ("787488", "c4b8c0"), fine=2)
	for s in (-1, 1):
		m.ball(0.017, (s * 0.045, 1.44, 1.35), DARKNESS, fine=1)
	eyes(m, 0.118, 1.1, 1.6, 0.034)
	if not charger:
		m.ball((0.035, 0.1, 0.05), (0, 1.22, 1.555), "fff2dc", fine=1, turn=(-40, 0, 0))
	ears(m, 0.075, 0.98, 1.71, 0.17, 0.045, skin, ("c89078", "e8b8a0"), 8)
	# The mane in locks, and a forelock.
	for i in range(8):
		t = i / 7
		y, z = 0.95 - 0.42 * t, 1.74 - 0.5 * t
		side = 0.16 + 0.03 * math.sin(i * 2)
		tuft(m, [(0, y, z, 0.05), (side * 0.6, y - 0.04, z - 0.02, 0.065), (side + 0.03, y - 0.05, z - 0.19, 0.05), (side + 0.02, y - 0.02, z - 0.33, 0.008)], mane, rings=5)
	tuft(m, [(0.0, 1.0, 1.75, 0.05), (0.03, 1.1, 1.72, 0.045), (0.02, 1.18, 1.6, 0.008)], mane, rings=4)
	tuft(m, [(0, -0.8, 1.13, 0.06), (0, -0.96, 1.1, 0.085), (0, -1.04, 0.85, 0.11), (0.02, -1.0, 0.58, 0.085), (0.03, -1.05, 0.36, 0.01)], mane, 7, 9)
	# A cloth, a saddle with high ends, and reins.
	low = 0.34 if charger else 0.68

	def over(u, v, y0=-0.42, y1=0.3, low=low):
		a = math.pi * v
		x, z = math.cos(a), math.sin(a)
		y = y0 + (y1 - y0) * u
		return Vector((x * (0.34 if z > 0.05 else 0.36), y, 0.97 + z * 0.3)) if 0.0 < v < 1.0 else Vector((x * 0.37, y, low))
	cloth(m, lambda u, v: over(u, min(1, max(0, (v * 1.3 - 0.15)))) if 0.1 < v < 0.9 else over(u, round(v)), 4, 10)
	for s in (-1, 1):
		m.beam((s * 0.385, -0.44, low + 0.04), (s * 0.385, 0.32, low + 0.04), (0.03, 0.06), GOLD, bevel=0.1, wobble=0)
	if charger:
		for y0, y1, r in ((-0.98, -0.44, 0.36), (0.32, 0.8, 0.35)):
			def skirt(u, v, y0=y0, y1=y1, r=r):
				a = math.pi * 1.0 * v
				end = 1.0 - (0.3 if y0 < 0 else 0.4) * (1 - u if y0 < 0 else u) ** 2
				if v < 0.12 or v > 0.88:
					return Vector(((1 if v < 0.5 else -1) * (r + 0.07) * end, y0 + (y1 - y0) * u, 0.36 + 0.05 * math.sin(u * 14)))
				return Vector((math.cos(a) * r * end, y0 + (y1 - y0) * u, 0.96 + math.sin(a) * (0.37 if y0 < 0 else 0.4) * (0.8 + 0.2 * end)))
			cloth(m, skirt, 5, 10)
		# Steel for its chest, neck and face, and a spike that is mostly for show.
		m.ball((0.27, 0.12, 0.24), (0, 0.84, 1.0), STEEL, fine=2)
		for i in range(4):
			t = i / 3
			m.lathe([(0.2 - 0.035 * t, 0.0), (0.185 - 0.035 * t, 0.12)], STEEL, sides=10, at=(0, 0.75 + 0.2 * t, 1.2 + 0.28 * t), turn=(-32, 0, 0))
		m.clump([(0, 1.06, 1.655, 0.11), (0, 1.17, 1.57, 0.09), (0, 1.28, 1.47, 0.07)], STEEL, 90, voxel=0.035, rough=0.0)
		m.lathe([(0.05, 0.0), (0.035, 0.06), (0.03, 0.08), (0.004, 0.27)], GOLD, sides=7, at=(0, 1.11, 1.73), turn=(-30, 0, 0))
	else:
		m.box((0.2, 0.4, 0.13), (0.34, -0.4, 0.92), HIDE, bevel=0.25, turn=(0, 8, 0))
		m.tube([(-0.22, -0.55, 1.28, 0.09), (0.22, -0.55, 1.28, 0.09)], ("8a6a90", "c8a0c0"), sides=8, rings=3)
	m.clump([(0, -0.28, 1.22, 0.16), (0, -0.05, 1.17, 0.15), (0, 0.14, 1.22, 0.14)], ("5c3430", "a0604a"), 110, voxel=0.05, rough=0.0)
	m.ball((0.19, 0.055, 0.12), (0, -0.33, 1.31), ("5c3430", "a0604a"), fine=2)
	m.ball((0.09, 0.05, 0.12), (0, 0.22, 1.32), ("5c3430", "a0604a"), fine=2)
	for s in (-1, 1):
		m.beam((s * 0.3, -0.03, 1.05), (s * 0.4, 0.0, 0.66), 0.035, HIDE, bevel=0)
		m.tube([(s * 0.4, -0.06, 0.58, 0.018), (s * 0.4, 0.0, 0.7, 0.018), (s * 0.4, 0.06, 0.58, 0.018), (s * 0.4, 0.0, 0.57, 0.018), (s * 0.4, -0.06, 0.58, 0.018)], IRON, sides=5, rings=8)
		m.tube([(s * 0.1, 1.3, 1.37, 0.014), (s * 0.15, 1.0, 1.35, 0.014), (s * 0.14, 0.6, 1.36, 0.014), (s * 0.05, 0.3, 1.4, 0.014)], DARKNESS, sides=4, rings=6)
		m.ball(0.026, (s * 0.1, 1.3, 1.38), GOLD, fine=1)
		m.beam((s * 0.1, 1.28, 1.38), (s * 0.125, 1.02, 1.68), 0.022, HIDE, bevel=0)
	m.tube([(-0.11, 1.24, 1.44, 0.014), (0, 1.27, 1.51, 0.014), (0.11, 1.24, 1.44, 0.014)], HIDE, sides=5, rings=4)
	m.finish(FOLDER["mounts"], reach=0.6, angle=40)


def antlers(m, x, y, z, size, points=3):
	for s in (-1, 1):
		beam = [(s * x, y, z, 0.035 * size), (s * (x + 0.16 * size), y - 0.12 * size, z + 0.22 * size, 0.032 * size), (s * (x + 0.34 * size), y - 0.06 * size, z + 0.5 * size, 0.026 * size), (s * (x + 0.28 * size), y + 0.1 * size, z + 0.78 * size, 0.006)]
		m.tube(beam, ANTLER, sides=6, rings=8)
		for i in range(points):
			t = 0.18 + 0.26 * i
			from storybook_kit import along
			a = along(beam, t)
			m.tube([(*a[:3], 0.024 * size), (a[0] + s * 0.02 * size, a[1] + 0.13 * size, a[2] + 0.1 * size, 0.018 * size), (a[0] + s * 0.05 * size, a[1] + 0.15 * size, a[2] + 0.25 * size, 0.004)], ANTLER, sides=5, rings=5)


def deer(name, ridden=False):
	"""Slender and startled. The Elves ride a larger kind, with flowers in its antlers."""
	m = Model(name, 940 + ridden)
	hip = 0.85 if ridden else 0.72
	up = hip / 0.72
	skin = coat("9a5a34", "d89a5c", "f0dcc0", 0.6 * up, 1.3 * up) if not ridden else coat("a89478", "f0e2c4", "fff6e4", 0.7, 1.5)
	legs(m, hip, 0.43 * up, -0.43 * up, 0.12 * up, 0.055 * up, (("5c3828", "b87848") if not ridden else ("7c6c5c", "dccab0")), HOOF, bend=0.05)
	at = lambda y, z, r: (0, y * up, z * up, r * up)
	m.clump([at(-0.43, 0.95, 0.23), at(-0.15, 0.9, 0.215), at(0.15, 0.9, 0.22), at(0.42, 0.96, 0.225), at(0.55, 1.14, 0.14), at(0.64, 1.32, 0.11), at(0.71, 1.48, 0.1)], skin, 460, voxel=0.045, rough=0.015)
	m.clump([at(0.73, 1.54, 0.115), at(0.83, 1.49, 0.085), at(0.93, 1.43, 0.06)], skin, 150, voxel=0.03, rough=0.0)
	m.ball((0.04 * up, 0.035 * up, 0.032 * up), at(0.985, 1.435, 0)[:3], DARKNESS, fine=1)
	eyes(m, 0.095 * up, 0.79 * up, 1.57 * up, 0.032 * up)
	for s in (-1, 1):
		m.tube([(s * 0.09 * up, 0.68 * up, 1.6 * up, 0.035 * up), (s * 0.2 * up, 0.64 * up, 1.66 * up, 0.055 * up), (s * 0.31 * up, 0.6 * up, 1.68 * up, 0.005)], skin, sides=6, rings=5, flat=0.5)
	antlers(m, 0.05 * up, 0.7 * up, 1.64 * up, 0.72 if not ridden else 0.95, 2 if not ridden else 3)
	m.ball((0.07 * up, 0.06 * up, 0.1 * up), (0, -0.66 * up, 1.0 * up), "fff8ea", fine=2, turn=(-25, 0, 0))
	if not ridden:
		for i in range(18):
			s = -1 if i % 2 else 1
			y = -0.5 + 0.055 * i
			m.ball((0.012, 0.03, 0.026), (s * (0.19 + 0.012 * math.sin(i * 3)), y, 1.02 + 0.05 * math.sin(i * 1.7)), "fff0d8", fine=1)
	else:
		m.ball((0.15, 0.13, 0.2), (0, 0.68, 1.28), "fffaf0", fine=2, rough=0.25, grain=2.5)
		for i in range(9):
			a = TAU * i / 9
			m.ball(0.035, (math.cos(a) * 0.16, 0.72 + math.sin(a) * 0.12, 1.52), ("ffb0cc", "ffe08a", "b8c8ff")[i % 3], fine=1)
		cloth(m, lambda u, v: Vector((math.cos(math.pi * (v * 1.2 - 0.1)) * (0.29 + 0.03 * abs(2 * v - 1)), -0.34 + 0.6 * u, 1.05 + math.sin(math.pi * (v * 1.2 - 0.1)) * 0.27 - 0.14 * max(0, abs(2 * v - 1) - 0.7) * 3)), 4, 10)
		m.clump([(0, -0.25, 1.33, 0.13), (0, -0.05, 1.29, 0.12), (0, 0.12, 1.33, 0.1)], ("3c6a4c", "88b070"), 90, voxel=0.045, rough=0.0)
		for s in (-1, 1):
			m.tube([(s * 0.3, -0.25, 1.0, 0.02), (s * 0.32, -0.05, 0.88, 0.02), (s * 0.3, 0.18, 1.0, 0.02)], GOLD, sides=5, rings=6)
	m.finish(FOLDER["mounts" if ridden else "beasts"], reach=0.5, angle=40)


def wolf(name, kind="grey"):
	"""Lean, with a ruff. Of the ridden kind, twice the wolf."""
	m = Model(name, 950)
	big = kind == "ridden"
	hip = 0.6 if big else 0.45
	k = hip / 0.45
	low, high, belly, dark = {"grey": ("4c5064", "a4aab8", "d8dae0", ("3a3c4e", "6c7084")), "ridden": ("3e3a40", "8a7e7c", "b8a89c", ("2c282e", "5c5254")), "spirit": ("6cc4d4", "e4ffff", "ffffff", ("5cb0c8", "b8f0f4"))}[kind]
	skin = coat(low, high, belly, 0.3 * k, 0.85 * k, dark[0])
	legs(m, hip, 0.38 * k, -0.38 * k, 0.13 * k, 0.05 * k, (low, high), dark, paws=True, bend=0.07 * k)
	at = lambda y, z, r: (0, y * k, z * k, r * k)
	m.clump([at(-0.4, 0.58, 0.16), at(-0.12, 0.56, 0.155), at(0.15, 0.58, 0.19), at(0.36, 0.63, 0.2), at(0.52, 0.75, 0.15), at(0.6, 0.86, 0.13)], skin, 400, voxel=0.035 * k, rough=0.035, grain=5)
	m.clump([at(0.64, 0.9, 0.135), at(0.76, 0.87, 0.085), at(0.86, 0.84, 0.062), at(0.94, 0.825, 0.05)], skin, 190, voxel=0.024 * k, rough=0.0)
	m.ball((0.03 * k, 0.025 * k, 0.025 * k), at(0.99, 0.845, 0)[:3], DARKNESS, fine=1)
	# A ruff of fur, in points.
	for i in range(13):
		a = TAU * i / 13
		c, s = math.cos(a), math.sin(a)
		m.tube([(c * 0.12 * k, 0.55 * k, (0.8 + s * 0.12) * k, 0.06 * k), (c * 0.2 * k, 0.43 * k, (0.72 + s * 0.2) * k, 0.055 * k), (c * 0.24 * k, 0.26 * k, (0.66 + s * 0.23) * k, 0.004)], skin, sides=5, rings=4)
	for i in range(6):
		m.tube([(0, (0.3 - 0.13 * i) * k, (0.77 - 0.018 * i) * k, 0.045 * k), (0, (0.2 - 0.13 * i) * k, (0.83 - 0.02 * i) * k, 0.004)], dark, sides=5, rings=2)
	ears(m, 0.075 * k, 0.6 * k, 0.99 * k, 0.15 * k, 0.045 * k, dark, ("b08078", "dcb0a0"), 10, 0.1)
	if kind == "grey":
		eyes(m, 0.07 * k, 0.755 * k, 0.935 * k, 0.019 * k, "ffd23a", True)
	else:
		eyes(m, 0.07 * k, 0.755 * k, 0.935 * k, 0.024 * k, FLAME if big else "ffffff", True)
	for s in (-1, 1):
		m.tube([(s * 0.03 * k, 0.92 * k, 0.8 * k, 0.009 * k), (s * 0.03 * k, 0.925 * k, 0.755 * k, 0.001)], BONE, sides=4, rings=1)
	m.tube([(*at(-0.5, 0.64, 0.05),), (*at(-0.68, 0.6, 0.085),), (*at(-0.85, 0.48, 0.095),), (*at(-0.98, 0.42, 0.01),)], skin, sides=7, rings=8, rough=0.12)
	if big:
		cloth(m, lambda u, v: Vector((math.cos(math.pi * v) * 0.24, -0.3 + 0.5 * u, 0.76 + math.sin(math.pi * v) * 0.23)), 3, 8)
		m.clump([(0, -0.2, 0.99, 0.1), (0, 0.05, 0.98, 0.09)], HIDE, 60, voxel=0.045, rough=0.0)
	m.finish(FOLDER["mounts" if big else "beasts"], reach=0.45, angle=40)


def boar(name):
	"""Mostly shoulders, and in a bad mood."""
	m = Model(name, 960)
	skin = coat("5a3a34", "9c6a50", "8a5c48", 0.3, 1.0, "3c2628")
	legs(m, 0.36, 0.34, -0.36, 0.15, 0.06, ("3c2626", "7c5042"), HOOF, bend=0.04)
	m.clump([(0, -0.38, 0.56, 0.23), (0, -0.1, 0.58, 0.25), (0, 0.2, 0.64, 0.28), (0, 0.42, 0.6, 0.235), (0, 0.6, 0.54, 0.18)], skin, 400, voxel=0.045, rough=0.03, grain=4)
	m.clump([(0, 0.62, 0.54, 0.17), (0, 0.76, 0.47, 0.115), (0, 0.88, 0.43, 0.085)], skin, 120, voxel=0.035, rough=0.0)
	m.lathe([(0.08, 0.0), (0.095, 0.035), (0.08, 0.05)], ("c08078", "ecb8a8"), sides=9, at=(0, 0.93, 0.42), turn=(-85, 0, 0), stretch=(1.0, 0.85))
	for s in (-1, 1):
		m.ball((0.016, 0.01, 0.022), (s * 0.03, 0.985, 0.425), DARKNESS, fine=1)
		m.tube([(s * 0.075, 0.8, 0.39, 0.028), (s * 0.15, 0.86, 0.4, 0.025), (s * 0.165, 0.88, 0.5, 0.018), (s * 0.13, 0.86, 0.58, 0.003)], BONE, sides=6, rings=6)
	eyes(m, 0.115, 0.7, 0.62, 0.02, "ffb03c", True)
	ears(m, 0.11, 0.54, 0.68, 0.16, 0.055, skin, ("b07868", "d8a090"), 38)
	for i in range(9):
		y, z = 0.56 - 0.115 * i, 0.8 + 0.1 * math.sin(math.pi * min(1, (i + 1.5) / 6)) - 0.018 * i
		m.tube([(0, y, z - 0.05, 0.06), (0, y - 0.05, z + 0.06, 0.045), (0, y - 0.13, z + 0.13, 0.004)], ("2c1c20", "6c4438"), sides=5, rings=3)
	m.tube([(0, -0.58, 0.66, 0.025), (0.04, -0.68, 0.62, 0.02), (-0.02, -0.72, 0.52, 0.016), (0.0, -0.74, 0.46, 0.03), (0, -0.74, 0.4, 0.004)], skin, sides=5, rings=8)
	m.finish(FOLDER["beasts"], reach=0.5, angle=40)


def spider(name, brood=False):
	"""Too many knees. The mother of them carries her eggs."""
	m = Model(name, 970 + brood)
	low, high, sign = ("3a2c3c", "7c6478", ("c8702c", "ffb85c")) if not brood else ("2c1e2e", "6a3c54", ("a81c38", "ff5c6c"))
	for i in range(8):
		s = -1 if i < 4 else 1
		a = (i % 4 - 1.5)
		m.moving("LEG_A" if (i + (s > 0)) % 2 else "LEG_B", 0.35, 0.0, 0.7)
		foot = Vector((s * (0.74 - abs(a) * 0.05), -a * 0.5 + 0.08, 0.0))
		knee = Vector((s * 0.45, -a * 0.32 + 0.08, 0.62))
		shin = Vector((s * 0.68, -a * 0.45 + 0.08, 0.34))
		m.tube([(s * 0.1, -a * 0.1 + 0.1, 0.34, 0.05), (*(Vector((s * 0.1, -a * 0.1 + 0.1, 0.34)).lerp(knee, 0.6)), 0.052), (*knee, 0.042)], (low, high), sides=6, rings=5)
		m.ball(0.05, knee, sign, fine=1)
		m.tube([(*knee, 0.04), (*shin, 0.034), (*foot, 0.006)], (low, high), sides=6, rings=5)
	m.moving()
	m.clump([(0, 0.05, 0.36, 0.17), (0, 0.22, 0.37, 0.145)], coat(low, high, None, 0.2, 0.55), 130, voxel=0.045, rough=0.03, grain=5)
	m.clump([(0, -0.22, 0.48, 0.22), (0, -0.44, 0.54, 0.29), (0, -0.62, 0.5, 0.2)], coat(low, high, None, 0.25, 0.85), 260, voxel=0.055, rough=0.04, grain=5)
	for i, r in enumerate((0.05, 0.075, 0.055, 0.035)):
		y = -0.24 - 0.13 * i
		m.ball((r, r * 0.9, 0.03), (0, y, 0.72 + 0.115 * math.sin(math.pi * (i + 0.6) / 3.6)), sign, fine=1)
	for s in (-1, 1):
		for x, y, z, r in ((0.045, 0.35, 0.42, 0.035), (0.1, 0.31, 0.45, 0.026), (0.05, 0.3, 0.49, 0.02)):
			m.ball(r, (s * x, y, z), FLAME if not brood else "ff6a3a", fine=1, glow=True)
		m.moving("ARM", 0.3, 0.2, 0.8)
		m.tube([(s * 0.06, 0.3, 0.33, 0.045), (s * 0.085, 0.38, 0.27, 0.035), (s * 0.05, 0.4, 0.14, 0.004)], BONE, sides=6, rings=4)
		m.moving()
	if brood:
		for i in range(11):
			a = TAU * i / 11
			m.ball(0.085 - 0.01 * (i % 3), (math.cos(a) * 0.2, -0.5 + math.sin(a) * 0.17, 0.78 + 0.05 * (i % 2)), ("d8ccc0", "fffaf0"), fine=1)
	else:
		for i in range(10):
			a = TAU * i / 10
			m.tube([(math.cos(a) * 0.2, -0.45 + math.sin(a) * 0.2, 0.72, 0.02), (math.cos(a) * 0.3, -0.5 + math.sin(a) * 0.28, 0.82, 0.002)], (low, high), sides=4, rings=1)
	m.finish(FOLDER["beasts"], reach=0.5, angle=40)


def guardian(name):
	"""Boulders that remember being a man, with moss on them and an old light inside."""
	m = Model(name, 980)
	rock = lambda middle, normal: mix(mix(rgb("5c6278"), rgb("b4b4bc"), middle.z / 2.3), rgb("7ca048"), rise(0.55, 0.9, normal.z) * 0.75)

	def boulder(at, size, n=90, turn=0):
		made = [(at[0], at[1], at[2], size), (at[0] + size[0] * 0.25, at[1] - size[1] * 0.2, at[2] + size[2] * 0.2, tuple(s * 0.8 for s in size))]
		m.clump(made, rock, n, voxel=0.09, rough=0.16, grain=2.2)
	for s, part in ((-1, "LEG_A"), (1, "LEG_B")):
		m.moving(part, 0.8, 0.0, 0.5)
		boulder((s * 0.34, 0.0, 0.55), (0.23, 0.24, 0.3), 70)
		boulder((s * 0.36, 0.06, 0.16), (0.27, 0.32, 0.18), 60)
	m.moving()
	boulder((0, 0, 1.3), (0.58, 0.4, 0.46), 170)
	boulder((-0.05, -0.1, 1.68), (0.5, 0.34, 0.26), 110)
	boulder((0, 0.2, 2.0), (0.22, 0.22, 0.24), 80)
	for s in (-1, 1):
		m.ball((0.05, 0.03, 0.035), (s * 0.1, 0.44, 2.03), FLAME, fine=1, glow=True)
	for a, b in (((-0.2, 0.43, 1.5), (0.0, 0.46, 1.3)), ((0.0, 0.46, 1.3), (0.2, 0.42, 1.48)), ((0.0, 0.46, 1.3), (0.02, 0.44, 1.05))):
		m.beam(a, b, 0.07, FLAME, bevel=0, glow=True)
	boulder((-0.78, 0.02, 1.35), (0.22, 0.24, 0.3), 70)
	boulder((-0.88, 0.16, 0.75), (0.27, 0.29, 0.38), 90)
	m.moving("ARM", 1.6, 0.0, 1.5)
	boulder((0.78, 0.02, 1.35), (0.22, 0.24, 0.3), 70)
	boulder((0.9, 0.18, 0.72), (0.3, 0.32, 0.4), 90)
	m.moving()
	for x, y, z in ((-0.3, -0.15, 2.0), (0.28, 0.05, 1.96), (-0.75, 0.0, 1.72)):
		m.ball((0.15, 0.15, 0.1), (x, y, z), ("4c7838", "a0cc58"), fine=2, rough=0.4, grain=2)
	m.tube([(0.2, -0.1, 1.98, 0.03), (0.24, -0.12, 2.2, 0.022), (0.3, -0.1, 2.36, 0.01)], ("6a4630", "a9774c"), sides=5, rings=3)
	m.ball((0.15, 0.15, 0.12), (0.31, -0.1, 2.42), ("4c8848", "b0dc70"), fine=2, rough=0.4, grain=2.5)
	m.finish(FOLDER["beasts"], reach=0.7, angle=35)


# The deep woods and the deep sea -----------------------------------------------------------------------------------------
def mossed(low, high, moss=("4c7838", "98c850"), z0=0.4, z1=2.2, share=0.85):
	"""A hide that the woods have grown over, from above."""
	def paint(middle, normal):
		patch = 0.5 + 0.5 * math.sin(middle.x * 7.1 + 1.3) * math.cos(middle.y * 5.3)
		colour = mix(rgb(low), rgb(high), (middle.z - z0) / (z1 - z0))
		green = mix(rgb(moss[0]), rgb(moss[1]), rise(0.3, 1.0, normal.z))
		return mix(colour, green, rise(0.25, 0.65, normal.z * 0.8 + patch * 0.25) * share)
	return paint


def mossback(name):
	"""As big as a hut, and older than the trees around it. It has slept for so long that a sapling grows on it."""
	m = Model(name, 990)
	skin = mossed("3c2c2e", "7c5c48")
	legs(m, 0.95, 0.78, -0.72, 0.5, 0.2, ("33262a", "6e5244"), ("2c2228", "4c3c40"), paws=True, bend=0.1)
	for x, y, part in ((-0.5, 0.78, "LEG_A"), (0.5, 0.78, "LEG_B"), (-0.5, -0.72, "LEG_B"), (0.5, -0.72, "LEG_A")):
		m.moving(part, 0.95, y, 0.6)
		for i in (-1, 0, 1):
			m.tube([(x + i * 0.11, y + 0.3, 0.13, 0.045), (x + i * 0.13, y + 0.46, 0.12, 0.035), (x + i * 0.13, y + 0.56, 0.01, 0.003)], BONE, sides=5, rings=3)
	m.moving()
	m.clump([(0, -0.85, 1.2, 0.58), (0, -0.35, 1.32, 0.66), (0, 0.2, 1.48, 0.74), (0, 0.66, 1.5, 0.66), (0, 0.98, 1.36, 0.5)], skin, 620, voxel=0.1, rough=0.09, grain=3)
	m.clump([(0, 1.1, 1.38, 0.43), (0, 1.38, 1.28, 0.34), (0, 1.62, 1.16, 0.25), (0, 1.78, 1.12, 0.19)], skin, 260, voxel=0.07, rough=0.03)
	m.ball((0.11, 0.08, 0.08), (0, 1.97, 1.2), DARKNESS, fine=1)
	# The lower jaw, and what is in it.
	m.clump([(0, 1.4, 1.02, 0.2), (0, 1.66, 0.94, 0.14)], ("33262a", "5c4440"), 90, voxel=0.06, rough=0.0)
	for s in (-1, 1):
		m.tube([(s * 0.13, 1.76, 0.96, 0.045), (s * 0.19, 1.84, 1.12, 0.035), (s * 0.17, 1.86, 1.3, 0.004)], BONE, sides=6, rings=4)
		m.tube([(s * 0.22, 1.55, 0.98, 0.035), (s * 0.27, 1.58, 1.16, 0.003)], BONE, sides=5, rings=2)
		# Roots for antlers.
		m.tube([(s * 0.24, 1.12, 1.7, 0.1), (s * 0.5, 1.1, 1.98, 0.08), (s * 0.78, 1.22, 2.12, 0.06), (s * 0.98, 1.46, 2.34, 0.01)], ("4a3430", "9a7454"), sides=6, rings=8, rough=0.1)
		m.tube([(s * 0.52, 1.1, 2.0, 0.06), (s * 0.56, 0.96, 2.3, 0.045), (s * 0.74, 0.9, 2.56, 0.006)], ("4a3430", "9a7454"), sides=5, rings=5, rough=0.1)
		m.tube([(s * 0.78, 1.22, 2.12, 0.045), (s * 1.0, 1.1, 2.32, 0.03), (s * 1.08, 1.06, 2.5, 0.004)], ("4a3430", "9a7454"), sides=5, rings=4, rough=0.1)
		m.ball((0.13, 0.13, 0.1), (s * 0.99, 1.44, 2.36), ("4c8848", "b0dc70"), fine=2, rough=0.4, grain=2.5)
	eyes(m, 0.235, 1.46, 1.45, 0.055, "ffcf4a", True)
	# Plates of stone down the back, toadstools, and the sapling.
	for i in range(6):
		y = 0.75 - 0.3 * i
		z = 2.12 - 0.045 * i * i * 0.6
		for s in (-1, 1):
			m.ball((0.2, 0.17, 0.2), (s * (0.3 + 0.04 * (i % 2)), y, z - 0.1), ("6a6a7c", "b8b8bc"), fine=1, rough=0.35, grain=2)
	for x, y, z, r in ((0.55, -0.15, 1.72, 0.12), (0.62, 0.05, 1.66, 0.09), (-0.52, 0.45, 1.98, 0.11), (-0.5, -0.75, 1.52, 0.13)):
		m.lathe([(0.035, -0.1), (0.03, 0.12)], ("e8dcc8", "fffaf0"), sides=6, at=(x, y, z))
		m.lathe([(r, 0.0), (r * 0.75, r * 0.55), (0.01, r * 0.85)], ("b83a3c", "f0705c"), sides=8, at=(x, y, z + 0.1))
	m.tube([(0.05, -0.5, 1.8, 0.07), (0.0, -0.55, 2.2, 0.05), (0.08, -0.52, 2.6, 0.03)], ("6a4630", "a9774c"), sides=6, rings=5)
	m.clump([(0.08, -0.52, 2.75, 0.34), (-0.18, -0.6, 2.6, 0.24), (0.3, -0.42, 2.6, 0.22), (0.1, -0.5, 3.02, 0.2)], ("3c7844", "a4d85c"), 150, voxel=0.08, rough=0.12, grain=3)
	for i in range(7):
		a = TAU * i / 7
		m.tube([(math.cos(a) * 0.5, 0.3 + math.sin(a) * 0.9, 1.05, 0.05), (math.cos(a) * 0.56, 0.3 + math.sin(a) * 0.95, 0.62 + 0.1 * (i % 3), 0.005)], ("5c8840", "9cc858"), sides=4, rings=3)
	m.ball((0.16, 0.14, 0.14), (0, -1.38, 1.3), skin, fine=2)
	m.finish(FOLDER["beasts"], reach=0.8, angle=38)


def hollow_hart(name):
	"""A stag that died in the woods and was not told. Something green burns between its ribs."""
	m = Model(name, 991)
	glow = "7cffb0"
	hide = coat("2c3038", "6c7480", "4c5460", 1.0, 2.0, "20242c")
	legs(m, 1.25, 0.55, -0.55, 0.22, 0.072, ("242830", "59626e"), HOOF, bend=0.1)
	m.clump([(0, 0.5, 1.5, 0.3), (0, 0.62, 1.68, 0.24), (0, 0.3, 1.58, 0.24)], hide, 220, voxel=0.06, rough=0.05, grain=4)
	m.clump([(0, -0.52, 1.48, 0.27), (0, -0.68, 1.42, 0.2), (0, -0.3, 1.58, 0.17)], hide, 180, voxel=0.06, rough=0.05, grain=4)
	# A spine and ribs, and what is in there.
	m.tube([(0, 0.4, 1.74, 0.07), (0, 0.0, 1.7, 0.06), (0, -0.45, 1.68, 0.07)], BONE, sides=6, rings=7, rough=0.15)
	for i in range(5):
		y = 0.3 - 0.13 * i
		for s in (-1, 1):
			m.tube([(s * 0.03, y, 1.7, 0.028), (s * 0.23, y + 0.02, 1.6, 0.028), (s * 0.24, y + 0.05, 1.38, 0.024), (s * 0.08, y + 0.08, 1.22, 0.008)], BONE, sides=5, rings=7)
	for x, y, z, r in ((0, 0.05, 1.45, 0.12), (0.03, 0.16, 1.5, 0.08), (-0.02, -0.1, 1.5, 0.075)):
		m.ball(r, (x, y, z), glow, fine=1, rough=0.25, glow=True)
	m.clump([(0, 0.66, 1.76, 0.17), (0, 0.82, 2.0, 0.13), (0, 0.9, 2.22, 0.12)], hide, 140, voxel=0.045, rough=0.05)
	# The skull.
	m.clump([(0, 0.92, 2.34, 0.145), (0, 1.06, 2.28, 0.105), (0, 1.22, 2.18, 0.075), (0, 1.36, 2.1, 0.06)], BONE, 190, voxel=0.032, rough=0.02)
	m.clump([(0, 1.05, 2.16, 0.05), (0, 1.26, 2.03, 0.04)], BONE, 50, voxel=0.03, rough=0.0)
	for s in (-1, 1):
		m.ball((0.045, 0.05, 0.05), (s * 0.108, 1.04, 2.35), DARKNESS, fine=1)
		m.ball(0.026, (s * 0.125, 1.07, 2.355), glow, fine=1, glow=True)
		m.ball((0.016, 0.03, 0.018), (s * 0.03, 1.4, 2.12), DARKNESS, fine=1)
		# Antlers like dead branches.
		root = Vector((s * 0.09, 0.9, 2.45))
		beam = [root, Vector((s * 0.34, 0.74, 2.72)), Vector((s * 0.62, 0.72, 3.02)), Vector((s * 0.66, 0.92, 3.38))]
		m.tube([(*p, r) for p, r in zip(beam, (0.05, 0.045, 0.034, 0.005))], ANTLER, sides=6, rings=9, rough=0.08)
		for base, tip in ((1, (0.3, 1.06, 2.96)), (1, (0.52, 0.5, 2.94)), (2, (0.52, 0.98, 3.3)), (2, (0.9, 0.64, 3.28)), (2, (0.86, 0.86, 3.12))):
			b, t = beam[base], Vector((s * tip[0], tip[1], tip[2]))
			m.tube([(*b, 0.032), (*b.lerp(t, 0.55), 0.024), (*t, 0.003)], ANTLER, sides=5, rings=4, rough=0.08)
		for at, drop in (((s * 0.48, 0.73, 2.86), 0.34), ((s * 0.68, 0.74, 3.1), 0.26), ((s * 0.3, 0.77, 2.68), 0.22)):
			m.tube([(at[0], at[1], at[2], 0.035), (at[0] + 0.02, at[1], at[2] - drop * 0.6, 0.03), (at[0], at[1] + 0.02, at[2] - drop, 0.003)], ("3c6444", "7cac64"), sides=4, rings=3)
	for i in range(9):
		a = math.pi * (0.1 + 0.8 * i / 8)
		m.tube([(math.cos(a) * 0.2, 0.68, 1.6 - math.sin(a) * 0.12, 0.05), (math.cos(a) * 0.22, 0.74, 1.3 - 0.06 * (i % 2), 0.035), (math.cos(a) * 0.2, 0.72, 1.06 - 0.1 * (i % 3), 0.004)], ("20242c", "4c5460"), sides=4, rings=4)
	tuft(m, [(0, -0.85, 1.5, 0.05), (0, -0.98, 1.36, 0.06), (0, -1.0, 1.14, 0.005)], ("20242c", "4c5460"))
	m.finish(FOLDER["beasts"], reach=0.6, angle=40)


def fenwyrm(name):
	"""Long, low and wet, with more legs than it needs, and a throat that swells before it spits."""
	m = Model(name, 992)
	skin = coat("1e4a50", "4cae94", "e8c878", 0.2, 1.0, "183840")
	dots = ("e0702c", "ffb454")
	for i, y in enumerate((0.95, 0.0, -0.95)):
		for s in (-1, 1):
			m.moving("LEG_A" if (i + (s > 0)) % 2 else "LEG_B", 0.5, y, 0.5)
			m.tube([(s * 0.28, y, 0.5, 0.15), (s * 0.62, y + 0.06, 0.56, 0.115), (s * 0.76, y + 0.1, 0.28, 0.08), (s * 0.8, y + 0.16, 0.06, 0.085)], ("1e4a50", "4cae94"), sides=7, rings=8)
			for k in (-1, 0, 1):
				m.tube([(s * 0.8 + k * 0.05, y + 0.18, 0.06, 0.035), (s * 0.82 + k * 0.12, y + 0.4 - abs(k) * 0.05, 0.03, 0.02)], ("183840", "3c8c80"), sides=5, rings=2)
	m.moving()
	m.clump([(0, 1.1, 0.58, 0.36), (0, 0.65, 0.6, 0.4), (0, 0.15, 0.6, 0.43), (0, -0.4, 0.58, 0.41), (0, -0.95, 0.54, 0.34), (0, -1.35, 0.48, 0.25)], skin, 520, voxel=0.07, rough=0.02)
	m.tube([(0, -1.35, 0.48, 0.25), (0.1, -1.9, 0.4, 0.18), (0.28, -2.35, 0.3, 0.12), (0.3, -2.8, 0.22, 0.01)], skin, sides=9, rings=12)
	m.clump([(0, 1.4, 0.78, 0.36), (0, 1.7, 0.86, 0.32), (0.13, 1.95, 0.82, 0.21), (-0.13, 1.95, 0.82, 0.21)], skin, 260, voxel=0.06, rough=0.0)
	m.clump([(0, 1.5, 0.55, 0.3), (0, 1.78, 0.6, 0.23)], ("d8b060", "ffecb0"), 120, voxel=0.06, rough=0.0)
	m.tube([(-0.3, 1.86, 0.74, 0.02), (-0.18, 2.1, 0.72, 0.02), (0.18, 2.1, 0.72, 0.02), (0.3, 1.86, 0.74, 0.02)], DARKNESS, sides=4, rings=9)
	for s in (-1, 1):
		m.ball((0.12, 0.12, 0.13), (s * 0.24, 1.72, 1.1), skin, fine=2)
		m.ball(0.085, (s * 0.29, 1.79, 1.13), "ffb02c", fine=2, glow=True)
		m.ball((0.02, 0.03, 0.065), (s * 0.35, 1.84, 1.14), DARKNESS, fine=1)
		m.tube([(s * 0.12, 2.06, 0.7, 0.025), (s * 0.13, 2.09, 0.56, 0.002)], BONE, sides=5, rings=2)
		# Gills like feathers.
		for k in range(4):
			a = 0.5 + 0.42 * k
			root = Vector((s * 0.3, 1.4, 0.86))
			tip = root + Vector((s * math.sin(a) * 0.55, -0.42, math.cos(a) * 0.55))
			m.tube([(*root, 0.05), (*root.lerp(tip, 0.5), 0.07), (*tip, 0.005)], ("b0345c", "ff7c8c"), sides=5, rings=4, flat=0.5)
	# A crest, and spots to warn whoever can read them.
	for i in range(13):
		y = 1.25 - 0.27 * i
		h = 0.34 * math.sin(math.pi * (i + 1.2) / 15)
		z = 0.98 if i < 8 else 0.98 - 0.11 * (i - 7)
		x = 0.0 if i < 10 else 0.05 * (i - 9)
		m.tube([(x, y, z - 0.08, 0.06), (x, y - 0.1, z + h * 0.6, 0.045), (x, y - 0.22, z + h, 0.004)], ("b0345c", "ff7c8c"), sides=4, rings=3, flat=0.4)
	for i in range(9):
		for s in (-1, 1):
			y = 1.0 - 0.28 * i
			m.ball((0.05, 0.085 - 0.02 * (i % 2), 0.07), (s * (0.36 if i < 6 else 0.33 - 0.05 * (i - 5)), y, 0.74 - 0.02 * (i % 3) - (0.03 * max(0, i - 5))), dots, fine=1)
	m.finish(FOLDER["beasts"], reach=0.7, angle=42)


def kraken_arm(name):
	"""One of many. It stands in the water and curls over forwards; the game turns it to the ship."""
	m = Model(name, 993)
	skin = coat("2c1838", "7c4878", None, 0.0, 6.0)
	path = [(0, 0, -2.5, 0.62), (0, 0.15, 0.4, 0.56), (0.12, 0.1, 2.6, 0.46), (0.05, 0.5, 4.6, 0.36), (-0.1, 1.5, 5.7, 0.27), (-0.1, 2.7, 5.5, 0.19), (0.05, 3.2, 4.6, 0.13), (0.12, 2.9, 3.9, 0.08), (0.1, 2.4, 3.9, 0.01)]
	m.tube(path, skin, sides=10, rings=34, rough=0.03)
	for i in range(13):
		t = i / 12
		k = min(int(t * 6), 5)
		f = t * 6 - k
		a, b = Vector(path[k + 1][:3]), Vector(path[min(k + 2, 8)][:3])
		at, r = a.lerp(b, f), path[k + 1][3] * (1 - f) + path[min(k + 2, 8)][3] * f
		way = (b - a).normalized()
		out = Vector((0, 1, 0)) - way * way.y
		out = (out.normalized() if out.length > 0.2 else Vector((0, 0, -1)))
		if way.z < 0.1:
			out = Vector((0, 0, -1)) - way * -way.z
			out.normalize()
		if way.z < -0.5:
			out = Vector((0, -1, 0))
		for s in (-1, 1):
			spot = at + out * r * 0.72 + Vector((s * r * 0.45, 0, 0))
			m.ball((r * 0.3, r * 0.3, r * 0.3), spot, ("e8a8b0", "ffe4dc"), fine=1)
	m.finish(FOLDER["beasts"], reach=0.8, angle=45)


def kraken_head(name):
	"""As much of it as anybody has seen and told about."""
	m = Model(name, 994)
	skin = coat("2c1838", "845080", None, 0.0, 4.0)
	m.clump([(0, 0, 0.2, 1.7), (0, -0.7, 1.3, 1.5), (0, -1.6, 2.3, 1.15), (0, -2.4, 3.1, 0.7), (0, -2.9, 3.6, 0.35)], skin, 560, voxel=0.22, rough=0.08, grain=1.5)
	for s in (-1, 1):
		m.ball((0.5, 0.42, 0.45), (s * 1.15, 0.85, 1.15), skin, fine=2)
		m.ball(0.34, (s * 1.28, 1.1, 1.2), "ffd23a", fine=2, glow=True)
		m.ball((0.3, 0.07, 0.07), (s * 1.38, 1.38, 1.24), DARKNESS, fine=1)
		for i in range(4):
			m.ball((0.16, 0.16, 0.06), (s * (0.5 + 0.1 * (i % 2)), -0.2 - 0.6 * i, 2.35 + 0.42 * i), ("e07c9c", "ffb8c0"), fine=1)
		m.tube([(s * 0.9, -2.0, 2.2, 0.2), (s * 1.9, -2.5, 2.9, 0.16), (s * 2.0, -3.0, 3.5, 0.02)], skin, sides=5, rings=6, flat=0.4)
	m.finish(FOLDER["beasts"], reach=0.9, angle=45)


def beast_lair(name):
	"""Rocks that lean on each other under roots, with bones in front. Nobody would mistake it for a good place to sleep."""
	m = Model(name, 995)
	rock = mossed("4c4a5c", "a09cab", z0=0.0, z1=3.0, share=0.9)
	def boulder(at, size, n=90):
		m.clump([(at[0], at[1], at[2], size), (at[0] + size[0] * 0.3, at[1] - size[1] * 0.2, at[2] + size[2] * 0.25, tuple(k * 0.8 for k in size))], rock, n, voxel=0.16, rough=0.2, grain=1.6)
	for s in (-1, 1):
		boulder((s * 1.75, 0.0, 0.9), (0.85, 1.1, 1.15), 130)
		boulder((s * 1.6, 1.1, 0.5), (0.6, 0.6, 0.7), 80)
		boulder((s * 2.45, -0.6, 0.45), (0.7, 0.8, 0.6), 80)
	boulder((0, -0.9, 1.3), (1.5, 0.9, 1.3), 150)
	boulder((0.1, 0.1, 2.35), (1.75, 1.2, 0.6), 170)
	m.ball((1.05, 0.5, 1.1), (0, -0.1, 0.75), DARKNESS, fine=2)
	bark = ("4a3430", "96704e")
	for x, tip in ((-1.5, (-1.25, 1.5)), (-0.6, (-0.5, 1.2)), (0.5, (0.75, 1.3)), (1.4, (1.9, 1.7))):
		m.tube([(x * 0.5, -0.5, 2.95, 0.17), (x * 0.9, 0.7, 2.75, 0.13), (x, 1.15, 1.9, 0.1), (tip[0], tip[1], 0.6, 0.075), (tip[0] * 1.15, tip[1] + 0.3, -0.05, 0.05)], bark, sides=6, rings=12, rough=0.12)
	m.tube([(0, -0.5, 2.7, 0.42), (0.1, -0.6, 3.6, 0.3), (-0.2, -0.5, 4.6, 0.2), (-0.7, -0.3, 5.4, 0.03)], bark, sides=8, rings=10, rough=0.12)
	m.tube([(0.05, -0.55, 3.9, 0.16), (0.7, -0.4, 4.6, 0.1), (1.3, -0.5, 5.0, 0.01)], bark, sides=6, rings=6, rough=0.12)
	m.tube([(-0.2, -0.5, 4.5, 0.1), (-0.1, -0.3, 5.1, 0.07), (0.2, -0.2, 5.5, 0.006)], bark, sides=5, rings=4, rough=0.12)
	# What is left of those who came before.
	for x, y, a in ((-0.9, 1.9, 0.4), (0.3, 1.75, 1.9), (0.9, 2.2, -0.5), (-0.2, 2.4, 1.1)):
		c, s = math.cos(a) * 0.3, math.sin(a) * 0.3
		m.tube([(x - c, y - s, 0.07, 0.075), (x - c * 0.7, y - s * 0.7, 0.07, 0.04), (x + c * 0.7, y + s * 0.7, 0.07, 0.04), (x + c, y + s, 0.07, 0.075)], BONE, sides=6, rings=6)
	m.ball((0.17, 0.2, 0.17), (0.55, 1.95, 0.15), BONE, fine=2)
	for s in (-1, 1):
		m.ball((0.045, 0.04, 0.05), (0.55 + s * 0.07, 2.12, 0.17), DARKNESS, fine=1)
	for i in range(4):
		x = -1.95 - 0.13 * i
		m.tube([(x, 1.7, -0.05, 0.03), (x - 0.05, 1.85, 0.45, 0.03), (x + 0.02, 1.75, 0.8 - 0.06 * i, 0.006)], BONE, sides=5, rings=5)
	for x, y, r in ((1.5, 1.75, 0.16), (1.75, 1.6, 0.11), (-1.3, 1.6, 0.13)):
		m.lathe([(0.05, 0.0), (0.04, 0.2)], ("e8dcc8", "fffaf0"), sides=6, at=(x, y, 0))
		m.lathe([(r, 0.0), (r * 0.75, r * 0.55), (0.01, r * 0.85)], ("7c4cb0", "c89cff"), sides=8, at=(x, y, 0.18))
	m.finish(FOLDER["graves"], reach=0.9, angle=38)


# What artillery leaves behind -----------------------------------------------------------------------------------------
def crater(name):
	"""A metre across to either side: dark earth, thrown up into a ragged rim, and clods all around."""
	m = Model(name, 996)
	m.lathe([(0.01, 0.05), (0.45, 0.045), (0.9, 0.07)], ("1e1712", "2c221a"), sides=14, rough=0.05)
	ring = [(math.cos(TAU * i / 12) * 0.95, math.sin(TAU * i / 12) * 0.95, 0.03 + 0.03 * math.sin(i * 2.6), 0.24 + 0.05 * math.sin(i * 4.1)) for i in range(13)]
	m.tube(ring, ("3c2e22", "80644a"), sides=6, rings=26, rough=0.14)
	for i in range(13):
		a = TAU * (i + 0.37 * math.sin(i * 5.1)) / 13
		r = 1.05 + 0.5 * abs(math.sin(i * 2.7))
		k = 0.07 + 0.08 * abs(math.sin(i * 3.9))
		m.ball((k, k * 0.9, k * 0.8), (math.cos(a) * r, math.sin(a) * r, k * 0.4), (("443528", "80644a"), ("6c6a72", "a8a4a8"))[i % 3 == 0], fine=1, rough=0.35, grain=2)
	m.finish(FOLDER["graves"], reach=0.5, angle=30)


def scar(name):
	"""Where a stone went into a wall: a dark hole with broken edges, looking along +y."""
	m = Model(name, 997)
	m.ball((0.62, 0.1, 0.55), (0, 0, 0), ("15131a", "211e28"), fine=2, rough=0.14, grain=3)
	for i in range(12):
		a = TAU * (i + 0.3 * math.sin(i * 4.3)) / 12
		r = 0.62 + 0.1 * math.sin(i * 2.9)
		k = 0.13 + 0.06 * abs(math.sin(i * 1.7))
		m.ball((k * 1.25, 0.12, k), (math.cos(a) * r, 0.03 + 0.03 * math.sin(i * 3.1), math.sin(a) * r * 0.9), ("78747e", "b8b2b4"), dye="stone", fine=1, rough=0.4, grain=2.5)
	for a, n in ((0.5, 0.7), (2.3, 0.8), (3.6, 0.6), (5.2, 0.9)):
		x, z = math.cos(a), math.sin(a)
		m.tube([(x * 0.6, 0.05, z * 0.55, 0.05), (x * (0.6 + n * 0.3) - z * 0.1, 0.045, z * (0.55 + n * 0.3) + x * 0.08, 0.035), (x * (0.6 + n * 0.6), 0.04, z * (0.55 + n * 0.6), 0.004)], ("15131a", "211e28"), sides=4, rings=5)
	m.finish(FOLDER["graves"], reach=0.4, angle=25)


def rubble_heap(name):
	"""What was in the hole."""
	m = Model(name, 998)
	for i in range(17):
		a = i * 2.4
		r = 0.17 * math.sqrt(i) * 1.35
		k = (0.3 - 0.011 * i) * (0.8 + 0.3 * abs(math.sin(i * 3.3)))
		m.ball((k * 1.2, k, k * 0.85), (math.cos(a) * r * 1.3, math.sin(a) * r * 0.8, max(k * 0.35, 0.3 - r * 0.35)), ("74707a", "b4aeb0"), dye="stone", fine=1, rough=0.42, grain=2.2, turn=(i * 31, i * 17, i * 47))
	m.finish(FOLDER["graves"], reach=0.4, angle=25)


MODELS = {
	"crater": crater, "scar": scar, "rubble_heap": rubble_heap,
	"mossback": mossback, "hollow_hart": hollow_hart, "fenwyrm": fenwyrm, "kraken_arm": kraken_arm, "kraken_head": kraken_head, "beast_lair": beast_lair,
	"horse": horse, "charger": lambda n: horse(n, True), "stag": lambda n: deer(n, True), "deer": deer, "boar": boar,
	"wolf": wolf, "spirit_wolf": lambda n: wolf(n, "spirit"), "cave_spiders": spider, "brood_mother": lambda n: spider(n, True), "stone_guardian": guardian,
	# For the Goblins, and named like the grey one.
	"mounts/wolf": lambda n: wolf("wolf", "ridden"),
}

if __name__ == "__main__":
	args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [os.getcwd()]
	FOLDER = {folder: os.path.join(args[0], OUT, folder) for folder in ("beasts", "mounts", "graves")}
	for folder in FOLDER.values():
		os.makedirs(folder, exist_ok=True)
	bpy.ops.wm.read_factory_settings(use_empty=True)
	for name in args[1:] or MODELS:
		MODELS[name](name)
