# Builds the pieces that delves are put together from (systems/delve_room.gd), in Blender for the Skarnhold Blender MCP: run
# it with run_python, then export_all(folder). Each piece is exported to folder/<name>.glb and baked with
# tools/bake_blender_model.gd into art/models/interiors/<name>.res, where DelveRoom._model() looks for it: first
# <kind>_<piece> (lost_mine_wall_a, temple_brazier), else delve_<piece> (delve_chest), which every kind shares.
#
# A delve is a grid of 3 m cells (DelveLayout.CELL). A floor fills one cell, with its top at z = 0 and the ceiling over it at
# the height of the kind. A wall stands on the far edge of its cell, towards +y in Blender (the game's -z), its face at
# y = 1.45. A post stands where walls meet, a pillar in a chamber, and the door on the edge of a cell, facing +y, into the room.
#
# Blender axes: x across, z up, metres; people are about 1.1 m tall.
import math
import os
import random
import sys

HERE = globals().get("HERE") or os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
	sys.path.insert(0, HERE)

import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

import house  # noqa: E402
import peoples  # noqa: E402
from peoples import Kit  # noqa: E402

CELL = 3.0
HALF = CELL / 2.0
MINE = 2.35  # The height of the lost mine; as MINE_HEIGHT in tools/build_models.gd.
TEMPLE = 3.5  # And of the temple.
FACE = 1.45  # Where the face of a wall is, from the middle of its cell.

house.PALETTE.update({
	"mine_earth": ("4a3e31", "PLASTER", False),
	"mine_rock": ("55514c", "PLAIN", False),
	"dark_rock": ("3d3a37", "PLAIN", False),
	"ore": ("8fa3b3", "PLAIN", False),
	"crystal": ("9fd3e6", "PLAIN", False),
	"web": ("c9ccd0", "PLAIN", False),
	"old_web": ("9fa2a3", "PLAIN", False),
	"daylight": ("ffe9b8", "PLAIN", False),
	"old_stone": ("8a8780", "STONE", False),
	"worn_stone": ("6f6d68", "STONE", False),
	"temple_dark": ("46454a", "STONE", False),
	"dark_gold": ("8c6d2e", "IRON", False),
	"coal": ("2a2422", "PLAIN", False),
	"flame": ("ff8a2a", "PLAIN", False),
	"puddle": ("1f2a30", "PLAIN", False),
	"coins": ("e2b44a", "IRON", False),
})


def scatter(k, count, seed, area, z, size, mats, rough=0.3):
	"""Small stones strewn over a rectangle (x0, y0, x1, y1)."""
	rng = random.Random(seed)
	for i in range(count):
		s = rng.uniform(size * 0.5, size * 1.2)
		k.rock((s, s * rng.uniform(0.7, 1.1), s * 0.6), (rng.uniform(area[0], area[2]), rng.uniform(area[1], area[3]), z + s * 0.15),
			mats[i % len(mats)], seed * 31 + i, rng.uniform(0, 180), rough, 1, "stone")


def lantern(k, x, y, z):
	"""An iron lantern on a hook, lit."""
	k.box((0.04, 0.04, 0.2), (x, y, z + 0.28), "dark_iron", tag="hook")
	k.box((0.18, 0.18, 0.04), (x, y, z + 0.16), "dark_iron", tag="lanterntop")
	k.box((0.14, 0.14, 0.22), (x, y, z), "ember", tag="lantern")
	for dx in (-0.08, 0.08):
		for dy in (-0.08, 0.08):
			k.box((0.025, 0.025, 0.24), (x + dx, y + dy, z), "dark_iron", tag="lanternbar")
	k.box((0.18, 0.18, 0.04), (x, y, z - 0.13), "dark_iron", tag="lanternfoot")


# The lost mine: rough rock held up by timber, rails along the passages, and ore that nobody dug out --------------------------

def mine_ceiling(k, seed):
	k.box((CELL, CELL, 0.3), (0, 0, MINE + 0.15), "dark_rock", tag="ceiling")
	rng = random.Random(seed)
	for i in range(9):
		s = rng.uniform(0.6, 1.1)
		k.rock((s, s, s * 0.5), (-1.1 + 2.2 * (i % 3) / 2 + rng.uniform(-0.2, 0.2), -1.1 + 2.2 * (i // 3) / 2 + rng.uniform(-0.2, 0.2), MINE - 0.05), ("mine_rock", "dark_rock")[i % 2], seed + i, rng.uniform(0, 90), 0.3, 1, "lump")


def lost_mine_floor_a(k):
	"""A passage: rails on sleepers along y, a frame of timber across it, and the rock above."""
	k.box((CELL, CELL, 0.2), (0, 0, -0.1), "mine_earth", tag="floor")
	mine_ceiling(k, 1)
	for i in range(6):
		k.box((1.0, 0.16, 0.07), (0, -1.25 + i * 0.5, 0.03), "timber", ("Z", (i % 3 - 1) * 2.0), tag="sleeper")
	for side in (-1.0, 1.0):
		k.box((0.05, CELL, 0.07), (side * 0.3, 0, 0.1), "dark_iron", tag="rail")
		k.box((0.1, CELL, 0.02), (side * 0.3, 0, 0.065), "dark_iron", tag="railfoot")
	# The frame: two posts that lean in a little, a cap beam and wedges.
	for side in (-1.0, 1.0):
		k.rod((side * 1.35, 0.0, 0.0), (side * 1.25, 0.0, MINE - 0.22), 0.1, "wood", 7, 0.09)
		k.box((0.28, 0.28, 0.1), (side * 1.35, 0.0, 0.05), "dark_rock", tag="footstone")
		k.box((0.2, 0.06, 0.2), (side * 1.12, 0.0, MINE - 0.32), "timber", ("Y", side * 45.0), tag="brace")
	k.box((2.9, 0.22, 0.22), (0, 0, MINE - 0.11), "wood", tag="cap")
	for x in (-0.8, 0.0, 0.8):
		k.box((0.3, 0.18, 0.06), (x, 0, MINE - 0.0), "timber", tag="wedge")
	lantern(k, 0.6, 0.12, MINE - 0.55)
	scatter(k, 6, 2, (-1.3, -1.3, 1.3, 1.3), 0.0, 0.14, ("mine_rock", "dark_rock"))


def lost_mine_floor_b(k):
	"""A chamber's floor: stones, a broken plank, a puddle, a lost pick and some ore."""
	k.box((CELL, CELL, 0.2), (0, 0, -0.1), "mine_earth", tag="floor")
	mine_ceiling(k, 7)
	scatter(k, 12, 9, (-1.35, -1.35, 1.35, 1.35), 0.0, 0.18, ("mine_rock", "dark_rock", "mine_earth"))
	k.box((0.22, 1.3, 0.04), (0.8, -0.3, 0.02), "timber", ("Z", 28.0), tag="plank")
	k.box((0.22, 0.6, 0.04), (0.45, -1.0, 0.02), "timber", ("Z", -12.0), tag="plank")
	k.cylinder(0.38, 0.01, (-0.6, 0.55, 0.0), "puddle", segments=12, tag="puddle")
	k.beam((-0.9, -0.6, 0.03), (-0.3, -0.85, 0.05), 0.04, "wood")
	k.box((0.42, 0.05, 0.05), (-0.3, -0.85, 0.06), "iron", ("Z", -22.0), tag="pickhead")
	for i, (x, y) in enumerate(((0.9, 0.9), (1.1, 0.7), (0.75, 0.6))):
		k.rock((0.2, 0.18, 0.14), (x, y, 0.06), "ore" if i != 1 else "mine_rock", 40 + i, 30 * i, 0.25, 1, "ore")


def mine_face(k, seed):
	"""Rough rock along the far edge of the cell, its face at y = FACE."""
	k.box((CELL, 0.5, MINE + 0.3), (0, FACE + 0.25, (MINE + 0.3) / 2), "dark_rock", tag="wall")
	rng = random.Random(seed)
	for i in range(9):
		s = rng.uniform(0.5, 0.95)
		k.rock((s, s * 0.6, s * 0.8), (-1.25 + 2.5 * (i + rng.uniform(0.2, 0.8)) / 9, FACE + 0.12, rng.uniform(0.15, MINE - 0.2)),
			("mine_rock", "dark_rock")[i % 2], seed * 13 + i, rng.uniform(0, 90), 0.3, 1, "face")
	scatter(k, 4, seed + 5, (-1.3, FACE - 0.35, 1.3, FACE - 0.1), 0.0, 0.2, ("mine_rock", "dark_rock"))


def lost_mine_wall_a(k):
	"""Rock held back by planks between two posts, with a lantern on a nail."""
	mine_face(k, 3)
	for side in (-1.0, 1.0):
		k.box((0.18, 0.2, MINE), (side * 1.05, FACE - 0.05, MINE / 2), "wood", tag="post")
	for i in range(4):
		k.box((2.3, 0.06, 0.24), (0, FACE - 0.16, 0.35 + i * 0.42), ("timber", "wood")[i % 2], ("Y", (i % 2 - 0.5) * 2.0), tag="lagging")
	lantern(k, 0.0, FACE - 0.32, 1.95)
	k.box((0.04, 0.24, 0.04), (0.0, FACE - 0.2, 2.25), "dark_iron", tag="nail")


def lost_mine_wall_b(k):
	"""A vein that nobody dug out: crystals of ore in the rock, and a pick left stuck in it."""
	mine_face(k, 4)
	rng = random.Random(4)
	for i in range(9):
		at = Vector((-0.9 + 1.8 * i / 8 + rng.uniform(-0.1, 0.1), FACE - 0.02, 0.7 + 0.5 * math.sin(i * 1.3) + rng.uniform(0, 0.2)))
		out = Vector((rng.uniform(-0.4, 0.4), -1.0, rng.uniform(-0.2, 0.6))).normalized()
		k.rod(at, at + out * rng.uniform(0.18, 0.34), 0.06, ("ore", "crystal")[i % 2], 5, 0.0, "crystal")
	k.beam((0.6, FACE - 0.05, 1.3), (0.85, FACE - 0.7, 0.85), 0.045, "wood")
	k.box((0.5, 0.06, 0.06), (0.6, FACE - 0.08, 1.3), "iron", ("Y", 70.0), tag="pickhead")
	k.box((0.5, 0.35, 0.35), (-0.9, FACE - 0.35, 0.18), "wood", tag="basket")
	k.rock((0.4, 0.28, 0.2), (-0.9, FACE - 0.35, 0.38), "ore", 50, 0, 0.3, 1, "ore")


def lost_mine_post(k):
	"""Where walls meet: a knuckle of rock, propped."""
	for i, z in enumerate((0.35, 1.15, 1.95)):
		k.rock((0.95 - 0.08 * i, 0.9 - 0.05 * i, 1.0), (0.03 * (i % 2), -0.03 * i, z), ("dark_rock", "mine_rock")[i % 2], 61 + i, 40 * i, 0.15, 1, "knuckle")
	k.rod((0.38, -0.38, 0.0), (0.3, -0.3, MINE), 0.09, "wood", 6)


def lost_mine_pillar(k):
	"""A crib of timber in a chamber, bound with iron, a rope and a lantern on it."""
	for i in range(4):
		a = math.tau * i / 4 + math.pi / 4
		k.box((0.18, 0.18, MINE), (math.cos(a) * 0.3, math.sin(a) * 0.3, MINE / 2), "wood", tag="post")
	for z in (0.4, 1.2, 2.0):
		for i in range(2):
			k.box((0.8, 0.14, 0.12), (0, (i - 0.5) * 0.42, z), "timber", tag="crib")
			k.box((0.14, 0.8, 0.12), ((i - 0.5) * 0.42, 0, z + 0.12), "timber", tag="crib")
	for z in (0.75, 1.6):
		k.box((0.66, 0.66, 0.07), (0, 0, z), "dark_iron", tag="band")
	k.box((0.9, 0.9, 0.14), (0, 0, MINE - 0.07), "wood", tag="cap")
	k.cylinder(0.18, 0.25, (0.45, 0.3, 0.0), "rope", segments=10, tag="coil")
	lantern(k, -0.42, 0.0, 1.5)


def lost_mine_door(k):
	"""The way out: daylight between the planks of a shuttered adit, facing +y into the room."""
	k.box((2.4, 0.3, MINE), (0, -0.25, MINE / 2), "dark_rock", tag="wall")
	for side in (-1.0, 1.0):
		k.box((0.26, 0.32, 2.15), (side * 0.88, 0.1, 1.075), "wood", tag="doorpost")
	k.box((2.15, 0.36, 0.28), (0, 0.1, 2.12), "wood", tag="lintel")
	k.box((1.5, 0.08, 1.95), (0, 0.02, 0.98), "daylight", tag="daylight")
	for i in range(5):
		k.box((0.26, 0.08, 1.92 - 0.06 * (i % 2)), (-0.6 + 0.3 * i, 0.14, 0.96), ("light_wood", "wood")[i % 2], ("Y", (i - 2) * 1.2), tag="plank")
	for z in (0.45, 1.5):
		k.box((1.5, 0.08, 0.12), (0, 0.2, z), "timber", tag="batten")
	k.box((1.6, 0.1, 0.1), (0, 0.25, 0.95), "dark_iron", tag="bar")
	for side in (-1.0, 1.0):
		k.box((0.1, 0.12, 0.2), (side * 0.75, 0.24, 0.95), "dark_iron", tag="staple")


# The temple: worn flagstones, walls of dressed blocks with letters nobody reads, and the old ones in their niches -----------

def temple_ceiling(k):
	k.box((CELL, CELL, 0.3), (0, 0, TEMPLE + 0.15), "temple_dark", tag="ceiling")
	for side in (-1.0, 1.0):
		k.box((CELL, 0.3, 0.22), (0, side * 1.35, TEMPLE - 0.11), "worn_stone", tag="rib")
	k.box((0.26, CELL, 0.18), (0, 0, TEMPLE - 0.09), "worn_stone", tag="rib")


def flagstones(k, cracked, seed):
	rng = random.Random(seed)
	k.box((CELL, CELL, 0.2), (0, 0, -0.12), "temple_dark", tag="bed")
	for y in range(3):
		for x in range(3):
			broken = cracked and (x, y) == (2, 0)
			sink = rng.uniform(0.0, 0.02) + (0.05 if broken else 0.0)
			k.box((0.96, 0.96, 0.12), (-1.0 + x, -1.0 + y, -0.06 - sink), ("old_stone", "worn_stone")[(x + y) % 2],
				("X", 3.0) if broken else ("Z", rng.uniform(-1.5, 1.5)), tag="flag")
	if cracked:
		k.box((0.9, 0.03, 0.03), (1.0, -1.0, 0.005), "temple_dark", ("Z", 35.0), tag="crack")


def temple_floor_a(k):
	flagstones(k, False, 1)
	temple_ceiling(k)


def temple_floor_b(k):
	"""Cracked stones, rubble, and the bones of someone who got this far."""
	flagstones(k, True, 2)
	temple_ceiling(k)
	scatter(k, 7, 3, (0.4, -1.4, 1.4, -0.4), 0.0, 0.2, ("worn_stone", "old_stone"))
	k.rock((0.24, 0.26, 0.22), (-0.7, 0.5, 0.11), "bone", 4, 0, 0.08, 2, "skull")
	for i in range(5):
		a = 0.8 * i
		k.rod((-0.45 + 0.12 * i, 0.65 - 0.08 * i, 0.03), (-0.45 + 0.12 * i + math.cos(a) * 0.38, 0.65 - 0.08 * i + math.sin(a) * 0.38, 0.03), 0.025, "bone", 4)
	k.box((0.5, 0.06, 0.04), (-0.2, 0.25, 0.02), "dark_iron", ("Z", 30.0), tag="blade")


def temple_face(k):
	"""Dressed blocks in courses, a plinth and a cornice, with its face at y = FACE."""
	k.box((CELL, 0.4, TEMPLE), (0, FACE + 0.25, TEMPLE / 2), "temple_dark", tag="wall")
	rng = random.Random(5)
	z = 0.4
	course = 0
	while z < TEMPLE - 0.5:
		h = 0.42
		x = -HALF + (0.35 if course % 2 else 0.0)
		while x < HALF - 0.05:
			w = min(rng.choice((0.7, 0.8, 0.9)), HALF - x)
			k.box((w - 0.04, 0.1, h - 0.04), (x + w / 2, FACE + 0.0, z + h / 2), ("old_stone", "worn_stone")[(course + int(x * 3)) % 2], tag="block")
			x += w
		z += h
		course += 1
	k.box((CELL, 0.22, 0.42), (0, FACE - 0.05, 0.21), "temple_dark", tag="plinth")
	k.box((CELL, 0.26, 0.2), (0, FACE - 0.06, 2.75), "old_stone", tag="string")
	k.box((CELL, 0.3, 0.3), (0, FACE - 0.08, TEMPLE - 0.35), "worn_stone", tag="cornice")
	for side in (-1.0, 1.0):
		k.box((0.32, 0.26, TEMPLE), (side * 1.34, FACE - 0.06, TEMPLE / 2), "old_stone", tag="pilaster")


def temple_wall_a(k):
	"""Letters that nobody reads any more, and an iron sconce, cold."""
	temple_face(k)
	rng = random.Random(6)
	for i in range(7):
		k.box((0.06, 0.04, rng.uniform(0.18, 0.32)), (-0.9 + 0.3 * i, FACE - 0.06, 1.85), "temple_dark", ("Y", rng.choice((-40, 0, 40, 25))), tag="letter")
		k.box((0.16, 0.04, 0.04), (-0.9 + 0.3 * i, FACE - 0.06, 1.85 + rng.choice((-0.12, 0.12))), "temple_dark", tag="letter")
	k.box((0.08, 0.3, 0.08), (0.0, FACE - 0.2, 2.3), "dark_iron", tag="sconcearm")
	k.cylinder(0.12, 0.14, (0.0, FACE - 0.36, 2.25), "dark_iron", segments=8, top=0.16, tag="sconce")
	k.cylinder(0.1, 0.03, (0.0, FACE - 0.36, 2.38), "coal", segments=8, tag="ash")


def temple_wall_b(k):
	"""One of the old ones in a niche: robed, hooded, leaning on a sword, with candles burnt down at his feet."""
	temple_face(k)
	k.box((1.2, 0.1, 2.5), (0, FACE - 0.02, 1.55), "hollow", tag="niche")
	for side in (-1.0, 1.0):
		k.box((0.16, 0.3, 2.6), (side * 0.66, FACE - 0.1, 1.6), "worn_stone", tag="jamb")
	for t in (-1.0, 1.0):
		k.box((0.8, 0.3, 0.14), (t * 0.3, FACE - 0.1, 2.95), "worn_stone", ("Y", t * -30.0), tag="arch")
	k.box((0.9, 0.5, 0.3), (0, FACE - 0.22, 0.45), "old_stone", tag="pedestal")
	k.cylinder(0.26, 1.35, (0, FACE - 0.25, 0.6), "old_stone", segments=8, top=0.18, tag="robe")
	k.box((0.56, 0.3, 0.22), (0, FACE - 0.25, 1.9), "old_stone", tag="shoulders")
	k.cylinder(0.17, 0.36, (0, FACE - 0.25, 2.0), "worn_stone", segments=8, top=0.08, tag="hood")
	k.box((0.06, 0.06, 1.25), (0, FACE - 0.55, 1.0), "dark_iron", tag="blade")
	k.box((0.36, 0.08, 0.07), (0, FACE - 0.55, 1.62), "dark_gold", tag="guard")
	k.box((0.1, 0.1, 0.2), (0, FACE - 0.53, 1.75), "old_stone", tag="hands")
	for i, x in enumerate((-0.32, -0.2, 0.25, 0.36)):
		h = 0.08 + 0.05 * (i % 3)
		k.cylinder(0.035, h, (x, FACE - 0.52, 0.6), "candle", segments=6, tag="candle")
		k.cylinder(0.05, 0.01, (x, FACE - 0.52, 0.6), "candle", segments=6, tag="drip")


def temple_post(k):
	k.box((0.62, 0.62, 0.5), (0, 0, 0.25), "temple_dark", tag="base")
	k.cylinder(0.24, TEMPLE - 0.8, (0, 0, 0.5), "old_stone", segments=10, top=0.22, tag="shaft")
	k.box((0.62, 0.62, 0.3), (0, 0, TEMPLE - 0.15), "temple_dark", tag="capital")


def temple_pillar(k):
	k.box((0.9, 0.9, 0.2), (0, 0, 0.1), "temple_dark", tag="plinth")
	k.cylinder(0.4, 0.2, (0, 0, 0.2), "worn_stone", segments=12, top=0.34, tag="base")
	k.cylinder(0.3, TEMPLE - 0.85, (0, 0, 0.4), "old_stone", segments=12, top=0.27, tag="shaft")
	for z in (0.95, 2.15):
		k.cylinder(0.33, 0.09, (0, 0, z), "dark_gold", segments=12, tag="band")
	for i in range(8):
		a = math.tau * i / 8
		k.box((0.05, 0.05, TEMPLE - 1.0), (math.cos(a) * 0.29, math.sin(a) * 0.29, 0.5 + (TEMPLE - 1.0) / 2), "worn_stone", ("Z", math.degrees(a)), tag="flute")
	k.cylinder(0.3, 0.25, (0, 0, TEMPLE - 0.45), "worn_stone", segments=12, top=0.42, tag="echinus")
	k.box((0.95, 0.95, 0.22), (0, 0, TEMPLE - 0.11), "temple_dark", tag="abacus")


def temple_door(k):
	"""Great doors of iron in a frame of pale stone, with a line of daylight where they meet."""
	k.box((2.8, 0.3, TEMPLE), (0, -0.25, TEMPLE / 2), "temple_dark", tag="wall")
	for side in (-1.0, 1.0):
		k.box((0.45, 0.42, 2.75), (side * 1.05, 0.1, 1.375), "old_stone", tag="jamb")
		k.box((0.78, 0.12, 2.45), (side * 0.41, 0.12, 1.225), "dark_iron", tag="leaf")
		for z in (0.5, 1.3, 2.1):
			k.box((0.78, 0.14, 0.08), (side * 0.41, 0.14, z), "iron", tag="band")
			for u in (-0.25, 0.0, 0.25):
				k.box((0.06, 0.16, 0.06), (side * 0.41 + u, 0.15, z), "dark_gold", tag="stud")
		k.disc(0.1, 0.18, (side * 0.18, 0.2, 1.05), "dark_gold", 8, "ring")
	k.box((2.8, 0.5, 0.4), (0, 0.1, 2.75), "worn_stone", tag="lintel")
	k.box((0.05, 0.14, 2.45), (0, 0.12, 1.225), "daylight", tag="crack")
	k.box((1.4, 0.06, 0.4), (0, 0.36, 2.75), "dark_gold", tag="inscription")


# Shared by every kind ------------------------------------------------------------------------------------------------------

def delve_chest(k, open_=False):
	"""An old chest with a rounded lid, bound in iron, a lock of gold; open, with the coins showing."""
	k.box((0.8, 0.5, 0.36), (0, 0, 0.18), "wood", tag="body")
	for x in (-0.3, 0.3):
		k.box((0.07, 0.54, 0.38), (x, 0, 0.19), "dark_iron", tag="band")
	for x in (-0.42, 0.42):
		k.box((0.04, 0.52, 0.06), (x, 0, 0.32), "dark_iron", tag="corner")
	k.box((0.8, 0.52, 0.05), (0, 0, 0.03), "dark_iron", tag="skid")
	if open_:
		k.box((0.68, 0.4, 0.04), (0, 0, 0.32), "hollow", tag="inside")
		scatter(k, 9, 3, (-0.28, -0.14, 0.28, 0.14), 0.3, 0.09, ("coins",), 0.1)
		k.box((0.06, 0.06, 0.12), (0.12, 0.05, 0.4), "crystal", tag="gem")
		k.cylinder(0.25, 0.8, (-0.4, 0.3, 0.6), "light_wood", "X", 10, tag="lid")
		k.box((0.8, 0.06, 0.25), (0, 0.27, 0.48), "light_wood", tag="lidback")
	else:
		k.cylinder(0.25, 0.8, (0, 0, 0.36), "light_wood", "X", 10, tag="lid")
		for x in (-0.3, 0.3):
			k.cylinder(0.27, 0.07, (x, 0, 0.36), "dark_iron", "X", 10, tag="lidband")
		k.box((0.14, 0.05, 0.16), (0, -0.27, 0.32), "gold", tag="lock")
		k.box((0.04, 0.06, 0.05), (0, -0.29, 0.3), "hollow", tag="keyhole")


def delve_chest_open(k):
	delve_chest(k, True)


def delve_brazier(k, lit=False):
	"""A bowl of iron on three legs, full of charcoal; lit, with flames in it."""
	for i in range(3):
		a = math.tau * i / 3
		k.bent([(math.cos(a) * 0.32, math.sin(a) * 0.32, 0.0), (math.cos(a) * 0.22, math.sin(a) * 0.22, 0.3), (math.cos(a) * 0.17, math.sin(a) * 0.17, 0.55)],
			0.03, "dark_iron", 0.025, 5, "leg")
		k.box((0.08, 0.08, 0.03), (math.cos(a) * 0.32, math.sin(a) * 0.32, 0.015), "dark_iron", tag="foot")
	k.cylinder(0.17, 0.2, (0, 0, 0.5), "dark_iron", segments=10, top=0.3, tag="bowl")
	k.cylinder(0.32, 0.04, (0, 0, 0.68), "iron", segments=10, tag="rim")
	k.cylinder(0.26, 0.04, (0, 0, 0.66), "coal", segments=10, tag="coal")
	for i in range(5):
		a = 1.3 * i
		k.rod((math.cos(a) * 0.2, math.sin(a) * 0.2, 0.7), (-math.cos(a) * 0.12, -math.sin(a) * 0.12, 0.78), 0.035, ("timber", "coal")[i % 2], 5)
	if lit:
		k.cylinder(0.2, 0.55, (0, 0, 0.7), "ember", segments=6, top=0.0, tag="flame")
		k.cylinder(0.12, 0.4, (0.1, 0.06, 0.7), "flame", segments=5, top=0.0, tag="flame")
		k.cylinder(0.1, 0.32, (-0.09, -0.05, 0.7), "flame", segments=5, top=0.0, tag="flame")
		for i in range(4):
			k.box((0.05, 0.05, 0.05), (math.cos(i * 1.7) * 0.15, math.sin(i * 1.7) * 0.15, 0.73), "ember", tag="glow")


def delve_brazier_lit(k):
	delve_brazier(k, True)


def temple_brazier(k, lit=False):
	"""In the temple, a fire bowl of bronze on a pedestal of stone."""
	k.box((0.5, 0.5, 0.12), (0, 0, 0.06), "temple_dark", tag="foot")
	k.cylinder(0.14, 0.55, (0, 0, 0.12), "old_stone", segments=8, top=0.11, tag="stem")
	k.cylinder(0.12, 0.14, (0, 0, 0.62), "dark_gold", segments=10, top=0.34, tag="bowl")
	k.cylinder(0.36, 0.04, (0, 0, 0.76), "dark_gold", segments=10, tag="rim")
	k.cylinder(0.3, 0.03, (0, 0, 0.74), "coal", segments=10, tag="coal")
	if lit:
		k.cylinder(0.22, 0.6, (0, 0, 0.77), "ember", segments=6, top=0.0, tag="flame")
		k.cylinder(0.12, 0.42, (0.1, 0.05, 0.77), "flame", segments=5, top=0.0, tag="flame")
		k.cylinder(0.1, 0.34, (-0.1, -0.04, 0.77), "flame", segments=5, top=0.0, tag="flame")


def temple_brazier_lit(k):
	temple_brazier(k, True)


def delve_eggs(k, hatched=False):
	"""A clutch of spider's eggs in a bed of web; hatched, the shells torn open."""
	k.cylinder(0.75, 0.05, (0, 0, 0), "old_web", segments=10, top=0.35, tag="bed")
	for i in range(7):
		a = 1.25 * i
		r = 0.0 if i == 0 else 0.34 + 0.06 * (i % 2)
		x, y = math.cos(a) * r, math.sin(a) * r
		s = 0.32 + 0.05 * (i % 3)
		if hatched:
			k.cylinder(s * 0.5, s * 0.35, (x, y, 0.04), "old_web", segments=7, top=s * 0.3, tag="shell")
			k.cylinder(s * 0.36, 0.02, (x, y, 0.04 + s * 0.35), "hollow", segments=7, tag="torn")
		else:
			k.rock((s, s, s * 1.3), (x, y, 0.04 + s * 0.6), ("web", "old_web")[i % 2], 70 + i, 30 * i, 0.06, 2, "egg")
	for i in range(6):
		a = math.tau * i / 6
		k.rod((math.cos(a) * 0.7, math.sin(a) * 0.7, 0.02), (math.cos(a + 0.4) * 0.15, math.sin(a + 0.4) * 0.15, 0.45), 0.008, "web", 3)


def delve_eggs_open(k):
	delve_eggs(k, True)


def delve_web(k, torn=False):
	"""Web from wall to wall across a passage, in the plane x-z, to be walked through along y."""
	middle = Vector((0.1, 0.0, 1.15))
	ends = []
	for i in range(9):
		a = math.tau * i / 9 + 0.2
		ends.append(middle + Vector((math.cos(a) * 1.45, 0, math.sin(a) * 1.1)))
	if torn:
		for i in range(7):
			side = -1.0 if i % 2 else 1.0
			k.bent([(1.45 * side, 0, 2.2 - 0.3 * i), ((1.15 - 0.05 * i) * side, 0.02, 1.8 - 0.25 * i), ((0.95 - 0.06 * i) * side, 0.08, 1.45 - 0.22 * i)], 0.01, "web", 0.006, 3, "strand")
		return
	for e in ends:
		k.rod(middle, e, 0.01, "web", 3)
	for ring in range(6):
		share = 0.15 + 0.15 * ring
		for i in range(9):
			a, b = middle.lerp(ends[i], share), middle.lerp(ends[(i + 1) % 9], share)
			k.rod(a, b + Vector((0, 0, -0.03)), 0.007, "web", 3)
	k.rock((0.12, 0.1, 0.14), middle + Vector((0.35, 0.02, 0.25)), "old_web", 9, 0, 0.1, 1, "cocoon")


def delve_web_torn(k):
	delve_web(k, True)


PIECES = {name: fn for name, fn in globals().items() if callable(fn) and name.startswith(("lost_mine_", "temple_", "delve_"))
	and name not in ("temple_ceiling", "temple_face")}


def build(name):
	old = bpy.data.collections.get(name)
	if old:
		for obj in list(old.objects):
			bpy.data.objects.remove(obj, do_unlink=True)
	else:
		old = bpy.data.collections.new(name)
		bpy.context.scene.collection.children.link(old)
	PIECES[name](Kit(name, old))
	return old


def export_all(folder):
	"""Builds every piece, writes folder/<name>.glb, then lays them out to look at, a kind to a row."""
	import contextlib
	import io

	for obj in list(bpy.data.objects):
		bpy.data.objects.remove(obj, do_unlink=True)
	for collection in list(bpy.data.collections):
		bpy.data.collections.remove(collection)
	for mesh in list(bpy.data.meshes):
		bpy.data.meshes.remove(mesh)
	window_ = bpy.context.window_manager.windows[0] if bpy.context.window_manager.windows else None
	os.makedirs(folder, exist_ok=True)
	columns = {}
	for name in PIECES:
		collection = build(name)
		for obj in bpy.data.objects:
			obj.select_set(False)
		for obj in collection.objects:
			obj.select_set(True)
		with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
			with bpy.context.temp_override(window=window_) if window_ else contextlib.nullcontext():
				bpy.ops.export_scene.gltf(filepath=f"{folder}/{name}.glb", export_format="GLB", use_selection=True,
					export_apply=True, export_yup=True, export_animations=False, export_extras=True)
		row = ("lost_mine_", "temple_", "delve_").index(next(p for p in ("lost_mine_", "temple_", "delve_") if name.startswith(p)))
		column = columns.get(row, 0)
		columns[row] = column + 1
		for obj in collection.objects:
			obj.location.x += column * 3.6
			obj.location.y += row * 5.0
	for obj in bpy.data.objects:
		obj.select_set(False)
	return list(PIECES)
