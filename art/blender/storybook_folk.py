# The people of matches in the storybook look, in parts that the game puts together: bodies by what they wear, heads by
# their folk, faces that show what they feel, hair, beards, helmets, and what hangs on them. Run like storybook.py:
#   blender -b --python art/blender/storybook_folk.py -- <folder of the project> [names...]
# It writes art/models/storybook/folk/<name>.glb. Bodies are on the mannequin's skeleton; everything else is made where
# it is on the mannequin at rest, and moves with one bone (see components/rigged_squad.gd).
#
# Skin, clothes, hair and the team's colour are dyed by the game: here they are only light and dark (DYES in
# storybook_kit.py). Faces have shapes, mixed by components/mood.gd: blink, wide, angry, sad, joy; mouths: open, smile, frown.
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
from storybook_people import ARM_Y, ARM_Z, MANNEQUIN, NECK, arm, boot, chest, cloak, fist, head, leg, torso, waist

OUT = "art/models/storybook/folk"
# Dyed things, from dark to light; steel and leather have colours of their own.
CLOTH, PALE = ("a8a8a8", "ffffff"), ("d0d0d0", "ffffff")
STEEL, IRON, RUST = ("5b6580", "c0cadc"), ("3f4560", "8d97b2"), ("4a3f48", "8a7468")
LEATHER, GOLD = ("4a2f2a", "84583f"), "e0b050"


# Bodies ------------------------------------------------------------------------------------------------------------------

def beside(weights, x):
	"""Those of one leg, for what reaches over to the other's side."""
	return lambda at: weights(Vector((max(at.x * x, 0.03) * x, at.y, at.z)))


def legs(m, s=1.0, dye="trousers", paws=False):
	for x in (-1, 1):
		m.tube([(0.1 * x, 0.0, 0.94, 0.115 * s), (0.105 * x, 0.0, 0.72, 0.108), (0.1 * x, -0.005, 0.53, 0.085), (0.1 * x, 0.015, 0.34, 0.08), (0.1 * x, 0.02, 0.2, 0.07)],
			CLOTH, sides=8, rings=8, weights=beside(leg, x), dye=dye)
		if paws:
			m.clump([(0.1 * x, 0.03, 0.09, (0.085, 0.1, 0.1)), (0.103 * x, -0.1, 0.06, (0.1, 0.13, 0.065)), (0.106 * x, -0.19, 0.05, (0.1, 0.07, 0.05))], CLOTH, 120, voxel=0.022, rough=0.0, weights=boot, dye="skin")
			for k in (-1, 0, 1):
				m.tube([(0.106 * x + 0.055 * k, -0.23, 0.05, 0.016), (0.106 * x + 0.06 * k, -0.285, 0.015, 0.002)], "f0e6d0", sides=4, rings=2, weights=boot)
			continue
		m.lathe([(0.1, 0.13), (0.094, 0.24), (0.112, 0.35), (0.125, 0.37), (0.118, 0.41), (0.085, 0.41)], PALE, sides=9, at=(0.1 * x, 0.02, 0), weights=beside(lambda at: leg(at) if at.z > 0.2 else boot(at), x), dye="boots")
		m.clump([(0.1 * x, 0.03, 0.09, (0.092, 0.11, 0.1)), (0.103 * x, -0.1, 0.07, (0.092, 0.12, 0.078)), (0.106 * x, -0.19, 0.062, (0.09, 0.085, 0.068))],
			lambda at, n: rgb("707070") if at.z < 0.02 else mix(rgb("c0c0c0"), rgb("ffffff"), at.z * 6), 130, voxel=0.022, rough=0.0, weights=beside(boot, x), dye="boots")


def arms(m, upper="shirt", lower="sleeves", cuffs=LEATHER, wide=1.0, claws=False):
	for x in (-1, 1):
		m.tube([(0.1 * x, ARM_Y - 0.03, 1.405, 0.105), (0.2 * x, ARM_Y - 0.01, 1.43, 0.1), (0.34 * x, ARM_Y, ARM_Z, 0.083 * wide), (0.47 * x, ARM_Y, ARM_Z, 0.073 * wide), (0.6 * x, ARM_Y, ARM_Z, 0.07), (0.73 * x, ARM_Y, ARM_Z, 0.062)],
			lambda at, n: mix(rgb("b4b4b4"), rgb("ffffff"), 0.5 + 0.5 * n.z), sides=8, rings=11, weights=arm, dye=lambda at, n: lower if abs(at.x) > 0.44 else upper)
		if cuffs:
			m.lathe([(0.07, -0.085), (0.082, -0.07), (0.088, 0.06), (0.074, 0.075)], cuffs, sides=8, at=(0.655 * x, ARM_Y, ARM_Z), turn=(0, 90 * x, 0), weights=arm, close=(False, False))
		m.clump([(0.8 * x, ARM_Y, ARM_Z - 0.004, (0.058, 0.064, 0.046)), (0.85 * x, ARM_Y, ARM_Z - 0.022, (0.046, 0.064, 0.05)), (0.79 * x, ARM_Y - 0.06, ARM_Z - 0.02, (0.05, 0.028, 0.027))],
			PALE, 110, voxel=0.014, rough=0.0, weights=fist, dye="skin")
		for k in range(4 if claws else 0):
			y = ARM_Y - 0.05 + 0.034 * k
			m.tube([(0.885 * x, y, ARM_Z - 0.02, 0.014), (0.95 * x, y, ARM_Z - 0.045, 0.01), (0.985 * x, y, ARM_Z - 0.085, 0.002)], "f0e6d0", sides=4, rings=3, weights=fist)


def trunk(m, s=1.0, paint=CLOTH, dye="shirt", fat=1.0, rough=0.0, low=0.9):
	m.lathe([(0.19 * s, low), (0.192 * s * fat, 0.99), (0.2 * s * fat, 1.1), (0.212 * s, 1.22), (0.205, 1.33), (0.165, 1.43), (0.1, 1.5)],
		paint, sides=14, stretch=(1.0, 0.8), weights=torso, at=(0, 0.01, 0), dye=dye, rough=rough)
	m.lathe([(0.088, 1.46), (0.08, 1.6)], PALE, sides=9, weights=head, dye="skin")


def skirt(m, hem, s=1.0, paint=CLOTH, dye="shirt", trim="team", rough=0.035, flare=1.0):
	m.lathe([(0.3 * s * flare, hem), (0.262 * s * (1 + flare) / 2, hem + 0.09), (0.222 * s, 0.86), (0.196 * s, 0.97)], paint, sides=14, stretch=(1.0, 0.84), rough=rough,
		close=(False, False), weights=torso, at=(0, 0.01, 0), dye=lambda at, n: trim if trim and at.z < hem + 0.05 else dye)


def belt(m, s=1.0, paint="4a2f2a", pouch=True):
	m.lathe([(0.2 * s, 0.945), (0.213 * s, 0.955), (0.213 * s, 1.005), (0.2 * s, 1.015)], paint, sides=14, stretch=(1.0, 0.82), at=(0, 0.01, 0), weights=waist, close=(False, False))
	m.box((0.075, 0.03, 0.07), (0, -0.168 * s, 0.98), GOLD, bevel=0.25, weights=waist)


def scarf(m, dye="team"):
	"""Whose people they are can be seen from all sides."""
	m.lathe([(0.15, 1.44), (0.172, 1.47), (0.15, 1.525), (0.1, 1.535)], PALE, sides=11, stretch=(1.08, 0.92), at=(0, 0.01, 0), weights=chest, close=(False, False), dye=dye, rough=0.03)


def tabard(m, low=0.62, high=1.4, wide=0.13):
	"""A strip of the team's colour down the front and the back."""
	for side in (-1, 1):
		mesh = bmesh.new()
		rows = []
		for i in range(9):
			z = high + (low - high) * i / 8
			r = along([(0.17,), (0.178,), (0.17,), (0.168,), (0.2,), (0.262,)], (high - z) / (high - 0.62) if z > 0.62 else 1.0)[0] + 0.042
			w = wide * (0.8 + 0.2 * i / 8)
			rows.append([mesh.verts.new((w * u, 0.01 + side * r * (1 - 0.22 * abs(u) ** 2), z - (0.05 * (1 - abs(u)) if i == 8 else 0))) for u in (-1, -0.45, 0.45, 1)])
		for a, b in zip(rows, rows[1:]):
			for k in range(3):
				quad = (a[k], a[k + 1], b[k + 1], b[k])
				mesh.faces.new(quad if side > 0 else quad[::-1])
		m.add(mesh, CLOTH, weights=torso, dye="team")


def body_cloth(m):
	legs(m)
	trunk(m)
	skirt(m, 0.66)
	belt(m)
	arms(m)
	scarf(m)


def body_apron(m):
	body_cloth(m)
	mesh = bmesh.new()
	rows = [[mesh.verts.new((w * u, 0.01 - r * (1 - 0.2 * abs(u) ** 2), z)) for u in (-1, -0.4, 0.4, 1)] for z, w, r in
		((1.36, 0.1, 0.19), (1.2, 0.15, 0.192), (1.0, 0.17, 0.19), (0.8, 0.2, 0.235), (0.6, 0.22, 0.285))]
	for a, b in zip(rows, rows[1:]):
		for k in range(3):
			mesh.faces.new((a[k], b[k], b[k + 1], a[k + 1]))
	m.add(mesh, ("6b4636", "a87450"), weights=torso)


def body_robe(m):
	legs(m)
	trunk(m)
	skirt(m, 0.3, flare=1.12)
	belt(m)
	arms(m, lower="shirt", cuffs=None, wide=1.12)
	for x in (-1, 1):
		m.lathe([(0.07, -0.16), (0.1, -0.02), (0.135, 0.09), (0.125, 0.1), (0.06, 0.05)], CLOTH, sides=9, at=(0.64 * x, ARM_Y, ARM_Z), turn=(0, 90 * x, 0), weights=arm, close=(False, False), dye=lambda at, n: "team" if abs(at.x) > 0.7 else "shirt")
	scarf(m)


def body_bare(m):
	legs(m)
	trunk(m, dye="skin", paint=PALE)
	for x in (-1, 1):
		m.ball((0.1, 0.05, 0.075), (0.085 * x, -0.125, 1.33), PALE, fine=2, weights=chest, dye="skin")
	m.ball((0.12, 0.05, 0.13), (0, -0.115, 1.1), PALE, fine=2, weights=torso, dye="skin")
	skirt(m, 0.7, dye="trousers", rough=0.09)
	belt(m, paint=LEATHER)
	arms(m, "skin", "skin")
	m.beam((-0.15, -0.15, 1.38), (0.17, -0.18, 1.03), (0.05, 0.022), "4a2f2a", weights=torso)


def body_padded(m):
	"""Quilted: rings of padding, buttoned down the front."""
	legs(m)
	trunk(m, 0.98)
	for i in range(6):
		z = 1.05 + 0.065 * i
		r = along([(0.2,), (0.21,), (0.214,), (0.2,), (0.175,)], i / 6)[0]
		m.lathe([(r, z - 0.033), (r + 0.016, z), (r, z + 0.033)], CLOTH, sides=14, stretch=(1.0, 0.82), at=(0, 0.01, 0), weights=torso, close=(False, False), dye="shirt")
	for i in range(4):
		m.ball(0.016, (0, -0.19 + 0.004 * i, 1.07 + 0.085 * i), GOLD, fine=1, weights=torso)
	skirt(m, 0.68, 1.06)
	belt(m, 1.04)
	arms(m, wide=1.18, lower="shirt")
	for x in (-1, 1):
		m.ball((0.115, 0.12, 0.08), (0.19 * x, 0.05, 1.46), CLOTH, fine=2, weights=arm, dye="shirt", turn=(0, 22 * x, 0))
	scarf(m)


def body_mail(m, metal=STEEL, torn=False):
	"""Scales in rows, each row under the one above."""
	legs(m)
	trunk(m, 0.97, metal, "")
	for i in range(8):
		z = 0.78 + 0.082 * i
		r = along([(0.262,), (0.225,), (0.208,), (0.21,), (0.218,), (0.214,), (0.196,), (0.165,)], i / 7)[0]
		m.lathe([(r + 0.022, z - 0.055), (r + 0.012, z), (r - 0.012, z + 0.05)], lambda at, n, i=i: mix(rgb(metal[0]), rgb(metal[1]), 0.35 + 0.35 * (i % 2) + 0.3 * n.z),
			sides=16, stretch=(1.0, 0.83), at=(0, 0.01, 0), weights=torso, close=(False, False), rough=0.07 if torn else 0.015)
	belt(m, 1.07)
	arms(m, "shirt", "sleeves")
	for x in (-1, 1):
		for k, (at_x, r) in enumerate(((0.19, 0.118), (0.26, 0.11), (0.33, 0.102))):
			m.lathe([(r - 0.01, -0.05), (r, 0.0), (r + 0.012, 0.05)], lambda at, n, k=k: mix(rgb(metal[0]), rgb(metal[1]), 0.4 + 0.3 * (k % 2) + 0.3 * n.z), sides=10, at=(at_x * x, ARM_Y - 0.01, ARM_Z - 0.005), turn=(0, 90 * x, 0), weights=arm, close=(False, False))
	if not torn:
		tabard(m)
	scarf(m, "team" if not torn else "trousers")


def body_barrow(m):
	body_mail(m, RUST, True)


def body_plate(m):
	legs(m)
	trunk(m, 1.02, STEEL, "")
	# A breastplate with a ridge, and what protects the hips.
	m.clump([(0.0, -0.075, 1.28, (0.19, 0.125, 0.16)), (0.0, -0.07, 1.14, (0.165, 0.115, 0.13)), (0, 0.06, 1.26, (0.2, 0.12, 0.17))], STEEL, 260, voxel=0.026, rough=0.0, weights=torso)
	m.beam((0, -0.203, 1.38), (0, -0.2, 1.1), (0.024, 0.02), GOLD, weights=torso)
	skirt(m, 0.66, 1.05, trim="team", dye="team")
	for i in range(6):
		a = TAU * i / 6 + TAU / 12
		x, y = math.sin(a), math.cos(a)
		m.ball((0.095, 0.095, 0.11), (x * 0.215, 0.01 + y * 0.175, 0.9), STEEL, fine=1, weights=torso)
	belt(m, 1.1)
	arms(m, "shirt", "sleeves", None)
	for x in (-1, 1):
		m.ball((0.135, 0.14, 0.1), (0.205 * x, 0.055, 1.47), STEEL, fine=2, weights=arm, turn=(0, 24 * x, 0))
		m.lathe([(0.142, 0), (0.142, 0.024)], GOLD, sides=12, at=(0.235 * x, 0.055, 1.425), turn=(0, 24 * x, 0), weights=arm, close=(False, False))
		m.ball((0.07, 0.088, 0.085), (0.465 * x, ARM_Y + 0.012, ARM_Z), STEEL, fine=1, weights=arm)
		m.lathe([(0.072, -0.1), (0.086, -0.08), (0.1, 0.07), (0.084, 0.085)], STEEL, sides=9, at=(0.65 * x, ARM_Y, ARM_Z), turn=(0, 90 * x, 0), weights=arm, close=(False, False))
		m.ball((0.095, 0.1, 0.085), (0.1 * x, -0.03, 0.53), STEEL, fine=1, weights=leg)
		m.lathe([(0.1, 0.17), (0.105, 0.3), (0.115, 0.46)], STEEL, sides=9, at=(0.1 * x, 0.01, 0), weights=beside(leg, x), close=(False, False))
	scarf(m)


def body_fur(m):
	"""A werewolf from the neck down."""
	legs(m, 1.1, "skin", paws=True)
	trunk(m, 1.06, CLOTH, "skin")
	balls = [(math.sin(TAU * i / 12) * 0.2, 0.02 + math.cos(TAU * i / 12) * 0.15, 1.42 - 0.03 * (i % 2), (0.1, 0.085, 0.1)) for i in range(12)]
	balls += [(0, -0.12, 1.3, (0.13, 0.08, 0.12)), (0, -0.12, 1.17, (0.1, 0.07, 0.1)), (0, 0.13, 1.3, (0.13, 0.09, 0.14))]
	m.clump(balls, lambda at, n: mix(rgb("a8a8a8"), rgb("ffffff"), 0.4 + 0.5 * n.z - at.y), 460, voxel=0.026, rough=0.05, grain=13, weights=lambda at: chest(at) if abs(at.x) < 0.2 else {"spine_03": 0.6, ("upperarm_l" if at.x > 0 else "upperarm_r"): 0.4}, dye="skin")
	skirt(m, 0.68, 1.02, trim="", dye="trousers", rough=0.12)
	arms(m, "skin", "skin", None, 1.15, claws=True)
	m.tube([(0, 0.15, 0.96, 0.05), (0, 0.33, 0.9, 0.085), (0.02, 0.5, 0.76, 0.095), (0.05, 0.6, 0.55, 0.01)], CLOTH, sides=8, rings=8, rough=0.08, weights=waist, dye="skin")


SINEW = ("7a7a7a", "ffffff")
BONE = ("b0a07c", "f4ead0")


def body_hollow(m):
	"""Skin over bones, far too tall and bent, with claws that nearly reach the ground."""
	flesh = lambda at, n: mix(rgb("707070"), rgb("ffffff"), 0.45 + 0.4 * n.z + 0.35 * noise.noise(at * 22))
	for x in (-1, 1):
		m.tube([(0.1 * x, 0.0, 0.94, 0.075), (0.115 * x, 0.0, 0.78, 0.07), (0.105 * x, -0.005, 0.56, 0.044), (0.1 * x, -0.005, 0.5, 0.055), (0.1 * x, 0.015, 0.36, 0.05), (0.1 * x, 0.02, 0.14, 0.034)],
			flesh, sides=7, rings=10, weights=beside(leg, x), dye="skin", rough=0.03)
		m.clump([(0.1 * x, 0.04, 0.07, (0.05, 0.07, 0.07)), (0.103 * x, -0.09, 0.045, (0.06, 0.13, 0.04))], flesh, 90, voxel=0.018, rough=0.0, weights=boot, dye="skin")
		for k in (-1, 0, 1):
			m.tube([(0.103 * x + 0.04 * k, -0.17, 0.045, 0.02), (0.105 * x + 0.06 * k, -0.26, 0.045, 0.016), (0.106 * x + 0.066 * k, -0.34, 0.01, 0.002)], BONE, sides=5, rings=3, weights=boot)
	# A spine, what hangs on it, and ribs one could count.
	m.lathe([(0.13, 0.9), (0.14, 0.96), (0.085, 1.03), (0.075, 1.12), (0.1, 1.2)], flesh, sides=9, stretch=(1.0, 0.72), at=(0, 0.03, 0), weights=torso, dye="skin")
	m.clump([(0, 0.045, 1.25, (0.11, 0.07, 0.13)), (0, 0.03, 1.4, (0.14, 0.085, 0.08))] + [(0.15 * x, 0.02, 1.42, (0.09, 0.07, 0.06)) for x in (-1, 1)], "4a4a4a", 220, voxel=0.024, rough=0.0, weights=torso, dye="skin")
	for i in range(6):
		z = 1.405 - 0.058 * i
		r = 0.172 - 0.006 * abs(i - 1.5) ** 1.6
		for x in (-1, 1):
			m.tube([(0.02 * x, 0.12, z + 0.03, 0.016), (r * 0.85 * x, 0.08, z + 0.02, 0.019), (r * x, -0.02, z - 0.01, 0.019), (r * 0.7 * x, -0.115, z - 0.03, 0.016), (0.025 * x, -0.135, z - 0.015, 0.012)],
				flesh, sides=5, rings=9, weights=torso, dye="skin")
	for i in range(9): # Spikes of bone down its back, the longest between the shoulders.
		z = 1.47 - 0.062 * i
		long = (0.2, 0.26, 0.22, 0.13, 0.1, 0.08, 0.08, 0.07, 0.06)[i]
		x = (0.05, -0.04, 0.03, 0, 0, 0, 0, 0, 0)[i]
		m.tube([(x, 0.11, z, 0.026), (x * 1.5, 0.11 + long * 0.55, z + long * 0.35, 0.017), (x * 1.8, 0.11 + long * 0.8, z + long * 0.95, 0.003)], BONE, sides=5, rings=4, weights=torso)
	# Its neck comes forward, in cords.
	for a, r in ((0.0, 0.055), (1.0, 0.028), (-1.0, 0.028), (0.5, 0.024), (-0.5, 0.024)):
		m.tube([(0.075 * a, 0.03, 1.45, r), (0.06 * a, -0.03 - 0.03 * (1 - abs(a)), 1.58, r * 0.85), (0.045 * a, -0.045, 1.72, r * 0.8)], flesh, sides=6, rings=6, weights=lambda at: head(at) if at.z > 1.52 else torso(at), dye="skin")
	for x in (-1, 1):
		m.ball((0.085, 0.08, 0.075), (0.19 * x, 0.015, 1.455), flesh, fine=1, rough=0.1, weights=arm, dye="skin")
		m.tube([(0.16 * x, ARM_Y - 0.01, 1.44, 0.06), (0.3 * x, ARM_Y, ARM_Z, 0.045), (0.43 * x, ARM_Y, ARM_Z, 0.032), (0.47 * x, ARM_Y + 0.012, ARM_Z, 0.046), (0.56 * x, ARM_Y, ARM_Z, 0.042), (0.74 * x, ARM_Y, ARM_Z, 0.027)],
			flesh, sides=7, rings=12, weights=arm, dye="skin", rough=0.03)
		m.tube([(0.47 * x, ARM_Y + 0.04, ARM_Z, 0.018), (0.44 * x, ARM_Y + 0.13, ARM_Z + 0.02, 0.002)], BONE, sides=5, rings=2, weights=arm)
		m.ball((0.06, 0.055, 0.03), (0.79 * x, ARM_Y, ARM_Z - 0.004), flesh, fine=1, weights=fist, dye="skin")
		for k in range(4):
			y = ARM_Y - 0.05 + 0.034 * k
			long = (0.3, 0.37, 0.36, 0.28)[k]
			m.tube([(0.83 * x, y, ARM_Z - 0.01, 0.014), ((0.83 + long * 0.45) * x, y * 1.0 + (k - 1.5) * 0.018, ARM_Z + 0.012, 0.015), ((0.83 + long * 0.75) * x, y + (k - 1.5) * 0.026, ARM_Z - 0.03, 0.012), ((0.83 + long) * x, y + (k - 1.5) * 0.03, ARM_Z - 0.12, 0.002)],
				lambda at, n: mix(rgb("ffffff"), rgb("4a4a4a"), (abs(at.x) - 0.95) * 6), sides=5, rings=7, weights=fist, dye="skin")
		m.tube([(0.78 * x, ARM_Y - 0.05, ARM_Z - 0.01, 0.014), (0.86 * x, ARM_Y - 0.13, ARM_Z - 0.02, 0.012), (0.9 * x, ARM_Y - 0.2, ARM_Z - 0.09, 0.002)], flesh, sides=5, rings=4, weights=fist, dye="skin")


def body_drowned(m):
	"""What she was buried in, or drowned in: a long dress in rags, with weed and moss on it."""
	dress = lambda at, n: mix(rgb("6c6c6c"), rgb("ffffff"), 0.3 + 0.35 * n.z + 0.5 * rise(0.2, 1.3, at.z) + 0.3 * noise.noise(Vector((at.x * 14, at.y * 14, at.z * 5))))
	trunk(m, 0.9, dress, "shirt", rough=0.02)
	m.lathe([(0.34, 0.2), (0.31, 0.45), (0.26, 0.7), (0.19, 0.9), (0.17, 1.02)], dress, sides=15, stretch=(1.0, 0.84), rough=0.07, at=(0, 0.01, 0), weights=torso, close=(False, False), dye="shirt")
	for i in range(15): # Its hem is in tatters.
		a = TAU * i / 15
		c, s = math.cos(a), math.sin(a)
		long = m.dice.uniform(0.1, 0.24)
		m.beam((c * 0.325, 0.01 + s * 0.275, 0.3), (c * 0.345, 0.01 + s * 0.29, 0.22 - long), (0.1, 0.012), dress, bevel=0, weights=torso, dye="shirt")
	for z, r in ((1.02, 0.18), (1.07, 0.182), (1.12, 0.186)): # A cord, wound about her.
		m.lathe([(r, z - 0.016), (r + 0.014, z), (r, z + 0.016)], ("3a3a34", "6c6a58"), sides=12, stretch=(1.0, 0.82), at=(0, 0.01, 0), turn=(4, 3, 0), weights=torso, close=(False, False))
	arms(m, "shirt", "skin", None, 0.82)
	for x in (-1, 1):
		for i in range(5): # Sleeves, or what is left of them.
			a = TAU * i / 5
			y, z = ARM_Y + math.cos(a) * 0.07, ARM_Z + math.sin(a) * 0.06
			m.beam((0.4 * x, y, z), (m.dice.uniform(0.52, 0.62) * x, y * 1.05, z - 0.06), (0.07, 0.012), dress, bevel=0, weights=arm, dye="shirt")
		for k in range(4):
			y = ARM_Y - 0.05 + 0.034 * k
			m.tube([(0.87 * x, y, ARM_Z - 0.02, 0.014), (0.96 * x, y, ARM_Z - 0.03, 0.01), (1.02 * x, y, ARM_Z - 0.07, 0.002)], lambda at, n: mix(rgb("ffffff"), rgb("3a3a44"), (abs(at.x) - 0.9) * 9), sides=4, rings=4, weights=fist, dye="skin")
	for i in range(16): # Weed.
		a, z = i * 2.4, 0.45 + 0.065 * i
		r = along([(0.315,), (0.26,), (0.195,), (0.19,), (0.205,)], (z - 0.45) / 0.98)[0]
		p = Vector((math.cos(a) * r, 0.01 + math.sin(a) * r * 0.84, z))
		m.ball((0.055, 0.045, 0.07), p, ("3e5230", "869a48"), fine=1, rough=0.4, weights=torso)
		if i % 2:
			m.tube([(*p, 0.014), (p.x * 1.1, p.y * 1.1, z - 0.13, 0.012), (p.x * 1.12, p.y * 1.12, z - 0.27, 0.002)], ("3e5230", "7c9044"), sides=4, rings=4, weights=torso)


def body_fen(m):
	"""Somebody who has been under water for years: thin, slick, with fins, webs and weed."""
	flesh = lambda at, n: mix(rgb("6e7a70"), rgb("ffffff"), 0.4 + 0.45 * n.z + 0.5 * rise(0.0, 0.16, -at.y) * (abs(at.x) < 0.16) + 0.3 * noise.noise(at * 17))
	legs(m, 0.86, "skin", paws=True)
	trunk(m, 0.9, flesh, "skin", rough=0.02)
	m.ball((0.13, 0.085, 0.13), (0, -0.1, 1.08), flesh, fine=2, weights=torso, dye="skin") # Swollen with water.
	for i in range(5):
		for x in (-1, 1):
			z = 1.4 - 0.05 * i
			m.tube([(0.165 * x, -0.02, z, 0.013), (0.12 * x, -0.13, z - 0.015, 0.013), (0.03 * x, -0.165, z - 0.01, 0.007)], flesh, sides=5, rings=5, weights=torso, dye="skin")
	skirt(m, 0.66, dye="trousers", rough=0.14)
	arms(m, "skin", "skin", None, 0.84)
	fin = lambda at, n: mix(rgb("5d8a78"), rgb("d2e2a0"), 0.5 + 2.2 * (at.y - 0.18))
	for i in range(8): # Down its back.
		z = 1.5 - 0.07 * i
		long = (0.1, 0.19, 0.25, 0.25, 0.2, 0.15, 0.1, 0.07)[i]
		m.tube([(0, 0.12, z, 0.045), (0, 0.13 + long * 0.6, z + 0.05, 0.03), (0, 0.13 + long, z + 0.11, 0.003)], fin, sides=4, rings=3, flat=0.3, weights=torso)
	for x in (-1, 1):
		for k in range(3): # From the elbows.
			m.tube([((0.5 + 0.05 * k) * x, ARM_Y + 0.03, ARM_Z, 0.03), ((0.45 + 0.05 * k) * x, ARM_Y + 0.13 - 0.02 * k, ARM_Z + 0.01, 0.003)], ("4e7a68", "a8c48a"), sides=4, rings=2, flat=0.35, weights=arm)
		for k in range(4): # Long webbed fingers.
			y = ARM_Y - 0.055 + 0.036 * k
			m.tube([(0.84 * x, y, ARM_Z - 0.01, 0.017), (0.96 * x, y + (k - 1.5) * 0.014, ARM_Z - 0.02, 0.014), (1.07 * x, y + (k - 1.5) * 0.022, ARM_Z - 0.08, 0.002)], lambda at, n: mix(rgb("ffffff"), rgb("2c3a34"), (abs(at.x) - 0.95) * 9), sides=4, rings=4, weights=fist, dye="skin")
		m.beam((0.84 * x, ARM_Y, ARM_Z - 0.012), (0.97 * x, ARM_Y, ARM_Z - 0.022), (0.13, 0.008), ("6f9484", "b6cca0"), bevel=0, weights=fist)
	for i in range(9): # Weed about its neck and shoulders.
		a = i * 2.4
		x, y, z = math.cos(a) * 0.19, 0.01 + math.sin(a) * 0.15, 1.49 - 0.02 * (i % 3)
		m.ball((0.06, 0.05, 0.045), (x, y, z), ("2c4a2c", "7c9a44"), fine=1, rough=0.4, weights=torso)
		m.tube([(x, y, z, 0.018), (x * 1.12, y * 1.15, z - 0.17, 0.014), (x * 1.1, y * 1.12, z - 0.24 - 0.05 * (i % 4), 0.002)], ("2c4a2c", "6c8c40"), sides=4, rings=4, weights=torso)


# Heads and faces -----------------------------------------------------------------------------------------------------------

# How wide, how long the chin, how big the nose, how heavy the brow; where the eyes are (out, up) and their size.
HEADS = {
	"round": dict(wide=1.0, chin=0.0, jaw=1.0, nose=1.0, brow=0.0, eye=(0.076, 1.762), size=1.0),
	"long": dict(wide=0.93, chin=0.025, jaw=0.86, nose=0.82, brow=0.0, eye=(0.073, 1.768), size=1.04),
	"broad": dict(wide=1.08, chin=0.0, jaw=1.16, nose=1.5, brow=0.35, eye=(0.08, 1.768), size=0.92),
	"brute": dict(wide=1.1, chin=0.02, jaw=1.36, nose=1.15, brow=1.0, eye=(0.078, 1.765), size=0.82),
	"goblin": dict(wide=1.14, chin=0.01, jaw=0.84, nose=1.75, brow=0.3, eye=(0.088, 1.765), size=1.22),
	"gaunt": dict(wide=0.95, chin=0.02, jaw=0.78, nose=0.5, brow=0.4, eye=(0.076, 1.765), size=1.1),
}


def skull(m, wide, chin, jaw, nose, brow, eye, size, hollow=False):
	def paint(at, normal):
		cheek = min((Vector((abs(at.x), at.y, at.z)) - Vector((0.115 * wide, -0.15, 1.7))).length / 0.07, 1.0)
		if hollow:
			return mix(rgb("6a6478"), rgb("ffffff"), 0.2 + 0.8 * cheek)
		return mix((1.0, 0.72, 0.68), (1.0, 1.0, 1.0), 0.3 + 0.7 * cheek)
	balls = [(0, 0.0, 1.79, (0.2 * wide, 0.195, 0.2)), (0, -0.03, 1.69 - chin, (0.172 * wide * jaw, 0.165, 0.14))]
	if brow:
		balls += [(0.07 * x, -0.15, 1.83, (0.085 * wide, 0.045 + 0.022 * brow, 0.03 + 0.012 * brow)) for x in (-1, 1)]
	m.clump(balls, paint, 420, voxel=0.022, rough=0.0, dye="skin", jitter=0.02)
	m.ball((0.034 * nose, 0.042 * nose, 0.033 * nose), (0, -0.2, 1.715), (lambda at, n: (1.0, 0.86, 0.84)) if not hollow else "8a8496", fine=2, dye="skin") if nose > 0.6 else \
		m.ball((0.02, 0.02, 0.03), (0, -0.19, 1.71), "4a4458", fine=1, dye="skin")


def head_of(kind):
	def make(m):
		skull(m, hollow=kind == "gaunt", **HEADS[kind])
		if kind != "goblin":
			for x in (-1, 1):
				m.ball((0.03, 0.035, 0.05), (0.2 * x * HEADS[kind]["wide"], 0.0, 1.74), lambda at, n: (1.0, 0.85, 0.82), fine=1, dye="skin")
		if kind == "goblin":
			pointed_ears(m, 1.14, 0.27)
		if kind in ("brute", "goblin"):
			tusk = 1.0 if kind == "brute" else 0.55
			for x in (-1, 1):
				m.tube([(0.06 * x * (1.2 if tusk == 1 else 0.8), -0.175, 1.625, 0.018 * tusk), (0.07 * x * (1.2 if tusk == 1 else 0.8), -0.205, 1.66, 0.015 * tusk), (0.066 * x * (1.2 if tusk == 1 else 0.8), -0.2, 1.625 + 0.095 * tusk, 0.002)], "fff6dc", sides=6, rings=4)
	return make


def pointed_ears(m, wide=1.0, long=0.13):
	for x in (-1, 1):
		m.tube([(0.17 * x * wide, 0.0, 1.75, 0.04), (0.25 * x * wide, 0.015, 1.78, 0.042), (0.21 * x * wide + long * x * 0.7, 0.05, 1.8 + long * 0.45, 0.022), (0.22 * x * wide + long * x, 0.07, 1.82 + long * 0.72, 0.003)],
			lambda at, n: mix((1, 1, 1), (1.0, 0.74, 0.7), rise(0, 0.6, -n.y)), sides=6, rings=5, flat=0.5, dye="skin")


def face_of(kind):
	"""Eyes and brows, and every shape they take."""
	spec = HEADS[kind]
	out, up = spec["eye"]
	size, wide = spec["size"], spec["wide"]
	front = -0.18 - 0.012 * spec["brow"]
	lift = 0.064 + 0.012 * (size - 1)

	def make(m):
		for x in (-1, 1):
			eye = Vector((out * x * wide, front, up))

			def squash(amount, grow=1.0, bow=0.0, eye=eye):
				def move(at):
					d = at - eye
					return eye + Vector((d.x * grow, d.y, d.z * amount + bow * (1.0 - min(abs(d.x) / (0.031 * size), 1.0) ** 2)))
				return move

			def brow(inner, outer, pinch=0.0, x=x, eye=eye):
				def move(at):
					t = min(max((abs(at.x) - 0.035 * wide) / (0.083 * wide), 0), 1)
					return at + Vector((-x * pinch, 0, inner + (outer - inner) * t))
				return move
			lids = {"blink": squash(0.1, 1.12), "wide": squash(1.22, 1.15), "angry": squash(0.72), "sad": squash(0.86), "joy": squash(0.16, 1.2, 0.022)}
			m.ball((0.031 * size, 0.02, 0.043 * size), eye, "ffffff", fine=2, jitter=0, dye="eyes", shapes=lids)
			m.ball((0.0105 * size, 0.008, 0.0125 * size), eye + Vector((0.01, -0.019, 0.018 * size)), "ffffff", fine=1, jitter=0, glow=True, shapes=lids)
			m.beam((0.035 * x * wide, front - 0.016 - 0.02 * spec["brow"], up + lift), (0.118 * x * wide, front + 0.008 - 0.02 * spec["brow"], up + lift + 0.012), (0.03, 0.024), PALE, bevel=0.35, dye="hair",
				shapes={"blink": brow(-0.006, -0.006), "wide": brow(0.034, 0.03), "angry": brow(-0.032, 0.02, 0.008), "sad": brow(0.034, -0.016, 0.004), "joy": brow(0.016, 0.012)})
	return make


def mouth(m):
	"""A line that becomes a smile, a frown or a shout."""
	middle = Vector((0, -0.187, 1.643))
	mesh = bmesh.new()
	n = 14
	ring, rim = [], []
	for k in range(n):
		a = TAU * k / n
		x, z = math.cos(a) * 0.036, math.sin(a) * 0.0055
		ring.append(mesh.verts.new(middle + Vector((x, 0.16 * abs(x) ** 1.1, z))))
		rim.append(mesh.verts.new(middle + Vector((x * 0.9, 0.012 + 0.16 * abs(x) ** 1.1, z * 0.6))))
	hub = mesh.verts.new(middle + Vector((0, -0.004, 0)))
	for k in range(n):
		j = (k + 1) % n
		mesh.faces.new((hub, ring[j], ring[k]))
		mesh.faces.new((ring[k], ring[j], rim[j], rim[k]))

	def curve(by, grow):
		return lambda at: Vector((at.x * grow, at.y + 0.006 * (grow - 1) * 10 * abs(at.x), at.z + by * ((at.x / 0.036) ** 2 - 0.35)))

	def gape(at):
		d = at - middle
		return middle + Vector((d.x * 0.86, d.y - (0.006 if abs(d.x) < 0.001 else 0), d.z * 6.5 - 0.016))
	m.add(mesh, lambda at, normal: rgb("6e2f3a") if at.z < middle.z else rgb("3a1a2a"), jitter=0, shapes={"open": gape, "smile": curve(0.018, 1.3), "frown": curve(-0.016, 1.05)})


def head_wolf(m):
	def paint(at, normal):
		return mix(rgb("b0b0b0"), rgb("ffffff"), 0.35 + 0.5 * normal.z + 0.5 * rise(-0.1, -0.3, at.y))
	m.clump([(0, 0.0, 1.8, (0.19, 0.19, 0.18)), (0, -0.16, 1.73, (0.095, 0.16, 0.075)), (0, -0.14, 1.66, (0.075, 0.12, 0.045)), (-0.15, 0.03, 1.7, (0.09, 0.11, 0.12)), (0.15, 0.03, 1.7, (0.09, 0.11, 0.12)), (0, 0.12, 1.68, (0.15, 0.1, 0.17))],
		paint, 520, voxel=0.022, rough=0.016, grain=16, dye="skin")
	m.ball((0.034, 0.028, 0.026), (0, -0.325, 1.765), "241a2c", fine=1)
	for x in (-1, 1):
		m.tube([(0.1 * x, 0.02, 1.92, 0.065), (0.14 * x, 0.02, 2.03, 0.05), (0.15 * x, 0.03, 2.15, 0.004)], lambda at, n: mix((1, 1, 1), (0.9, 0.6, 0.6), rise(0.2, 0.7, -n.y)), sides=6, rings=4, flat=0.5, dye="skin")
		m.tube([(0.045 * x, -0.28, 1.7, 0.013), (0.045 * x, -0.285, 1.64, 0.002)], "fff6dc", sides=5, rings=2)


def head_hollow(m):
	"""Somebody's skull, long and old. Its jaw hangs."""
	def paint(at, normal):
		worn = 0.5 + 0.35 * normal.z + 0.35 * noise.noise(at * 16)
		return mix(rgb(BONE[0]), rgb(BONE[1]), worn)
	m.clump([(0, 0.02, 1.84, (0.18, 0.21, 0.165)), (0, -0.11, 1.755, (0.125, 0.12, 0.1)), (0, -0.19, 1.69, (0.075, 0.075, 0.07))] +
		[(0.1 * x, -0.13, 1.735, (0.06, 0.08, 0.035)) for x in (-1, 1)] + [(0.065 * x, -0.185, 1.845, (0.065, 0.04, 0.026)) for x in (-1, 1)], paint, 620, voxel=0.02, rough=0.004, grain=14)
	for x in (-1, 1):
		m.ball((0.046, 0.035, 0.05), (0.07 * x, -0.198, 1.79), "120c10", fine=2)
		m.tube([(0.012 * x, -0.262, 1.755, 0.013), (0.022 * x, -0.262, 1.715, 0.016)], "120c10", sides=6, rings=2)
		m.tube([(0.12 * x, -0.03, 1.68, 0.03), (0.115 * x, -0.07, 1.57, 0.03), (0.07 * x, -0.2, 1.535, 0.028), (0.0, -0.245, 1.535, 0.026)], paint, sides=6, rings=8)
		m.beam((0.05 * x, -0.12, 1.955), (0.085 * x, 0.02, 1.975), 0.008, "4a3a30", bevel=0)
	for i in range(8):
		u = (i - 3.5) / 3.5
		y = -0.25 + 0.05 * u * u
		m.box((0.016, 0.014, 0.04 + 0.012 * (i in (1, 6))), (0.064 * u, y, 1.632), "efe2c0", bevel=0.2)
		m.box((0.015, 0.013, 0.034), (0.06 * u, y + 0.006, 1.57), "e2d2aa", bevel=0.2)
	m.box((0.1, 0.1, 0.03), (0, -0.16, 1.6), "1c0e12", bevel=0)


def face_hollow(m):
	"""Two sparks, far back."""
	for x in (-1, 1):
		eye = Vector((0.07 * x, -0.226, 1.79))

		def squash(amount, eye=eye):
			return lambda at: eye + (at - eye) * amount
		m.ball((0.017, 0.012, 0.017), eye, "ffffff", fine=1, jitter=0, dye="eyes", glow=True, shapes={"blink": squash(0.1), "wide": squash(1.35), "angry": squash(1.2), "sad": squash(0.7), "joy": squash(1.1)})


def head_fen(m):
	"""Flat and wide as a toad's, all mouth, with a fin for hair."""
	def paint(at, normal):
		return mix(rgb("6e7a70"), rgb("ffffff"), 0.42 + 0.35 * normal.z + 0.7 * rise(1.72, 1.6, at.z) + 0.35 * noise.noise(at * 15))
	m.clump([(0, 0.03, 1.8, (0.195, 0.2, 0.14)), (0, -0.1, 1.775, (0.175, 0.13, 0.075)), (0, -0.07, 1.6, (0.165, 0.14, 0.05)), (0, 0.07, 1.66, (0.13, 0.1, 0.12))] +
		[(0.115 * x, -0.09, 1.855, (0.07, 0.07, 0.065)) for x in (-1, 1)] + [(0.155 * x, 0.0, 1.68, (0.045, 0.09, 0.1)) for x in (-1, 1)], paint, 620, voxel=0.02, rough=0.006, grain=14, dye="skin")
	m.box((0.27, 0.2, 0.09), (0, -0.07, 1.675), "2a0f18", bevel=0.3)
	for i in range(11): # Needles, no two alike.
		u = (i - 5) / 5
		x, y = 0.145 * u, -0.215 + 0.1 * u * u
		long = m.dice.uniform(0.035, 0.07)
		m.tube([(x, y, 1.725, 0.011), (x, y - 0.006, 1.725 - long, 0.001)], "e8e4c4", sides=4, rings=1)
		m.tube([(x + 0.012, y + 0.01, 1.632, 0.011), (x + 0.012, y + 0.002, 1.632 + long * 0.8, 0.001)], "e8e4c4", sides=4, rings=1)
	for i in range(6):
		y = -0.13 + 0.07 * i
		high = (0.07, 0.13, 0.18, 0.19, 0.16, 0.11)[i]
		m.tube([(0, y, 1.9, 0.045), (0, y + 0.03, 1.93 + high * 0.6, 0.03), (0, y + 0.075, 1.93 + high, 0.003)], ("5d8a78", "d2e2a0"), sides=4, rings=3, flat=0.3)
	for x in (-1, 1):
		for k in range(4): # Where ears would be.
			m.tube([(0.18 * x, 0.03, 1.77, 0.032), ((0.25 + 0.015 * k) * x, 0.07, 1.86 - 0.055 * k, 0.022), ((0.33 - 0.01 * k) * x, 0.12, 1.91 - 0.085 * k, 0.003)], ("5d8a78", "c4d898"), sides=4, rings=3, flat=0.35)


def face_fen(m):
	"""Pale lamps at the sides of its head."""
	for x in (-1, 1):
		eye = Vector((0.118 * x, -0.145, 1.868))

		def squash(amount, grow=1.0, eye=eye):
			return lambda at: eye + Vector(((at - eye).x * grow, (at - eye).y, (at - eye).z * amount))
		lids = {"blink": squash(0.1), "wide": squash(1.2, 1.2), "angry": squash(0.7), "sad": squash(0.8), "joy": squash(0.4)}
		m.ball((0.046, 0.032, 0.046), eye, "ffffff", fine=2, jitter=0, dye="eyes", glow=True, shapes=lids)
		m.ball((0.011, 0.01, 0.03), eye + Vector((0, -0.027, 0)), "0c1410", fine=1, jitter=0, shapes=lids)


def face_wolf(m):
	for x in (-1, 1):
		eye = Vector((0.083 * x, -0.165, 1.81))

		def squash(amount, tilt=0.0, eye=eye, x=x):
			return lambda at: eye + Vector(((at - eye).x, (at - eye).y, (at - eye).z * amount + tilt * ((at - eye).x * x) / 0.03))
		m.ball((0.03, 0.022, 0.032), eye, "ffffff", fine=2, jitter=0, dye="eyes", shapes={"blink": squash(0.1), "wide": squash(1.3), "angry": squash(0.6, 0.014), "sad": squash(0.8, -0.012), "joy": squash(0.3)})
		m.beam((0.035 * x, -0.175, 1.85), (0.13 * x, -0.13, 1.875), (0.035, 0.03), ("909090", "b0b0b0"), bevel=0.35, dye="skin",
			shapes={"wide": lambda at: at + Vector((0, 0, 0.025)), "angry": lambda at: at + Vector((0, -0.008, -0.03 + 0.25 * (abs(at.x) - 0.035))), "sad": lambda at: at + Vector((0, 0, 0.02 - 0.3 * (abs(at.x) - 0.035)))})


# Hair, beards, and what goes on a head ---------------------------------------------------------------------------------

def scalp():
	return [(0, 0.04, 1.83, (0.215, 0.2, 0.19)), (0, 0.13, 1.72, (0.19, 0.1, 0.17))] + [(0.19 * x, 0.02, 1.75, (0.045, 0.085, 0.11)) for x in (-1, 1)] + \
		[(-0.1, -0.13, 1.905, (0.09, 0.07, 0.05)), (0.05, -0.145, 1.91, (0.12, 0.065, 0.048))]


def tress(m, balls, triangles=420, rough=0.02):
	m.clump(balls, lambda at, n: mix(rgb("a8a8a8"), rgb("ffffff"), 0.5 + 0.4 * n.z + 0.8 * noise.noise(Vector((at.x * 30, at.y * 30, at.z * 4)))), triangles, voxel=0.02, rough=rough, grain=9, dye="hair")


def hair_short(m):
	tress(m, scalp(), 340)


def hair_long(m):
	balls = scalp() + [(0, 0.14, 1.47, (0.15, 0.06, 0.24))]
	for x in (-1, 1):
		balls += [(0.17 * x, 0.07, 1.62, (0.07, 0.07, 0.14)), (0.15 * x, 0.09, 1.42, (0.055, 0.05, 0.18))]
	tress(m, balls)


def hair_drowned(m):
	"""Long, wet, and half over her face."""
	balls = scalp() + [(0, 0.15, 1.42, (0.16, 0.055, 0.3)), (0, 0.17, 1.15, (0.13, 0.04, 0.2))]
	for x in (-1, 1):
		balls += [(0.175 * x, 0.04, 1.6, (0.055, 0.07, 0.17)), (0.17 * x, -0.03, 1.36, (0.045, 0.045, 0.2)), (0.15 * x, -0.1, 1.16, (0.03, 0.03, 0.16)), (0.12 * x, -0.15, 1.74, (0.032, 0.03, 0.14)), (0.135 * x, -0.14, 1.52, (0.026, 0.026, 0.15))]
	tress(m, balls, 620, 0.03)


def hair_tail(m):
	tress(m, scalp() + [(0, 0.24, 1.86, (0.06, 0.06, 0.06)), (0, 0.31, 1.78, (0.07, 0.065, 0.11)), (0, 0.33, 1.62, (0.055, 0.05, 0.13)), (0, 0.31, 1.48, (0.03, 0.03, 0.08))])
	m.lathe([(0.05, -0.014), (0.05, 0.014)], GOLD, sides=8, at=(0, 0.235, 1.86), turn=(90, 0, 0), close=(False, False))


def hair_braid(m):
	tress(m, scalp(), 340)
	for x in (-1, 1):
		for i in range(6):
			m.ball((0.042 - 0.002 * i, 0.038, 0.044), (0.185 * x - 0.008 * x * i, -0.02 - 0.014 * i, 1.63 - 0.058 * i), PALE, fine=1, rough=0.1, dye="hair")
		m.ball(0.022, (0.14 * x, -0.1, 1.29), GOLD, fine=1)


def hair_mohawk(m):
	tress(m, [(0, -0.14 + 0.075 * i, 1.95 + 0.06 * math.sin(i * 0.62), (0.042, 0.062, 0.085)) for i in range(6)] + [(0, 0.2, 1.8, (0.04, 0.05, 0.1))], 200, 0.03)


def hair_topknot(m):
	tress(m, [(0, 0.05, 1.88, (0.17, 0.16, 0.14)), (0, 0.06, 2.03, (0.055, 0.055, 0.05)), (0, 0.11, 2.1, (0.06, 0.065, 0.055)), (0, 0.17, 2.06, (0.035, 0.05, 0.05))], 260)


def whiskers(m, long, wide=1.0, triangles=300):
	balls = [(0.05 * x * wide, -0.172, 1.668, (0.066, 0.05, 0.033)) for x in (-1, 1)]
	balls += [(0.14 * x * wide, -0.07, 1.67, (0.06, 0.09, 0.09)) for x in (-1, 1)]
	balls += [(0.09 * x * wide, -0.145, 1.595, (0.085, 0.07, 0.07)) for x in (-1, 1)]
	for i in range(3):
		t = (i + 1) / 3
		balls.append((0.0, -0.165 - 0.025 * t, 1.59 - long * t, ((0.125 - 0.07 * t) * wide, 0.07 - 0.02 * t, 0.07 + long * 0.16)))
	tress(m, balls, triangles)


def moustache(m):
	for x in (-1, 1):
		m.tube([(0.0, -0.215, 1.672, 0.022), (0.05 * x, -0.21, 1.668, 0.026), (0.11 * x, -0.175, 1.645, 0.016), (0.145 * x, -0.15, 1.675, 0.003)], PALE, sides=6, rings=6, dye="hair")


def dome(m, paint, rings, sides=12):
	m.lathe(rings, paint, sides=sides, at=(0, 0.005, 0), close=(False, True))


def brim(m, paint=GOLD, wide=0.0):
	m.lathe([(0.226, 1.838), (0.25 + wide, 1.842 - wide * 0.3), (0.248 + wide, 1.872 - wide * 0.3), (0.226, 1.888)], paint, sides=12, at=(0, 0.005, 0), close=(False, False))


CAP = [(0.226, 1.845), (0.237, 1.87), (0.224, 1.945), (0.17, 2.03), (0.08, 2.085), (0.02, 2.1)]


def helmet(m):
	dome(m, STEEL, CAP[:3] + [(0.16, 2.05), (0.07, 2.15), (0.01, 2.2)])
	brim(m)
	m.beam((0, -0.245, 1.9), (0, -0.25, 1.75), (0.042, 0.022), GOLD)
	m.ball(0.022, (0, 0.005, 2.2), GOLD, fine=1)


def helmet_kettle(m):
	dome(m, STEEL, CAP)
	m.lathe([(0.22, 1.9), (0.33, 1.86), (0.335, 1.872), (0.22, 1.925)], STEEL, sides=14, at=(0, 0.005, 0), close=(False, False))
	m.ball(0.03, (0, 0.005, 2.1), GOLD, fine=1)


def helmet_great(m):
	"""All one can see is the slit, with the dark behind."""
	m.lathe([(0.19, 1.57), (0.226, 1.62), (0.238, 1.75), (0.236, 1.9), (0.2, 2.0), (0.1, 2.05), (0.02, 2.06)], STEEL, sides=12, at=(0, -0.005, 0), close=(False, True))
	m.box((0.24, 0.05, 0.032), (0, -0.222, 1.79), "16121f", bevel=0.2)
	m.beam((0, -0.252, 1.98), (0, -0.25, 1.6), (0.04, 0.02), GOLD)
	m.beam((-0.14, -0.215, 1.83), (0.14, -0.215, 1.83), (0.02, 0.05), GOLD)
	for i in range(6):
		m.ball(0.011, (0.045 + 0.035 * (i % 3), -0.222 + 0.01 * (i % 3), 1.7 - 0.045 * (i // 3)), "16121f", fine=1)
	m.tube([(0, 0.02, 2.04, 0.03), (0, 0.08, 2.17, 0.055), (0, 0.22, 2.2, 0.05), (0, 0.32, 2.08, 0.01)], PALE, sides=7, rings=7, rough=0.12, dye="team")


def helmet_dwarf(m):
	dome(m, IRON, CAP)
	brim(m, GOLD, 0.01)
	for a in (0, 60, 120):
		x, y = math.cos(math.radians(a)), math.sin(math.radians(a))
		m.tube([(x * 0.24, y * 0.24, 1.88, 0.018), (x * 0.18, y * 0.18, 2.04, 0.018), (0, 0, 2.115, 0.018), (-x * 0.18, -y * 0.18, 2.04, 0.018), (-x * 0.24, -y * 0.24, 1.88, 0.018)], GOLD, sides=5, rings=8)
	m.ball(0.04, (0, 0.005, 2.12), ("7ad0e8", "d0f8ff"), fine=1, glow=True)
	for x in (-1, 1):
		m.ball((0.03, 0.075, 0.1), (0.225 * x, 0.0, 1.76), IRON, fine=1)


def helmet_spectacle(m):
	dome(m, IRON, CAP)
	brim(m, "a8743c")
	m.beam((0, -0.24, 1.88), (0, -0.06, 2.09), (0.045, 0.03), "a8743c")
	for x in (-1, 1):
		ring = [(0.078 * x + math.cos(TAU * i / 9) * 0.06, -0.215, 1.765 + math.sin(TAU * i / 9) * 0.062) for i in range(9)]
		for i in range(9):
			m.beam(ring[i], ring[(i + 1) % 9], (0.022, 0.02), "a8743c", wobble=0)


def helmet_horned(m):
	dome(m, IRON, CAP)
	brim(m, "a8743c")
	for x in (-1, 1):
		m.tube([(0.19 * x, 0.01, 1.95, 0.062), (0.31 * x, 0.0, 1.97, 0.055), (0.385 * x, -0.02, 2.07, 0.04), (0.38 * x, -0.03, 2.2, 0.022), (0.33 * x, -0.03, 2.3, 0.003)],
			lambda at, n: mix(rgb("e8d8b8"), rgb("6a4a3a"), rise(2.08, 2.28, at.z)), sides=8, rings=8)


def helmet_orc(m):
	dome(m, ("3a3440", "7a7080"), CAP)
	brim(m, ("4a3a40", "6a5458"))
	for i in range(5):
		a = math.radians(-60 + 30 * i)
		m.tube([(math.sin(a) * 0.2, -0.0 - math.cos(a) * 0.0, 1.98, 0.03), (math.sin(a) * 0.27, 0, 2.0 + math.cos(a) * 0.17, 0.003)], "d8c8a8", sides=5, rings=2)
	m.beam((0, -0.245, 1.9), (0, -0.25, 1.77), (0.06, 0.03), ("3a3440", "7a7080"))


def helmet_goblin(m):
	m.lathe([(0.2, 1.9), (0.21, 1.95), (0.17, 2.02), (0.09, 2.07), (0.02, 2.08)], ("6a3a30", "a8604a"), sides=10, rough=0.06, close=(False, True))
	m.tube([(0, 0, 2.05, 0.02), (0.02, 0, 2.17, 0.016), (-0.02, 0.01, 2.27, 0.002)], "d8c8a8", sides=5, rings=3)
	m.lathe([(0.212, 1.89), (0.222, 1.9), (0.212, 1.935)], LEATHER, sides=10, close=(False, False))


def helmet_elf(m):
	dome(m, ("7f9a90", "e2f0e0"), CAP[:3] + [(0.15, 2.06), (0.05, 2.2), (0.004, 2.34)])
	brim(m)
	for x in (-1, 1):
		m.tube([(0.2 * x, -0.06, 1.9, 0.012), (0.27 * x, 0.06, 2.02, 0.03), (0.28 * x, 0.2, 2.16, 0.002)], "f2e6b0", sides=5, rings=5, flat=0.4)
	m.lathe([(0.004, -0.04), (0.022, 0), (0.004, 0.045)], ("7ad8b0", "d8fff0"), sides=5, at=(0, -0.25, 1.89), glow=True)


def circlet(m):
	m.lathe([(0.218, 1.885), (0.226, 1.885), (0.226, 1.925), (0.218, 1.925)], GOLD, sides=14, at=(0, 0.005, 0), close=(False, False))
	for i in range(7):
		a = TAU * i / 7 - TAU / 4
		m.tube([(math.cos(a) * 0.222, 0.005 + math.sin(a) * 0.222, 1.915, 0.026), (math.cos(a) * 0.232, 0.005 + math.sin(a) * 0.232, 2.0, 0.003)], "f2cc68", sides=5, rings=2, flat=0.5)
	m.ball((0.02, 0.014, 0.024), (0, -0.226, 1.91), "ff7a8a", fine=1, glow=True)


def hat_straw(m):
	m.lathe([(0.2, 1.915), (0.32, 1.9), (0.43, 1.87), (0.43, 1.885), (0.31, 1.925), (0.2, 1.95)], ("b08a4c", "ecd08a"), sides=14, rough=0.04, close=(False, False))
	m.lathe([(0.215, 1.92), (0.2, 2.02), (0.15, 2.08), (0.04, 2.1)], ("b08a4c", "ecd08a"), sides=12, rough=0.02, close=(False, True))
	m.lathe([(0.218, 1.935), (0.215, 1.97)], PALE, sides=12, close=(False, False), dye="team")


def cap(m):
	m.clump([(0, 0.03, 1.9, (0.22, 0.215, 0.13)), (0.06, 0.1, 1.98, (0.13, 0.12, 0.07))], CLOTH, 200, voxel=0.026, rough=0.012, dye="cloak")
	m.lathe([(0.214, 1.86), (0.228, 1.87), (0.228, 1.905), (0.212, 1.915)], PALE, sides=12, at=(0, 0.01, 0), close=(False, False), dye="cloak")


def hood(m):
	mesh = bmesh.new()
	rows, columns = 8, 12
	grid = []
	for j in range(rows + 1):
		t = j / rows
		spine = along([(0, -0.17, 0.235), (0, -0.02, 0.26), (0, 0.13, 0.2), (0, 0.27, 0.075), (0, 0.36, 0.008)], t)
		top = along([(1.82,), (1.84,), (1.82,), (1.79,), (1.72,)], t)[0]
		grid.append([mesh.verts.new((math.sin(a) * spine[2], spine[1], top + math.cos(a) * spine[2] * 1.04)) for a in (-2.15 + 4.3 * i / columns for i in range(columns + 1))])
	for j in range(rows):
		for i in range(columns):
			a, b, c, d = grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]
			mesh.faces.new((a, b, d) if (i + j) % 2 else (a, b, c))
			mesh.faces.new((b, c, d) if (i + j) % 2 else (a, c, d))
	m.add(mesh, lambda at, n: rgb("ffffff") if at.y < -0.13 else mix(rgb("909090"), rgb("f0f0f0"), (at.z - 1.55) / 0.5), dye="cloak")


def hat_witch(m):
	m.lathe([(0.19, 1.9), (0.3, 1.895), (0.4, 1.875), (0.405, 1.89), (0.3, 1.925), (0.2, 1.945)], CLOTH, sides=14, rough=0.05, at=(0, 0.01, 0), close=(False, False), dye="cloak")
	m.tube([(0, 0.01, 1.9, 0.208), (0, 0.02, 2.02, 0.172), (0.01, 0.05, 2.17, 0.115), (0.06, 0.13, 2.3, 0.07), (0.16, 0.19, 2.33, 0.035), (0.22, 0.2, 2.25, 0.008)], CLOTH, sides=11, rings=11, rough=0.03, dye="cloak")
	m.lathe([(0.213, 1.925), (0.217, 1.935), (0.2, 1.985), (0.19, 1.99)], GOLD, sides=12, at=(0, 0.01, 0), close=(False, False))
	m.ball(0.032, (0.23, 0.2, 2.21), "fff0a8", fine=1, glow=True)


def ears(m):
	pointed_ears(m, 0.95, 0.13)


def fangs(m):
	for x in (-1, 1):
		m.tube([(0.024 * x, -0.192, 1.64, 0.008), (0.024 * x, -0.198, 1.605, 0.001)], "ffffff", sides=5, rings=2)


def scar(m):
	m.beam((0.045, -0.192, 1.83), (0.115, -0.165, 1.68), (0.012, 0.008), "c87a78", wobble=0)


def eyepatch(m):
	m.ball((0.05, 0.022, 0.055), (-0.076, -0.188, 1.765), "2a1f2c", fine=1)
	m.beam((-0.1, -0.19, 1.8), (0.16, -0.14, 1.885), (0.016, 0.01), "2a1f2c", wobble=0)
	m.beam((-0.1, -0.18, 1.78), (-0.2, -0.05, 1.84), (0.016, 0.01), "2a1f2c", wobble=0)


# What hangs on a body: these move with the chest or the hips -----------------------------------------------------------

def mantle(m):
	"""Fur over the shoulders, for those from the north."""
	balls = [(math.sin(TAU * i / 13) * 0.235, 0.03 + math.cos(TAU * i / 13) * 0.15, 1.44 - 0.02 * (i % 2), (0.085, 0.07, 0.075)) for i in range(13)]
	m.clump(balls, ("5c4a44", "c8b2a0"), 380, voxel=0.024, rough=0.05, grain=14)


def collar(m):
	mesh = bmesh.new()
	rows = []
	for z, r in ((1.44, 0.15), (1.58, 0.2), (1.76, 0.29)):
		rows.append([mesh.verts.new((math.sin(a) * r * 1.1, 0.02 + math.cos(a) * r, z - 0.03 * abs(a) ** 1.5)) for a in (-2.1 + 4.2 * i / 10 for i in range(11))])
	for a, b in zip(rows, rows[1:]):
		for i in range(10):
			mesh.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
	m.add(mesh, lambda at, n: rgb("ffffff"), dye="cloak")


def quiver(m):
	m.tube([(0.1, 0.2, 1.0, 0.055), (-0.08, 0.24, 1.42, 0.072)], ("5a3a2c", "93643f"), sides=8, rings=3)
	for i in range(5):
		x, y = -0.1 + 0.032 * math.cos(i * 1.25), 0.245 + 0.032 * math.sin(i * 1.25)
		m.tube([(x + 0.03, y, 1.38, 0.007), (x - 0.03, y, 1.55, 0.007)], "d8c09a", sides=3, rings=1)
		m.box((0.035, 0.008, 0.07), (x - 0.026, y, 1.545), ("ff8a7a", "fff0d8")[i % 2], turn=(0, -19, i * 40))


def amulet(m):
	m.ball((0.03, 0.014, 0.038), (0, -0.19, 1.37), "8ff5e6", fine=1, glow=True)
	m.lathe([(0.04, -0.008), (0.04, 0.008)], GOLD, sides=8, at=(0, -0.183, 1.37), turn=(90, 0, 0), close=(False, False))


def pouch(m):
	m.ball((0.06, 0.045, 0.07), (0.17, -0.09, 0.92), ("5a3a2c", "8a5f44"), fine=2)
	m.box((0.05, 0.02, 0.02), (0.18, -0.13, 0.945), GOLD)


def knife(m):
	m.tube([(-0.2, -0.04, 1.0, 0.02), (-0.215, -0.03, 0.8, 0.016)], LEATHER, sides=6, rings=2)
	m.tube([(-0.198, -0.04, 1.0, 0.014), (-0.19, -0.045, 1.09, 0.017)], "84583f", sides=6, rings=2)


def satchel(m):
	m.box((0.09, 0.2, 0.17), (-0.235, 0.05, 0.9), ("6a4a38", "a07850"), bevel=0.2)
	m.beam((-0.2, 0.0, 0.98), (0.14, -0.12, 1.43), (0.035, 0.016), "5a3a2c")


def lumps(m):
	"""A troll's back: stones and moss that have settled there."""
	for i, (x, y, z, r) in enumerate([(0.1, 0.17, 1.42, 0.09), (-0.11, 0.18, 1.36, 0.1), (0.0, 0.21, 1.22, 0.085), (0.19, 0.07, 1.47, 0.07), (-0.2, 0.06, 1.46, 0.075)]):
		m.ball((r, r * 0.8, r * 0.9), (x, y, z), lambda at, n: mix(rgb("6a6878"), rgb("7fa060"), rise(0.2, 0.7, n.z)), fine=1, rough=0.35)


def cape(m):
	mesh = bmesh.new()
	rows, columns, low = 9, 13, 0.3
	grid = []
	for j in range(rows + 1):
		t = j / rows
		r = 0.17 + 0.2 * t ** 0.8 + 0.05 * rise(0, 0.25, t)
		grid.append([mesh.verts.new((math.sin(u * (1.9 - 0.55 * t)) * r * (1 + 0.09 * t * math.sin(i * 2.1 + 0.6)) * 1.12, 0.02 + math.cos(u * (1.9 - 0.55 * t)) * r * (1 + 0.09 * t * math.sin(i * 2.1 + 0.6)) * 0.92, 1.475 - (1.475 - low) * t + 0.025 * t * math.sin(i * 2.1)))
			for i, u in enumerate(-1 + 2 * k / columns for k in range(columns + 1))])
	for j in range(rows):
		for i in range(columns):
			a, b, c, d = grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]
			for face in (((a, d, c), (a, c, b)) if (i + j) % 2 else ((a, d, b), (b, d, c))):
				mesh.faces.new(face)
	m.add(mesh, lambda at, n: mix(rgb("909090"), rgb("ffffff"), (at.z - low) / 1.1), weights=cloak, dye="cloak")
	m.ball(0.028, (0.0, -0.165, 1.44), GOLD, fine=1, weights=chest)


BODIES = {"body_cloth": body_cloth, "body_apron": body_apron, "body_robe": body_robe, "body_bare": body_bare, "body_padded": body_padded, "body_mail": body_mail,
	"body_barrow_mail": body_barrow, "body_plate": body_plate, "body_fur": body_fur, "body_hollow": body_hollow, "body_drowned": body_drowned, "body_fen": body_fen, "cape": cape}
ON_HEAD = {"head_" + kind: head_of(kind) for kind in HEADS}
ON_HEAD.update({"face_" + kind: face_of(kind) for kind in HEADS})
ON_HEAD.update({"head_fen": head_fen, "face_fen": face_fen, "head_hollow": head_hollow, "face_hollow": face_hollow, "hair_drowned": hair_drowned, "head_wolf": head_wolf, "face_wolf": face_wolf, "mouth": mouth, "hair_short": hair_short, "hair_long": hair_long, "hair_tail": hair_tail,
	"hair_braid": hair_braid, "hair_mohawk": hair_mohawk, "hair_topknot": hair_topknot, "moustache": moustache,
	"beard_short": lambda m: whiskers(m, 0.02), "beard_full": lambda m: whiskers(m, 0.13), "beard_long": lambda m: whiskers(m, 0.34, 1.06, 360),
	"helmet": helmet, "helmet_kettle": helmet_kettle, "helmet_great": helmet_great, "helmet_dwarf": helmet_dwarf, "helmet_spectacle": helmet_spectacle,
	"helmet_horned": helmet_horned, "helmet_orc": helmet_orc, "helmet_goblin": helmet_goblin, "helmet_elf": helmet_elf, "circlet": circlet,
	"hat_straw": hat_straw, "hat_witch": hat_witch, "cap": cap, "hood": hood, "ears": ears, "fangs": fangs, "scar": scar, "eyepatch": eyepatch})
ON_BODY = {"mantle": mantle, "collar": collar, "quiver": quiver, "amulet": amulet, "pouch": pouch, "knife": knife, "satchel": satchel, "lumps": lumps}


def enlarge(at, share=1.0):
	"""Heads are bigger than anybody needs."""
	return NECK + (at - NECK) * (1.0 + 0.17 * share)


if __name__ == "__main__":
	args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [os.getcwd()]
	folder = os.path.join(args[0], OUT)
	os.makedirs(folder, exist_ok=True)
	for name in args[1:] or [*BODIES, *ON_HEAD, *ON_BODY]:
		bpy.ops.wm.read_factory_settings(use_empty=True)
		model = Model(name, 7)
		if name in BODIES:
			bpy.ops.import_scene.gltf(filepath=os.path.join(args[0], MANNEQUIN))
			skeleton = next(o for o in bpy.data.objects if o.type == "ARMATURE")
			for each in [o for o in bpy.data.objects if o.type == "MESH"]:
				bpy.data.objects.remove(each, do_unlink=True)
			BODIES[name](model)
			for point, bones in zip(model.points, model.bones):
				point.xyz = enlarge(point, bones.get("Head", 0.0))
			model.finish(folder, shade=0.6, reach=0.24, ground=False, angle=60, armature=skeleton)
		elif name in ON_HEAD:
			ON_HEAD[name](model)
			for point in model.points:
				point.xyz = enlarge(point)
			for moved in model.shapes.values():
				for index in moved:
					moved[index] = enlarge(moved[index])
			flat = name == "mouth" or name.startswith("face_")
			model.finish(folder, shade=0.0 if flat else 0.6, reach=0.24, ground=False, angle=60)
		else:
			ON_BODY[name](model)
			model.finish(folder, shade=0.6, reach=0.24, ground=False, angle=60)
