# The buildings out in the country, in Blender, for the Skarnhold Blender MCP: the Watchtower (timber, then a stone
# bastion), the Mine, the Shrine, the Village and the Boathouse (two tiers each), the Lumber Yard, the hunters' Lodge and
# an outlaw's Camp. Run it with run_python, then export_all(<project>/art/models/buildings); each is written to
# <name>.glb there and baked to the .res beside it with tools/bake_blender_model.gd. They take the place of those that
# tools/build_models.gd made of boxes.
#
# They go with town_buildings.py: the same palette and helpers, timber and stone, thatch first and shingles after, and
# the owner's colours on banners and roofs. Blender axes: x across, -y the front (the game's +z), z up. Metres, at the
# size of people about 1.1 m tall. A building of n by m cells fits within n by m times 2 m.
import math
import os
import sys

HERE = globals().get("HERE") or os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
	sys.path.insert(0, HERE)

import bpy
from mathutils import Matrix

import house
import props
import town_buildings  # noqa: F401 (its slates are in the palette)
from house import door, window
from props import Props
from town_buildings import arch_door, barge, framed_wall_x, framed_wall_y, gable, gable_roof_x, gable_roof_y, lantern, pennant, place, \
	pyramid

house.PALETTE.update({
	"crystal": ("b48cff", "PLAIN", False),
	"pale_crystal": ("d2bcff", "PLAIN", False),
	"ore": ("8fa3b3", "PLAIN", False),
	"mossy_stone": ("6c7466", "STONE", False),
	"fur": ("6d5b4a", "LEATHER", False),
	"meat": ("8a3e32", "PLAIN", False),
})


def banner(p, x, y, height, size=1.0):
	"""A pole with the owner's colours hanging from a crossbar, facing -y."""
	p.cylinder(0.05, height, (x, y, 0.0), "timber", segments=6, tag="pole")
	p.cylinder(0.08, 0.2, (x, y, height), "gold", segments=6, top=0.0, tag="finial")
	p.box((0.7 * size + 0.1, 0.05, 0.05), (x + 0.35 * size, y, height - 0.1), "timber", tag="crossbar")
	p.box((0.7 * size, 0.03, 1.0 * size), (x + 0.35 * size, y, height - 0.15 - 0.5 * size), "team_cloth", tag="banner")
	p.box((0.3 * size, 0.035, 0.3 * size), (x + 0.35 * size, y - 0.005, height - 0.15 - 0.45 * size), "gold",
		rotate=("Y", 45), tag="device")


def logs_x(p, x0, x1, y, z0, z1, r=0.11, mat="wood"):
	"""A log wall along x, its logs stacked from z0 to z1, their ends standing past the corners."""
	n = max(2, round((z1 - z0) / (2 * r * 0.92)))
	for i in range(n):
		z = z0 + r + i * (z1 - z0 - 2 * r) / (n - 1)
		p.cylinder(r, x1 - x0 + 0.3, ((x0 + x1) / 2, y, z), mat if i % 3 else "timber", "X", 7, tag="log")


def logs_y(p, x, y0, y1, z0, z1, r=0.11, mat="wood"):
	n = max(2, round((z1 - z0) / (2 * r * 0.92)))
	for i in range(n):
		z = z0 + r + i * (z1 - z0 - 2 * r) / (n - 1) + r * 0.9
		p.cylinder(r, y1 - y0 + 0.3, (x, (y0 + y1) / 2, min(z, z1 - r)), mat if (i + 1) % 3 else "timber", "Y", 7,
			tag="log")


def shifted(p, by, make, *args):
	"""Calls make(*args) and moves whatever it added to p by by. Returns what make returned."""
	before = set(p.collection.objects)
	made = make(*args)
	for obj in p.collection.objects:
		if obj not in before:
			obj.data.transform(Matrix.Translation(by))
	return made


def rock(p, x, y, z, sx, sy, sz, mat="dark_stone"):
	p.lump((sx, sy, sz), (x, y, z), mat, tag="rock")


# The Watchtower ---------------------------------------------------------------------------------------------------------

PLATFORM = 4.2


def watchtower(p, tier):
	if tier == 1:
		# Four splayed legs of whole logs on stone pads, braced crosswise, and a ladder up the front.
		for sx in (-1.0, 1.0):
			for sy in (-1.0, 1.0):
				p.box((0.36, 0.36, 0.16), (sx * 0.8, sy * 0.8, 0.08), "dark_stone", tag="pad")
				p.beam((sx * 0.8, sy * 0.8, 0.1), (sx * 0.62, sy * 0.62, PLATFORM + 1.1), 0.16, "timber")
		for k, (z0, z1) in enumerate(((0.35, 2.25), (2.25, PLATFORM - 0.1))):
			w0 = 0.8 - 0.18 * z0 / PLATFORM
			w1 = 0.8 - 0.18 * z1 / PLATFORM
			for s in (-1.0, 1.0):
				for t in (-1.0, 1.0):
					if k == 0 and s < 0 and t > 0:
						continue
					p.beam((-w0 * t, s * w0, z0), (w1 * t, s * w1, z1), 0.08, "wood")
					p.beam((s * w0, -w0 * t, z0), (s * w1, w1 * t, z1), 0.08, "wood")
			p.box((w1 * 2 + 0.2, 0.1, 0.12), (0, -w1, z1), "timber", tag="girt")
			p.box((w1 * 2 + 0.2, 0.1, 0.12), (0, w1, z1), "timber", tag="girt")
		for s in (-1.0, 1.0):
			p.beam((s * 0.25, -1.25, 0.0), (s * 0.25, -0.66, PLATFORM), 0.06, "light_wood")
		for k in range(11):
			z = 0.35 + k * (PLATFORM - 0.5) / 10
			y = -1.25 + (z / PLATFORM) * 0.59
			p.box((0.5, 0.05, 0.05), (0, y, z), "light_wood", tag="rung")
		# The platform, a breastwork of planks, corner posts and a roof.
		for k in range(8):
			p.box((2.2, 0.26, 0.08), (0, -0.96 + k * 0.275, PLATFORM), "light_wood" if k % 2 else "wood", tag="plank")
		p.box((2.3, 2.3, 0.14), (0, 0, PLATFORM - 0.1), "timber", tag="joists")
		for side in range(4):
			for k in range(6):
				t = -0.95 + k * 0.38
				x, y, size = [(t, -1.08, (0.36, 0.06, 0.8)), (1.08, t, (0.06, 0.36, 0.8)), (t, 1.08, (0.36, 0.06, 0.8)),
					(-1.08, t, (0.06, 0.36, 0.8))][side]
				if side == 0 and k in (2, 3):
					continue
				p.box(size, (x, y, PLATFORM + 0.44 + 0.03 * (k % 2)), "wood" if (k + side) % 3 else "light_wood",
					tag="breastwork")
		for sx in (-1.0, 1.0):
			for sy in (-1.0, 1.0):
				p.box((0.12, 0.12, 1.75), (sx * 1.05, sy * 1.05, PLATFORM + 0.87), "timber", tag="post")
		p.box((2.3, 2.3, 0.1), (0, 0, PLATFORM + 1.75), "timber", tag="wallplate")
		# Overhanging the posts, but within its cell (look_tests.gd).
		pyramid(p, 0.0, 0.0, 1.28, PLATFORM + 1.75, 1.2, "thatch", tag="roof")
		pyramid(p, 0.0, 0.0, 0.5, PLATFORM + 2.6, 0.5, "team", tag="cap")
		pennant(p, 0.0, 0.0, PLATFORM + 3.0, PLATFORM + 3.9)
		# A horn to sound and a torch at the corner.
		p.cylinder(0.04, 0.4, (0.75, -1.12, PLATFORM + 0.95), "horn", "X", 6, top=0.09, tag="horn")
		lantern(p, -1.08, 0.98, PLATFORM + 1.25, 1.0)
		return

	# The bastion: a tapering round tower of stone with slits, a corbelled top with merlons and a roof on posts.
	p.cylinder(1.05, 0.35, (0, 0, 0), "dark_stone", segments=10, top=1.0, tag="plinth")
	p.cylinder(0.92, PLATFORM - 0.35, (0, 0, 0.35), "stone", segments=10, top=0.8, tag="body")
	for z in (1.4, 2.8):
		r = 0.92 - 0.12 * z / PLATFORM
		p.cylinder(r + 0.04, 0.1, (0, 0, z), "pale_stone", segments=10, tag="course")
	for k, a in enumerate((0.9, 2.3, 3.9, 5.4)):
		for z in (1.9, 3.3):
			r = 0.92 - 0.12 * z / PLATFORM
			p.box((0.08, 0.06, 0.5), (math.cos(a) * r, math.sin(a) * r, z), "hollow", rotate=("Z", math.degrees(a) + 90),
				tag="slit")
	arch_door(p, 0.0, -0.84, 0.55, 1.15, 0.35)
	p.box((0.9, 0.5, 0.12), (0, -1.05, 0.06), "pale_stone", tag="step")
	for k in range(10):
		a = k * math.pi / 5 + math.pi / 10
		p.box((0.22, 0.3, 0.3), (math.cos(a) * 0.88, math.sin(a) * 0.88, PLATFORM - 0.25), "pale_stone",
			rotate=("Z", math.degrees(a)), tag="corbel")
	p.cylinder(1.12, 0.22, (0, 0, PLATFORM - 0.12), "pale_stone", segments=10, tag="top")
	for k in range(10):
		a = k * math.pi / 5
		if k % 2 == 0:
			p.box((0.42, 0.24, 0.6), (math.cos(a) * 1.0, math.sin(a) * 1.0, PLATFORM + 0.4), "stone",
				rotate=("Z", math.degrees(a) + 90), tag="merlon")
		else:
			p.box((0.5, 0.24, 0.28), (math.cos(a) * 1.0, math.sin(a) * 1.0, PLATFORM + 0.24), "stone",
				rotate=("Z", math.degrees(a) + 90), tag="parapet")
	for k in range(4):
		a = k * math.pi / 2 + math.pi / 4
		p.box((0.12, 0.12, 1.5), (math.cos(a) * 0.72, math.sin(a) * 0.72, PLATFORM + 0.85), "timber", tag="post")
	p.cylinder(1.3, 1.25, (0, 0, PLATFORM + 1.55), "team_slate", segments=10, top=0.0, tag="roof")
	p.cylinder(1.32, 0.08, (0, 0, PLATFORM + 1.52), "timber", segments=10, tag="eave")
	pennant(p, 0.0, 0.0, PLATFORM + 2.6, PLATFORM + 3.5)
	lantern(p, 0.45, -0.88, 1.75)
	p.box((0.7, 0.03, 1.1), (0.0, -0.98, 2.85), "team_cloth", rotate=("X", -4), tag="hanging")
	p.box((0.26, 0.035, 0.26), (0.0, -1.0, 2.95), "gold", rotate=("Y", 45), tag="device")


# The Mine ----------------------------------------------------------------------------------------------------------------

def _rails(p, x, y0, y1):
	for k in range(int((y1 - y0) / 0.35) + 1):
		p.box((0.7, 0.12, 0.05), (x, y0 + k * 0.35, 0.03), "timber", tag="sleeper")
	for s in (-0.22, 0.22):
		p.box((0.05, y1 - y0, 0.05), (x + s, (y0 + y1) / 2, 0.08), "dark_iron", tag="rail")


def _ore_cart(p, x, y, z=0.1):
	p.box((0.6, 0.85, 0.42), (x, y, z + 0.33), "wood", tag="cart")
	for s in (-1.0, 1.0):
		p.box((0.62, 0.05, 0.44), (x, y + s * 0.41, z + 0.33), "dark_iron", tag="band")
		for t in (-0.25, 0.25):
			p.cylinder(0.12, 0.06, (x + s * 0.24, y + t, z + 0.1), "dark_iron", "X", 8, tag="wheel")
	for k in range(5):
		p.lump((0.2, 0.18, 0.16), (x - 0.15 + 0.15 * (k % 3), y - 0.25 + 0.17 * k, z + 0.58), "ore" if k % 2 else "stone",
			tag="ore")


def mine(p, tier):
	# A hill of rock at the back, and the mouth of a gallery framed in timber at its foot.
	rock(p, -0.2, 0.9, 0.5, 3.6, 2.4, 2.6)
	rock(p, 1.2, 1.1, 0.4, 1.8, 1.6, 1.6, "stone")
	rock(p, -1.4, 0.6, 0.2, 1.4, 1.3, 1.1, "stone")
	rock(p, 0.9, -0.1, 0.1, 0.7, 0.6, 0.45, "stone")
	for k in range(5):
		a = k * 1.3
		p.box((0.12, 0.25, 0.1), (-1.2 + k * 0.6, 0.55 + 0.12 * (k % 2), 1.0 + 0.35 * (k % 3)), "ore",
			rotate=("Z", math.degrees(a)), tag="vein")
	mx = -0.3
	p.box((1.1, 0.9, 1.35), (mx, -0.05, 0.68), "hollow", tag="mouth")
	for s in (-1.0, 1.0):
		p.box((0.2, 0.22, 1.45), (mx + s * 0.6, -0.48, 0.73), "timber", tag="post")
		p.beam((mx + s * 0.6, -0.48, 1.25), (mx + s * 0.3, -0.48, 1.45), 0.1, "timber")
	p.box((1.55, 0.26, 0.24), (mx, -0.48, 1.55), "timber", tag="cap")
	p.box((1.3, 0.5, 0.05), (mx, -0.4, 1.7), "wood", tag="hood")
	_rails(p, mx, -1.85, -0.3)
	_ore_cart(p, mx, -1.25)
	lantern(p, mx + 0.62, -0.6, 1.2)
	# Spoil, a pick and a barrow of ore.
	rock(p, 1.35, -1.3, 0.05, 0.9, 0.8, 0.5, "earth")
	p.beam((1.0, -1.6, 0.05), (1.25, -1.05, 0.75), 0.04, "light_wood")
	p.box((0.4, 0.05, 0.05), (1.25, -1.05, 0.75), "iron", rotate=("Z", 28), tag="pick")
	banner(p, 1.75, -0.4, 2.4, 0.7)
	if tier == 1:
		# A windlass over a shaft at the side.
		p.box((0.9, 0.9, 0.06), (-1.45, -1.25, 0.03), "hollow", tag="shaft")
		for s in (-1.0, 1.0):
			p.box((1.0, 0.12, 0.2), (-1.45, -1.25 + s * 0.48, 0.1), "timber", tag="curb")
			p.beam((-1.45 + s * 0.5, -1.25, 0.0), (-1.45 + s * 0.42, -1.25, 1.0), 0.09, "timber")
		p.cylinder(0.1, 1.05, (-1.45, -1.25, 0.95), "wood", "X", 8, tag="drum")
		p.box((0.05, 0.05, 0.3), (-0.95, -1.25, 0.82), "timber", tag="crank")
		p.box((0.02, 0.02, 0.6), (-1.45, -1.25, 0.6), "rope", tag="rope")
		p.cylinder(0.12, 0.2, (-1.45, -1.25, 0.2), "wood", segments=8, tag="bucket")
		return
	# A headframe with a great wheel, a shed for the ore and a chute.
	for s in (-1.0, 1.0):
		p.beam((-1.45 + s * 0.45, -0.85, 0.0), (-1.45 + s * 0.15, -0.85, 3.2), 0.12, "timber")
		p.beam((-1.45 + s * 0.45, -0.85, 0.0), (-1.45 + s * 0.1, 0.0, 2.9), 0.1, "timber")
	p.box((0.5, 0.16, 0.16), (-1.45, -0.85, 3.2), "timber", tag="head")
	p.cylinder(0.5, 0.08, (-1.45, -0.85, 2.85), "light_wood", "X", 12, tag="wheel")
	p.cylinder(0.1, 0.12, (-1.45, -0.85, 2.85), "dark_iron", "X", 8, tag="hub")
	for k in range(4):
		a = k * math.pi / 4
		p.beam((-1.45, -0.85 + math.cos(a) * 0.48, 2.85 + math.sin(a) * 0.48),
			(-1.45, -0.85 - math.cos(a) * 0.48, 2.85 - math.sin(a) * 0.48), 0.04, "wood")
	p.box((0.02, 0.02, 2.5), (-1.45, -1.33, 1.6), "rope", tag="rope")
	p.box((1.0, 1.0, 0.06), (-1.45, -1.25, 0.03), "hollow", tag="shaft")
	for s in (-1.0, 1.0):
		p.box((1.1, 0.14, 0.24), (-1.45, -1.25 + s * 0.53, 0.12), "timber", tag="curb")
	# The ore shed: framed, on a stone sill, under slates.
	sx0, sx1, sy0, sy1 = 0.55, 1.85, -1.85, -0.75
	p.box((sx1 - sx0 + 0.1, sy1 - sy0 + 0.1, 0.2), ((sx0 + sx1) / 2, (sy0 + sy1) / 2, 0.1), "dark_stone", tag="sill")
	for x in (sx0, sx1):
		for y in (sy0, sy1):
			p.box((0.14, 0.14, 1.55), (x, y, 0.95), "timber", tag="post")
	logs_y(p, sx1, sy0, sy1, 0.2, 1.1, 0.09, "light_wood")
	p.box((sx1 - sx0, 0.06, 0.9), ((sx0 + sx1) / 2, sy1, 0.65), "wood", tag="backboard")
	for k in range(3):
		p.lump((0.4, 0.3, 0.3), (0.85 + k * 0.32, -1.25, 0.32), "ore", tag="ore")
	shifted(p, (0, (sy0 + sy1) / 2, 0), gable_roof_x, p, sx0 - 0.2, sx1 + 0.2, (sy1 - sy0) / 2 + 0.05, 1.7, 0.6, 0.25, 0.1,
		"slate")
	p.beam((0.0, 0.1, 1.3), (0.6, -1.0, 0.75), 0.18, "wood")
	_ore_cart(p, 0.3, -0.75, 0.1)


# The Shrine -------------------------------------------------------------------------------------------------------------

def shrine(p, tier):
	stone = "stone" if tier == 1 else "pale_stone"
	p.cylinder(1.9, 0.18, (0, 0, 0), "dark_stone", segments=12, tag="step")
	p.cylinder(1.6, 0.16, (0, 0, 0.18), stone, segments=12, tag="step")
	for k in range(12):
		a = k * math.pi / 6
		p.box((0.6, 0.2, 0.02), (math.cos(a) * 1.25, math.sin(a) * 1.25, 0.345), "dark_stone",
			rotate=("Z", math.degrees(a) + 90), tag="joint")
	# A ring of standing stones, carved and set with crystal.
	n = 6
	heights = []
	for k in range(n):
		a = (k + 0.5) * 2 * math.pi / n - math.pi / 2
		if tier == 1 and k == 1:
			# One has leaned over with the years.
			x, y = math.cos(a) * 1.5, math.sin(a) * 1.5
			p.box((0.5, 0.32, 1.6), (x, y, 1.05), "mossy_stone", rotate=("Z", math.degrees(a) + 90), tag="stone")
			heights.append(0.0)
			continue
		x, y = math.cos(a) * 1.5, math.sin(a) * 1.5
		h = 2.4 + 0.2 * ((k * 5) % 3) if tier == 1 else 2.6
		heights.append(h)
		p.box((0.55, 0.34, h), (x, y, 0.34 + h / 2), stone if k % 2 else "mossy_stone" if tier == 1 else stone,
			rotate=("Z", math.degrees(a) + 90), tag="stone")
		p.box((0.45, 0.28, 0.2), (x, y, 0.34 + h + 0.06), stone, rotate=("Z", math.degrees(a) + 90), tag="cap")
		inward = (-math.cos(a) * 0.16, -math.sin(a) * 0.16)
		p.box((0.14, 0.06, 0.55), (x + inward[0], y + inward[1], 0.34 + h * 0.62), "crystal",
			rotate=("Z", math.degrees(a) + 90), tag="inset")
		for r in range(3):
			p.box((0.22, 0.05, 0.03), (x + inward[0] * 1.05, y + inward[1] * 1.05, 0.7 + r * 0.22), "rune_red",
				rotate=("Z", math.degrees(a) + 90 + (25 if r % 2 else -25)), tag="rune")
	if tier == 2:
		# Lintels from stone to stone, as at the old rings.
		for k in range(n):
			a0 = (k + 0.5) * 2 * math.pi / n - math.pi / 2
			a1 = (k + 1.5) * 2 * math.pi / n - math.pi / 2
			mid = (a0 + a1) / 2
			p.box((1.55, 0.32, 0.3), (math.cos(mid) * 1.32, math.sin(mid) * 1.32, 3.2), "pale_stone",
				rotate=("Z", math.degrees(mid) + 90), tag="lintel")
	# The crystal on its altar, offerings and candles before it.
	lift = 0.34
	if tier == 2:
		p.cylinder(0.55, 0.7, (0, 0, 0.34), "pale_stone", segments=6, top=0.45, tag="altar")
		p.cylinder(0.6, 0.08, (0, 0, 1.04), "stone", segments=6, tag="altartop")
		lift = 1.12
	else:
		p.cylinder(0.45, 0.3, (0, 0, 0.34), "stone", segments=6, top=0.4, tag="altar")
		lift = 0.64
	# Above the lintels on the second tier, so that it is seen from afar.
	body, point = (1.2, 0.8) if tier == 1 else (1.75, 1.15)
	p.cylinder(0.3, body, (0, 0, lift), "crystal", segments=5, top=0.2, tag="crystal")
	p.cylinder(0.2, point, (0, 0, lift + body), "pale_crystal", segments=5, top=0.0, tag="crystal")
	for k, (x, y, s) in enumerate(((0.32, 0.1, 0.5), (-0.28, 0.18, 0.4), (0.1, -0.3, 0.35))):
		p.cylinder(0.08 * s * 2, 0.6 * s, (x, y, lift), "crystal", segments=4, top=0.0, tag="shard")
	p.cylinder(0.2, 0.08, (0.0, -0.8, 0.34), "dark_iron", segments=8, top=0.24, tag="bowl")
	for k in range(3):
		p.lump((0.08, 0.08, 0.06), (-0.06 + k * 0.06, -0.8, 0.44), ("apple", "cheese", "apple")[k], tag="offering")
	for x in (-0.5, -0.38, 0.4, 0.52):
		p.cylinder(0.03, 0.12 + 0.04 * (x > 0), (x, -0.7, 0.34), "candle", segments=6, tag="candle")
		p.lump((0.04, 0.04, 0.06), (x, -0.7, 0.52 + 0.04 * (x > 0)), "ember", tag="flame")
	for s in (-1.0, 1.0):
		banner(p, s * 1.75 - (0.6 if s > 0 else 0.0), -1.75, 2.6 if tier == 1 else 3.0, 0.7)
	if tier == 2:
		for s in (-1.0, 1.0):
			place(p, props.brazier, (s * 0.85, -1.15, 0.34))


# The Lumber Yard: 4 by 2 m ------------------------------------------------------------------------------------------------

def lumber_yard(p, tier):
	p.box((3.9, 1.9, 0.08), (0, 0, 0.04), "earth", tag="yard")
	for k in range(14):
		p.lump((0.1, 0.06, 0.02), (-1.6 + (k * 0.53) % 3.2, -0.7 + (k * 0.37) % 1.4, 0.09), "chips", tag="chips")
	# A lean-to shed at the left with planks drying in it.
	for x in (-1.85, -0.25):
		p.box((0.14, 0.14, 1.8), (x, 0.8, 0.9), "timber", tag="post")
		p.box((0.14, 0.14, 1.25), (x, -0.8, 0.63), "timber", tag="post")
	for y, z in ((0.8, 1.8), (-0.8, 1.25)):
		p.box((1.8, 0.14, 0.14), (-1.05, y, z), "timber", tag="plate")
	p.prism([(0.98, 1.82), (-0.98, 1.22), (-0.98, 1.3), (0.98, 1.9)], -2.0, -0.1, "team_slate", "roof")
	p.box((1.7, 0.06, 1.2), (-1.05, 0.86, 0.75), "wood", tag="back")
	for row in range(6):
		for k in range(3):
			p.box((1.55, 0.3, 0.04), (-1.05, -0.45 + k * 0.42, 0.18 + row * 0.1), "light_wood" if (row + k) % 2 else "wood",
				tag="plank")
		p.box((0.06, 1.3, 0.04), (-1.6, 0.0, 0.14 + row * 0.1), "timber", tag="stick")
		p.box((0.06, 1.3, 0.04), (-0.5, 0.0, 0.14 + row * 0.1), "timber", tag="stick")
	# A saw horse with a log on it and a two-handed saw through it.
	for x in (0.35, 1.05):
		for s in (-1.0, 1.0):
			p.beam((x, s * 0.3, 0.0), (x, 0.0, 0.75), 0.07, "timber")
	p.cylinder(0.19, 1.5, (0.7, 0.0, 0.92), "bark", "X", 9, tag="log")
	p.cylinder(0.17, 0.02, (0.4, 0.0, 0.92), "chips", "X", 9, tag="cut")
	p.box((0.02, 0.9, 0.12), (0.62, 0.0, 1.1), "steel", rotate=("X", 8), tag="saw")
	for s in (-1.0, 1.0):
		p.box((0.04, 0.04, 0.22), (0.62, s * 0.47, 1.17), "light_wood", tag="handle")
	# Logs waiting to be cut, held by stakes, and a chopping block.
	for row in range(3):
		for k in range(3 - row):
			p.cylinder(0.17, 1.5, (1.25, -0.55 + k * 0.36 + row * 0.18, 0.2 + row * 0.3), "bark" if (k + row) % 2 else "wood",
				"X", 8, tag="pile")
	for s in (-1.0, 1.0):
		p.box((0.06, 0.06, 0.9), (0.4 if s < 0 else 2.0, -0.75, 0.45), "timber", tag="stake")
	place(p, props.chopping_block, (1.55, 0.55, 0.08), 200.0)
	banner(p, -1.85, -0.85, 2.4, 0.6)


# The hunters' Lodge ------------------------------------------------------------------------------------------------------

def lodge(p, tier):
	x0, x1, y0, y1 = -1.6, 0.9, -1.0, 1.2
	p.box((x1 - x0 + 0.3, y1 - y0 + 0.3, 0.2), ((x0 + x1) / 2, (y0 + y1) / 2, 0.1), "dark_stone", tag="sill")
	wall = 1.5
	for y in (y0, y1):
		logs_x(p, x0, x1, y, 0.2, 0.2 + wall)
	for x in (x0, x1):
		logs_y(p, x, y0, y1, 0.2, 0.2 + wall)
	p.box((x1 - x0 - 0.1, y1 - y0 - 0.1, wall), ((x0 + x1) / 2, (y0 + y1) / 2, 0.2 + wall / 2), "hollow", tag="inside")
	half = (y1 - y0) / 2
	cy = (y0 + y1) / 2
	ridge, up = shifted(p, (0, cy, 0), gable_roof_x, p, x0 - 0.35, x1 + 0.35, half + 0.05, 0.2 + wall, 1.05, 0.35, 0.3,
		"old_thatch")
	p.box((x1 - x0 + 0.75, 0.42, 0.42), ((x0 + x1) / 2, cy, ridge + up - 0.05), "fur", ("X", 45.0), tag="ridge")
	for x in (x0, x1):
		# Gables of logs, smaller as they go up.
		for k in range(6):
			z = 0.2 + wall + 0.1 + k * 0.2
			w = max(0.1, (half + 0.05) - (z - 0.2 - wall) / 1.05)
			p.cylinder(0.1, w * 2, (x, cy, z), "wood", "Y", 7, tag="gablelog")
	door(p, -0.35, y0 - 0.12, -1, 0.6, 1.1, 0.2)
	window(p, x1 + 0.12, 0.3, 1.0, "x+", 0.4, 0.4)
	# Antlers and a skull high on the gable end, where the roof leaves room.
	ax, az = x0 - 0.2, 2.05
	p.lump((0.12, 0.14, 0.16), (ax, cy, az), "horn", tag="skull")
	for s in (-1.0, 1.0):
		p.beam((ax, cy + s * 0.06, az + 0.06), (ax - 0.02, cy + s * 0.42, az + 0.48), 0.035, "horn")
		p.beam((ax, cy + s * 0.25, az + 0.26), (ax - 0.04, cy + s * 0.3, az + 0.53), 0.03, "horn")
		p.beam((ax, cy + s * 0.35, az + 0.38), (ax - 0.04, cy + s * 0.52, az + 0.58), 0.03, "horn")
	lantern(p, 0.3, y0 - 0.1, 1.35)
	# A smoke hole at the ridge, furs and hides out to dry, a rack of smoking meat over a fire.
	p.box((0.4, 0.4, 0.3), (-0.6, cy, ridge + up + 0.05), "timber", tag="smokehole")
	p.box((0.3, 0.3, 0.06), (-0.6, cy, ridge + up + 0.2), "hollow", tag="smoke")
	place(p, props.drying_hides, (1.45, 0.0, 0.0), 90.0)
	for s in (-1.0, 1.0):
		p.beam((-1.15 + s * 0.45, -1.55, 0.0), (-1.15 + s * 0.4, -1.55, 1.2), 0.06, "timber")
	p.box((1.0, 0.06, 0.06), (-1.15, -1.55, 1.18), "timber", tag="rack")
	for k in range(3):
		p.box((0.01, 0.01, 0.2), (-1.45 + k * 0.3, -1.55, 1.05), "rope", tag="string")
		p.lump((0.14, 0.1, 0.3), (-1.45 + k * 0.3, -1.55, 0.82), "meat" if k != 1 else "dried_fish", tag="meat")
	p.cylinder(0.25, 0.04, (-1.15, -1.55, 0.0), "soot", segments=8, tag="ash")
	p.lump((0.18, 0.16, 0.12), (-1.15, -1.55, 0.06), "ember", tag="embers")
	p.cylinder(0.2, 0.45, (0.55, -1.6, 0.0), "wood", segments=9, tag="stump")
	p.box((0.03, 0.05, 0.6), (0.62, -1.62, 0.7), "light_wood", rotate=("Y", 30), tag="spear")
	banner(p, -1.85, 1.6, 2.4, 0.6)


# An outlaw's Camp -------------------------------------------------------------------------------------------------------

def camp(p, tier):
	"""A fire with a pot over it, a tent in the owner's colours and one of plain cloth, logs to sit on and a woodpile."""
	props._fire(p, 0.0, 0.0)
	for s in (-1.0, 1.0):
		p.beam((s * 0.75, 0.0, 0.0), (s * 0.7, 0.0, 1.12), 0.04, "timber")
	p.beam((-0.8, 0.0, 1.08), (0.8, 0.0, 1.08), 0.035, "timber")
	p.beam((0.0, 0.0, 1.08), (0.0, 0.0, 0.8), 0.01, "dark_iron")
	p.cylinder(0.16, 0.2, (0.0, 0.0, 0.58), "dark_iron", segments=10, top=0.13, tag="pot")
	props._tent(p, -1.2, 1.0, 1.6, 1.4, 1.15, "team_cloth")
	props._tent(p, 1.25, 1.05, 1.6, 1.4, 1.1, "cloth")
	p.cylinder(0.14, 1.0, (-0.6, -1.15, 0.14), "bark", "X", 7, tag="seat_log")
	p.cylinder(0.12, 0.85, (1.15, -0.65, 0.12), "bark", "Y", 7, tag="seat_log")
	props._bedroll(p, 1.6, -1.4, 60, "green_cloth")
	for row in range(2):
		for k in range(3 - row):
			p.cylinder(0.08, 0.6, (-1.7 + 0.0, -0.6 + k * 0.17 + row * 0.08, 0.08 + row * 0.14), "wood", "X", 6, tag="wood")
	p.lump((0.32, 0.26, 0.34), (-1.55, 0.1, 0.17), "leather", tag="pack")


# The Village: 3 by 3 cells ------------------------------------------------------------------------------------------------

def village(p, tier):
	"""A hall for the village with a bell tower at its front corner, a well on the green and a banner."""
	x0, x1, y0, y1 = -2.3, 2.3, -0.4, 2.5
	cy, half = (y0 + y1) / 2, (y1 - y0) / 2
	eave = 2.15 if tier == 1 else 2.45
	slope = 0.95
	p.box((x1 - x0 + 0.3, y1 - y0 + 0.3, 0.25), (0, cy, 0.125), "dark_stone", tag="plinth")
	if tier == 1:
		framed_wall_y(p, y0, x0, x1, 0.25, eave, bays=4)
		framed_wall_y(p, y1, x0, x1, 0.25, eave, bays=4)
		for x in (x0, x1):
			framed_wall_x(p, x, y0, y1, 0.25, eave)
		p.box((x1 - x0 - 0.1, y1 - y0 - 0.1, eave - 0.25), (0, cy, (eave + 0.25) / 2), "plaster", tag="infill")
	else:
		p.box((x1 - x0, y1 - y0, eave - 0.25), (0, cy, (eave + 0.25) / 2), "pale_stone", tag="walls")
		for x in (x0, x1):
			for y in (y0, y1):
				p.box((0.32, 0.32, eave - 0.2), (x, y, eave / 2 + 0.1), "stone", tag="quoin")
		p.box((x1 - x0 + 0.1, y1 - y0 + 0.1, 0.14), (0, cy, eave - 0.05), "stone", tag="cornice")
	roof = "thatch" if tier == 1 else "slate"
	ridge, up = shifted(p, (0, cy, 0), gable_roof_x, p, x0 - 0.3, x1 + 0.3, half, eave, slope, 0.35,
		0.28 if tier == 1 else 0.14, roof)
	if tier == 1:
		p.box((x1 - x0 + 0.6, 0.4, 0.4), (0, cy, ridge + up - 0.05), "old_thatch", ("X", 45.0), tag="ridge")
	else:
		p.box((x1 - x0 + 0.6, 0.2, 0.14), (0, cy, ridge + up - 0.02), "dark_stone", tag="ridge")
	for sx in (-1.0, 1.0):
		shifted(p, (0, cy, 0), gable, p, sx * (x1 if sx > 0 else -x0), half, eave, ridge,
			"plaster" if tier == 1 else "pale_stone", sx, tier == 1)
		shifted(p, (0, cy, 0), barge, p, sx * (x1 + 0.3), half, 0.35, eave, slope, ridge, sx, tier == 1)
	door(p, 0.4, y0 - 0.02, -1, 0.75, 1.3, 0.25)
	for x in (1.6, -0.75):
		window(p, x, y0 - 0.02, 1.25, -1, 0.45, 0.55, shutters=tier == 1)
	window(p, 0.0, y1 + 0.02, 1.25, 1, 0.45, 0.55)
	window(p, x1 + 0.02, cy, 1.25, "x+", 0.45, 0.55)
	lantern(p, 1.0, y0 - 0.05, 1.35)
	# The bell tower, at the front left: timber on stone, then all of stone with a spire in the owner's colours.
	tx, ty = -1.75, -1.05
	top = 3.7 if tier == 1 else 4.6
	p.box((1.3, 1.3, 0.9), (tx, ty, 0.45), "stone", tag="base")
	if tier == 1:
		for sx in (-1.0, 1.0):
			for sy in (-1.0, 1.0):
				p.box((0.16, 0.16, top - 0.9), (tx + sx * 0.5, ty + sy * 0.5, (top + 0.9) / 2), "timber", tag="post")
				p.beam((tx + sx * 0.5, ty + sy * 0.5, 1.0), (tx - sx * 0.5, ty + sy * 0.5, 2.3), 0.08, "wood")
		for k in range(10):
			p.box((1.12, 0.05, 0.22), (tx, ty - 0.55, 1.0 + k * 0.17), "wood" if k % 2 else "light_wood", tag="board")
	else:
		p.box((1.15, 1.15, top - 0.9), (tx, ty, (top + 0.9) / 2), "pale_stone", tag="tower")
		for z in (1.9, 3.0):
			p.box((1.25, 1.25, 0.1), (tx, ty, z), "stone", tag="course")
		p.box((0.08, 0.06, 0.45), (tx, ty - 0.6, 2.4), "hollow", tag="slit")
	p.box((1.4, 1.4, 0.14), (tx, ty, top), "timber" if tier == 1 else "stone", tag="floor")
	for sx in (-1.0, 1.0):
		for sy in (-1.0, 1.0):
			p.box((0.14, 0.14, 0.9), (tx + sx * 0.55, ty + sy * 0.55, top + 0.52), "timber", tag="belfry")
	p.cylinder(0.08, 0.06, (tx, ty, top + 0.9), "timber", "X", 6, tag="headstock")
	p.cylinder(0.24, 0.4, (tx, ty, top + 0.42), "gold", segments=10, top=0.12, tag="bell")
	p.box((1.4, 1.4, 0.1), (tx, ty, top + 0.98), "timber", tag="plate")
	pyramid(p, tx, ty, 0.85, top + 1.0, 1.1 if tier == 1 else 1.8, "team_slate" if tier == 2 else "thatch", tag="spire")
	if tier == 1:
		pyramid(p, tx, ty, 0.3, top + 1.75, 0.45, "team", tag="cap")
	p.cylinder(0.03, 0.4, (tx, ty, top + (2.1 if tier == 1 else 2.8)), "dark_iron", segments=6, tag="finial")
	# The green: a well, a bench, a cart of hay and a banner.
	place(p, props.well, (1.25, -2.0, 0.0), 0.0)
	place(p, props.bench, (-0.3, -1.9, 0.0), 180.0)
	if tier == 2:
		place(p, props.lantern_post, (0.3, -2.6, 0.0), 0.0)
	banner(p, 2.55, -2.5, 3.0, 0.8)


# The Boathouse: 3 by 3 cells, on a shore, its jetty out over the water towards -y -------------------------------------

def _hull(p, x, y, z, length, beam, mat="wood"):
	"""A small boat along y: a hull of planks, a keel, thwarts and pointed ends."""
	h = beam * 0.55
	p.slab_y([(x - beam / 2, z + h), (x - beam * 0.3, z + h * 0.25), (x, z), (x + beam * 0.3, z + h * 0.25),
		(x + beam / 2, z + h)], y - length / 2 + beam * 0.5, y + length / 2 - beam * 0.5, mat, tag="hull")
	p.box((beam * 0.82, length - beam * 1.1, 0.02), (x, y, z + h - 0.02), "timber", tag="inside")
	for t in (-1.0, 1.0):
		for s in (-1.0, 1.0):
			p.box((beam * 0.6, 0.06, h), (x + s * beam * 0.22, y + t * (length / 2 - beam * 0.28), z + h * 0.55), mat,
				rotate=("Z", s * t * 52), tag="bow")
		p.box((0.06, 0.12, h + 0.25), (x, y + t * length / 2, z + h * 0.6), "timber", tag="stem")
	p.box((0.05, length, 0.06), (x, y, z), "timber", tag="keel")
	for k in (-1, 0, 1):
		p.box((beam * 0.85, 0.12, 0.04), (x, y + k * length * 0.25, z + h * 0.8), "light_wood", tag="thwart")
	p.box((0.04, length * 0.9, 0.05), (x - beam / 2, y, z + h), "timber", tag="gunwale")
	p.box((0.04, length * 0.9, 0.05), (x + beam / 2, y, z + h), "timber", tag="gunwale")


def boathouse(p, tier):
	roof = "thatch" if tier == 1 else "slate"
	sx0, sx1, sy0, sy1 = -2.45, 0.65, -1.0, 2.45
	cx, half = (sx0 + sx1) / 2, (sx1 - sx0) / 2
	# Posts that go down into the water, the shed's walls and a slipway down the middle.
	for x in (sx0, sx1):
		for y in (sy0, -0.7 + 0.0, 1.0, sy1):
			p.box((0.22, 0.22, 4.4), (x, y, -0.6), "timber", tag="post")
		p.box((0.12, sy1 - sy0, 1.5), (x, (sy0 + sy1) / 2, 1.35), "wood", tag="side")
		for k in range(5):
			p.box((0.14, sy1 - sy0, 0.04), (x, (sy0 + sy1) / 2, 0.65 + k * 0.3), "timber", tag="batten")
	p.box((sx1 - sx0, 0.14, 2.6), (cx, sy1, 1.0), "wood", tag="back")
	p.box((sx1 - sx0 + 0.3, sy1 - sy0 + 0.2, 0.12), (cx, (sy0 + sy1) / 2, 0.2), "light_wood", tag="deck")
	p.box((0.9, sy1 - sy0 + 0.8, 0.06), (cx, (sy0 + sy1) / 2 - 0.4, 0.27), "timber", tag="slip")
	for k in range(7):
		p.box((1.1, 0.08, 0.06), (cx, sy0 - 0.4 + k * 0.5, 0.3), "dark_iron" if k % 3 == 0 else "timber", tag="roller")
	eave = 2.15
	ridge, up = gable_roof_y(p, sy0 - 0.35, sy1 + 0.25, half, eave, 0.9, 0.35, 0.26 if tier == 1 else 0.14, roof, x=cx)
	p.box((0.38, sy1 - sy0 + 0.6, 0.38), (cx, (sy0 + sy1) / 2, ridge + up - 0.06), "old_thatch" if tier == 1 else "dark_stone",
		("Y", 45.0), tag="ridge")
	# The front gable over the open end, in the owner's colours, with a carved head at its peak.
	p.slab_y([(cx - half, eave), (cx + half, eave), (cx, ridge)], sy0 - 0.12, sy0, "wood", tag="gable")
	p.box((1.0, 0.04, 0.6), (cx, sy0 - 0.15, eave + 0.45), "team_cloth", tag="sign")
	p.box((sx1 - sx0 + 0.1, 0.18, 0.2), (cx, sy0, eave - 0.05), "timber", tag="tiebeam")
	p.cylinder(0.08, 0.6, (cx, sy0 - 0.1, ridge + up - 0.1), "timber", segments=6, tag="post")
	p.lump((0.12, 0.3, 0.14), (cx, sy0 - 0.25, ridge + up + 0.42), "wood", tag="head")
	# A boat on the slip, being built or mended, with its oars and a pot of pitch.
	_hull(p, cx, 0.6, 0.48, 2.6, 0.95, "wood" if tier == 1 else "light_wood")
	for k in range(2):
		p.box((0.06, 1.6, 0.03), (sx0 + 0.25, 0.3 + k * 0.1, 0.9 + k * 0.06), "light_wood", rotate=("X", 70), tag="oar")
	p.cylinder(0.14, 0.2, (sx1 - 0.4, 2.0, 0.26), "soot", segments=8, tag="pitch")
	for k in range(3):
		p.box((1.6, 0.18, 0.04), (sx0 + 1.1, 2.05 - k * 0.2, 0.28 + k * 0.04), "light_wood", tag="plank")
	if tier == 2:
		window(p, sx0 - 0.08, 1.7, 1.45, "x-", 0.45, 0.4, shutters=False)
		lantern(p, sx1 + 0.1, sy0 + 0.1, 1.6, -1.0)
	# The jetty along +x of the shed, out over the water, with a lantern at its end.
	jx = 1.6
	for k in range(11):
		p.box((1.5, 0.6, 0.12), (jx, 1.3 - k * 0.66, 0.2), "light_wood" if k % 2 == 0 else "wood", tag="board")
	for k in range(4):
		for s in (-1.0, 1.0):
			p.cylinder(0.1, 3.6, (jx + 0.72 * s, 1.2 - k * 2.1, -3.45), "timber", segments=6, tag="pile")
			p.cylinder(0.11, 0.4, (jx + 0.72 * s, 1.2 - k * 2.1, 0.15), "timber", segments=6, tag="pilehead")
	p.box((0.5, 0.5, 0.5), (jx + 0.3, 0.6, 0.51), "wood", tag="crate")
	p.cylinder(0.24, 0.5, (jx - 0.3, -0.5, 0.26), "light_wood", segments=8, tag="barrel")
	p.cylinder(0.06, 1.2, (jx + 0.72, -5.1, 0.26), "timber", segments=6, tag="lanternpost")
	lantern(p, jx + 0.72, -5.1, 1.25, 1.0)
	p.box((0.02, 0.02, 0.4), (jx - 0.72, -3.0, 0.1), "rope", tag="mooring")
	p.cylinder(0.12, 0.08, (jx - 0.75, -3.0, 0.24), "rope", segments=8, tag="coil")
	# Nets drying on poles at the back.
	for y in (2.6, 1.6):
		p.box((0.09, 0.09, 1.9), (2.5, y, 1.15), "timber", tag="netpole")
	p.box((0.05, 1.0, 1.0), (2.5, 2.1, 1.35), "rope", tag="net")
	p.lump((0.3, 0.3, 0.12), (2.3, 2.2, 0.32), "fish", tag="catch")


BUILDINGS = {
	"watchtower_1": (watchtower, 1), "watchtower_2": (watchtower, 2),
	"mine_1": (mine, 1), "mine_2": (mine, 2),
	"shrine_1": (shrine, 1), "shrine_2": (shrine, 2),
	"lumber_yard_1": (lumber_yard, 1), "lodge_1": (lodge, 1), "camp_1": (camp, 1),
	"village_1": (village, 1), "village_2": (village, 2), "boathouse_1": (boathouse, 1), "boathouse_2": (boathouse, 2),
}


def build(name):
	old = bpy.data.collections.get(name)
	if old:
		for obj in list(old.objects):
			bpy.data.objects.remove(obj, do_unlink=True)
	else:
		old = bpy.data.collections.new(name)
		bpy.context.scene.collection.children.link(old)
	make, tier = BUILDINGS[name]
	make(Props(name, old), tier)
	return old


def export_all(folder, names=None):
	"""Builds each building, writes folder/<name>.glb, then lays them out in a row to look at."""
	import contextlib
	import io

	for obj in list(bpy.data.objects):
		bpy.data.objects.remove(obj, do_unlink=True)
	for collection in list(bpy.data.collections):
		bpy.data.collections.remove(collection)
	for mesh in list(bpy.data.meshes):
		bpy.data.meshes.remove(mesh)
	window_ = bpy.context.window_manager.windows[0] if bpy.context.window_manager.windows else None
	names = names or list(BUILDINGS)
	for name in names:
		collection = build(name)
		for obj in bpy.data.objects:
			obj.select_set(False)
		for obj in collection.objects:
			obj.select_set(True)
		with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
			with bpy.context.temp_override(window=window_) if window_ else contextlib.nullcontext():
				bpy.ops.export_scene.gltf(filepath=f"{folder}/{name}.glb", export_format="GLB", use_selection=True,
					export_apply=True, export_yup=True, export_animations=False, export_extras=True)
	for obj in bpy.data.objects:
		obj.select_set(False)
	for i, name in enumerate(names):
		for obj in bpy.data.collections[name].objects:
			obj.location.x += i * 5.5
	return names
