# The storybook look: low poly, but round and soft rather than blocky, sweet to look at and a little dark. Trees, stones,
# plants, a cottage, a camp, mountains and a castle. Run headless, or with the bpy module of PyPI:
#   blender -b --python art/blender/storybook.py -- <folder of the project> [names...]
# It writes art/models/storybook/<name>.glb. The people are in storybook_people.py, and the scene that shows them all
# is maps/storybook.tscn.
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
	sys.path.insert(0, HERE)

import bpy  # Before bmesh, which comes with it.
import bmesh
from mathutils import Vector, noise

from storybook_kit import TAU, Model, mix, rgb, rise

OUT = "art/models/storybook"
BARK = ("2c2433", "5d4a4c")
MOSS = "5b7a4a"


def mossy(stone, moss=MOSS, from_z=0.55):
	"""Moss where a stone faces up."""
	stone, moss = [rgb(s) for s in stone], rgb(moss)

	def paint(at, normal):
		under = mix(stone[0], stone[1], at.z * 0.8 + 0.1)
		return mix(under, moss, rise(from_z, from_z + 0.3, normal.z + 0.35 * noise.noise(at * 2.3)))
	return paint


def leafy(dark, light, low, high):
	"""Lighter where the sky reaches, warmer at the top."""
	dark, light = rgb(dark), rgb(light)

	def paint(at, normal):
		t = 0.5 * (at.z - low) / (high - low) + 0.38 * (normal.z * 0.5 + 0.5) + 0.2 * noise.noise(at * 0.9)
		return mix(dark, light, t)
	return paint


# Trees -----------------------------------------------------------------------------------------------------------------

def roots(m, count, radius, reach, paint):
	for i in range(count):
		a = TAU * (i + m.dice.uniform(-0.25, 0.25)) / count
		x, y = math.cos(a), math.sin(a)
		far = reach * m.dice.uniform(0.75, 1.2)
		m.tube([(x * radius * 0.3, y * radius * 0.3, radius * 2.1, radius * 0.5), (x * radius, y * radius, radius * 0.75, radius * 0.42),
			(x * far * 0.7, y * far * 0.7, 0.07, radius * 0.24), (x * far, y * far, -0.08, radius * 0.07)], paint, sides=6, rings=5)


# In matches there are three of each: for somebody who walks past, for the same one further away, and a smaller one for the
# view from above, where tall trees would hide too much.
CLOSE, FAR, ABOVE = "", "_far", "_above"


def oak(name, seed, dark, light, bark=BARK, scale=1.0, far=False):
	"""A crooked trunk with its crown in clouds."""
	m = Model(name, seed)
	d = m.dice
	m.tube([(0, 0, -0.2, 0.52), (0.05, 0.0, 0.5, 0.36), (-0.22, 0.1, 1.5, 0.3), (0.12, 0.02, 2.6, 0.27), (0.3, -0.05, 3.7, 0.2)],
		bark, sides=5 if far else 9, rings=4 if far else 11, twist=1.1, rough=0.0 if far else 0.07)
	if not far:
		roots(m, 6, 0.34, 1.05, bark)
	crown = []
	for i in range(6):
		a = TAU * i / 6 + d.uniform(-0.3, 0.3)
		out = d.uniform(1.15, 1.75)
		high = d.uniform(3.4, 4.5)
		end = (math.cos(a) * out, math.sin(a) * out, high)
		m.tube([(0.1, 0, 2.2 + 0.2 * (i % 3), 0.17), (end[0] * 0.5, end[1] * 0.5, high - 0.75, 0.12), (*end, 0.05)], bark, sides=3 if far else 6, rings=2 if far else 5)
		r = d.uniform(0.75, 1.05)
		crown.append((end[0] * 1.08, end[1] * 1.08, high + 0.1, (r * 1.1, r * 1.1, r * 0.78)))
		crown.append((end[0] * 0.55 + 0.1, end[1] * 0.55, high + 0.85, (r, r, r * 0.8)))
	crown.append((0.25, 0, 5.3, (1.15, 1.15, 0.85)))
	# Smaller clouds on the big ones.
	for x, y, z, r in crown[:]:
		for k in range(0 if far else 3):
			a, up = d.uniform(0, TAU), d.uniform(-0.25, 0.8)
			out = math.sqrt(1 - up * up)
			crown.append((x + math.cos(a) * out * r[0] * 0.8, y + math.sin(a) * out * r[1] * 0.8, z + up * r[2] * 0.8, r[0] * d.uniform(0.36, 0.5)))
	m.clump(crown, leafy(dark, light, 2.9, 6.1), 260 if far else 1500, voxel=0.1, rough=0.13, grain=2.4)
	m.finish(FOLDER, reach=1.5, scale=scale)


def skirt(m, z, radius, drop, points, paint, lean):
	"""One layer of a spruce: branches that sweep out, droop, and turn up at their tips."""
	mesh = bmesh.new()
	shift = m.dice.uniform(0, TAU)
	rows = [(0.1, 0.0), (0.45, 0.32), (0.78, 0.72), (1.0, 0.94)]
	loops = []
	for share, fall in rows:
		loop = []
		for k in range(points * 2):
			a = shift + TAU * k / (points * 2)
			tip = k % 2 == 0
			r = radius * share * (1.0 if tip else mix((1.0,), (0.66,), share)[0]) * m.dice.uniform(0.94, 1.06)
			low = drop * fall * (1.0 if tip else 0.8) - (0.07 * radius if tip and share == 1.0 else 0.0)
			loop.append(mesh.verts.new((math.cos(a) * r + lean[0] * share, math.sin(a) * r + lean[1] * share, z - low)))
		loops.append(loop)
	under = mesh.verts.new((0, 0, z - drop * 0.62))
	n = points * 2
	for a, b in zip(loops, loops[1:]):
		for k in range(n):
			j = (k + 1) % n
			if k % 2 == 0:
				mesh.faces.new((a[k], b[k], a[j]))
				mesh.faces.new((a[j], b[k], b[j]))
			else:
				mesh.faces.new((a[k], b[j], a[j]))
				mesh.faces.new((a[k], b[k], b[j]))
	for k in range(n):
		mesh.faces.new((loops[-1][(k + 1) % n], loops[-1][k], under))
	top = mesh.verts.new((0, 0, z + radius * 0.12))
	for k in range(n):
		mesh.faces.new((loops[0][k], loops[0][(k + 1) % n], top))
	m.add(mesh, paint(z, radius, drop))


def spruce(name, seed, dark, light, layers=7, height=7.3, wide=2.15, snow=False, scale=1.0, far=False, start=0.29, droop=0.8, bark=BARK):
	"""start is how far up its lowest branches grow: in matches one walks below them."""
	m = Model(name, seed)
	bend = m.dice.uniform(-0.25, 0.25)
	m.tube([(0, 0, -0.2, 0.3), (0, 0, 0.5, 0.19), (bend * 0.5, 0, height * 0.5, 0.12), (bend * 0.9, 0, height * (start + 0.06 if far else 0.9), 0.03)], bark, sides=5 if far else 7, rings=2 if far else 7)
	if not far:
		roots(m, 5, 0.2, 0.6, bark)

	def paint(z, radius, drop):
		def colour(at, normal):
			out = Vector((at.x, at.y)).length / radius
			green = mix(rgb(dark), rgb(light), 0.1 + 0.65 * out * out + 0.25 * z / height)
			if normal.z < 0:
				return mix(rgb(dark), (0.08, 0.1, 0.17), 0.45)
			if snow:
				return mix(green, rgb("dfe8f5"), rise(0.1, 0.45, 0.75 - abs(out - 0.55) + 0.5 * noise.noise(at * 2.1) - 0.15))
			return green
		return colour

	for i in range(layers):
		t = i / (layers - 1)
		z = height * (start + (0.98 - start) * t ** 0.9)
		r = wide * (1.0 - t) ** 0.9 + 0.34
		skirt(m, z, r, r * (droop + 0.35 * t) + 0.12 + 0.3 * t, max(5, (6 if far else 10) - i // 2), paint, (m.dice.uniform(-0.1, 0.1) * r + bend * t * 0.9, m.dice.uniform(-0.1, 0.1) * r))
	m.finish(FOLDER, reach=1.0, angle=35, scale=scale)


def dead_tree(name, seed, scale=1.0, far=False):
	m = Model(name, seed)
	bark = ("1f1b2b", "4a4258")
	m.tube([(0, 0, -0.2, 0.5), (0.1, 0, 0.6, 0.33), (-0.35, 0.1, 1.9, 0.27), (0.2, 0, 3.2, 0.2), (0.95, -0.1, 4.3, 0.13), (1.25, 0, 5.3, 0.03)],
		bark, sides=5 if far else 8, rings=5 if far else 14, twist=1.6, rough=0.08)
	if not far:
		roots(m, 7, 0.34, 1.35, bark)

	def branch(at, a, size, depth):
		x, y = math.cos(a) * size, math.sin(a) * size
		end = (at[0] + x, at[1] + y, at[2] + size * m.dice.uniform(0.35, 0.8))
		middle = (at[0] + x * 0.55, at[1] + y * 0.55, at[2] + size * m.dice.uniform(-0.05, 0.2))
		thick = 0.085 * size
		m.tube([(*at, thick), (*middle, thick * 0.75), (*end, 0.012 if depth == 0 else thick * 0.4)], bark, sides=3 if far else 5, rings=2 if far else 6)
		# A claw at its end.
		for k in range(2 if depth else 0):
			branch(end if k else middle, a + (0.9 if k else -0.8) * m.dice.uniform(0.6, 1.2), size * 0.55, depth - 1)
	for at, a, size in [((-0.25, 0.1, 2.1), 2.7, 1.5), ((0.0, 0, 2.8), 4.6, 1.25), ((0.4, 0, 3.5), 1.2, 1.3), ((0.8, -0.05, 4.0), -0.3, 1.2), ((1.0, 0, 4.5), 2.6, 0.9)]:
		branch(at, a, size, 1 if far else 2)
	m.finish(FOLDER, scale=scale)


def willow(name, seed, dark, light, scale=1.0, far=False):
	"""It leans over the water, and its branches hang down to it like hair."""
	m = Model(name, seed)
	d = m.dice
	bark = ("2c2a30", "6a665c")
	m.tube([(0, 0, -0.5, 0.55), (0.05, 0, 0.4, 0.4), (-0.25, 0.05, 1.3, 0.34), (0.15, 0, 2.5, 0.3), (0.75, 0.05, 3.5, 0.2)], bark, sides=5 if far else 9, rings=4 if far else 11, twist=1.3, rough=0.0 if far else 0.09)
	if not far:
		roots(m, 7, 0.38, 1.5, bark)
	crown = [(0.55, 0, 4.25, (1.35, 1.25, 0.6)), (-0.4, 0.35, 3.85, (0.95, 0.9, 0.5)), (1.35, -0.3, 3.8, (0.95, 0.9, 0.5)), (0.3, -0.85, 3.8, (0.9, 0.8, 0.45)), (0.7, 0.9, 3.85, (0.9, 0.8, 0.45))]
	for x, y, z, r in crown[1:]:
		m.tube([(0.1, 0, 2.3, 0.16), (x * 0.5 + 0.1, y * 0.5, z - 0.7, 0.11), (x, y, z - 0.1, 0.05)], bark, sides=3 if far else 6, rings=2 if far else 5)
	paint = leafy(dark, light, 0.6, 4.7)
	m.clump(crown, paint, 130 if far else 620, voxel=0.12, rough=0.14, grain=2.2)
	# Curtains, in two rings, each strand a flat ribbon that narrows.
	for ring, (count, out, low) in enumerate(((11 if far else 21, 2.05, 0.55), (0 if far else 13, 1.35, 1.5))):
		for i in range(count):
			a = TAU * (i + d.uniform(-0.3, 0.3)) / count
			r = out * d.uniform(0.82, 1.08)
			x, y = 0.5 + math.cos(a) * r, math.sin(a) * r * 0.92
			top, foot = d.uniform(3.7, 4.1), low + d.uniform(-0.3, 0.9)
			wide = d.uniform(0.16, 0.26) * (1.7 if far else 1.0)
			m.tube([(0.5 + (x - 0.5) * 0.72, y * 0.72, top + 0.15, wide * 0.8), (x, y, top - 0.45, wide), (x * 1.06, y * 1.06, (top + foot) / 2, wide * 0.72), (x * 1.04, y * 1.04, foot, 0.015)],
				paint, sides=4 if far else 5, rings=3 if far else 7, flat=0.45, rough=0.0 if far else 0.12)
	m.finish(FOLDER, reach=1.6, scale=scale)


def stilt_tree(name, seed, scale=1.0, far=False):
	"""It stands on its roots above the bog, with a hollow like a face, bare claws for branches, and rags of moss."""
	m = Model(name, seed)
	d = m.dice
	bark = ("1c1f22", "4b5046")
	moss = ("2f4630", "8aa05a")
	m.tube([(0, 0, 1.0, 0.3), (0.08, 0, 1.5, 0.44), (-0.2, 0.05, 2.3, 0.33), (0.22, 0, 3.3, 0.24), (-0.12, 0.05, 4.3, 0.15), (0.3, 0, 5.2, 0.03)], bark, sides=5 if far else 9, rings=5 if far else 14, twist=1.9, rough=0.0 if far else 0.1)
	for i in range(6 if far else 9):
		a = TAU * (i + d.uniform(-0.3, 0.3)) / (6 if far else 9)
		x, y, out = math.cos(a), math.sin(a), d.uniform(0.85, 1.5)
		m.tube([(x * 0.12, y * 0.12, 1.55, 0.13), (x * 0.42, y * 0.42, 1.3, 0.12), (x * out * 0.8, y * out * 0.8, 0.55, 0.085), (x * out, y * out, -0.7, 0.04)], bark, sides=4 if far else 6, rings=3 if far else 8, rough=0.0 if far else 0.06)
	if not far:
		for x in (-0.13, 0.13):
			m.ball((0.06, 0.06, 0.1), (x + 0.0, -0.37, 1.86), "07080a", fine=1)
		m.ball((0.1, 0.07, 0.15), (0.02, -0.38, 1.52), "07080a", fine=1)
	for i in range(7):
		a, z = i * 2.4, 2.3 + 0.36 * i
		size = 1.75 - 0.15 * i
		x, y = math.cos(a), math.sin(a)
		elbow = (x * size * 0.55, y * size * 0.55, z + 0.42)
		tip = (x * size, y * size, z + 0.2)
		m.tube([(0, 0, z - 0.1, 0.12), (*elbow, 0.08), (*tip, 0.045), (x * size * 1.12, y * size * 1.12, z - 0.25, 0.006)], bark, sides=3 if far else 5, rings=3 if far else 8)
		if not far:
			for turn in (-0.6, 0.7):
				c, s = math.cos(a + turn), math.sin(a + turn)
				m.tube([(*elbow, 0.05), (elbow[0] + c * 0.45, elbow[1] + s * 0.45, z + 0.62, 0.03), (elbow[0] + c * 0.8, elbow[1] + s * 0.8, z + 0.42, 0.004)], bark, sides=4, rings=4)
		for k in range(1 if far else 3): # Moss hangs from it.
			t = 0.5 + 0.22 * k
			long = d.uniform(0.5, 1.25)
			p = (x * size * t, y * size * t, z + 0.36)
			m.tube([(p[0], p[1], p[2], 0.07), (p[0] * 1.02, p[1] * 1.02, p[2] - long * 0.5, 0.1), (p[0] * 1.03, p[1] * 1.03, p[2] - long, 0.008)], moss, sides=4, rings=2 if far else 4, flat=0.5)
	m.finish(FOLDER, reach=1.4, scale=scale)


def lilies(name, seed):
	"""Pads flat on the water, with a pale flower. Its foot is the surface."""
	m = Model(name, seed)
	for i in range(6):
		a = i * 2.4
		r = 0.17 + 0.16 * i * 0.72
		size = m.dice.uniform(0.13, 0.24)
		x, y = math.cos(a) * r, math.sin(a) * r
		n, mesh = 9, bmesh.new()
		hub = mesh.verts.new((x, y, 0.012))
		turn = m.dice.uniform(0, TAU)
		rim = [mesh.verts.new((x + math.cos(turn + k * 5.6 / n) * size, y + math.sin(turn + k * 5.6 / n) * size, 0.022 + 0.008 * (k % 2))) for k in range(n + 1)]
		for k in range(n):
			mesh.faces.new((hub, rim[k], rim[k + 1]))
		m.add(mesh, ("3d6238", "93b558"))
	for ring, (count, out, high) in enumerate(((7, 0.085, 0.05), (5, 0.05, 0.085))):
		for k in range(count):
			a = TAU * k / count + ring
			m.ball((0.035, 0.018, 0.05), (0.1 + math.cos(a) * out, 0.05 + math.sin(a) * out, high), ("d6a8c4", "fff2f6"), fine=1, turn=(0, 0, math.degrees(a)))
	m.ball(0.025, (0.1, 0.05, 0.1), "ffcf5a", fine=1)
	m.finish(FOLDER, shade=0.25, reach=0.2, angle=30, ground=False)


# Stones and plants -----------------------------------------------------------------------------------------------------

STONE = ("39384d", "7d7c8c")


def boulder(name, seed, size):
	m = Model(name, seed)
	x, y, z = size
	balls = [(0, 0, z * 0.42, (x, y, z * 0.62)), (x * 0.5, -y * 0.25, z * 0.25, (x * 0.6, y * 0.65, z * 0.42)), (-x * 0.35, y * 0.3, z * 0.6, (x * 0.5, y * 0.5, z * 0.45))]
	m.clump(balls, mossy(STONE), 210, voxel=min(size) * 0.11, rough=min(size) * 0.34, grain=1.5 / max(size))
	for i in range(5):
		a = m.dice.uniform(0, TAU)
		r = m.dice.uniform(0.1, 0.22) * min(size)
		m.ball((r * 1.2, r, r * 0.8), (math.cos(a) * x * 1.3, math.sin(a) * y * 1.3, r * 0.3), mossy(STONE), fine=1, rough=0.35)
	m.finish(FOLDER, reach=max(size))


def rune_stone(name, seed):
	"""Leaning, old, and still awake."""
	m = Model(name, seed)
	balls = [(0, 0, 0.3, (0.55, 0.34, 0.6)), (0.05, 0, 1.0, (0.48, 0.27, 0.7)), (0.13, 0, 1.75, (0.36, 0.22, 0.62)), (0.2, 0, 2.25, (0.2, 0.17, 0.35))]
	m.clump(balls, mossy(STONE, from_z=0.45), 260, voxel=0.06, rough=0.16, grain=1.9)
	runes = [[(-0.1, -0.16), (-0.1, 0.16)], [(-0.1, 0.16), (0.09, 0.05)], [(-0.1, 0.03), (0.09, -0.08)]], \
		[[(0, -0.17), (0, 0.17)], [(0, 0.05), (-0.11, 0.16)], [(0, 0.05), (0.11, 0.16)]], \
		[[(-0.09, -0.15), (0.09, 0.15)], [(0.09, -0.15), (-0.09, 0.15)]]
	for i, rune in enumerate(runes):
		x, y, z = 0.03 + 0.05 * i, (-0.37, -0.315, -0.25)[i], 0.62 + 0.52 * i
		for a, b in rune:
			m.beam((x + a[0], y, z + a[1]), (x + b[0], y, z + b[1]), (0.035, 0.09), "8ff5e6", wobble=0, glow=True)
	m.finish(FOLDER)


def mushrooms(name, seed, cap=("7a3f9c", "d28af0"), glow="b9fff0"):
	m = Model(name, seed)
	for x, y, high, r in [(0, 0, 0.62, 0.3), (0.34, -0.1, 0.38, 0.2), (-0.27, -0.16, 0.27, 0.15), (0.1, -0.34, 0.17, 0.1), (-0.2, 0.22, 0.45, 0.19)]:
		tip = (x + m.dice.uniform(-0.12, 0.12), y + m.dice.uniform(-0.1, 0.1))
		m.tube([(x, y, -0.04, r * 0.32), (x * 0.9 + tip[0] * 0.1, y, high * 0.4, r * 0.2), (*tip, high, r * 0.2)], ("b9a9c9", "efe2f2"), sides=7, rings=5)
		lean = (m.dice.uniform(-14, 14), m.dice.uniform(-14, 14), 0)
		m.lathe([(r * 0.25, -0.02 * r), (r * 0.9, -0.1 * r)], glow, sides=11, at=(*tip, high), turn=lean, close=(False, False), glow=True)
		m.lathe([(r * 0.9, -0.1 * r), (r * 1.0, 0.02 * r), (r * 0.86, 0.34 * r), (r * 0.5, 0.6 * r), (r * 0.1, 0.7 * r)], cap, sides=11, at=(*tip, high),
			turn=lean, rough=0.03, close=(False, True))
		for i in range(5):
			a = TAU * i / 5 + 0.4
			out = r * (0.72 if i % 2 else 0.5)
			m.ball((r * 0.11, r * 0.11, r * 0.06), (tip[0] + math.cos(a) * out, tip[1] + math.sin(a) * out, high + r * (0.5 if i % 2 else 0.62)), "f7e9ff", fine=1)
	m.finish(FOLDER, reach=0.4)


def blade(m, at, a, long, wide, bow, paint, parts=4):
	"""A leaf that rises and bows over, folded along its middle."""
	mesh = bmesh.new()
	x, y = math.cos(a), math.sin(a)
	rows = []
	for i in range(parts + 1):
		t = i / parts
		out = bow * t * t
		up = long * (t - 0.28 * bow * t * t / max(long, 0.1))
		w = wide * (1.0 - t) ** 0.7 * (0.65 + 0.9 * t * (1 - t) * 2)
		middle = Vector((at[0] + x * out, at[1] + y * out, at[2] + up))
		side = Vector((-y, x, 0)) * w
		if i == parts:
			rows.append([mesh.verts.new(middle)])
		else:
			rows.append([mesh.verts.new(middle - side), mesh.verts.new(middle - Vector((x, y, 0)) * w * 0.5), mesh.verts.new(middle + side)])
	for a_row, b_row in zip(rows, rows[1:]):
		for k in range(2):
			if len(b_row) == 1:
				mesh.faces.new((a_row[k], a_row[k + 1], b_row[0]))
			else:
				mesh.faces.new((a_row[k], a_row[k + 1], b_row[k + 1], b_row[k]))
	m.add(mesh, paint)


def grass(name, seed, paint=("23424a", "7fae6a"), blades=9, long=0.42):
	m = Model(name, seed)
	for i in range(blades):
		a = TAU * i / blades + m.dice.uniform(-0.4, 0.4)
		r = m.dice.uniform(0.02, 0.12)
		size = long * m.dice.uniform(0.6, 1.15)
		blade(m, (math.cos(a) * r, math.sin(a) * r, -0.03), a, size, 0.03, size * m.dice.uniform(0.25, 0.75), paint, 3)
	m.finish(FOLDER, shade=0.5, reach=0.3, angle=20)


def fern(name, seed):
	m = Model(name, seed)
	for i in range(8):
		a = TAU * i / 8 + m.dice.uniform(-0.2, 0.2)
		long = m.dice.uniform(0.75, 1.05)
		x, y = math.cos(a), math.sin(a)
		for k in range(1, 9):
			t = k / 9
			at = (x * long * t * 0.95, y * long * t * 0.95, 0.03 + long * (1.15 * t - 0.95 * t * t) * 0.85)
			size = 0.34 * long * math.sin(math.pi * (0.12 + 0.86 * t)) ** 0.8
			for side in (-1, 1):
				blade(m, at, a + side * 1.05, size * 0.12, 0.045, size, ("1f4a47", "62a06b"), 2)
		m.tube([(0, 0, 0, 0.018), (x * long * 0.5, y * long * 0.5, 0.33 * long, 0.012), (x * long, y * long, 0.17 * long, 0.004)], "2c4a3c", sides=4, rings=5)
	m.finish(FOLDER, shade=0.6, reach=0.35, angle=20)


def bellflowers(name, seed, petals=("5b6fe0", "b7c4ff")):
	m = Model(name, seed)
	for i in range(5):
		a = TAU * i / 5 + 0.3
		long = m.dice.uniform(0.4, 0.68)
		x, y = math.cos(a), math.sin(a)
		tip = (x * long * 0.62, y * long * 0.62, long * 0.78)
		m.tube([(x * 0.03, y * 0.03, -0.02, 0.013), (x * long * 0.25, y * long * 0.25, long * 0.8, 0.011), (*tip, 0.008)], "35604f", sides=4, rings=5)
		m.lathe([(0.018, 0.0), (0.052, -0.035), (0.055, -0.085), (0.085, -0.13)], petals, sides=6, at=tip, close=(True, False), glow=True)
		m.lathe([(0.085, -0.13), (0.03, -0.05)], petals[1], sides=6, at=tip, close=(False, True), glow=True)
	for i in range(6):
		blade(m, (0, 0, -0.02), i * 1.1, 0.26, 0.032, 0.2, ("23424a", "5f9a68"), 3)
	m.finish(FOLDER, shade=0.4, reach=0.2, angle=30)


def bush(name, seed, dark="1d3c46", light="5d9670", berries="ff7a8a"):
	m = Model(name, seed)
	balls = [(math.cos(i * 1.3) * 0.42, math.sin(i * 1.3) * 0.38, 0.28 + 0.13 * (i % 3), m.dice.uniform(0.26, 0.42)) for i in range(7)]
	m.clump(balls, leafy(dark, light, 0, 0.95), 620, voxel=0.045, rough=0.07, grain=4.5)
	for i in range(11):
		a, z = m.dice.uniform(0, TAU), m.dice.uniform(0.3, 0.75)
		m.ball(0.042, (math.cos(a) * 0.68, math.sin(a) * 0.64, z), berries, fine=1)
	m.finish(FOLDER, reach=0.5)


# What grows all over a map, so with few facets --------------------------------------------------------------------------

def tuft(name, seed, paint=("2c5548", "8fbf6e"), blades=8, long=0.46, wide=0.06):
	m = Model(name, seed)
	for i in range(blades):
		a = TAU * i / blades + m.dice.uniform(-0.4, 0.4)
		r = m.dice.uniform(0.02, 0.16)
		size = long * m.dice.uniform(0.6, 1.15)
		blade(m, (math.cos(a) * r, math.sin(a) * r, -0.03), a, size, wide, size * m.dice.uniform(0.3, 0.8), paint, 2)
	m.finish(FOLDER, shade=0.4, reach=0.3, angle=20)


def small_fern(name, seed):
	m = Model(name, seed)
	for i in range(7):
		a = TAU * i / 7 + m.dice.uniform(-0.2, 0.2)
		long = m.dice.uniform(0.6, 0.85)
		x, y = math.cos(a), math.sin(a)
		for k in range(1, 6):
			t = k / 6
			at = (x * long * t, y * long * t, 0.05 + long * (1.5 * t - 1.25 * t * t))
			size = 0.42 * long * math.sin(math.pi * (0.16 + 0.8 * t)) ** 0.8
			for side in (-1, 1):
				blade(m, at, a + side * 0.95, size * 0.1, 0.085, size, ("1f4a47", "6cb074"), 1)
	m.finish(FOLDER, shade=0.5, reach=0.35, angle=20)


def small_bush(name, seed, dark="1d4246", light="6aa870", berries="ff7a8a"):
	m = Model(name, seed)
	balls = [(0, 0, 0.4, 0.45)] + [(math.cos(i * 1.26) * 0.4, math.sin(i * 1.26) * 0.36, 0.25 + 0.1 * (i % 3), m.dice.uniform(0.26, 0.38)) for i in range(5)]
	m.clump(balls, leafy(dark, light, 0, 0.95), 170, voxel=0.06, rough=0.06, grain=4.5)
	for i in range(7):
		a, z = m.dice.uniform(0, TAU), m.dice.uniform(0.3, 0.7)
		m.ball(0.05, (math.cos(a) * 0.66, math.sin(a) * 0.62, z), berries, fine=1)
	m.finish(FOLDER, reach=0.5)


def flowers(name, seed, petals, heart="ffd76a"):
	"""Round faces on thin stems, looking up every which way."""
	m = Model(name, seed)
	for i in range(6):
		a = TAU * i / 6 + m.dice.uniform(-0.3, 0.3)
		out, high = m.dice.uniform(0.08, 0.32), m.dice.uniform(0.24, 0.42)
		x, y = math.cos(a) * out, math.sin(a) * out
		m.tube([(x * 0.4, y * 0.4, -0.02, 0.012), (x, y, high, 0.01)], "3c6e52", sides=3, rings=1)
		lean = (m.dice.uniform(-28, 28), m.dice.uniform(-28, 28), 0)
		m.lathe([(0.02, -0.02), (0.1, 0.012), (0.03, 0.02)], petals, sides=6, at=(x, y, high), turn=lean, close=(True, False))
		m.ball((0.034, 0.034, 0.022), (x, y, high + 0.02), heart, fine=1)
	for i in range(5):
		blade(m, (0, 0, -0.02), i * 1.26, 0.2, 0.05, 0.16, ("2c5548", "7fb56c"), 2)
	m.finish(FOLDER, shade=0.3, reach=0.2, angle=30)


def small_bells(name, seed):
	m = Model(name, seed)
	for i in range(5):
		a = TAU * i / 5 + 0.3
		long = m.dice.uniform(0.42, 0.66)
		x, y = math.cos(a), math.sin(a)
		tip = (x * long * 0.55, y * long * 0.55, long * 0.78)
		m.tube([(x * 0.03, y * 0.03, -0.02, 0.014), (x * long * 0.25, y * long * 0.25, long * 0.8, 0.012), (*tip, 0.01)], "35604f", sides=3, rings=2)
		m.lathe([(0.03, 0.0), (0.06, -0.06), (0.095, -0.14)], ("5b6fe0", "b7c4ff"), sides=5, at=tip, close=(True, False), glow=True)
	for i in range(5):
		blade(m, (0, 0, -0.02), i * 1.26, 0.26, 0.05, 0.2, ("23424a", "5f9a68"), 2)
	m.finish(FOLDER, shade=0.4, reach=0.2, angle=30)


def small_mushrooms(name, seed, cap=("7a3f9c", "d28af0"), glow="b9fff0"):
	m = Model(name, seed)
	for x, y, high, r in [(0, 0, 0.5, 0.27), (0.3, -0.1, 0.3, 0.18), (-0.22, 0.2, 0.36, 0.16)]:
		m.tube([(x, y, -0.04, r * 0.32), (x, y, high, r * 0.2)], ("b9a9c9", "efe2f2"), sides=5, rings=1)
		m.lathe([(r * 0.25, 0.0), (r * 0.9, -0.1 * r)], glow, sides=8, at=(x, y, high), close=(False, False), glow=True)
		m.lathe([(r * 0.9, -0.1 * r), (r, 0.04 * r), (r * 0.7, 0.5 * r), (r * 0.1, 0.72 * r)], cap, sides=8, at=(x, y, high), rough=0.03, close=(False, True))
		for i in range(3):
			a = TAU * i / 3 + 0.4
			m.ball((r * 0.14, r * 0.14, r * 0.07), (x + math.cos(a) * r * 0.6, y + math.sin(a) * r * 0.6, high + r * 0.52), "f7e9ff", fine=1)
	m.finish(FOLDER, reach=0.4)


def small_rock(name, seed):
	m = Model(name, seed)
	m.clump([(0, 0, 0.2, (0.5, 0.4, 0.34)), (0.3, -0.16, 0.1, (0.28, 0.26, 0.2)), (-0.2, 0.15, 0.32, (0.24, 0.22, 0.2))], mossy(STONE, from_z=0.7), 90, voxel=0.05, rough=0.12, grain=3)
	m.ball((0.13, 0.11, 0.09), (-0.5, -0.25, 0.04), mossy(STONE), fine=1, rough=0.3)
	m.finish(FOLDER, reach=0.5)


def reeds(name, seed):
	m = Model(name, seed)
	for i in range(9):
		a = TAU * i / 9
		blade(m, (math.cos(a) * 0.16, math.sin(a) * 0.16, -0.05), a, m.dice.uniform(0.8, 1.35), 0.06, m.dice.uniform(0.1, 0.35), ("2c5548", "b0c070"), 2)
	for i in range(4):
		a = TAU * i / 4 + 0.5
		x, y, high = math.cos(a) * 0.14, math.sin(a) * 0.14, m.dice.uniform(1.1, 1.6)
		m.tube([(x, y, -0.05, 0.014), (x * 1.5, y * 1.5, high, 0.01)], "6f8f58", sides=3, rings=1)
		m.lathe([(0.012, -0.16), (0.045, -0.13), (0.045, 0.06), (0.01, 0.1)], ("5a3430", "8e5a44"), sides=6, at=(x * 1.5, y * 1.5, high))
	m.finish(FOLDER, shade=0.4, reach=0.3, angle=30)


# What people make ------------------------------------------------------------------------------------------------------

WOOD = ("4a3038", "8a5f4c")
GLASS = "ffc766"


def campfire(name, seed):
	m = Model(name, seed)
	for i in range(11):
		a = TAU * i / 11 + m.dice.uniform(-0.1, 0.1)
		r = m.dice.uniform(0.13, 0.19)
		m.ball((r * 1.15, r, r * 0.85), (math.cos(a) * 0.66, math.sin(a) * 0.66, r * 0.4), STONE, fine=2, rough=0.4, grain=1.4)
	for i in range(6):
		a = TAU * i / 6 + 0.2
		m.tube([(math.cos(a) * 0.52, math.sin(a) * 0.52, 0.08, 0.075), (math.cos(a) * 0.05, math.sin(a) * 0.05, 0.43, 0.06)], ("1d1620", "6a4038"), sides=7, rings=3, rough=0.1)
	m.ball((0.42, 0.42, 0.1), (0, 0, 0.03), "ff5a24", fine=2, rough=0.4, glow=True)
	m.finish(FOLDER, reach=0.5)


def flames(name, seed):
	"""Tongues of fire, red outside and nearly white within; the shader makes them dance."""
	m = Model(name, seed)
	for count, out, high, r, colours in [(6, 0.24, 0.72, 0.15, ("ff4a1c", "ff8a2a")), (4, 0.12, 1.0, 0.14, ("ff7a22", "ffb23e")), (3, 0.06, 0.62, 0.11, ("ffcf5a", "fff3b0"))]:
		for i in range(count):
			a = TAU * i / count + out * 9
			x, y = math.cos(a) * out, math.sin(a) * out
			h = high * m.dice.uniform(0.75, 1.15)
			m.tube([(x, y, 0.02, r * 0.5), (x * 1.3, y * 1.3, h * 0.25, r), (x * 0.9, y * 0.9, h * 0.6, r * 0.62), (x * 0.5 + 0.03, y * 0.5, h, 0.004)],
				colours, sides=6, rings=5, glow=True)
	m.finish(FOLDER, shade=0, angle=30)


def log_seat(name, seed):
	m = Model(name, seed)
	m.tube([(-0.95, 0, 0.27, 0.27), (0, 0.03, 0.28, 0.26), (0.9, 0, 0.27, 0.28)], lambda at, n: mix(rgb("3a2b33"), rgb(MOSS) if n.z > 0.6 and noise.noise(at * 2.5) > 0.0 else rgb("75564d"), 0.5 + 0.5 * n.z),
		sides=10, rings=7, rough=0.05, cap=False)
	for x, way in [(-0.95, -1), (0.9, 1)]:
		m.lathe([(0.272, 0), (0.19, 0.012), (0.1, 0.018), (0.02, 0.02)], lambda at, n: "d9b07c" if (at.z - 0.27) ** 2 + at.y ** 2 < 0.02 else "b98a5f", sides=10,
			at=(x, 0, 0.27), turn=(0, 90 * way, 0))
	m.tube([(0.3, 0, 0.45, 0.07), (0.42, -0.1, 0.68, 0.045)], WOOD, sides=6, rings=3)
	m.finish(FOLDER, reach=0.6)


def lantern_post(name, seed):
	m = Model(name, seed)
	m.tube([(0, 0, -0.1, 0.11), (0.05, 0, 0.9, 0.075), (-0.04, 0, 1.9, 0.065), (0.12, 0, 2.35, 0.055), (0.5, 0, 2.42, 0.03)], WOOD, sides=7, rings=11, rough=0.05)
	for i in range(4):
		a = TAU * i / 4 + 0.5
		m.ball(m.dice.uniform(0.1, 0.16), (math.cos(a) * 0.17, math.sin(a) * 0.17, 0.05), STONE, fine=1, rough=0.3)
	lamp(m, (0.48, 0, 2.05))
	m.finish(FOLDER, reach=0.5)


def lamp(m, at, size=1.0, **more):
	x, y, z = at
	s = size
	m.tube([(x, y, z + 0.37 * s, 0.01 * s), (x, y, z + 0.27 * s, 0.01 * s)], "2b2530", sides=4, rings=1, **more)
	m.lathe([(0.15 * s, 0.17 * s), (0.12 * s, 0.2 * s), (0.04 * s, 0.29 * s)], ("3a3040", "5c4b55"), sides=6, at=at, **more)
	m.lathe([(0.085 * s, -0.1 * s), (0.11 * s, 0.03 * s), (0.095 * s, 0.17 * s)], "ffc35c", sides=6, at=at, glow=True, **more)
	m.lathe([(0.1 * s, -0.15 * s), (0.12 * s, -0.1 * s)], "3a3040", sides=6, at=at, **more)
	for i in range(3):
		a = TAU * i / 3
		m.beam((x + math.cos(a) * 0.105 * s, y + math.sin(a) * 0.105 * s, z - 0.1 * s), (x + math.cos(a) * 0.115 * s, y + math.sin(a) * 0.115 * s, z + 0.18 * s), 0.018 * s, "3a3040", **more)


def round_window(m, at, r, turn):
	"""In the front (turn 0) or, turned, in another wall."""
	a = math.radians(turn)

	def put(x, y, z):
		return (at[0] + x * math.cos(a) - y * math.sin(a), at[1] + x * math.sin(a) + y * math.cos(a), at[2] + z)
	m.lathe([(r, 0.0), (r * 0.5, 0.02), (0.01, 0.025)], GLASS, sides=12, at=put(0, -0.02, 0), turn=(90, 0, turn), glow=True)
	for i in range(10):
		b, c = TAU * i / 10, TAU * (i + 1) / 10
		m.beam(put(math.cos(b) * r, -0.05, math.sin(b) * r), put(math.cos(c) * r, -0.05, math.sin(c) * r), (0.1, 0.12), WOOD)
	m.beam(put(0, -0.06, -r), put(0, -0.06, r), 0.05, WOOD)
	m.beam(put(-r, -0.06, 0), put(r, -0.06, 0), 0.05, WOOD)


def cottage(name, seed, roof=("4c2f52", "9c5470")):
	"""Crooked, with a roof too big for it, and somebody home."""
	m = Model(name, seed)
	d = m.dice
	wide, deep, wall = 2.1, 1.65, 2.25
	# A foot of round stones.
	for side in range(4):
		across = wide if side % 2 == 0 else deep
		count = int(across * 2 / 0.42)
		for row in range(2):
			for i in range(count + 1):
				t = -across + 2 * across * (i + 0.5 * row - 0.25) / count
				x, y = [(t, -deep), (wide, t), (t, deep), (-wide, t)][side]
				if side == 0 and abs(x) < 0.55:
					continue
				r = d.uniform(0.2, 0.27)
				m.ball((r, r, r * 0.8), (x, y, 0.1 + row * 0.27), mossy(STONE, from_z=0.75), fine=2, rough=0.3, grain=1.3)
	# Plaster that bulges a little, and the gables.
	mesh = bmesh.new()
	rows = []
	for z, grow in [(0.05, 0.0), (0.9, 0.05), (1.7, 0.03), (wall, -0.02)]:
		loop = []
		for side in range(4):
			for k in range(5):
				t = -1 + 2 * k / 5
				x, y = [(t * wide, -deep), (wide, t * deep), (-t * wide, deep), (-wide, -t * deep)][side]
				swell = 1.0 + grow * (1 - t * t)
				loop.append(mesh.verts.new((x * swell, y * swell, z)))
		rows.append(loop)
	for a, b in zip(rows, rows[1:]):
		for k in range(20):
			n = (k + 1) % 20
			mesh.faces.new((a[k], a[n], b[n]))
			mesh.faces.new((a[k], b[n], b[k]))
	m.add(mesh, ("a08f92", "e8d8c0"), jitter=0.035)
	peak = wall + 2.05
	for x in (-wide, wide):
		mesh = bmesh.new()
		points = [(-deep, wall - 0.05), (deep, wall - 0.05), (deep * 0.52, wall + 0.92), (0.0, peak), (-deep * 0.52, wall + 0.92)]
		inner = [mesh.verts.new((x, y, z)) for y, z in points]
		mesh.faces.new(inner if x > 0 else inner[::-1])
		m.add(mesh, "e0cdb4")
	# Timbers.
	for x in (-wide, wide):
		for y in (-deep, deep):
			m.beam((x, y, 0.35), (x * 1.01, y * 1.01, wall + 0.05), 0.24, WOOD)
	for y in (-deep, deep):
		m.beam((-wide - 0.25, y * 1.02, wall), (wide + 0.25, y * 1.02, wall - 0.05), 0.24, WOOD)
	for x in (-wide * 1.02, wide * 1.02):
		m.beam((x, -deep - 0.2, wall), (x, deep + 0.2, wall), 0.22, WOOD)
		m.beam((x, 0, wall), (x, 0, peak - 0.25), 0.18, WOOD)
		m.beam((x, -deep * 0.95, 0.5), (x, -deep * 0.25, wall), 0.16, WOOD)
		m.beam((x, deep * 0.95, 0.5), (x, deep * 0.25, wall), 0.16, WOOD)
	m.beam((-0.78, -deep * 1.03, 0.3), (-0.78, -deep * 1.03, wall), 0.18, WOOD)
	m.beam((0.72, -deep * 1.03, 0.3), (0.72, -deep * 1.03, wall), 0.18, WOOD)
	m.beam((-wide, -deep * 1.03, 1.95), (-0.8, -deep * 1.03, 0.55), 0.14, WOOD)
	# The roof: shingles on a slope that sags and kicks out at the eaves.
	over = 0.55

	def slope(u, v, side):
		"""u from -1 to 1 along the ridge, v from 0 at the ridge to 1 at the eaves."""
		ridge = peak + 0.22 - 0.3 * (1 - u * u) + 0.1 * u
		y = (deep + 0.62) * (0.1 * v + 0.9 * v ** 1.18)
		z = ridge - (ridge - wall + 0.32) * (1.18 * v - 0.18 * v ** 3)
		return Vector((u * (wide + over + 0.12 * (1 - v)), y * side, z))
	rows, across = 9, 15
	for side in (-1, 1):
		mesh = bmesh.new()
		grid = [[mesh.verts.new(slope(-1 + 2 * i / 8, j / 5, side) - Vector((0, 0, 0.09))) for i in range(9)] for j in range(6)]
		for j in range(5):
			for i in range(8):
				quad = (grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i])
				mesh.faces.new(quad if side > 0 else quad[::-1])
		m.add(mesh, "2e2030")
		for j in range(rows):
			for i in range(across + j % 2):
				u = -1 + 2 * (i + (0.5 if j % 2 == 0 else 0.0)) / across
				u = min(max(u, -0.985), 0.985)
				top, low = slope(u, j / rows, side), slope(u, min((j + 1.35) / rows, 1.07), side)
				if j == rows - 1:
					low = slope(u, 1.04, side)
				way = low - top
				lift = Vector((0, side * 0.05, 0.085))
				shade = mix(rgb(roof[0]), rgb(roof[1]), 1.05 - 0.75 * j / rows + d.uniform(-0.2, 0.2))
				if noise.noise(Vector((u * 2.3, j * 0.4, side * 3.0))) > 0.33:
					shade = mix(shade, rgb(MOSS), 0.6)
				mesh = bmesh.new()
				half = (wide + over) / across * d.uniform(0.86, 0.99)
				thick = 0.05
				a, b = top + lift * 0.25, low + lift
				normal = way.cross(Vector((1, 0, 0))).normalized() * (1 if side < 0 else -1)
				normal = normal if normal.z > 0 else -normal
				shape = [(a, -half * 0.96), (a, half * 0.96), (b - way * 0.16, half), (b, half * 0.55), (b, -half * 0.55), (b - way * 0.16, -half)]
				upper = [mesh.verts.new(p + Vector((h, 0, 0)) + normal * thick) for p, h in shape]
				under = [mesh.verts.new(p + Vector((h, 0, 0)) - normal * 0.02) for p, h in shape]
				mesh.faces.new(upper)
				for k in range(1, 6):
					n = (k + 1) % 6
					mesh.faces.new((upper[n], upper[k], under[k], under[n]))
				mesh.normal_update()
				mesh.faces.ensure_lookup_table()
				if mesh.faces[0].normal.z < 0:
					bmesh.ops.reverse_faces(mesh, faces=mesh.faces[:])
				m.add(mesh, lambda at, n, c=shade: c, jitter=0.07)
	for i in range(8):
		u = -1 + 2 * (i + 0.5) / 8
		a = slope(u - 0.15, 0, 1) + Vector((0, 0, 0.1))
		b = slope(u + 0.15, 0, 1) + Vector((0, 0, 0.1))
		m.beam(a + Vector((0, 0, 0.02)), b + Vector((0, 0, 0.02)), (0.36, 0.34), roof[1])
	# Bargeboards, curling up at the ridge like horns.
	for u in (-1.02, 1.02):
		for side in (-1, 1):
			path = [(*(slope(u, v, side) + Vector((0, 0, -0.03))), 0.09) for v in (1.05, 0.7, 0.35, 0.02)]
			end = slope(u, 0, side)
			m.tube(path + [(end.x, end.y - side * 0.35, end.z + 0.42, 0.03)], WOOD, sides=6, rings=12)
	# The chimney leans.
	for i in range(8):
		t = i / 7
		m.lathe([(0.34 - 0.07 * t, -0.18), (0.36 - 0.07 * t, 0.0), (0.33 - 0.07 * t, 0.18)], STONE, sides=7, at=(1.15 + 0.13 * math.sin(i * 1.1), 0.7, wall + 0.5 + i * 0.33), rough=0.07)
	m.lathe([(0.36, 0), (0.38, 0.1), (0.3, 0.16)], ("57424f", "7d5c62"), sides=8, at=(1.2, 0.7, wall + 3.02))
	# The door, under its own small roof.
	m.box((1.0, 0.14, 1.45), (0, -deep - 0.06, 0.85), ("2f4a58", "4d7a80"), bevel=0.1)
	m.lathe([(0.5, -0.07), (0.5, 0.07)], "4d7a80", sides=12, at=(0, -deep - 0.045, 1.55), turn=(90, 0, 0))
	for z in (0.55, 1.35):
		m.box((0.8, 0.06, 0.07), (-0.03, -deep - 0.15, z), "2b2530")
	m.ball(0.055, (0.34, -deep - 0.19, 0.95), "e0b050", fine=1)
	m.lathe([(0.15, 0), (0.05, 0.02)], GLASS, sides=8, at=(0, -deep - 0.13, 1.62), turn=(90, 0, 0), glow=True)
	for i in range(9):
		a = math.pi * i / 8
		m.ball((0.15, 0.17, 0.13), (math.cos(a) * 0.62, -deep - 0.08, 1.55 + math.sin(a) * 0.6), STONE, fine=1, rough=0.25)
	for side in (-1, 1):
		for i in range(4):
			m.ball((0.15, 0.17, 0.16), (side * 0.62, -deep - 0.08, 0.3 + i * 0.32), STONE, fine=1, rough=0.25)
	for i, (w, y) in enumerate([(0.62, 0.35), (0.85, 0.7), (1.0, 1.1)]):
		m.ball((w, 0.3, 0.11), (d.uniform(-0.05, 0.05), -deep - y, 0.2 - i * 0.075), ("57566a", "9795a0"), fine=2, rough=0.14)
	round_window(m, (1.42, -deep * 1.04, 1.28), 0.36, 0)
	round_window(m, (-1.45, -deep * 1.04, 1.05), 0.3, 0)
	round_window(m, (wide * 1.04, 0.0, 1.35), 0.4, 90)
	round_window(m, (wide * 1.0, 0.45, wall + 0.72), 0.24, 90)
	round_window(m, (-wide * 1.04, 0.0, 1.35), 0.4, -90)
	# A window box, a lamp, a barrel, and ivy up the corner.
	m.box((0.85, 0.24, 0.17), (1.42, -deep - 0.24, 0.8), WOOD)
	for i in range(6):
		m.ball(0.1, (1.1 + i * 0.13, -deep - 0.27, 0.93 + 0.04 * (i % 2)), "3f6f58", fine=1, rough=0.3)
		m.ball(0.052, (1.08 + i * 0.135, -deep - 0.33, 1.02 + 0.05 * (i % 2)), ("ff8fa8", "ffd27a", "c79bff")[i % 3], fine=1)
	m.beam((-0.8, -deep - 0.02, 1.95), (-0.8, -deep - 0.45, 2.02), 0.06, WOOD)
	lamp(m, (-0.8, -deep - 0.42, 1.6))
	barrel(m, (2.0, -deep - 0.5, 0))
	ivy = [(-wide - 0.05, -deep + 0.15 + d.uniform(-0.25, 0.3), 0.35 + i * 0.23, (0.17, 0.26, 0.22)) for i in range(9)]
	m.clump(ivy, leafy("1f4146", "5d9a6a", 0, 2.6), 260, voxel=0.06, rough=0.14, grain=4)
	m.finish(FOLDER, reach=1.0, angle=35)


def barrel(m, at, **more):
	m.lathe([(0.24, 0), (0.3, 0.2), (0.32, 0.36), (0.3, 0.52), (0.24, 0.72)], WOOD, sides=10, at=at, **more)
	for z, r in [(0.16, 0.3), (0.52, 0.315)]:
		m.lathe([(r, 0), (r + 0.012, 0.03), (r, 0.06)], "3f3a4c", sides=10, at=(at[0], at[1], z), **more)


def tent(name, seed, cloth=("7c3346", "d96f5c")):
	m = Model(name, seed)
	tip = 1.75
	mesh = bmesh.new()
	n = 7
	for side in (-1, 1):
		grid = []
		for j in range(6):
			v = j / 5
			row = []
			for i in range(n):
				u = -1 + 2 * i / (n - 1)
				z = (tip - 0.22 * (1 - u * u)) * (1 - v) ** 1.25
				row.append(mesh.verts.new((side * (1.25 * v + 0.02), u * 1.35 + 0.1 * v * u, max(z + 0.03 * math.sin(i * 3.1 + j), 0.0))))
			grid.append(row)
		for j in range(5):
			for i in range(n - 1):
				quad = (grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i])
				mesh.faces.new(quad[::-1] if side > 0 else quad)
	stripes = [rgb(cloth[0]), rgb(cloth[1])]
	m.add(mesh, lambda at, normal: mix(stripes[0], stripes[1], 0.25 + 0.5 * at.z) if int((at.y + 9) / 0.45) % 2 else mix(rgb("a58f8a"), rgb("f0dcc0"), 0.3 + 0.5 * at.z))
	for y in (-1.4, 1.4):
		m.beam((-0.95, y, 0), (0.17, y, tip + 0.35), 0.08, WOOD)
		m.beam((0.95, y, 0), (-0.17, y, tip + 0.35), 0.08, WOOD)
	m.beam((0, -1.6, tip + 0.03), (0, 1.6, tip + 0.03), 0.08, WOOD)
	m.ball((0.55, 1.0, 0.1), (0, 0, 0.06), ("59435a", "8f6f78"), fine=2, rough=0.1)
	m.ball((0.3, 0.18, 0.13), (0, 0.75, 0.18), "d9c6a8", fine=2)
	m.finish(FOLDER, reach=0.9, angle=30)


# Far away --------------------------------------------------------------------------------------------------------------

def castle(name, seed):
	"""On a spire of rock, high over the lake."""
	m = Model(name, seed)
	d = m.dice
	rock = lambda at, n: mix(mix(rgb("2f3050"), rgb("6d6f92"), at.z / 30), rgb("dfe6f5"), rise(0.55, 0.8, n.z) * rise(8, 22, at.z))
	spire = []
	for i in range(9):
		t = i / 8
		r = 13.0 * (1 - t) ** 1.6 + 5.0
		for k in range(3):
			a = TAU * k / 3 + i
			spire.append((math.cos(a) * r * 0.32, math.sin(a) * r * 0.32, t * 22, (r * 0.66, r * 0.66, 3.6)))
	m.clump(spire, rock, 900, voxel=0.8, rough=3.2, grain=0.22)

	def tower(x, y, z, r, high, sides=10):
		m.lathe([(r * 1.15, -4), (r, 1), (r * 0.93, high * 0.9), (r * 1.25, high), (r * 1.25, high + r * 0.5)], ("45466a", "9a98b4"), sides=sides, at=(x, y, z), rough=0.015)
		m.lathe([(r * 1.5, high + r * 0.35), (r * 0.95, high + r * 1.5), (r * 0.4, high + r * 3.0), (0.03, high + r * 4.6)], ("33264e", "6d4a86"), sides=sides, at=(x, y, z))
		m.tube([(x, y, z + high + r * 4.5, 0.07), (x, y, z + high + r * 5.5, 0.05)], "2b2540", sides=4, rings=1)
		for i in range(5):
			a = -math.pi / 2 + d.uniform(-1.3, 1.3)
			w = high * d.uniform(0.35, 0.85)
			m.box((0.36, 0.3, 0.8), (x + math.cos(a) * r * 0.98, y + math.sin(a) * r * 0.98, z + w), "ffc766", turn=(0, 0, math.degrees(a) + 90), glow=True)
	tower(0, 1, 22, 2.3, 15)
	tower(-4.2, -0.5, 21, 1.5, 9)
	tower(4.0, -1.0, 21, 1.7, 7.5)
	tower(2.0, 3.2, 22, 1.3, 18)
	tower(-1.8, -3.6, 20.5, 1.15, 6)
	for a, b, high in [((-4.2, -0.5), (-1.8, -3.6), 4), ((-1.8, -3.6), (4, -1), 4.5), ((0, 1), (-4.2, -0.5), 6.5), ((4, -1), (0, 1), 6)]:
		m.beam((*a, 20), (*a, 20 + high), 1.2, ("45466a", "8a88a6"))
		middle = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, 20 + high / 2)
		long = math.hypot(b[0] - a[0], b[1] - a[1])
		m.box((long, 1.1, high), middle, ("45466a", "8a88a6"), turn=(0, 0, math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))), bevel=0.1)
	m.finish(FOLDER, reach=6, angle=35)


def mountains(name, seed, wide, deep, high, low, rock, snow_from):
	"""A range along x: sharp ridges, snow where it can lie."""
	m = Model(name, seed)
	mesh = bmesh.new()
	stray = Vector((seed * 13.7, seed * 5.1, 0))
	columns, rows = 84, 20
	grid = []
	for j in range(rows + 1):
		v = j / rows
		row = []
		for i in range(columns + 1):
			u = -1 + 2 * i / columns
			x = u * wide + m.dice.uniform(-0.35, 0.35) * wide * 2 / columns
			y = v * deep + m.dice.uniform(-0.3, 0.3) * deep / rows
			at = Vector((x / high * 0.62, y / high * 0.85, 0)) + stray
			ridge = sum((1 - abs(noise.noise(at * 2 ** o + stray * o)) * 2.1) * 0.5 ** o for o in range(4)) / 1.9
			peaks = 0.55 + 0.75 * noise.noise(Vector((x / high * 0.33, 0, seed * 3.3)))
			body = math.sin(math.pi * min(v * 0.75 + 0.02, 1.0)) ** 1.1
			row.append(mesh.verts.new((x, y, low + high * body * max(0.05, ridge * 1.25 - 0.18) * (0.55 + peaks))))
		grid.append(row)
	for j in range(rows):
		for i in range(columns):
			a, b, c, e = grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]
			if (i + j) % 2:
				mesh.faces.new((a, b, c))
				mesh.faces.new((a, c, e))
			else:
				mesh.faces.new((a, b, e))
				mesh.faces.new((b, c, e))
	rock = [rgb(r) for r in rock]

	def paint(at, normal):
		t = (at.z - low) / high
		stone = mix(rock[0], rock[1], t * 0.9 + 0.3 * normal.x)
		lies = rise(snow_from, snow_from + 0.22, t + 0.35 * (normal.z - 0.6) + 0.12 * noise.noise(at / high * 4))
		return mix(stone, rgb("e3eaf8"), lies)
	m.add(mesh, paint, jitter=0.03)
	m.finish(FOLDER, shade=0.5, reach=high * 0.4, ground=False, angle=15)


def ground_height(x, y):
	"""The land of the scene; y is away from the viewer. A knoll for the camp, a lake below it, woods on the left."""
	flat = 1 - rise(5.0, 13.0, math.hypot(x * 0.85, y))
	hills = 1.3 * noise.noise(Vector((x * 0.055, y * 0.055, 1.7))) + 0.35 * noise.noise(Vector((x * 0.19, y * 0.19, 5.0)))
	z = hills * (1 - flat)
	z += 4.2 * rise(9, 34, -x - 0.15 * y) + 3.4 * rise(13, 36, x - 0.1 * y)
	z -= 4.6 * rise(9, 24, y - 0.22 * abs(x))
	z += 0.55 * math.exp(-((x - 8.2) ** 2 + (y - 3.5) ** 2) / 18)
	return z + 0.05 * noise.noise(Vector((x * 0.8, y * 0.8, 0)))


def land(name, seed):
	m = Model(name, seed)
	mesh = bmesh.new()
	size, step = 52, 0.7
	n = int(size * 2 / step)
	grid = []
	for j in range(int(68 / step) + 1):
		row = []
		for i in range(n + 1):
			x = -size + i * step + m.dice.uniform(-0.3, 0.3) + (0.5 if j % 2 else 0)
			y = -26 + j * step + m.dice.uniform(-0.3, 0.3)
			row.append(mesh.verts.new((x, y, ground_height(x, y))))
		grid.append(row)
	for j in range(len(grid) - 1):
		for i in range(n):
			a, b, c, e = grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]
			if j % 2:
				mesh.faces.new((a, b, c))
				mesh.faces.new((a, c, e))
			else:
				mesh.faces.new((a, b, e))
				mesh.faces.new((b, c, e))

	def paint(at, normal):
		big = noise.noise(at * 0.13)
		green = mix(rgb("2f5a52"), rgb("6c9a5c"), 0.5 + 0.8 * big + 0.3 * noise.noise(at * 0.7))
		# Trodden earth by the fire and up to the cottage's door.
		t = min(max((at.x - 0.0) / 8.0, 0), 1)
		path = math.hypot(at.x - 8.0 * t, at.y - (-0.2 + 1.6 * t + 0.7 * math.sin(t * 4)))
		trodden = max(1 - rise(0.45, 1.15, path + 0.5 * noise.noise(at * 0.9)), 1 - rise(1.3, 2.7, at.xy.length + noise.noise(at * 0.8)))
		colour = mix(green, rgb("8a6a58"), trodden)
		colour = mix(colour, rgb("5d5b70"), rise(0.28, 0.4, 1 - normal.z))
		return mix(rgb("8f8478"), colour, rise(-2.5, -1.7, at.z + 0.4 * noise.noise(at * 0.5)))
	m.add(mesh, paint, jitter=0.045)
	m.finish(FOLDER, shade=0.0, ground=False, angle=60)


MODELS = {
	"oak": lambda n: oak(n, 3, "1c3b48", "6fa86c"),
	"oak_plum": lambda n: oak(n, 8, "43203f", "d8607a"),
	"oak_gold": lambda n: oak(n, 14, "5a2f35", "f0a850"),
	"spruce": lambda n: spruce(n, 4, "15303f", "4f8a72"),
	"spruce_tall": lambda n: spruce(n, 9, "132a3c", "427a70", 9, 10.2, 2.4),
	"spruce_small": lambda n: spruce(n, 6, "183742", "5f9a78", 5, 3.6, 1.35),
	"dead_tree": lambda n: dead_tree(n, 5),
	"boulder": lambda n: boulder(n, 2, (1.0, 0.8, 1.1)),
	"boulder_flat": lambda n: boulder(n, 7, (1.5, 1.1, 0.7)),
	"rune_stone": lambda n: rune_stone(n, 3),
	"mushrooms": lambda n: mushrooms(n, 2),
	"mushrooms_red": lambda n: mushrooms(n, 5, ("8e2636", "e8574c"), "ffd9a0"),
	"grass": lambda n: grass(n, 1),
	"grass_tall": lambda n: grass(n, 4, ("29465a", "9ab37a"), 11, 0.75),
	"fern": lambda n: fern(n, 3),
	"bellflowers": lambda n: bellflowers(n, 2),
	"bush": lambda n: bush(n, 3),
	"campfire": lambda n: campfire(n, 2),
	"flames": lambda n: flames(n, 2),
	"log_seat": lambda n: log_seat(n, 2),
	"lantern_post": lambda n: lantern_post(n, 2),
	"cottage": lambda n: cottage(n, 5),
	"tent": lambda n: tent(n, 2),
	"castle": lambda n: castle(n, 4),
	"mountains_near": lambda n: mountains(n, 3, 150, 60, 34, -6, ("25304f", "5a6390"), 0.52),
	"mountains_far": lambda n: mountains(n, 8, 260, 90, 78, -8, ("3a4270", "7d83b4"), 0.4),
	"land": lambda n: land(n, 1),
}

PALE = ("8d8494", "efe6e2")
WARM = ("57404a", "a07c6c")
for end, close, above in ((CLOSE, True, False), (FAR, False, False), (ABOVE, False, True)):
	def size(tall, low, above=above):
		return low if above else tall
	MODELS.update({
		"tree_oak" + end: lambda n, f=not close, s=size(1.35, 0.66): oak(n, 3, "1f4a4a", "86b86a", WARM, s, f),
		"tree_plum" + end: lambda n, f=not close, s=size(1.3, 0.64): oak(n, 8, "5a2750", "e8748c", WARM, s, f),
		"tree_birch" + end: lambda n, f=not close, s=size(1.25, 0.62): oak(n, 14, "a5552f", "ffc860", PALE, s, f),
		"tree_spruce" + end: lambda n, f=not close, s=size(1.35, 0.6): spruce(n, 4, "173a44", "5c9c78", 5 if f else 7, 8.8, 2.3, False, s, f, 0.44, 0.66, WARM),
		"tree_snowy" + end: lambda n, f=not close, s=size(1.35, 0.6): spruce(n, 9, "173444", "4f8a7c", 5 if f else 8, 9.0, 2.25, True, s, f, 0.44, 0.66, WARM),
		"tree_willow" + end: lambda n, f=not close, s=size(1.45, 0.72): willow(n, 6, "24453c", "a3b865", s, f),
		"tree_stilt" + end: lambda n, f=not close, s=size(1.3, 0.66): stilt_tree(n, 11, s, f),
		"tree_dead" + end: lambda n, f=not close, s=size(1.25, 0.6): dead_tree(n, 5, s, f),
	})
MODELS.update({
	"tuft": lambda n: tuft(n, 1),
	"dry_grass": lambda n: tuft(n, 4, ("6a5a48", "d8bf86"), 7, 0.5),
	"small_fern": lambda n: small_fern(n, 3),
	"small_bush": lambda n: small_bush(n, 3),
	"daisies": lambda n: flowers(n, 2, ("d8d4f0", "ffffff")),
	"poppies": lambda n: flowers(n, 5, ("c8344c", "ff7a5e"), "3a2038"),
	"bluebells": lambda n: small_bells(n, 2),
	"small_mushrooms": lambda n: small_mushrooms(n, 2),
	"small_mushrooms_red": lambda n: small_mushrooms(n, 5, ("8e2636", "f0604e"), "ffd9a0"),
	"small_rock": lambda n: small_rock(n, 2),
	"reeds": lambda n: reeds(n, 2),
	"lilies": lambda n: lilies(n, 3),
})

if __name__ == "__main__":
	args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [os.getcwd()]
	FOLDER = os.path.join(args[0], OUT)
	os.makedirs(FOLDER, exist_ok=True)
	bpy.ops.wm.read_factory_settings(use_empty=True)
	for name in args[1:] or MODELS:
		MODELS[name](name)
