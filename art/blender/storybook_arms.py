# What people of matches carry, in the storybook look. Run like storybook.py:
#   blender -b --python art/blender/storybook_arms.py -- <folder of the project> [names...]
# It writes art/models/storybook/arms/<name>.glb. The grip is at the origin and weapons point up; edges that have a front
# have it towards +y (-z in Godot), and so do shields, whose strap is at the origin. The team's colour is dyed.
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
	sys.path.insert(0, HERE)

import bpy  # Before bmesh, which comes with it.
import bmesh
from mathutils import Vector

from storybook_kit import TAU, Model, along, mix, rgb, rise

OUT = "art/models/storybook/arms"
WOOD, LEATHER, GOLD = ("5a3a2c", "9a6c48"), ("4a2f2a", "7a4f3c"), "e0b050"
STEEL, IRON = ("6f7c9a", "dfe8f4"), ("3f4560", "8d97b2")


def handle(m, low, high, thick=0.018, bend=0.0, paint=WOOD, rings=5):
	m.tube([(0, 0, low, thick * 1.1), (0, bend, (low + high) / 2, thick * 0.95), (0, 0, high, thick * 1.1)], paint, sides=7, rings=rings, rough=0.03)


def wrapped(m, low, high, thick=0.021):
	for i in range(4):
		z = low + (high - low) * (i + 0.5) / 4
		m.lathe([(thick, z - 0.014), (thick * 1.2, z), (thick, z + 0.014)], LEATHER, sides=7, close=(False, False))


def blade(m, low, high, wide, thick=0.013, belly=1.08, paint=STEEL):
	"""Two-edged, with a ridge; the edges are bright."""
	mesh = bmesh.new()
	rows = []
	long = high - low
	for t, w in ((0.0, 1.0), (0.12, 0.92), (0.65, belly), (0.86, 0.78)):
		rows.append([mesh.verts.new((x, y, low + long * t)) for x, y in ((0, -w * wide), (thick, 0), (0, w * wide), (-thick, 0))])
	tip = mesh.verts.new((0, 0, high))
	for a, b in zip(rows, rows[1:]):
		for k in range(4):
			n = (k + 1) % 4
			mesh.faces.new((a[k], a[n], b[n], b[k]))
	for k in range(4):
		mesh.faces.new((rows[-1][k], rows[-1][(k + 1) % 4], tip))
	mesh.faces.new(rows[0][::-1])
	m.add(mesh, lambda at, n: mix(rgb(paint[0]), rgb(paint[1]), 0.5 + 0.5 * n.y))


def slab(m, outline, thick, paint, edge=0.15):
	"""An axe's head, from its outline (y, z): thin where it cuts, thick at the handle."""
	mesh = bmesh.new()
	far = max(abs(y) for y, z in outline)
	sides = [[mesh.verts.new((s * thick * (1.0 - (1.0 - edge) * (abs(y) / far) ** 1.5), y, z)) for y, z in outline] for s in (-1, 1)]
	mesh.faces.new(sides[0])
	mesh.faces.new(sides[1][::-1])
	for k in range(len(outline)):
		n = (k + 1) % len(outline)
		mesh.faces.new((sides[0][n], sides[0][k], sides[1][k], sides[1][n]))
	bmesh.ops.triangulate(mesh, faces=mesh.faces[:])
	bmesh.ops.recalc_face_normals(mesh, faces=mesh.faces[:])
	m.add(mesh, paint)


def bit(high, tall, reach):
	"""One side of an axe's head: its outline around a handle at the origin."""
	return [(-0.03, high - 0.05 * tall), (0.06, high - 0.04 * tall), (reach * 0.78, high - 0.5 * tall), (reach, high - 0.17 * tall), (reach, high + 0.2 * tall), (reach * 0.78, high + 0.5 * tall), (0.06, high + 0.12 * tall), (-0.03, high + 0.1 * tall)]


def bright(reach):
	return lambda at, n: mix(rgb("5f6a88"), rgb("e4ecf6"), rise(reach * 0.55, reach * 0.95, abs(at.y)))


def guard(m, z, wide, dip=0.03, paint=GOLD):
	m.tube([(0, -wide, z + dip, 0.016), (0, 0, z, 0.024), (0, wide, z + dip, 0.016)], paint, sides=6, rings=6)


def sword(m):
	handle(m, -0.1, 0.09, paint=LEATHER)
	m.ball(0.034, (0, 0, -0.125), GOLD, fine=1)
	guard(m, 0.1, 0.13)
	blade(m, 0.105, 0.84, 0.046)


def dagger(m):
	handle(m, -0.08, 0.06, paint=LEATHER)
	m.ball(0.026, (0, 0, -0.095), GOLD, fine=1)
	guard(m, 0.065, 0.07, 0.015)
	blade(m, 0.07, 0.4, 0.034, 0.011)


def greatsword(m):
	handle(m, -0.33, 0.1, 0.02, paint=LEATHER)
	wrapped(m, -0.3, 0.06, 0.022)
	m.ball(0.046, (0, 0, -0.36), GOLD, fine=1)
	guard(m, 0.11, 0.2, 0.05)
	blade(m, 0.115, 1.3, 0.066, 0.017, 1.05)
	m.lathe([(0.003, -0.035), (0.024, 0), (0.003, 0.035)], ("7ad8ff", "d8f8ff"), sides=6, at=(0, 0, 0.11), glow=True)


def axe(m):
	handle(m, -0.2, 0.62, 0.019, -0.012)
	wrapped(m, -0.15, 0.05)
	slab(m, bit(0.5, 0.28, 0.21), 0.027, bright(0.21))
	m.lathe([(0.03, 0.44), (0.032, 0.46), (0.03, 0.49)], GOLD, sides=7, close=(False, False))


def great_axe(m):
	handle(m, -0.42, 0.94, 0.022)
	wrapped(m, -0.3, 0.1, 0.024)
	slab(m, bit(0.74, 0.42, 0.28), 0.032, bright(0.28))
	slab(m, [(-y, z) for y, z in bit(0.74, 0.34, 0.21)], 0.031, bright(0.21))
	m.lathe([(0.036, 0.66), (0.04, 0.72), (0.036, 0.78)], GOLD, sides=8, close=(False, False))
	m.lathe([(0.03, 0.93), (0.02, 1.0), (0.002, 1.08)], STEEL, sides=6)


def head_of_hammer(m, z, long, thick, paint=IRON):
	m.box((thick * 1.5, long, thick * 1.5), (0, 0, z), paint, bevel=0.2)
	for y in (-1, 1):
		m.box((thick * 1.85, long * 0.24, thick * 1.85), (0, y * long * 0.45, z), ("59627e", "c0cadc"), bevel=0.22)
	m.box((thick * 1.62, long * 0.12, thick * 1.62), (0, 0, z), GOLD, bevel=0.15)


def hammer(m):
	handle(m, -0.2, 0.62, 0.02)
	wrapped(m, -0.15, 0.05)
	head_of_hammer(m, 0.56, 0.27, 0.075)


def maul(m):
	handle(m, -0.38, 0.8, 0.024)
	wrapped(m, -0.3, 0.1, 0.026)
	head_of_hammer(m, 0.76, 0.42, 0.13)
	m.ball(0.04, (0, 0, -0.4), GOLD, fine=1)


def spear(m):
	handle(m, -0.78, 1.1, 0.017, 0.006, rings=8)
	wrapped(m, -0.08, 0.14, 0.018)
	m.lathe([(0.022, 1.02), (0.028, 1.06), (0.018, 1.13)], GOLD, sides=7)
	blade(m, 1.11, 1.44, 0.05, 0.014, 0.7)
	m.clump([(0, 0, 1.0, (0.035, 0.035, 0.03)), (0.01, -0.02, 0.93, (0.03, 0.035, 0.06))], ("c0c0c0", "ffffff"), 70, voxel=0.014, rough=0.01, grain=20, dye="team")


def staff(m):
	m.tube([(0.0, 0.0, -0.72, 0.02), (0.02, 0, -0.25, 0.024), (-0.015, 0.01, 0.2, 0.024), (0.01, 0, 0.58, 0.028), (0.085, 0, 0.72, 0.026), (0.06, 0, 0.88, 0.019), (-0.025, 0, 0.91, 0.007)],
		("3a2733", "8a6658"), sides=7, rings=15, rough=0.08)
	m.tube([(0.01, 0, 0.56, 0.02), (-0.075, 0, 0.69, 0.018), (-0.085, 0, 0.8, 0.005)], ("3a2733", "8a6658"), sides=6, rings=5)
	m.lathe([(0.004, -0.08), (0.048, -0.01), (0.038, 0.035), (0.003, 0.095)], ("5ad8d8", "c8fff4"), sides=6, at=(0.0, 0, 0.76), glow=True)


def club(m):
	m.tube([(0, 0, -0.12, 0.03), (0, 0, 0.2, 0.032), (0.01, 0, 0.6, 0.06), (0, 0.01, 1.0, 0.105), (0, 0, 1.2, 0.09), (0, 0, 1.25, 0.03)], ("4a3430", "94694a"), sides=8, rings=10, rough=0.12)
	for i in range(7):
		a, z = i * 2.4, 0.78 + 0.055 * i
		m.lathe([(0.022, 0.07), (0.016, 0.12), (0.001, 0.19)], "e0d4bc", sides=5, at=(0, 0, z), turn=(90, 0, math.degrees(a)))
	wrapped(m, -0.08, 0.14, 0.033)


def torch(m):
	handle(m, -0.15, 0.36, 0.02)
	m.lathe([(0.024, 0.3), (0.046, 0.36), (0.05, 0.43), (0.03, 0.46)], ("4a342c", "84583f"), sides=8, rough=0.06)
	for size, tall, paint in ((0.052, 0.21, "ff8a3a"), (0.032, 0.14, "ffe08a")):
		m.tube([(0, 0, 0.42, size), (0.012, 0.006, 0.42 + tall * 0.35, size * 0.95), (-0.01, 0, 0.42 + tall * 0.7, size * 0.5), (0.004, 0, 0.42 + tall, 0.002)], paint, sides=7, rings=6, glow=True)


def bow(m):
	m.tube([(0, 0.05, -0.58, 0.008), (0, -0.05, -0.43, 0.016), (0, -0.02, -0.14, 0.021), (0, 0.0, 0.0, 0.023), (0, -0.02, 0.14, 0.021), (0, -0.05, 0.43, 0.016), (0, 0.05, 0.58, 0.008)],
		("6a4230", "b8804e"), sides=6, rings=14)
	m.tube([(0, 0.05, -0.575, 0.004), (0, 0.05, 0.575, 0.004)], "efe4cc", sides=3, rings=1)
	m.lathe([(0.028, -0.06), (0.03, 0.0), (0.028, 0.06)], ("d0d0d0", "ffffff"), sides=7, dye="team")


def crossbow(m):
	"""The stock along z, pointing up like everything else, its upper side towards -y, where whoever aims it looks along it."""
	m.tube([(0, 0.05, -0.34, 0.032), (0, 0.03, -0.2, 0.024), (0, 0.006, -0.05, 0.024), (0, 0.0, 0.16, 0.027), (0, 0.0, 0.42, 0.024)], WOOD, sides=6, rings=14)
	m.beam((0, -0.022, -0.02), (0, -0.022, 0.42), (0.016, 0.01), ("b07a4c", "d8a870"), wobble=0)
	for s in (-1, 1):
		m.tube([(0, -0.01, 0.38, 0.02), (0.13 * s, -0.01, 0.375, 0.018), (0.26 * s, -0.01, 0.32, 0.013), (0.34 * s, -0.01, 0.235, 0.007)], STEEL, sides=5, rings=10)
		m.tube([(0.337 * s, -0.014, 0.24, 0.004), (0, -0.03, 0.075, 0.004)], "efe4cc", sides=3, rings=1)
	m.lathe([(0.03, 0.34), (0.034, 0.38), (0.03, 0.42)], ("d0d0d0", "ffffff"), sides=7, dye="team")
	m.tube([(-0.035, 0, 0.42, 0.006), (-0.04, 0, 0.5, 0.006), (0.04, 0, 0.5, 0.006), (0.035, 0, 0.42, 0.006)], IRON, sides=5, rings=8) # To stand in while spanning it.
	m.ball((0.018, 0.024, 0.018), (0, -0.026, 0.07), IRON, fine=1)
	m.tube([(0, 0.02, 0.05, 0.006), (0, 0.06, 0.02, 0.006), (0, 0.07, -0.08, 0.005)], IRON, sides=5, rings=6)


def bulge(x, z, wide, tall, deep):
	return 0.02 + deep * max(1.0 - (x / wide) ** 2 * 0.9 - (z / tall) ** 2 * 0.35, 0.0)


def board(m, outline, deep, middle=(0.0, 0.0), paint=None, dye="team", rings=3, rim=None, thick=0.028):
	"""A shield from its outline (x, z): curved, with a rim of metal. paint and dye are functions of x and z."""
	mesh = bmesh.new()
	wide = max(abs(x - middle[0]) for x, z in outline)
	tall = max(abs(z - middle[1]) for x, z in outline)
	for back in (False, True):
		loops = []
		for i in range(1, rings + 1):
			t = i / rings
			loop = []
			for x, z in outline:
				px, pz = middle[0] + (x - middle[0]) * t, middle[1] + (z - middle[1]) * t
				loop.append(mesh.verts.new((px, bulge(px - middle[0], pz - middle[1], wide, tall, deep) - (0.016 if back else 0), pz)))
			loops.append(loop)
		hub = mesh.verts.new((middle[0], bulge(0, 0, wide, tall, deep) - (0.016 if back else 0), middle[1]))
		n = len(outline)
		for k in range(n):
			j = (k + 1) % n
			faces = [(hub, loops[0][k], loops[0][j])] + [(a[k], b[k], b[j], a[j]) for a, b in zip(loops, loops[1:])]
			for face in faces:
				mesh.faces.new(face if back else face[::-1])
	bmesh.ops.triangulate(mesh, faces=[f for f in mesh.faces if len(f.verts) > 3])
	m.add(mesh, lambda at, n: paint(at.x, at.z) if n.y > 0 else rgb("6a4634"), dye=lambda at, n: dye(at.x, at.z) if n.y > 0 else "")
	for k in range(len(outline)):
		(x, z), (u, w) = outline[k], outline[(k + 1) % len(outline)]
		m.beam((x, bulge(x - middle[0], z - middle[1], wide, tall, deep) - 0.006, z), (u, bulge(u - middle[0], w - middle[1], wide, tall, deep) - 0.006, w), (0.03, thick), rim or ("59627e", "aab4cc"), wobble=0)


def boss(m, y, z=0.0, size=0.075, paint=STEEL):
	m.ball((size, size * 0.8, size), (0, y, z), paint, fine=2)
	m.lathe([(size * 1.25, -0.008), (size * 1.25, 0.008), (size * 0.9, 0.014)], GOLD, sides=10, at=(0, y, z), turn=(-90, 0, 0))


def shield(m):
	"""Round, in quarters."""
	quarter = lambda x, z: (x > 0) == (z > 0)
	board(m, [(math.cos(TAU * i / 16) * 0.31, math.sin(TAU * i / 16) * 0.31) for i in range(16)], 0.05, rings=4,
		paint=lambda x, z: rgb("f4f4f4") if quarter(x, z) else rgb("efe2c2"), dye=lambda x, z: "team" if quarter(x, z) else "")
	boss(m, 0.07)


def kite(m):
	half = [(0.0, 0.4), (0.13, 0.385), (0.225, 0.3), (0.235, 0.14), (0.19, -0.08), (0.1, -0.31)]
	board(m, half + [(0.0, -0.47)] + [(-x, z) for x, z in half[:0:-1]], 0.065, (0.0, 0.08), rings=4,
		paint=lambda x, z: rgb("ffffff") if abs(x) > 0.045 and abs(z - 0.16) > 0.045 else rgb("f0e2bc"), dye=lambda x, z: "team" if abs(x) > 0.045 and abs(z - 0.16) > 0.045 else "", rim=GOLD)
	boss(m, 0.085, 0.16, 0.05)


def tower(m):
	board(m, [(0.1, 0.88), (0.29, 0.84), (0.315, 0.6), (0.315, 0.38), (0.315, 0.1), (0.29, -0.11), (0.1, -0.14), (-0.1, -0.14), (-0.29, -0.11), (-0.315, 0.1), (-0.315, 0.38), (-0.315, 0.6), (-0.29, 0.84), (-0.1, 0.88)],
		0.1, (0.0, 0.37), rings=4, paint=lambda x, z: rgb("ffffff"), dye=lambda x, z: "team")
	for z, w in ((0.66, 0.2), (0.08, 0.2)):
		m.beam((-w, 0.075, z), (w, 0.075, z), (0.02, 0.04), GOLD, wobble=0)
	m.beam((0, 0.125, 0.74), (0, 0.125, 0.0), (0.04, 0.02), GOLD, wobble=0)
	boss(m, 0.125, 0.37, 0.085)


def oathwall(m):
	half = [(0.0, 0.24), (0.14, 0.2), (0.235, 0.22), (0.24, 0.0), (0.2, -0.26), (0.11, -0.45)]
	board(m, half + [(0.0, -0.56)] + [(-x, z) for x, z in half[:0:-1]], 0.07, (0.0, -0.08), rings=4, paint=lambda x, z: rgb("7f8fb4") if abs(x) > 0.05 else rgb("d8e4f4"), dye=lambda x, z: "", rim=GOLD)
	m.lathe([(0.004, -0.09), (0.06, 0), (0.004, 0.11)], ("7ad8ff", "e0faff"), sides=6, at=(0, 0.085, -0.06), glow=True)
	for x in (-1, 1):
		m.tube([(0.05 * x, 0.085, -0.06, 0.012), (0.14 * x, 0.075, 0.03, 0.022), (0.2 * x, 0.06, 0.13, 0.002)], GOLD, sides=5, rings=5, flat=0.6)


def arrow(m):
	m.tube([(0, 0, -0.4, 0.007), (0, 0, 0.3, 0.007)], "c8a070", sides=5, rings=1)
	m.lathe([(0.018, 0.29), (0.001, 0.37)], STEEL, sides=5)
	for i in range(3):
		m.box((0.003, 0.05, 0.1), (0.022 * math.sin(i * TAU / 3), 0.022 * math.cos(i * TAU / 3), -0.34), "fff0d8", turn=(0, 0, -120 * i), bevel=0)


ARMS = {"sword": sword, "dagger": dagger, "greatsword": greatsword, "axe": axe, "great_axe": great_axe, "hammer": hammer, "maul": maul, "spear": spear,
	"staff": staff, "club": club, "torch": torch, "bow": bow, "crossbow": crossbow, "shield": shield, "kite": kite, "tower": tower, "oathwall": oathwall, "arrow": arrow}

if __name__ == "__main__":
	args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [os.getcwd()]
	folder = os.path.join(args[0], OUT)
	os.makedirs(folder, exist_ok=True)
	for name in args[1:] or ARMS:
		bpy.ops.wm.read_factory_settings(use_empty=True)
		model = Model(name, 7)
		ARMS[name](model)
		model.finish(folder, shade=0.5, reach=0.2, ground=False)
