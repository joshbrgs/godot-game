# The people of the storybook look: big heads, big hands and boots, round bodies, on the mannequin's skeleton, so that
# every animation of the game fits them. Also what they carry. Run like storybook.py:
#   blender -b --python art/blender/storybook_people.py -- <folder of the project> [names...]
#
# The mannequin stands in a T-pose, facing -y, arms along x: shoulders at z 1.44, elbows at x 0.47, wrists at 0.74,
# hips at z 0.93, knees at 0.53. +x is its left. Things held have their grip at the origin and point up; shields face +y.
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
	sys.path.insert(0, HERE)

import bpy  # Before bmesh, which comes with it.
import bmesh
from mathutils import Vector, noise

from storybook_kit import TAU, Model, along, mix, rgb, rise

MANNEQUIN = "art/people/animations/ual/UAL1_Standard.glb"
OUT = "art/models/storybook"
ARM_Y, ARM_Z = 0.067, 1.441
NECK = Vector((0.0, 0.0, 1.56))


# How much each bone moves a point ----------------------------------------------------------------------------------------

def head(at):
	return {"Head": 1.0}


def chest(at):
	return {"spine_03": 1.0}


def waist(at):
	return {"pelvis": 1.0}


def torso(at):
	"""From the hips up to the neck, and below the hips shared with the legs, for skirts."""
	z = at.z
	if z < 0.95:
		legs = 0.8 * rise(0.95, 0.66, z) if z > 0.66 else 0.8
		left = rise(-0.13, 0.13, at.x)
		return {"pelvis": 1.0 - legs, "thigh_l": legs * left, "thigh_r": legs * (1.0 - left)}
	steps = [("pelvis", 0.95), ("spine_01", 1.1), ("spine_02", 1.24), ("spine_03", 1.37)]
	for (a, low), (b, high) in zip(steps, steps[1:]):
		if z < high:
			t = rise(low, high, z)
			return {a: 1.0 - t, b: t}
	t = rise(1.49, 1.56, z)
	return {"spine_03": 1.0 - t, "neck_01": t}


def arm(at):
	side = "l" if at.x > 0 else "r"
	x = abs(at.x)
	if x < 0.25:
		t = rise(0.15, 0.25, x)
		return {"clavicle_" + side: 0.5 * (1 - t), "spine_03": 0.5 * (1 - t), "upperarm_" + side: t}
	if x < 0.6:
		t = rise(0.4, 0.53, x)
		return {"upperarm_" + side: 1.0 - t, "lowerarm_" + side: t}
	t = rise(0.72, 0.76, x)
	return {"lowerarm_" + side: 1.0 - t, "hand_" + side: t}


def fist(at):
	return {"hand_l" if at.x > 0 else "hand_r": 1.0}


def leg(at):
	side = "l" if at.x > 0 else "r"
	if at.z > 0.7:
		t = rise(0.98, 0.84, at.z) if at.z > 0.84 else 1.0
		return {"pelvis": 1.0 - t, "thigh_" + side: t}
	t = 1.0 - rise(0.46, 0.6, at.z)
	return {"thigh_" + side: 1.0 - t, "calf_" + side: t}


def boot(at):
	side = "l" if at.x > 0 else "r"
	if at.z > 0.09:
		t = 1.0 - rise(0.1, 0.17, at.z)
		return {"calf_" + side: 1.0 - t, "foot_" + side: t}
	t = rise(-0.1, -0.16, at.y) if -0.16 < at.y < -0.1 else float(at.y <= -0.16)
	return {"foot_" + side: 1.0 - t, "ball_" + side: t}


def cloak(at):
	"""Hangs from the shoulders and swings with the hips."""
	t = rise(1.3, 0.85, at.z) if 0.85 < at.z < 1.3 else float(at.z <= 0.85)
	return {"spine_03": 1.0 - t, "pelvis": t}



# The body ----------------------------------------------------------------------------------------------------------------

def body(m, tunic, trim, sleeves, trousers, boots, skin, bare_arms=False, stout=1.0, belt="4a2f2a", hem=0.66):
	s = stout
	# Legs and boots.
	for x in (-1, 1):
		m.tube([(0.1 * x, 0.0, 0.94, 0.115 * s), (0.105 * x, 0.0, 0.72, 0.108), (0.1 * x, -0.005, 0.53, 0.085), (0.1 * x, 0.015, 0.34, 0.08), (0.1 * x, 0.02, 0.2, 0.07)],
			trousers, sides=9, rings=9, weights=leg)
		m.lathe([(0.1, 0.13), (0.094, 0.24), (0.112, 0.35), (0.125, 0.37), (0.118, 0.41), (0.085, 0.41)], boots, sides=9, at=(0.1 * x, 0.02, 0), weights=lambda at: leg(at) if at.z > 0.2 else boot(at))
		m.clump([(0.1 * x, 0.03, 0.09, (0.092, 0.11, 0.1)), (0.103 * x, -0.1, 0.07, (0.092, 0.12, 0.078)), (0.106 * x, -0.19, 0.062, (0.09, 0.085, 0.068))],
			lambda at, n: rgb("2a1d22") if at.z < 0.02 else mix(rgb(boots[0]), rgb(boots[1]), at.z * 6), 130, voxel=0.022, rough=0.0, weights=boot)
	# The tunic, pear shaped, with a skirt that flares.
	m.lathe([(0.19 * s, 0.9), (0.192 * s, 0.99), (0.2 * s, 1.1), (0.212 * s, 1.22), (0.205, 1.33), (0.165, 1.43), (0.1, 1.5)],
		tunic, sides=14, stretch=(1.0, 0.8), weights=torso, at=(0, 0.01, 0))
	m.lathe([(0.3 * s, hem), (0.262 * s, hem + 0.09), (0.222 * s, hem + 0.2), (0.196 * s, 0.97)], lambda at, n: rgb(trim) if at.z < hem + 0.05 else mix(rgb(tunic[0]), rgb(tunic[1]), 0.15 + 2.2 * (at.z - hem)),
		sides=14, stretch=(1.0, 0.84), rough=0.035, close=(False, False), weights=torso, at=(0, 0.01, 0))
	m.lathe([(0.2 * s, 0.945), (0.212 * s, 0.955), (0.212 * s, 1.005), (0.2 * s, 1.015)], belt, sides=14, stretch=(1.0, 0.82), at=(0, 0.01, 0), weights=waist, close=(False, False))
	m.box((0.075, 0.03, 0.07), (0, -0.165 * s, 0.98), "e0b050", bevel=0.25, weights=waist)
	m.ball((0.06, 0.045, 0.07), (0.17 * s, -0.09, 0.92), ("5a3a2c", "8a5f44"), fine=2, weights=waist)
	# Arms, and hands that could hold anything.
	for x in (-1, 1):
		m.tube([(0.1 * x, ARM_Y - 0.03, 1.405, 0.105), (0.2 * x, ARM_Y - 0.01, 1.43, 0.1), (0.34 * x, ARM_Y, ARM_Z, 0.083), (0.47 * x, ARM_Y, ARM_Z, 0.073), (0.6 * x, ARM_Y, ARM_Z, 0.07), (0.73 * x, ARM_Y, ARM_Z, 0.062)],
			lambda at, n: rgb(skin) if bare_arms and abs(at.x) > 0.36 else mix(rgb(sleeves[0]), rgb(sleeves[1]), 0.5 + 0.5 * n.z), sides=9, rings=12, weights=arm)
		m.lathe([(0.07, -0.085), (0.082, -0.07), (0.088, 0.06), (0.074, 0.075)], ("5a3a30", "84583f"), sides=9, at=(0.655 * x, ARM_Y, ARM_Z), turn=(0, 90 * x, 0), weights=arm, close=(False, False))
		m.clump([(0.8 * x, ARM_Y, ARM_Z - 0.004, (0.058, 0.064, 0.046)), (0.85 * x, ARM_Y, ARM_Z - 0.022, (0.046, 0.064, 0.05)), (0.79 * x, ARM_Y - 0.06, ARM_Z - 0.02, (0.05, 0.028, 0.027))],
			skin, 120, voxel=0.014, rough=0.0, weights=fist)
	m.lathe([(0.088, 1.46), (0.08, 1.6)], skin, sides=9, weights=head)


def face(m, skin, eyes="241a2c", brows="5a3324", blush="e8846f", wide=1.0, ears=0.0, smile=True, glow=False, nose=1.0):
	flesh, pink = rgb(skin), rgb(blush)

	def paint(at, normal):
		cheek = min((Vector((abs(at.x), at.y, at.z)) - Vector((0.115, -0.15, 1.705))).length / 0.07, 1.0)
		return mix(pink, flesh, 0.45 + 0.55 * cheek)
	m.clump([(0, 0.0, 1.79, (0.2 * wide, 0.195, 0.2)), (0, -0.03, 1.69, (0.172 * wide, 0.165, 0.14))], paint, 420, voxel=0.022, rough=0.0, weights=head, jitter=0.02)
	for x in (-1, 1):
		m.ball((0.031, 0.02, 0.043), (0.076 * x * wide, -0.178, 1.762), eyes, fine=2, jitter=0, weights=head, glow=glow)
		if not glow:
			m.ball((0.0105, 0.008, 0.0125), (0.076 * x * wide + 0.01, -0.197, 1.78), "ffffff", fine=1, jitter=0, weights=head, glow=True)
		m.beam((0.035 * x * wide, -0.196, 1.826), (0.118 * x * wide, -0.172, 1.838), (0.03, 0.024), brows, bevel=0.35, weights=head)
		if ears > 0:
			# Pointed ones, swept back and up.
			m.tube([(0.17 * x * wide, 0.0, 1.75, 0.04), (0.25 * x * wide, 0.015, 1.78, 0.042), (0.21 * x * wide + ears * x * 0.7, 0.05, 1.8 + ears * 0.45, 0.022), (0.22 * x * wide + ears * x, 0.07, 1.82 + ears * 0.72, 0.003)],
				(skin, blush), sides=6, rings=5, flat=0.5, weights=head)
		else:
			m.ball((0.03, 0.035, 0.05), (0.2 * x * wide, 0.0, 1.74), skin, fine=1, weights=head)
	m.ball((0.034 * nose, 0.042 * nose, 0.033 * nose), (0, -0.2, 1.715), skin, fine=2, weights=head)
	if smile:
		m.beam((-0.03, -0.184, 1.648), (0.0, -0.19, 1.64), 0.01, "7a3a3a", weights=head, bevel=0)
		m.beam((0.0, -0.19, 1.64), (0.032, -0.184, 1.652), 0.01, "7a3a3a", weights=head, bevel=0)


def beard(m, colours, long, wide=1.0):
	"""Like a cloud under the nose."""
	balls = [(0.05 * x * wide, -0.172, 1.655, (0.07, 0.05, 0.042)) for x in (-1, 1)]
	balls += [(0.14 * x * wide, -0.07, 1.67, (0.06, 0.09, 0.09)) for x in (-1, 1)]
	balls += [(0.09 * x * wide, -0.145, 1.6, (0.085, 0.07, 0.075)) for x in (-1, 1)]
	for i in range(3):
		t = (i + 1) / 3
		balls.append((0.0, -0.165 - 0.025 * t, 1.6 - long * t, ((0.125 - 0.07 * t) * wide, 0.07 - 0.02 * t, 0.07 + long * 0.16)))
	m.clump(balls, colours, 330, voxel=0.018, rough=0.022, grain=13, weights=head)


def hair(m, colours, long=0.3, fringe=True):
	balls = [(0, 0.04, 1.83, (0.215, 0.2, 0.19)), (0, 0.13, 1.72, (0.19, 0.1, 0.17))]
	for x in (-1, 1):
		balls.append((0.19 * x, 0.02, 1.73, (0.045, 0.085, 0.13)))
		if long:
			balls += [(0.17 * x, 0.07, 1.62, (0.07, 0.07, 0.14)), (0.15 * x, 0.09, 1.55 - long * 0.5, (0.055, 0.05, long * 0.6))]
	if long:
		balls.append((0, 0.14, 1.58 - long * 0.4, (0.15, 0.06, long * 0.75)))
	if fringe:
		balls += [(-0.1, -0.13, 1.905, (0.09, 0.07, 0.05)), (0.05, -0.145, 1.91, (0.12, 0.065, 0.048))]
	m.clump(balls, colours, 420, voxel=0.02, rough=0.02, grain=9, weights=head)


def cape(m, colours, wide=0.27, low=0.3, trim=None, hood=None):
	"""Round the back from shoulder to shoulder, with folds."""
	mesh = bmesh.new()
	rows, columns = 9, 15
	grid = []
	for j in range(rows + 1):
		t = j / rows
		z = 1.475 - (1.475 - low) * t
		r = 0.17 + (wide + 0.1 - 0.17) * t ** 0.8 + 0.05 * rise(0, 0.25, t)
		row = []
		for i in range(columns + 1):
			u = -1 + 2 * i / columns
			a = u * (1.9 - 0.55 * t)
			fold = 1.0 + 0.09 * t * math.sin(i * 2.1 + 0.6)
			row.append(mesh.verts.new((math.sin(a) * r * fold * 1.12, 0.02 + math.cos(a) * r * fold * 0.92, z + 0.025 * t * math.sin(i * 2.1))))
		grid.append(row)
	for j in range(rows):
		for i in range(columns):
			a, b, c, d = grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]
			if (i + j) % 2:
				mesh.faces.new((a, d, c))
				mesh.faces.new((a, c, b))
			else:
				mesh.faces.new((a, d, b))
				mesh.faces.new((b, d, c))
	m.add(mesh, lambda at, n: rgb(trim) if trim and at.z < low + 0.07 else mix(rgb(colours[0]), rgb(colours[1]), (at.z - low) / 1.1), weights=cloak)
	m.lathe([(0.155, 1.42), (0.185, 1.45), (0.15, 1.52), (0.1, 1.54)], colours, sides=12, stretch=(1.1, 0.9), at=(0, 0.01, 0), weights=chest, close=(False, False))
	m.ball(0.028, (0.0, -0.165, 1.44), "e0b050", fine=1, weights=chest)


# Who there is --------------------------------------------------------------------------------------------------------------

def footman(m):
	skin = "e6ac88"
	body(m, ("27447c", "4a7cc4"), "e8c873", ("9c8468", "d8c09a"), ("4a3a44", "6a5560"), ("3d2822", "6e4a38"), skin)
	face(m, skin, smile=False)
	beard(m, ("5a3020", "a8643a"), 0.1)
	# A round steel cap with a brim, and a guard for the nose.
	steel = ("5b6580", "b4c0d4")
	m.lathe([(0.222, 1.845), (0.235, 1.87), (0.222, 1.945), (0.17, 2.03), (0.08, 2.085), (0.02, 2.1)], steel, sides=12, at=(0, 0.005, 0), weights=head, close=(False, True))
	m.lathe([(0.226, 1.838), (0.246, 1.845), (0.244, 1.875), (0.226, 1.885)], "d0a850", sides=12, at=(0, 0.005, 0), weights=head, close=(False, False))
	m.beam((0, -0.245, 1.9), (0, -0.25, 1.75), (0.042, 0.022), "d0a850", weights=head)
	m.beam((0, -0.24, 1.88), (0, -0.1, 2.085), (0.04, 0.03), "d0a850", weights=head)
	m.ball(0.032, (0, 0.005, 2.11), "d0a850", fine=1, weights=head)
	for x in (-1, 1):
		m.ball((0.11, 0.115, 0.075), (0.2 * x, 0.055, 1.475), steel, fine=2, weights=arm, turn=(0, 24 * x, 0))
		m.lathe([(0.118, 0), (0.118, 0.022)], "d0a850", sides=12, at=(0.222 * x, 0.055, 1.432), turn=(0, 24 * x, 0), weights=arm, close=(False, False))
	# A star on the chest.
	for i in range(4):
		a = TAU * i / 8
		m.beam((-math.cos(a) * 0.07, -0.168, 1.24 - math.sin(a) * 0.07), (math.cos(a) * 0.07, -0.168, 1.24 + math.sin(a) * 0.07), 0.02, "f2d98a", weights=chest)


def hedge_witch(m):
	skin = "f0c4a4"
	body(m, ("3b2250", "6f4390"), "c88adf", ("34204a", "60407e"), ("2b2036", "44324f"), ("2b2030", "54405a"), skin, hem=0.36)
	face(m, skin, brows="a89ac0", eyes="2a3a5c")
	hair(m, ("9a92b8", "f0eaff"), 0.42)
	cape(m, ("2c1a40", "573a78"), 0.28, 0.26, "c88adf")
	# The hat: a wide brim that waves, a cone that has given up half way.
	hat = ("2f1c44", "64408a")
	m.lathe([(0.19, 1.9), (0.3, 1.895), (0.4, 1.875), (0.405, 1.89), (0.3, 1.925), (0.2, 1.945)], hat, sides=14, rough=0.05, at=(0, 0.01, 0), weights=head, close=(False, False))
	m.tube([(0, 0.01, 1.9, 0.208), (0, 0.02, 2.02, 0.172), (0.01, 0.05, 2.17, 0.115), (0.06, 0.13, 2.3, 0.07), (0.16, 0.19, 2.33, 0.035), (0.22, 0.2, 2.25, 0.008)], hat, sides=12, rings=12, rough=0.03, weights=head)
	m.lathe([(0.213, 1.925), (0.217, 1.935), (0.2, 1.985), (0.19, 1.99)], "e0b050", sides=12, at=(0, 0.01, 0), weights=head, close=(False, False))
	m.ball(0.032, (0.23, 0.2, 2.21), "fff0a8", fine=1, weights=head, glow=True)
	m.ball((0.03, 0.014, 0.038), (0, -0.175, 1.37), "8ff5e6", fine=1, weights=chest, glow=True)


def northerner(m):
	skin = "e8a684"
	body(m, ("4a3a30", "7d6450"), "b49a78", ("6a3a34", "a05a48"), ("3a3f4f", "59627a"), ("54402f", "8d7355"), skin, bare_arms=True, stout=1.14)
	face(m, skin, smile=False, brows="c4622a", nose=1.25)
	beard(m, ("a8431c", "f0913c"), 0.28, 1.1)
	for x in (-1, 1):
		# Braids with rings.
		m.tube([(0.075 * x, -0.17, 1.58, 0.032), (0.09 * x, -0.2, 1.46, 0.034), (0.085 * x, -0.215, 1.34, 0.014)], ("a8431c", "f0913c"), sides=6, rings=5, rough=0.1, weights=head)
		m.lathe([(0.036, 0), (0.036, 0.03)], "e0b050", sides=7, at=(0.09 * x, -0.205, 1.4), weights=head, close=(False, False))
	hair(m, ("a8431c", "e07f34"), 0.12, fringe=False)
	iron = ("3f4560", "8d97b2")
	m.lathe([(0.225, 1.85), (0.235, 1.875), (0.22, 1.95), (0.165, 2.04), (0.07, 2.095), (0.01, 2.105)], iron, sides=12, at=(0, 0.01, 0), weights=head, close=(False, True))
	m.lathe([(0.23, 1.84), (0.25, 1.85), (0.246, 1.885), (0.228, 1.895)], "a8743c", sides=12, at=(0, 0.01, 0), weights=head, close=(False, False))
	for x in (-1, 1):
		m.tube([(0.19 * x, 0.01, 1.95, 0.062), (0.31 * x, 0.0, 1.97, 0.055), (0.385 * x, -0.02, 2.07, 0.04), (0.38 * x, -0.03, 2.2, 0.022), (0.33 * x, -0.03, 2.3, 0.003)],
			lambda at, n: mix(rgb("e8d8b8"), rgb("6a4a3a"), rise(2.08, 2.28, at.z)), sides=8, rings=9, weights=head)
		m.lathe([(0.072, -0.02), (0.07, 0.03)], "a8743c", sides=8, at=(0.215 * x, 0.01, 1.955), turn=(0, 80 * x, 0), weights=head)
	# Fur over the shoulders.
	balls = []
	for i in range(13):
		a = TAU * i / 13
		balls.append((math.sin(a) * 0.235, 0.03 + math.cos(a) * 0.15, 1.43 - 0.02 * (i % 2), (0.085, 0.07, 0.075)))
	m.clump(balls, ("5c4a44", "b8a290"), 420, voxel=0.024, rough=0.05, grain=14, weights=lambda at: chest(at) if abs(at.x) < 0.2 else {"spine_03": 0.6, ("upperarm_l" if at.x > 0 else "upperarm_r"): 0.4})
	m.beam((-0.16, -0.155, 1.36), (0.16, -0.185, 1.03), (0.05, 0.022), "4a2f2a", weights=torso)


def ranger(m):
	skin = "b9826a"
	body(m, ("3c3350", "65587c"), "e0a05a", ("7a5a48", "b58a68"), ("4b3f38", "6b5a4c"), ("4a3226", "7c573c"), skin, stout=0.94)
	face(m, skin, ears=0.13, brows="d8d4e0", eyes="3a2a1c", blush="c8604a")
	hair(m, ("8f8ca4", "ece8f4"), 0.3)
	rust = ("5a2a2c", "b0583e")
	cape(m, rust, 0.27, 0.36, "e0a05a")
	# A hood that ends in a point, pushed back enough to see them.
	mesh = bmesh.new()
	rows, columns = 8, 12
	grid = []
	for j in range(rows + 1):
		t = j / rows
		row = []
		for i in range(columns + 1):
			a = -2.15 + 4.3 * i / columns
			spine = along([(0, -0.17, 0.235), (0, -0.02, 0.26), (0, 0.13, 0.2), (0, 0.27, 0.075), (0, 0.36, 0.008)], t)
			top = along([(1.82,), (1.84,), (1.82,), (1.79,), (1.72,)], t)[0]
			row.append(mesh.verts.new((math.sin(a) * spine[2], spine[1], top + math.cos(a) * spine[2] * 1.04)))
		grid.append(row)
	for j in range(rows):
		for i in range(columns):
			a, b, c, d = grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]
			mesh.faces.new((a, b, d) if (i + j) % 2 else (a, b, c))
			mesh.faces.new((b, c, d) if (i + j) % 2 else (a, c, d))
	m.add(mesh, lambda at, n: rgb("e0a05a") if at.y < -0.13 else mix(rgb(rust[0]), rgb(rust[1]), (at.z - 1.55) / 0.5), weights=head)
	# A quiver.
	m.tube([(0.1, 0.2, 1.0, 0.055), (-0.08, 0.24, 1.42, 0.072)], ("5a3a2c", "93643f"), sides=8, rings=4, weights=chest)
	for i in range(5):
		x, y = -0.1 + 0.032 * math.cos(i * 1.25), 0.245 + 0.032 * math.sin(i * 1.25)
		m.tube([(x + 0.03, y, 1.38, 0.007), (x - 0.03, y, 1.55, 0.007)], "d8c09a", sides=4, rings=1, weights=chest)
		m.box((0.035, 0.008, 0.07), (x - 0.026, y, 1.545), ("ff8a7a", "fff0d8")[i % 2], turn=(0, -19, i * 40), weights=chest)


def goblin(m):
	skin = "7fae5a"
	body(m, ("5a3a34", "8a5f48"), "c8a070", ("7fae5a", "7fae5a"), ("4a3a30", "6a5442"), ("3a2a26", "5f463a"), skin, bare_arms=True, stout=1.06, hem=0.74)
	face(m, skin, ears=0.27, wide=1.12, eyes="ffd94a", glow=True, brows="4a6a34", blush="c88a58", nose=1.7)
	for x in (-1, 1):
		m.ball((0.011, 0.02, 0.032), (0.045 * x, -0.19, 1.655), "fff6dc", fine=1, weights=head)
	m.lathe([(0.2, 1.93), (0.17, 2.0), (0.09, 2.05), (0.02, 2.06)], ("6a3a30", "a8604a"), sides=10, at=(0, 0.01, 0), rough=0.06, weights=head, close=(False, True))
	m.lathe([(0.23, 1.44), (0.19, 1.5), (0.12, 1.53)], ("3f5a4a", "6a8a62"), sides=11, rough=0.09, stretch=(1.1, 0.9), weights=chest, close=(False, False))
	m.beam((-0.02, -0.19, 1.42), (0.01, -0.2, 1.36), 0.035, "f0e4c8", weights=chest)


# What they carry -----------------------------------------------------------------------------------------------------------

def sword(m):
	m.tube([(0, 0, -0.1, 0.02), (0, 0, 0.08, 0.022)], ("4a2f2a", "7a4f3c"), sides=7, rings=4)
	m.ball(0.036, (0, 0, -0.12), "e0b050", fine=1)
	m.tube([(0, -0.15, 0.125, 0.018), (0, 0, 0.095, 0.026), (0, 0.15, 0.125, 0.018)], "e0b050", sides=6, rings=6)
	mesh = bmesh.new()
	rows = []
	for z, w in [(0.1, 0.05), (0.2, 0.046), (0.62, 0.054), (0.78, 0.04)]:
		rows.append([mesh.verts.new((x, y, z)) for x, y in [(0, -w), (0.014, 0), (0, w), (-0.014, 0)]])
	tip = mesh.verts.new((0, 0, 0.9))
	for a, b in zip(rows, rows[1:]):
		for k in range(4):
			n = (k + 1) % 4
			mesh.faces.new((a[k], a[n], b[n], b[k]))
	for k in range(4):
		mesh.faces.new((rows[-1][k], rows[-1][(k + 1) % 4], tip))
	m.add(mesh, lambda at, n: mix(rgb("8fa0bc"), rgb("e8f0fa"), 0.5 + 0.5 * n.y))


def axe(m):
	m.tube([(0, 0, -0.28, 0.024), (0, 0.01, 0.2, 0.021), (0, 0, 0.66, 0.024)], ("5a3a2c", "8f6444"), sides=7, rings=6)
	mesh = bmesh.new()
	outline = [(0.03, 0.42), (-0.06, 0.45), (-0.19, 0.33), (-0.235, 0.46), (-0.235, 0.6), (-0.19, 0.72), (-0.06, 0.61), (0.03, 0.63), (0.07, 0.525)]
	sides = [[mesh.verts.new((x * (0.15 if y < -0.1 else 1.0), y, z)) for y, z in outline] for x in (-0.026, 0.026)]
	mesh.faces.new(sides[0])
	mesh.faces.new(sides[1][::-1])
	for k in range(len(outline)):
		n = (k + 1) % len(outline)
		mesh.faces.new((sides[0][n], sides[0][k], sides[1][k], sides[1][n]))
	bmesh.ops.recalc_face_normals(mesh, faces=mesh.faces[:])
	bmesh.ops.triangulate(mesh, faces=mesh.faces[:])
	m.add(mesh, lambda at, n: mix(rgb("dce6f2"), rgb("59627e"), rise(-0.23, -0.12, at.y)))
	m.lathe([(0.034, 0.44), (0.034, 0.47)], "e0b050", sides=7)


def staff(m):
	m.tube([(0.0, 0.0, -0.85, 0.022), (0.02, 0, -0.3, 0.026), (-0.02, 0.01, 0.2, 0.027), (0.01, 0, 0.62, 0.03), (0.09, 0, 0.78, 0.028), (0.06, 0, 0.95, 0.02), (-0.03, 0, 0.98, 0.008)],
		("3a2733", "7a5a52"), sides=7, rings=16, rough=0.08)
	m.tube([(0.01, 0, 0.6, 0.022), (-0.08, 0, 0.74, 0.02), (-0.09, 0, 0.86, 0.006)], ("3a2733", "7a5a52"), sides=6, rings=5)
	m.lathe([(0.004, -0.085), (0.05, -0.01), (0.04, 0.035), (0.003, 0.1)], ("5ad8d8", "c8fff4"), sides=6, at=(0.0, 0, 0.82), glow=True)


def round_shield(m):
	boards = [rgb("35589a"), rgb("4f82c8"), rgb("e8dcc0")]
	for i in range(6):
		x = -0.29 + 0.58 * (i + 0.5) / 6
		tall = math.sqrt(0.315 ** 2 - x * x)
		m.box((0.09, 0.03, tall * 2), (x, 0.0, 0.0), lambda at, n, c=boards[2 if i in (2, 3) else i % 2]: c, bevel=0.25, jitter=0.07)
	for i in range(16):
		a, b = TAU * i / 16, TAU * (i + 1) / 16
		m.beam((math.cos(a) * 0.32, 0, math.sin(a) * 0.32), (math.cos(b) * 0.32, 0, math.sin(b) * 0.32), (0.045, 0.045), ("7f8ba6" if i % 4 else "e0b050"), wobble=0)
	m.ball((0.09, 0.07, 0.09), (0, 0.02, 0), ("7f8ba6", "d4deea"), fine=2)


def bow(m):
	m.tube([(0, -0.17, -0.55, 0.009), (0, -0.05, -0.42, 0.017), (0, 0.02, -0.14, 0.022), (0, 0.0, 0.0, 0.024), (0, 0.02, 0.14, 0.022), (0, -0.05, 0.42, 0.017), (0, -0.17, 0.55, 0.009)],
		("5a3a2c", "a8744a"), sides=6, rings=14)
	m.tube([(0, -0.165, -0.55, 0.004), (0, -0.165, 0.55, 0.004)], "efe4cc", sides=3, rings=1)
	m.lathe([(0.03, -0.06), (0.03, 0.06)], "4f7d54", sides=7)


PEOPLE = {"footman": footman, "hedge_witch": hedge_witch, "northerner": northerner, "ranger": ranger, "goblin": goblin}
THINGS = {"sword": sword, "axe": axe, "staff": staff, "round_shield": round_shield, "bow": bow}

if __name__ == "__main__":
	args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [os.getcwd()]
	folder = os.path.join(args[0], OUT)
	os.makedirs(folder, exist_ok=True)
	for name in args[1:] or [*PEOPLE, *THINGS]:
		bpy.ops.wm.read_factory_settings(use_empty=True)
		model = Model(name, 7)
		if name in THINGS:
			THINGS[name](model)
			model.finish(folder, shade=0.6, reach=0.2, ground=False)
			continue
		bpy.ops.import_scene.gltf(filepath=os.path.join(args[0], MANNEQUIN))
		skeleton = next(o for o in bpy.data.objects if o.type == "ARMATURE")
		for each in [o for o in bpy.data.objects if o.type == "MESH"]:
			bpy.data.objects.remove(each, do_unlink=True)
		PEOPLE[name](model)
		# Bigger heads than anybody needs.
		for point, bones in zip(model.points, model.bones):
			point.xyz = NECK + (point - NECK) * (1.0 + 0.17 * bones.get("Head", 0.0))
		model.finish(folder, shade=0.6, reach=0.24, ground=False, angle=60, armature=skeleton)
