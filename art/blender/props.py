# Village props for Skarnhold's towns (systems/town_dressing.gd), built in Blender with the Skarnhold Blender MCP: run
# this file with run_python, then export_all(<project>/art/models/props). Each prop fits one 2 m cell of the build grid,
# stands on z = 0 and faces -y (the game's +z), like the houses. Bake each .glb into the .res beside it with
# tools/bake_blender_model.gd. Uses the builder and palette in house.py.
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

# run_python has no __file__: set HERE to this folder before running the file there.
HERE = globals().get("HERE") or os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
	sys.path.insert(0, HERE)
import house  # noqa: E402
from house import House  # noqa: E402

house.PALETTE.update({
	"iron": ("7d858c", "IRON", False),
	"dark_iron": ("4b5157", "IRON", False),
	"cloth": ("b9ad92", "CLOTH", False),
	"linen": ("dcd8cc", "CLOTH", False),
	"red_cloth": ("8a3a32", "CLOTH", False),
	"green_cloth": ("5b6e45", "CLOTH", False),
	"rope": ("a8956c", "ROPE", False),
	"hay": ("cfa84a", "THATCH", False),
	"straw": ("b8995a", "THATCH", False),
	"apple": ("a8402f", "PLAIN", False),
	"cabbage": ("7e9a4e", "PLAIN", False),
	"water": ("3e5866", "PLAIN", False),
	"earth": ("5d4a36", "PLAIN", False),
	"steel": ("a7b0b8", "IRON", False),
	"leather": ("6b4a33", "LEATHER", False),
	"gold": ("d6a53c", "PLAIN", False),
	"soot": ("1d1a18", "PLAIN", False),
	"glass": ("4f6b4a", "PLAIN", False),
	"cheese": ("e0b84a", "PLAIN", False),
	"ham": ("9c5a44", "PLAIN", False),
	"herbs": ("6f7f3e", "PLAIN", False),
	"candle": ("efe6c8", "PLAIN", False),
	"parchment": ("d9c9a0", "PLAIN", False),
	"rune_red": ("8e2f24", "PLAIN", False),
	"rune_stone": ("8d8a80", "STONE", False),
	"lichen": ("8f9a5c", "PLAIN", False),
	"fish": ("9aa3a0", "PLAIN", False),
	"dried_fish": ("8a7458", "LEATHER", False),
	"horn": ("d8cdb0", "PLAIN", False),
	"skep": ("c9a45a", "ROPE", False),
	"bee_board": ("6f5a3c", "WOOD", False),
	"raw_hide": ("a88a68", "LEATHER", False),
	"chips": ("b89a6a", "WOOD", False),
	"bark": ("4a3b2c", "WOOD", False),
})


class Props(House):
	def cylinder(self, radius, height, centre, mat, axis="Z", segments=10, top=None, tag="cyl"):
		"""A cylinder (or cone, with top) standing on centre, along axis."""
		bm = bmesh.new()
		bmesh.ops.create_cone(bm, cap_ends=True, segments=segments, radius1=radius, radius2=radius if top is None else top,
			depth=height)
		frame = Matrix.Translation(Vector(centre))
		if axis == "X":
			frame = frame @ Matrix.Rotation(math.pi / 2, 4, "Y")
		elif axis == "Y":
			frame = frame @ Matrix.Rotation(math.pi / 2, 4, "X")
		if axis == "Z":
			frame = frame @ Matrix.Translation((0, 0, height / 2))
		bmesh.ops.transform(bm, matrix=frame, verts=bm.verts)
		return self._object(bm, mat, tag)

	def lump(self, size, centre, mat, tag="lump"):
		"""A squashed ball: sacks, produce, hay."""
		bm = bmesh.new()
		bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.5)
		frame = Matrix.Translation(Vector(centre)) @ Matrix.Diagonal((*size, 1.0))
		bmesh.ops.transform(bm, matrix=frame, verts=bm.verts)
		return self._object(bm, mat, tag)


# The props ----------------------------------------------------------------------------------------------------------------

def _barrel(p, x, y, z=0.0, lying=False, radius=0.26, height=0.62):
	if lying:
		p.cylinder(radius, height, (x, y, z + radius), "wood", "X", 10, tag="barrel")
		for t in (-0.36, 0.36):
			p.cylinder(radius + 0.015, 0.05, (x + t * height, y, z + radius), "dark_iron", "X", 10, tag="hoop")
		return
	p.cylinder(radius, height, (x, y, z), "wood", segments=10, tag="barrel")
	for t in (0.12, height - 0.16):
		p.cylinder(radius + 0.015, 0.05, (x, y, z + t), "dark_iron", segments=10, tag="hoop")
	p.cylinder(radius - 0.03, 0.02, (x, y, z + height), "light_wood", segments=10, tag="lid")


def barrels(p):
	_barrel(p, -0.32, 0.1)
	_barrel(p, 0.3, 0.22)
	_barrel(p, 0.0, -0.4, lying=True)
	_barrel(p, -0.05, 0.18, 0.62, radius=0.2, height=0.45)


def _crate(p, x, y, z, s, turn=0.0):
	p.box((s, s, s), (x, y, z + s / 2), "light_wood", ("Z", turn), tag="crate")
	for dz in (0.04, s - 0.04):
		p.box((s + 0.03, s + 0.03, 0.06), (x, y, z + dz), "wood", ("Z", turn), tag="band")
	if turn == 0.0:
		p.box((s * 1.25, 0.05, 0.07), (x, y - s / 2 - 0.01, z + s / 2), "wood", ("Y", 45.0), tag="brace")


def crates(p):
	_crate(p, -0.3, 0.0, 0.0, 0.55)
	_crate(p, 0.32, 0.12, 0.0, 0.5, 12.0)
	_crate(p, -0.25, 0.05, 0.55, 0.42, -8.0)
	_crate(p, 0.2, -0.5, 0.0, 0.36, 30.0)


def sacks(p):
	for x, y, z, r in ((-0.3, 0.0, 0.0, 0), (0.15, 0.1, 0.0, 1), (-0.05, -0.3, 0.0, 2), (-0.1, 0.05, 0.3, 3)):
		p.lump((0.42, 0.34, 0.42), (x, y, z + 0.2), "cloth", tag="sack")
		p.cylinder(0.05, 0.08, (x, y, z + 0.38), "rope", segments=6, tag="tie")


def cart(p):
	for s in (-1.0, 1.0):
		p.cylinder(0.42, 0.08, (s * 0.62, 0.0, 0.42), "wood", "X", 12, tag="wheel")
		p.cylinder(0.44, 0.06, (s * 0.62, 0.0, 0.42), "dark_iron", "X", 12, tag="tyre")
		for k in range(4):
			p.box((0.1, 0.7, 0.06), (s * 0.67, 0.0, 0.42), "timber", ("X", 45.0 * k), tag="spoke")
		p.cylinder(0.09, 0.14, (s * 0.62, 0.0, 0.42), "timber", "X", 8, tag="hub")
	p.cylinder(0.05, 1.3, (0.0, 0.0, 0.42), "timber", "X", 6, tag="axle")
	p.box((1.05, 1.5, 0.08), (0.0, 0.1, 0.6), "light_wood", tag="bed")
	for s in (-1.0, 1.0):
		p.box((0.06, 1.5, 0.3), (s * 0.5, 0.1, 0.78), "wood", tag="side")
		p.beam((s * 0.3, -0.6, 0.6), (s * 0.25, -1.0 + 0.05, 0.25), 0.07, "timber")
	p.box((1.05, 0.06, 0.3), (0.0, 0.83, 0.78), "wood", tag="tail")
	p.box((0.06, 0.06, 0.6), (0.0, 0.7, 0.3), "timber", tag="prop")
	p.lump((0.4, 0.34, 0.36), (-0.2, 0.3, 0.82), "cloth", tag="sack")
	p.lump((0.4, 0.34, 0.36), (0.18, 0.45, 0.82), "cloth", tag="sack")
	_barrel(p, 0.2, -0.15, 0.64, radius=0.18, height=0.4)


def bench(p):
	p.box((1.3, 0.32, 0.07), (0.0, 0.0, 0.42), "light_wood", tag="seat")
	for s in (-1.0, 1.0):
		p.box((0.08, 0.26, 0.4), (s * 0.5, 0.0, 0.2), "wood", tag="leg")
	p.box((0.95, 0.05, 0.05), (0.0, 0.0, 0.18), "wood", tag="stretcher")


def tavern_table(p):
	p.box((1.3, 0.7, 0.07), (0.0, 0.0, 0.66), "light_wood", tag="top")
	for s in (-1.0, 1.0):
		p.box((0.08, 0.55, 0.62), (s * 0.5, 0.0, 0.32), "wood", tag="trestle")
		p.box((1.3, 0.26, 0.06), (0.0, s * 0.6, 0.4), "light_wood", tag="seat")
		for t in (-1.0, 1.0):
			p.box((0.07, 0.2, 0.38), (t * 0.5, s * 0.6, 0.19), "wood", tag="leg")
	for x, y in ((-0.3, 0.1), (0.25, -0.12), (0.4, 0.15)):
		p.cylinder(0.06, 0.14, (x, y, 0.7), "wood", segments=8, tag="tankard")
	p.box((0.3, 0.22, 0.05), (-0.05, -0.15, 0.72), "wood", tag="board")
	p.lump((0.16, 0.12, 0.1), (-0.05, -0.15, 0.78), "earth", tag="loaf")


def torch_post(p):
	p.box((0.14, 0.14, 2.0), (0.0, 0.0, 1.0), "timber", tag="post")
	p.box((0.3, 0.3, 0.12), (0.0, 0.0, 0.06), "stone", tag="foot")
	p.cylinder(0.1, 0.16, (0.0, 0.0, 2.0), "dark_iron", segments=8, top=0.15, tag="cup")
	p.lump((0.3, 0.3, 0.5), (0.0, 0.0, 2.36), "ember", tag="flame")
	p.beam((0.0, 0.0, 1.7), (0.0, -0.12, 2.0), 0.04, "dark_iron")


def fire_bowl(p):
	for k in range(3):
		a = k * 2 * math.pi / 3
		p.beam((math.cos(a) * 0.38, math.sin(a) * 0.38, 0.0), (math.cos(a) * 0.2, math.sin(a) * 0.2, 0.75), 0.06, "dark_iron")
	p.cylinder(0.32, 0.24, (0.0, 0.0, 0.72), "dark_iron", segments=12, top=0.44, tag="bowl")
	p.cylinder(0.36, 0.06, (0.0, 0.0, 0.92), "ember", segments=12, tag="coals")
	p.lump((0.3, 0.3, 0.42), (0.05, 0.0, 1.08), "ember", tag="flame")
	p.lump((0.2, 0.2, 0.3), (-0.12, 0.08, 1.02), "ember", tag="flame")


def signpost(p):
	p.box((0.14, 0.14, 2.1), (0.0, 0.0, 1.05), "timber", tag="post")
	p.box((0.34, 0.34, 0.1), (0.0, 0.0, 0.05), "stone", tag="foot")
	for z, turn, length in ((1.8, 15.0, 0.9), (1.5, -60.0, 0.8), (1.22, 110.0, 0.75)):
		frame = Matrix.Rotation(math.radians(turn), 3, "Z")
		middle = frame @ Vector((length / 2 - 0.05, 0.0, 0.0))
		p.box((length, 0.05, 0.2), (middle.x, middle.y, z), "light_wood", ("Z", turn), tag="board")
		tip = frame @ Vector((length - 0.02, 0.0, 0.0))
		p.box((0.12, 0.06, 0.12), (tip.x, tip.y, z), "light_wood", ("Z", turn), tag="point")
	p.cylinder(0.11, 0.1, (0.0, 0.0, 2.1), "timber", segments=6, top=0.0, tag="cap")


def well(p):
	p.cylinder(0.72, 0.62, (0.0, 0.0, 0.0), "stone", segments=14, tag="wall")
	p.cylinder(0.78, 0.1, (0.0, 0.0, 0.6), "pale_stone", segments=14, tag="rim")
	p.cylinder(0.56, 0.02, (0.0, 0.0, 0.5), "water", segments=14, tag="water")
	for s in (-1.0, 1.0):
		p.box((0.12, 0.12, 1.6), (s * 0.7, 0.0, 0.8), "timber", tag="post")
	p.cylinder(0.07, 1.5, (0.0, 0.0, 1.3), "wood", "X", 8, tag="windlass")
	p.box((0.06, 0.06, 0.32), (0.8, 0.0, 1.16), "timber", tag="crank")
	p.box((0.06, 0.04, 0.5), (0.0, 0.0, 1.05), "rope", tag="rope")
	p.cylinder(0.12, 0.2, (0.0, 0.0, 0.72), "wood", segments=8, tag="bucket")
	for s in (-1.0, 1.0):
		p.box((1.7, 0.7, 0.06), (0.0, s * 0.3, 1.78), "shingles", ("X", s * 28.0), tag="roof")
	p.box((1.75, 0.1, 0.1), (0.0, 0.0, 1.95), "timber", tag="ridge")


def stall(p):
	"""A market stall with an awning in the owner's colours."""
	for x in (-0.82, 0.82):
		for y, h in ((-0.5, 1.75), (0.5, 1.95)):
			p.box((0.09, 0.09, h), (x, y, h / 2), "timber", tag="post")
	p.box((1.7, 0.5, 0.08), (0.0, -0.5, 0.78), "light_wood", tag="counter")
	p.box((1.7, 0.06, 0.74), (0.0, -0.73, 0.37), "wood", tag="front")
	for i in range(6):
		p.box((0.3, 1.36, 0.04), (-0.71 + i * 0.284, 0.0, 1.86), "team_cloth" if i % 2 == 0 else "linen", ("X", -8.5), tag="awning")
	for i in range(6):
		p.box((0.29, 0.03, 0.18), (-0.71 + i * 0.284, -0.69, 1.66), "team_cloth" if i % 2 == 0 else "linen", tag="valance")
	for x, mat in ((-0.55, "apple"), (-0.05, "cabbage"), (0.5, "apple")):
		p.box((0.42, 0.34, 0.12), (x, -0.5, 0.88), "wood", tag="tray")
		for k in range(4):
			p.lump((0.12, 0.12, 0.1), (x - 0.12 + (k % 2) * 0.22, -0.55 + (k // 2) * 0.12, 0.98), mat, tag="produce")
	_crate(p, 0.5, 0.35, 0.0, 0.45)
	p.lump((0.42, 0.34, 0.42), (-0.45, 0.3, 0.2), "cloth", tag="sack")


def hay(p):
	for x, y, z, turn in ((-0.35, 0.0, 0.0, 0.0), (0.38, 0.05, 0.0, 6.0), (0.0, 0.02, 0.42, 90.0), (0.05, -0.55, 0.0, 80.0)):
		p.box((0.7, 0.45, 0.42), (x, y, z + 0.21), "hay", ("Z", turn), tag="bale")
		for t in (-0.18, 0.18):
			off = Matrix.Rotation(math.radians(turn), 3, "Z") @ Vector((t, 0.0, 0.0))
			p.box((0.04, 0.47, 0.44), (x + off.x, y + off.y, z + 0.21), "rope", ("Z", turn), tag="twine")
	p.beam((0.75, 0.3, 0.0), (0.6, 0.35, 1.3), 0.05, "light_wood")
	p.box((0.3, 0.05, 0.05), (0.6, 0.35, 1.3), "dark_iron", tag="fork")


def log_pile(p):
	for row, (count, z) in enumerate(((4, 0.0), (3, 0.3), (2, 0.6))):
		for i in range(count):
			x = (i - (count - 1) / 2) * 0.34
			p.cylinder(0.16, 1.5, (x, 0.0, z + 0.16), "wood", "Y", 8, tag="log")
			p.cylinder(0.13, 1.52, (x, 0.0, z + 0.16), "light_wood", "Y", 8, tag="end")
	for s in (-1.0, 1.0):
		p.box((0.1, 0.1, 0.9), (s * 0.8, 0.0, 0.45), "timber", tag="stake")
	p.box((0.12, 0.6, 0.3), (0.6, -0.65, 0.15), "wood", tag="block")
	p.beam((0.6, -0.65, 0.3), (0.5, -0.55, 0.75), 0.04, "light_wood")
	p.box((0.18, 0.04, 0.12), (0.5, -0.55, 0.78), "iron", tag="axe")


def banner_pole(p):
	p.cylinder(0.07, 3.6, (0.0, 0.0, 0.0), "timber", segments=8, tag="pole")
	p.box((0.36, 0.36, 0.25), (0.0, 0.0, 0.12), "stone", tag="foot")
	p.cylinder(0.04, 0.9, (0.0, -0.4, 3.35), "timber", "Y", 6, tag="bar")
	p.box((0.6, 0.04, 1.3), (0.0, -0.42, 2.65), "team_cloth", tag="banner")
	p.box((0.6, 0.05, 0.16), (0.0, -0.42, 2.2), "dark_team_cloth", tag="stripe")
	p.cylinder(0.09, 0.2, (0.0, 0.0, 3.6), "iron", segments=6, top=0.0, tag="finial")


def paddock(p):
	"""A small pen of rails, with a trough."""
	for x in (-0.9, 0.0, 0.9):
		for y in (-0.9, 0.9):
			p.box((0.1, 0.1, 0.95), (x, y, 0.47), "timber", tag="post")
	for x in (-0.9, 0.9):
		p.box((0.1, 0.1, 0.95), (x, 0.0, 0.47), "timber", tag="post")
	for z in (0.42, 0.8):
		for y in (-0.9, 0.9):
			p.box((1.85, 0.06, 0.08), (0.0, y, z), "light_wood", tag="rail")
		for x in (-0.9, 0.9):
			p.box((0.06, 1.85, 0.08), (x, 0.0, z), "light_wood", tag="rail")
	p.box((0.9, 0.36, 0.3), (0.2, 0.45, 0.15), "wood", tag="trough")
	p.box((0.8, 0.26, 0.04), (0.2, 0.45, 0.28), "water", tag="water")
	p.box((0.6, 0.45, 0.4), (-0.4, -0.4, 0.2), "hay", tag="bale")


def training_dummy(p):
	p.box((0.12, 0.12, 1.7), (0.0, 0.0, 0.85), "timber", tag="post")
	p.box((0.7, 0.36, 0.12), (0.0, 0.0, 0.06), "wood", tag="foot")
	p.box((0.36, 0.7, 0.12), (0.0, 0.0, 0.06), "wood", tag="foot")
	p.lump((0.44, 0.32, 0.62), (0.0, 0.0, 1.15), "straw", tag="body")
	p.box((0.9, 0.08, 0.08), (0.0, 0.0, 1.32), "timber", tag="arms")
	p.lump((0.26, 0.26, 0.28), (0.0, 0.0, 1.62), "cloth", tag="head")
	p.cylinder(0.24, 0.06, (0.22, -0.2, 1.1), "team", "Y", 10, tag="shield")


def weapon_rack(p):
	for s in (-1.0, 1.0):
		p.box((0.1, 0.4, 1.3), (s * 0.65, 0.0, 0.65), "timber", tag="end")
	p.box((1.4, 0.1, 0.08), (0.0, 0.1, 1.15), "wood", tag="rail")
	p.box((1.4, 0.4, 0.06), (0.0, 0.0, 0.08), "wood", tag="base")
	for i in range(5):
		x = -0.5 + i * 0.25
		p.beam((x, 0.0, 0.1), (x, 0.12, 1.75), 0.035, "light_wood")
		p.cylinder(0.04, 0.2, (x, 0.12, 1.75), "iron", segments=4, top=0.0, tag="head")
	for x in (-0.35, 0.35):
		p.cylinder(0.26, 0.05, (x, -0.24, 0.5), "team", "Y", 10, tag="shield")
		p.cylinder(0.07, 0.07, (x, -0.28, 0.5), "iron", "Y", 8, tag="boss")


def washing_line(p):
	for s in (-1.0, 1.0):
		p.box((0.08, 0.08, 1.6), (s * 0.85, 0.0, 0.8), "timber", tag="post")
	p.box((1.7, 0.02, 0.02), (0.0, 0.0, 1.5), "rope", tag="line")
	for x, w, h, mat in ((-0.55, 0.36, 0.5, "linen"), (-0.12, 0.34, 0.62, "red_cloth"), (0.3, 0.42, 0.42, "linen"),
			(0.66, 0.2, 0.5, "green_cloth")):
		p.box((w, 0.02, h), (x, 0.0, 1.5 - h / 2), mat, tag="cloth")
	p.cylinder(0.26, 0.2, (0.5, -0.45, 0.0), "light_wood", segments=10, top=0.3, tag="basket")


# Weapons and armour, for show ----------------------------------------------------------------------------------------------
# Wall pieces have their back on y = 0 and stand out towards -y, at the height they hang.

def _sword(p, base, length=0.95, turn=0.0, axis="Y"):
	"""A sword standing on its point at base, leaning by turn degrees about axis."""
	frame = Matrix.Translation(Vector(base)) @ Matrix.Rotation(math.radians(turn), 4, axis)
	tip = frame @ Vector((0, 0, 0))
	guard = frame @ Vector((0, 0, length * 0.72))
	pommel = frame @ Vector((0, 0, length))
	p.beam(tip, guard, 0.06, "steel", 0.015)
	p.beam(guard, pommel, 0.04, "leather")
	p.box((0.22, 0.04, 0.04), tuple(guard), "iron", (axis, turn), tag="guard")
	p.lump((0.06, 0.06, 0.06), tuple(pommel), "gold", tag="pommel")


def armour_stand(p):
	"""Mail, a surcoat in the owner's colours, a helmet and a shield, on a wooden frame."""
	p.box((0.5, 0.5, 0.08), (0.0, 0.0, 0.04), "wood", tag="foot")
	p.box((0.08, 0.08, 1.35), (0.0, 0.0, 0.7), "timber", tag="post")
	p.box((0.56, 0.08, 0.08), (0.0, 0.0, 1.2), "timber", tag="shoulders")
	p.cylinder(0.2, 0.62, (0.0, 0.0, 0.62), "iron", segments=10, top=0.22, tag="mail")
	p.cylinder(0.205, 0.5, (0.0, 0.0, 0.66), "team_cloth", segments=10, top=0.215, tag="surcoat")
	p.box((0.44, 0.06, 0.06), (0.0, -0.21, 1.0), "dark_team_cloth", tag="cross")
	p.box((0.06, 0.06, 0.4), (0.0, -0.215, 0.92), "dark_team_cloth", tag="cross")
	for s in (-1.0, 1.0):
		p.lump((0.2, 0.22, 0.16), (s * 0.27, 0.0, 1.16), "steel", tag="pauldron")
		p.cylinder(0.065, 0.42, (s * 0.3, 0.0, 0.72), "iron", segments=8, tag="sleeve")
	p.box((0.36, 0.26, 0.06), (0.0, 0.0, 0.66), "leather", tag="belt")
	p.cylinder(0.13, 0.2, (0.0, 0.0, 1.24), "steel", segments=10, top=0.11, tag="helmet")
	p.cylinder(0.02, 0.1, (0.0, 0.0, 1.43), "steel", segments=6, top=0.0, tag="spike")
	p.box((0.04, 0.03, 0.14), (0.0, -0.125, 1.28), "iron", tag="nasal")
	p.cylinder(0.27, 0.05, (0.3, -0.28, 0.32), "team", "Y", 12, tag="shield")
	p.cylinder(0.07, 0.07, (0.3, -0.31, 0.32), "iron", "Y", 8, tag="boss")
	_sword(p, (-0.34, -0.22, 0.0), 0.85, -10.0)


def weapon_wall(p):
	"""A shield in the owner's colours over two crossed swords, hung on a wall about two metres up."""
	_sword(p, (-0.45, -0.05, 1.45), 1.0, 40.0, "Y")
	_sword(p, (0.45, -0.05, 1.45), 1.0, -40.0, "Y")
	p.box((0.05, 0.03, 0.05), (0.0, -0.02, 2.05), "iron", tag="hook")
	p.box((0.56, 0.06, 0.66), (0.0, -0.1, 2.0), "team", tag="shield")
	p.box((0.4, 0.07, 0.32), (0.0, -0.1, 1.6), "team", ("Y", 0.0), tag="shieldfoot")
	p.box((0.12, 0.08, 0.84), (0.0, -0.11, 1.86), "dark_team", tag="stripe")
	p.box((0.58, 0.07, 0.05), (0.0, -0.105, 2.32), "iron", tag="rim")


def sword_rack(p):
	for s in (-1.0, 1.0):
		p.box((0.08, 0.36, 1.0), (s * 0.6, 0.0, 0.5), "timber", tag="end")
	p.box((1.3, 0.36, 0.06), (0.0, 0.0, 0.06), "wood", tag="base")
	p.box((1.3, 0.1, 0.06), (0.0, 0.0, 0.62), "wood", tag="rail")
	for i in range(4):
		_sword(p, (-0.42 + i * 0.28, 0.0, 0.08), 0.9)
	for x in (-0.15, 0.3):
		p.beam((x, 0.12, 0.08), (x, 0.12, 0.85), 0.05, "light_wood")
		p.box((0.05, 0.22, 0.18), (x, 0.06, 0.8), "steel", tag="axehead")


def arrow_barrel(p):
	_barrel(p, 0.0, 0.0, radius=0.24, height=0.6)
	for i in range(14):
		a = i * 2.39996
		r = 0.17 * math.sqrt((i + 0.5) / 14)
		x, y = math.cos(a) * r, math.sin(a) * r
		p.beam((x, y, 0.4), (x * 1.3, y * 1.3, 1.05), 0.018, "light_wood")
		p.box((0.025, 0.07, 0.1), (x * 1.3, y * 1.3, 1.0), "linen" if i % 3 else "team_cloth", tag="fletching")


def anvil(p):
	p.cylinder(0.24, 0.5, (0.0, 0.0, 0.0), "wood", segments=8, tag="stump")
	p.box((0.22, 0.2, 0.16), (0.0, 0.0, 0.58), "dark_iron", tag="waist")
	p.box((0.52, 0.24, 0.12), (0.03, 0.0, 0.72), "dark_iron", tag="face")
	p.cylinder(0.11, 0.22, (-0.33, 0.0, 0.72), "dark_iron", "X", 8, top=0.02, tag="horn")
	p.beam((0.15, -0.1, 0.78), (0.35, -0.3, 0.8), 0.04, "light_wood")
	p.box((0.12, 0.07, 0.07), (0.35, -0.3, 0.8), "iron", tag="hammer")
	p.cylinder(0.24, 0.5, (0.55, 0.35, 0.0), "wood", segments=10, tag="quench")
	p.cylinder(0.2, 0.02, (0.55, 0.35, 0.47), "water", segments=10, tag="water")
	p.beam((0.4, 0.35, 0.3), (0.6, 0.38, 0.75), 0.03, "dark_iron")


def forge(p):
	"""A smith's hearth of stone with glowing coals, a hood and a bellows."""
	p.box((1.3, 1.0, 0.75), (0.0, 0.1, 0.375), "stone", tag="hearth")
	p.box((1.1, 0.8, 0.06), (0.0, 0.1, 0.76), "soot", tag="bed")
	for k in range(6):
		p.lump((0.18, 0.18, 0.1), (-0.3 + (k % 3) * 0.3, -0.05 + (k // 3) * 0.3, 0.8), "ember", tag="coal")
	p.lump((0.36, 0.36, 0.3), (0.0, 0.1, 0.88), "ember", tag="glow")
	for s in (-1.0, 1.0):
		p.box((0.14, 0.14, 1.2), (s * 0.58, 0.52, 1.35), "stone", tag="pillar")
	p.cylinder(0.7, 0.55, (0.0, 0.25, 1.9), "dark_stone", segments=4, top=0.25, tag="hood")
	p.box((0.36, 0.36, 0.9), (0.0, 0.25, 2.8), "dark_stone", tag="flue")
	p.box((0.5, 0.36, 0.2), (0.85, 0.2, 0.55), "leather", ("Y", 12.0), tag="bellows")
	p.box((0.06, 0.06, 0.4), (1.1, 0.2, 0.62), "timber", ("Y", 70.0), tag="handle")
	p.beam((-0.4, -0.3, 0.8), (-0.75, -0.6, 0.85), 0.03, "dark_iron")


def grindstone(p):
	for s in (-1.0, 1.0):
		p.box((0.08, 0.5, 0.08), (s * 0.18, 0.0, 0.5), "timber", ("X", 0.0), tag="rail")
		for t in (-1.0, 1.0):
			p.beam((s * 0.18, t * 0.22, 0.0), (s * 0.18, t * 0.12, 0.5), 0.06, "timber")
	p.cylinder(0.32, 0.12, (0.0, 0.0, 0.72), "pale_stone", "X", 14, tag="wheel")
	p.cylinder(0.03, 0.5, (0.0, 0.0, 0.72), "dark_iron", "X", 6, tag="axle")
	p.box((0.04, 0.04, 0.2), (0.27, 0.0, 0.62), "dark_iron", tag="crank")
	p.box((0.36, 0.3, 0.2), (0.0, -0.05, 0.3), "wood", tag="trough")


# Taverns, inns and keeps ---------------------------------------------------------------------------------------------------

def fireplace(p):
	"""A stone fireplace with its back on y = 0: a fire on a hearth, a pot on a crane, and a mantel."""
	w, depth = 1.9, 0.8
	p.box((w, depth, 0.15), (0.0, -depth / 2, 0.075), "pale_stone", tag="hearthstone")
	p.box((w + 0.4, 0.5, 0.12), (0.0, -depth - 0.2, 0.06), "pale_stone", tag="apron")
	for s in (-1.0, 1.0):
		p.box((0.42, depth, 1.25), (s * (w / 2 - 0.21), -depth / 2, 0.75), "stone", tag="jamb")
	p.box((w - 0.84, 0.1, 1.1), (0.0, -0.05, 0.7), "soot", tag="back")
	p.box((w, depth, 0.32), (0.0, -depth / 2, 1.5), "stone", tag="lintel")
	p.box((w + 0.24, depth + 0.14, 0.1), (0.0, -depth / 2 - 0.05, 1.7), "timber", tag="mantel")
	p.cylinder(0.9, 0.7, (0.0, -0.35, 1.75), "stone", segments=4, top=0.4, tag="hood")
	p.box((0.8, 0.55, 0.6), (0.0, -0.28, 2.6), "stone", tag="breast")
	for k, x in enumerate((-0.25, 0.0, 0.25)):
		p.cylinder(0.07, 0.6, (x, -0.35, 0.22), "wood", "Y" if k == 1 else "X", 8, tag="log")
	p.lump((0.42, 0.34, 0.5), (0.0, -0.38, 0.42), "ember", tag="flame")
	p.lump((0.26, 0.22, 0.34), (-0.18, -0.32, 0.36), "ember", tag="flame")
	p.lump((0.24, 0.2, 0.3), (0.2, -0.42, 0.34), "ember", tag="flame")
	p.beam((-0.45, -0.15, 0.3), (-0.45, -0.15, 1.25), 0.04, "dark_iron")
	p.beam((-0.45, -0.15, 1.2), (0.0, -0.4, 1.2), 0.04, "dark_iron")
	p.beam((0.0, -0.4, 1.2), (0.0, -0.4, 0.95), 0.015, "dark_iron")
	p.cylinder(0.18, 0.22, (0.0, -0.4, 0.72), "dark_iron", segments=10, top=0.14, tag="pot")
	for x, mat in ((-0.7, "candle"), (-0.45, "glass"), (0.5, "candle"), (0.72, "glass")):
		p.cylinder(0.05, 0.18, (x, -0.45, 1.75), mat, segments=6, tag="mantelthing")
	p.lump((0.06, 0.06, 0.08), (-0.7, -0.45, 1.97), "ember", tag="flame")
	p.lump((0.06, 0.06, 0.08), (0.5, -0.45, 1.97), "ember", tag="flame")
	p.box((0.4, 0.3, 0.32), (0.85, -1.0, 0.16), "wood", tag="logbox")
	for k in range(3):
		p.cylinder(0.06, 0.38, (0.75 + k * 0.1, -1.0, 0.36), "light_wood", "Y", 6, tag="firewood")


def keg_rack(p):
	"""Kegs on their sides in a rack against a wall, with taps."""
	for s in (-1.0, 1.0):
		for z in (0.0, 0.62):
			p.box((1.6, 0.08, 0.08), (0.0, s * 0.22, z + 0.12), "timber", tag="rail")
	for x in (-0.75, 0.0, 0.75):
		p.box((0.08, 0.52, 1.3), (x, 0.0, 0.65), "timber", tag="upright")
	for x in (-0.38, 0.38):
		for z in (0.0, 0.62):
			p.cylinder(0.26, 0.6, (x, 0.0, z + 0.4), "wood", "Y", 10, tag="keg")
			for t in (-0.2, 0.2):
				p.cylinder(0.27, 0.04, (x, t, z + 0.4), "dark_iron", "Y", 10, tag="hoop")
			p.cylinder(0.03, 0.12, (x, -0.36, z + 0.3), "iron", "Y", 6, tag="tap")
	p.cylinder(0.08, 0.16, (0.0, -0.3, 0.0), "wood", segments=8, tag="drip")


def shelf(p):
	"""A shelf of jugs, bottles, cheeses and sacks against a wall."""
	for s in (-1.0, 1.0):
		p.box((0.06, 0.36, 1.8), (s * 0.6, -0.18, 0.9), "timber", tag="side")
	for z in (0.1, 0.65, 1.2, 1.75):
		p.box((1.26, 0.36, 0.05), (0.0, -0.18, z), "wood", tag="board")
	goods = [
		(0.1, [("glass", -0.45), ("glass", -0.35), ("cheese", 0.0), ("cheese", 0.25), ("glass", 0.45)]),
		(0.65, [("leather", -0.4), ("candle", -0.1), ("glass", 0.15), ("glass", 0.25), ("glass", 0.35)]),
		(1.2, [("cheese", -0.35), ("parchment", 0.05), ("glass", 0.3), ("glass", 0.42)]),
	]
	for z, row in goods:
		for mat, x in row:
			if mat == "cheese":
				p.cylinder(0.12, 0.1, (x, -0.18, z + 0.03), mat, segments=10, tag="cheese")
			elif mat == "parchment":
				p.box((0.3, 0.22, 0.1), (x, -0.18, z + 0.08), mat, tag="ledger")
			else:
				p.cylinder(0.05 if mat == "glass" else 0.08, 0.24 if mat == "glass" else 0.2, (x, -0.18, z + 0.03), mat,
					segments=6, top=0.03 if mat == "glass" else None, tag="bottle")
	p.lump((0.36, 0.3, 0.4), (-0.25, -0.2, 1.97), "cloth", tag="sack")


def chandelier(p):
	"""A wheel of candles hanging from chains; its top is at z = 0, so put it under a ceiling."""
	for k in range(3):
		a = k * 2 * math.pi / 3
		p.beam((0.0, 0.0, 0.0), (math.cos(a) * 0.5, math.sin(a) * 0.5, -0.9), 0.02, "dark_iron")
	p.cylinder(0.55, 0.06, (0.0, 0.0, -0.95), "wood", segments=12, tag="wheel")
	p.cylinder(0.45, 0.07, (0.0, 0.0, -0.955), "soot", segments=12, tag="hole")
	for k in range(8):
		a = k * math.pi / 4
		x, y = math.cos(a) * 0.5, math.sin(a) * 0.5
		p.cylinder(0.03, 0.12, (x, y, -0.89), "candle", segments=6, tag="candle")
		p.lump((0.05, 0.05, 0.08), (x, y, -0.73), "ember", tag="flame")


def round_table(p):
	p.cylinder(0.55, 0.06, (0.0, 0.0, 0.66), "light_wood", segments=12, tag="top")
	p.cylinder(0.08, 0.66, (0.0, 0.0, 0.0), "wood", segments=8, tag="leg")
	p.box((0.7, 0.1, 0.06), (0.0, 0.0, 0.04), "wood", tag="foot")
	p.box((0.1, 0.7, 0.06), (0.0, 0.0, 0.04), "wood", tag="foot")
	for k in range(4):
		a = k * math.pi / 2 + 0.4
		x, y = math.cos(a) * 0.82, math.sin(a) * 0.82
		p.cylinder(0.17, 0.05, (x, y, 0.42), "light_wood", segments=8, tag="stool")
		for t in range(3):
			b = t * 2 * math.pi / 3
			p.beam((x + math.cos(b) * 0.14, y + math.sin(b) * 0.14, 0.0), (x + math.cos(b) * 0.08, y + math.sin(b) * 0.08, 0.42),
				0.035, "wood")
	p.cylinder(0.06, 0.14, (0.15, 0.1, 0.69), "wood", segments=8, tag="tankard")
	p.cylinder(0.06, 0.14, (-0.2, -0.05, 0.69), "wood", segments=8, tag="tankard")
	p.lump((0.08, 0.08, 0.06), (0.0, -0.25, 0.72), "gold", tag="dice")


def hanging_goods(p):
	"""Hams, herbs and garlic hung from a beam; the beam is at z = 0, under a ceiling."""
	p.box((1.4, 0.1, 0.1), (0.0, 0.0, -0.05), "timber", tag="pole")
	for x, mat, size in ((-0.55, "ham", (0.18, 0.16, 0.36)), (-0.2, "herbs", (0.16, 0.12, 0.3)), (0.12, "ham", (0.2, 0.18, 0.4)),
			(0.42, "herbs", (0.14, 0.12, 0.26)), (0.6, "candle", (0.12, 0.12, 0.16))):
		p.box((0.01, 0.01, 0.3), (x, 0.0, -0.25), "rope", tag="string")
		p.lump(size, (x, 0.0, -0.4 - size[2] / 2), mat, tag="goods")


def tapestry(p):
	"""A long wall hanging in the owner's colours, with its rod at z = 3, back on y = 0."""
	p.cylinder(0.04, 1.5, (0.0, -0.08, 3.0), "dark_iron", "X", 6, tag="rod")
	p.box((1.2, 0.03, 2.2), (0.0, -0.06, 1.88), "team_cloth", tag="cloth")
	p.box((1.2, 0.035, 0.14), (0.0, -0.065, 2.8), "dark_team_cloth", tag="band")
	p.box((1.2, 0.035, 0.14), (0.0, -0.065, 0.92), "dark_team_cloth", tag="band")
	p.box((0.5, 0.04, 0.5), (0.0, -0.075, 1.95), "gold", ("Y", 45.0), tag="device")
	for k in range(5):
		p.box((0.12, 0.03, 0.2), (-0.48 + k * 0.24, -0.06, 0.7), "team_cloth", tag="tail")


def bed(p):
	"""A plain bed with a straw mattress and a blanket, its head against a wall at y = 0."""
	p.box((0.95, 1.9, 0.3), (0.0, -0.95, 0.25), "wood", tag="frame")
	for s in (-1.0, 1.0):
		for t in (-0.05, -1.85):
			p.box((0.1, 0.1, 0.45), (s * 0.43, t, 0.22), "timber", tag="leg")
	p.box((0.1 + 0.85, 0.08, 0.8), (0.0, -0.04, 0.6), "timber", tag="headboard")
	p.box((0.85, 1.8, 0.14), (0.0, -0.95, 0.47), "straw", tag="mattress")
	p.box((0.9, 1.2, 0.08), (0.0, -1.25, 0.56), "red_cloth", tag="blanket")
	p.lump((0.6, 0.3, 0.14), (0.0, -0.25, 0.6), "linen", tag="pillow")
	p.box((0.6, 0.4, 0.4), (0.0, -2.15, 0.2), "wood", tag="chest")
	p.box((0.62, 0.42, 0.05), (0.0, -2.15, 0.42), "dark_iron", tag="band")


# Wall decor and floor clutter for rooms, chosen at random by systems/interior.gd ----

def wall_shield(p):
	"""A shield in the owner's colours over two crossed spears, back on y = 0, centred at z = 2."""
	for t in (-1.0, 1.0):
		p.box((0.04, 0.04, 2.0), (0.0, -0.05, 2.0), "wood", ("Y", t * 35.0), tag="spear")
		p.cylinder(0.05, 0.22, (t * 0.57, -0.05, 2.0 + 0.8), "steel", segments=4, top=0.0, tag="spearhead")
	p.box((0.62, 0.06, 0.6), (0.0, -0.12, 2.1), "team", tag="shield")
	p.cylinder(0.31, 0.06, (0.0, -0.12, 1.8), "team", "Y", 4, tag="shieldfoot")
	p.box((0.66, 0.07, 0.06), (0.0, -0.12, 2.4), "dark_iron", tag="rim")
	p.box((0.12, 0.08, 0.8), (0.0, -0.13, 1.98), "dark_team", tag="stripe")
	p.cylinder(0.07, 0.06, (0.0, -0.16, 2.05), "steel", "Y", 8, tag="boss")


def antlers(p):
	"""A stag's antlers on a carved board, back on y = 0, at about z = 2.4."""
	p.cylinder(0.2, 0.05, (0.0, -0.03, 2.4), "timber", "Y", 7, tag="board")
	p.lump((0.14, 0.18, 0.2), (0.0, -0.12, 2.42), "leather", tag="skull")
	for t in (-1.0, 1.0):
		p.beam((t * 0.05, -0.14, 2.5), (t * 0.32, -0.2, 2.78), 0.035, "candle")
		p.beam((t * 0.32, -0.2, 2.78), (t * 0.4, -0.16, 3.05), 0.03, "candle")
		p.beam((t * 0.32, -0.2, 2.78), (t * 0.55, -0.2, 2.86), 0.025, "candle")
		p.beam((t * 0.2, -0.17, 2.66), (t * 0.18, -0.24, 2.9), 0.025, "candle")


def sconce(p):
	"""An iron bracket with a lit candle, back on y = 0, at about z = 1.8."""
	p.box((0.1, 0.03, 0.3), (0.0, -0.015, 1.75), "dark_iron", tag="plate")
	p.beam((0.0, -0.02, 1.68), (0.0, -0.22, 1.72), 0.025, "dark_iron")
	p.cylinder(0.07, 0.03, (0.0, -0.22, 1.72), "dark_iron", segments=8, tag="dish")
	p.cylinder(0.025, 0.16, (0.0, -0.22, 1.75), "candle", segments=6, tag="candle")
	p.lump((0.04, 0.04, 0.07), (0.0, -0.22, 1.94), "ember", tag="flame")


def wall_shelf(p):
	"""A short shelf on brackets with jugs, a book and a cup, back on y = 0, at z = 1.5."""
	p.box((0.9, 0.24, 0.04), (0.0, -0.12, 1.5), "wood", tag="board")
	for t in (-1.0, 1.0):
		p.beam((t * 0.35, -0.01, 1.32), (t * 0.35, -0.2, 1.48), 0.03, "timber")
	p.cylinder(0.07, 0.2, (-0.3, -0.12, 1.52), "earth", segments=8, top=0.04, tag="jug")
	p.cylinder(0.05, 0.14, (-0.12, -0.12, 1.52), "glass", segments=6, top=0.02, tag="bottle")
	p.box((0.16, 0.12, 0.05), (0.1, -0.12, 1.545), "red_cloth", tag="book")
	p.box((0.15, 0.11, 0.04), (0.1, -0.12, 1.59), "leather", tag="book")
	p.cylinder(0.04, 0.07, (0.32, -0.12, 1.52), "iron", segments=8, tag="cup")


def rug(p):
	"""A woven rug in the owner's colours with a border, flat on the floor."""
	p.box((1.6, 2.4, 0.02), (0.0, 0.0, 0.01), "red_cloth", tag="rug")
	p.box((1.3, 2.1, 0.025), (0.0, 0.0, 0.012), "team_cloth", tag="field")
	p.box((0.5, 0.5, 0.03), (0.0, 0.0, 0.014), "gold", ("Z", 45.0), tag="device")
	for t in (-1.0, 1.0):
		for k in range(7):
			p.box((0.04, 0.12, 0.01), (-0.72 + k * 0.24, t * 1.26, 0.006), "cloth", tag="fringe")


def chest(p):
	"""A wooden chest with iron bands and a lock."""
	p.box((0.8, 0.5, 0.42), (0.0, 0.0, 0.21), "wood", tag="body")
	p.box((0.82, 0.52, 0.1), (0.0, 0.0, 0.47), "light_wood", tag="lid")
	for x in (-0.28, 0.28):
		p.box((0.05, 0.53, 0.54), (x, 0.0, 0.27), "dark_iron", tag="band")
	p.box((0.1, 0.03, 0.12), (0.0, -0.27, 0.4), "iron", tag="lock")


def stool(p):
	"""A three-legged stool."""
	p.cylinder(0.18, 0.05, (0.0, 0.0, 0.45), "wood", segments=10, tag="seat")
	for k in range(3):
		a = math.radians(90 + k * 120)
		p.beam((math.cos(a) * 0.11, math.sin(a) * 0.11, 0.45), (math.cos(a) * 0.18, math.sin(a) * 0.18, 0.0), 0.035, "timber")


def candle_stand(p):
	"""A tall iron stand with three candles."""
	p.cylinder(0.2, 0.05, (0.0, 0.0, 0.0), "dark_iron", segments=8, tag="foot")
	p.cylinder(0.025, 1.35, (0.0, 0.0, 0.05), "dark_iron", segments=6, tag="stem")
	p.box((0.5, 0.04, 0.03), (0.0, 0.0, 1.38), "dark_iron", tag="arm")
	for x in (-0.24, 0.0, 0.24):
		h = 0.2 if x else 0.26
		p.cylinder(0.05, 0.03, (x, 0.0, 1.4), "dark_iron", segments=8, tag="dish")
		p.cylinder(0.025, h, (x, 0.0, 1.43), "candle", segments=6, tag="candle")
		p.lump((0.04, 0.04, 0.07), (x, 0.0, 1.47 + h), "ember", tag="flame")


def basket(p):
	"""A basket of bread and apples."""
	p.cylinder(0.24, 0.22, (0.0, 0.0, 0.0), "straw", segments=10, top=0.28, tag="basket")
	for x, y, mat, size in ((-0.08, 0.04, "apple", (0.1, 0.1, 0.1)), (0.08, -0.05, "apple", (0.1, 0.1, 0.1)),
			(0.04, 0.08, "cheese", (0.22, 0.12, 0.1))):
		p.lump(size, (x, y, 0.24), mat, tag="food")
	p.beam((-0.24, 0.0, 0.22), (0.0, 0.0, 0.46), 0.03, "straw")
	p.beam((0.0, 0.0, 0.46), (0.24, 0.0, 0.22), 0.03, "straw")


def straw(p):
	"""Straw strewn on a floor."""
	for k, (x, y, w) in enumerate(((0, 0, 1.1), (0.4, 0.5, 0.7), (-0.5, -0.4, 0.8), (0.3, -0.6, 0.5), (-0.3, 0.6, 0.6))):
		p.box((w, w * 0.6, 0.03), (x, y, 0.015), "straw" if k % 2 else "hay", ("Z", k * 37.0), tag="straw")


# Doorways and such on the face of a rampart, that nobody goes through: systems/wall_dressing.gd ----

def _arch(p, w, h, depth, mat):
	"""A stone surround of a doorway w wide and h high, back on y = 0."""
	for t in (-1.0, 1.0):
		p.box((0.32, depth, h), (t * (w / 2 + 0.16), -depth / 2, h / 2), mat, tag="jamb")
		p.box((w / 2 + 0.42, depth, 0.32), (t * (w / 4 + 0.08), -depth / 2, h + 0.18), mat, ("Y", t * 28.0), tag="arch")
	p.box((0.34, depth + 0.04, 0.42), (0.0, -depth / 2 - 0.02, h + 0.38), mat, tag="keystone")


def wall_door(p):
	"""A low oak door in the foot of a wall, barred, under a stone arch, with a step and a lantern."""
	w, h = 1.1, 2.0
	_arch(p, w, h, 0.3, "dark_stone")
	p.box((w + 0.1, 0.1, h + 0.2), (0.0, -0.05, (h + 0.2) / 2), "hollow", tag="back")
	p.box((w, 0.12, h), (0.0, -0.12, h / 2 + 0.12), "wood", tag="door")
	for z in (0.5, 1.2, 1.9):
		p.box((w + 0.02, 0.14, 0.08), (0.0, -0.13, z), "dark_iron", tag="strap")
	for x in (-0.36, -0.12, 0.12, 0.36):
		for z in (0.35, 0.85, 1.55):
			p.box((0.04, 0.15, 0.04), (x, -0.14, z), "iron", tag="stud")
	p.cylinder(0.06, 0.04, (0.32, -0.2, 1.05), "dark_iron", "Y", 8, tag="ring")
	p.box((w + 0.5, 0.55, 0.12), (0.0, -0.3, 0.06), "dark_stone", tag="step")
	p.box((0.08, 0.35, 0.06), (0.0, -0.18, h + 0.75), "dark_iron", tag="bracket")
	p.box((0.18, 0.18, 0.26), (0.0, -0.35, h + 0.55), "dark_iron", tag="lantern")
	p.box((0.14, 0.2, 0.18), (0.0, -0.35, h + 0.55), "ember", tag="lanternlight")


def sealed_door(p):
	"""An old doorway in a wall, walled up with rough stone, and a barred slit above."""
	w, h = 1.2, 2.1
	_arch(p, w, h, 0.25, "dark_stone")
	p.box((w, 0.16, h + 0.1), (0.0, -0.06, (h + 0.1) / 2), "stone", tag="infill")
	for k, (x, z) in enumerate(((-0.3, 0.4), (0.25, 0.9), (-0.15, 1.5), (0.3, 1.85), (0.0, 0.2))):
		p.box((0.36, 0.2, 0.22), (x, -0.08, z), "pale_stone", ("Y", k * 9.0 - 18.0), tag="block")
	p.box((0.3, 0.12, 0.6), (0.0, -0.02, h + 1.2), "hollow", tag="slit")
	for x in (-0.07, 0.07):
		p.box((0.03, 0.14, 0.6), (x, -0.06, h + 1.2), "dark_iron", tag="bar")
	p.lump((0.7, 0.3, 0.2), (-0.4, -0.2, 0.1), "herbs", tag="weeds")


def wall_grate(p):
	"""A drain out of the foot of a wall behind an iron grate, with dark water running out of it."""
	w, h = 0.9, 0.9
	_arch(p, w, h, 0.28, "dark_stone")
	p.box((w + 0.05, 0.1, h + 0.25), (0.0, -0.05, (h + 0.25) / 2), "hollow", tag="back")
	for k in range(5):
		p.box((0.05, 0.12, h + 0.15), (-0.36 + k * 0.18, -0.14, (h + 0.15) / 2), "dark_iron", tag="bar")
	for z in (0.3, 0.7):
		p.box((w, 0.12, 0.05), (0.0, -0.14, z), "dark_iron", tag="crossbar")
	p.box((0.7, 1.1, 0.03), (0.0, -0.7, 0.015), "water", tag="water")
	p.lump((0.5, 0.3, 0.16), (0.55, -0.3, 0.08), "herbs", tag="moss")


def cellar_hatch(p):
	"""A sloping pair of cellar doors at the foot of a wall, chained shut."""
	p.box((1.6, 1.1, 0.25), (0.0, -0.55, 0.12), "pale_stone", tag="kerb")
	for t in (-1.0, 1.0):
		p.box((0.7, 1.05, 0.08), (t * 0.36, -0.55, 0.34), "wood", ("X", -14.0), tag="leaf")
		for y in (-0.25, -0.8):
			p.box((0.72, 0.07, 0.1), (t * 0.36, y, 0.42 + (0.55 + y) * -0.25), "dark_iron", tag="strap")
	p.beam((-0.15, -0.6, 0.42), (0.15, -0.6, 0.42), 0.04, "iron")
	p.box((0.1, 0.06, 0.14), (0.0, -0.64, 0.36), "iron", tag="padlock")
	p.box((1.3, 0.3, 0.1), (0.0, -0.05, 0.5), "stone", tag="lintel")


def lantern_post(p):
	"""A post by a door with an arm over the path and a lantern hung from it, its glass lit."""
	p.box((0.3, 0.3, 0.14), (0.0, 0.0, 0.07), "stone", tag="foot")
	p.box((0.13, 0.13, 2.15), (0.0, 0.0, 1.14), "timber", tag="post")
	p.box((0.09, 0.5, 0.09), (0.0, -0.22, 2.08), "timber", tag="arm")
	p.beam((0.0, -0.02, 1.7), (0.0, -0.3, 2.04), 0.035, "timber")
	p.beam((0.0, -0.4, 2.04), (0.0, -0.4, 1.9), 0.012, "dark_iron")
	p.cylinder(0.11, 0.05, (0.0, -0.4, 1.86), "dark_iron", segments=8, tag="cap")
	p.box((0.15, 0.15, 0.22), (0.0, -0.4, 1.73), "ember", tag="glass")
	for sx in (-1, 1):
		for sy in (-1, 1):
			p.box((0.025, 0.025, 0.26), (sx * 0.08, -0.4 + sy * 0.08, 1.73), "dark_iron", tag="frame")
	p.box((0.19, 0.19, 0.04), (0.0, -0.4, 1.6), "dark_iron", tag="base")


def rune_stone(p):
	"""A standing stone carved with a band of runes that winds round it like a serpent, the cuts painted red."""
	p.box((0.95, 0.7, 0.12), (0.0, 0.0, 0.04), "earth", tag="bed")
	p.lump((0.75, 0.42, 2.0), (0.0, 0.0, 1.0), "rune_stone", tag="stone")
	p.lump((0.6, 0.36, 0.5), (0.0, 0.0, 1.95), "rune_stone", tag="top")
	# The serpent's band: down the face in a loop, its head at the top.
	band = [(-0.22, 1.85), (-0.27, 1.45), (-0.2, 1.0), (0.0, 0.62), (0.2, 0.95), (0.24, 1.4), (0.14, 1.8), (-0.05, 1.98)]
	for (x0, z0), (x1, z1) in zip(band, band[1:]):
		p.beam((x0, -0.215, z0), (x1, -0.215, z1), 0.035, "rune_red")
	p.lump((0.12, 0.05, 0.1), (-0.05, -0.22, 1.98), "rune_red", tag="head")
	for k in range(6):
		z = 0.85 + k * 0.17
		p.box((0.05, 0.02, 0.09), (-0.04 + (k % 2) * 0.05, -0.215, z), "soot", tag="rune")
	p.lump((0.2, 0.04, 0.14), (0.1, -0.2, 0.4), "lichen", tag="lichen")
	p.lump((0.12, 0.04, 0.09), (-0.18, -0.19, 0.55), "lichen", tag="lichen")
	p.lump((0.3, 0.2, 0.18), (0.32, 0.1, 0.1), "stone", tag="pebble")
	p.lump((0.2, 0.16, 0.12), (-0.35, -0.12, 0.07), "stone", tag="pebble")


def fish_rack(p):
	"""A frame of poles with split fish hung on lines to dry, some fresh and some brown."""
	for x in (-0.75, 0.75):
		p.beam((x, -0.4, 0.0), (x, 0.0, 1.7), 0.05, "timber")
		p.beam((x, 0.4, 0.0), (x, 0.0, 1.7), 0.05, "timber")
	p.beam((-0.85, 0.0, 1.68), (0.85, 0.0, 1.68), 0.045, "timber")
	for z, y in ((1.25, -0.22), (1.25, 0.22), (0.85, -0.32)):
		p.beam((-0.72, y, z), (0.72, y, z), 0.015, "rope")
		for k in range(6):
			x = -0.6 + k * 0.24
			mat = "dried_fish" if (k + int(z * 10)) % 3 else "fish"
			p.box((0.07, 0.02, 0.3), (x, y, z - 0.17), mat, ("Y", (k % 2) * 8.0 - 4.0), tag="fish")
			p.box((0.1, 0.02, 0.06), (x, y, z - 0.34), mat, tag="tail")
	p.box((0.5, 0.36, 0.3), (0.45, -0.55, 0.15), "wood", tag="tub")
	p.box((0.44, 0.3, 0.02), (0.45, -0.55, 0.29), "water", tag="brine")


def trough(p):
	"""A long trough hewn from a log, bound with iron, full of water, with a bucket beside it."""
	p.box((1.5, 0.5, 0.42), (0.0, 0.0, 0.25), "wood", tag="trough")
	p.box((1.36, 0.36, 0.02), (0.0, 0.0, 0.465), "water", tag="water")
	for x in (-0.55, 0.55):
		p.box((0.06, 0.54, 0.46), (x, 0.0, 0.25), "dark_iron", tag="band")
		p.box((0.12, 0.6, 0.06), (x, 0.0, 0.03), "timber", tag="chock")
	p.cylinder(0.14, 0.26, (0.9, -0.25, 0.0), "wood", segments=10, top=0.17, tag="bucket")
	p.cylinder(0.145, 0.03, (0.9, -0.25, 0.2), "dark_iron", segments=10, tag="hoop")
	p.beam((0.77, -0.25, 0.3), (1.03, -0.25, 0.3), 0.012, "rope")
	p.lump((0.5, 0.3, 0.03), (-0.2, -0.45, 0.0), "water", tag="splash")


def wheelbarrow(p):
	"""A plank barrow on one spoked wheel, its handles down on the ground, with a load of earth and a spade across it."""
	tilt = ("X", -6.0)
	p.box((0.62, 0.8, 0.05), (0.0, -0.05, 0.42), "wood", tilt, tag="bed")
	for s in (-1.0, 1.0):
		p.box((0.05, 0.82, 0.26), (s * 0.33, -0.05, 0.54), "wood", (("Y", s * -12.0)), tag="side")
		p.beam((s * 0.24, -0.55, 0.3), (s * 0.3, 0.75, 0.05), 0.05, "timber")
		p.box((0.05, 0.05, 0.3), (s * 0.24, 0.35, 0.18), "timber", tag="leg")
	p.box((0.6, 0.05, 0.24), (0.0, -0.46, 0.55), "wood", tilt, tag="front")
	p.cylinder(0.24, 0.07, (0.0, -0.62, 0.24), "dark_iron", axis="X", segments=14, tag="tyre")
	p.cylinder(0.2, 0.08, (0.0, -0.62, 0.24), "wood", axis="X", segments=14, tag="wheel")
	p.cylinder(0.05, 0.12, (0.0, -0.62, 0.24), "timber", axis="X", segments=8, tag="hub")
	p.lump((0.5, 0.62, 0.22), (0.0, -0.08, 0.58), "earth", tag="load")
	p.beam((-0.25, -0.35, 0.7), (0.3, 0.55, 0.62), 0.025, "timber")
	p.box((0.16, 0.03, 0.2), (-0.3, -0.42, 0.72), "iron", ("Z", 30.0), tag="spade")


def chopping_block(p):
	"""A stump for splitting logs, its top cut and stained, an axe sunk in it, split wood and chips round it."""
	p.cylinder(0.3, 0.5, (0.0, 0.0, 0.0), "bark", segments=12, top=0.27, tag="stump")
	p.cylinder(0.27, 0.02, (0.0, 0.0, 0.5), "chips", segments=12, tag="top")
	p.beam((0.05, 0.0, 0.52), (0.42, 0.25, 0.95), 0.03, "timber")
	p.box((0.05, 0.2, 0.14), (0.04, -0.02, 0.56), "steel", ("Z", 30.0), tag="axe")
	for k in range(7):
		a = k * 0.9
		r = 0.5 + (k % 3) * 0.12
		p.box((0.08, 0.32, 0.08), (math.cos(a) * r, math.sin(a) * r, 0.04 + (k % 2) * 0.06), "light_wood" if k % 2 else "chips",
			("Z", math.degrees(a) + 90.0 + k * 13.0), tag="split")
	for k in range(14):
		a = k * 2.4
		r = 0.33 + (k % 4) * 0.07
		p.box((0.05, 0.03, 0.01), (math.cos(a) * r, math.sin(a) * r, 0.005), "chips", ("Z", k * 37.0), tag="chip")


def beehives(p):
	"""Three straw skeps in coils on a plank bench, under a little roof of boards, with a stone on each."""
	p.box((1.6, 0.5, 0.06), (0.0, 0.0, 0.5), "bee_board", tag="bench")
	for x in (-0.7, 0.7):
		p.box((0.08, 0.4, 0.5), (x, 0.0, 0.25), "timber", tag="leg")
	for k, x in enumerate((-0.5, 0.0, 0.5)):
		for ring in range(5):
			r = 0.21 - ring * 0.035
			p.cylinder(r, 0.075, (x, 0.0, 0.53 + ring * 0.07), "skep", segments=12, top=r - 0.02, tag="coil")
		p.lump((0.1, 0.1, 0.06), (x, 0.0, 0.89), "stone", tag="weight")
		p.box((0.08, 0.03, 0.04), (x, -0.2, 0.55), "soot", tag="mouth")
	for y in (-0.3, 0.3):
		p.box((0.06, 0.06, 1.25), (-0.85, y, 0.63), "timber", tag="post")
		p.box((0.06, 0.06, 1.25), (0.85, y, 0.63), "timber", tag="post")
	for s in (-1.0, 1.0):
		p.box((1.9, 0.42, 0.04), (0.0, s * 0.18, 1.3), "wood", ("X", s * 18.0), tag="roof")


def drying_hides(p):
	"""Hides laced into frames of poles to dry and stretch, and a scraping log beside them."""
	for k, (x, turn) in enumerate(((-0.45, -8.0), (0.5, 10.0))):
		frame = 1.0 - k * 0.15
		h = 1.1 + k * 0.1
		for s in (-1.0, 1.0):
			p.beam((x + s * frame / 2, 0.1, 0.0), (x + s * frame / 2, -0.1, h + 0.25), 0.035, "timber")
		p.beam((x - frame / 2 - 0.05, 0.0, h + 0.1), (x + frame / 2 + 0.05, -0.05, h + 0.1), 0.03, "timber")
		p.beam((x - frame / 2 - 0.05, 0.08, 0.3), (x + frame / 2 + 0.05, 0.08, 0.3), 0.03, "timber")
		p.box((frame - 0.18, 0.03, h - 0.4), (x, 0.03, 0.3 + (h - 0.2) / 2), "raw_hide", ("Z", turn * 0.2), tag="hide")
		for z in (0.45, 0.75, 1.05):
			for s in (-1.0, 1.0):
				p.beam((x + s * (frame / 2 - 0.09), 0.03, z), (x + s * frame / 2, 0.03, z + 0.03), 0.008, "rope")
	p.cylinder(0.12, 0.9, (0.1, -0.5, 0.12), "bark", axis="X", segments=8, tag="log")
	p.box((0.6, 0.02, 0.4), (0.0, -0.5, 0.22), "dark_hide" if "dark_hide" in house.PALETTE else "leather", tag="draped")


# Inside taverns and keeps, and at the camps of old friends ---------------------------------------------------------------

def bar_goods(p):
	"""What lies along a counter, from x = -2.2 to 2.2; z = 0 is the counter top. Tankards, a jug, bread, a cut cheese, a
	small keg on a cradle with its tap over the edge, a board with a knife and a candle."""
	for k, x in enumerate((-2.0, -1.82, -0.95, 0.6, 0.78, 1.55, 2.05)):
		y = -0.05 + 0.08 * (k % 3)
		p.cylinder(0.055, 0.15, (x, y, 0.0), "wood" if k % 2 else "dark_iron", segments=8, tag="tankard")
		p.box((0.02, 0.06, 0.08), (x + 0.07, y, 0.08), "timber", tag="handle")
	p.cylinder(0.11, 0.3, (-1.45, 0.05, 0.0), "earth", segments=10, top=0.06, tag="jug")
	p.cylinder(0.065, 0.05, (-1.45, 0.05, 0.3), "earth", segments=8, tag="jug_lip")
	p.box((0.5, 0.3, 0.03), (-0.45, 0.0, 0.015), "light_wood", tag="board")
	for k in range(3):
		p.lump((0.17, 0.11, 0.09), (-0.55 + k * 0.12, 0.02 + 0.04 * (k % 2), 0.075), "chips", tag="loaf")
	p.cylinder(0.17, 0.11, (-0.2, -0.02, 0.03), "cheese", segments=12, tag="cheese")
	p.box((0.18, 0.02, 0.012), (-0.3, -0.1, 0.035), "steel", rotate=("Z", 20), tag="knife")
	# The keg, lying on a cradle, its tap towards the room.
	for x in (0.05, 0.35):
		p.box((0.06, 0.4, 0.12), (x, 0.0, 0.06), "timber", tag="cradle")
	p.cylinder(0.19, 0.48, (0.2, 0.0, 0.3), "wood", "X", 12, tag="keg")
	for x in (0.03, 0.37):
		p.cylinder(0.2, 0.035, (x, 0.0, 0.3), "dark_iron", "X", 12, tag="hoop")
	p.cylinder(0.025, 0.12, (0.2, -0.24, 0.2), "iron", "Y", 6, tag="tap")
	p.cylinder(0.05, 0.03, (1.2, 0.02, 0.0), "dark_iron", segments=8, tag="candleholder")
	p.cylinder(0.03, 0.16, (1.2, 0.02, 0.03), "candle", segments=6, tag="candle")
	p.lump((0.05, 0.05, 0.08), (1.2, 0.02, 0.23), "ember", tag="flame")
	p.lump((0.22, 0.16, 0.06), (1.8, 0.08, 0.03), "linen", tag="rag")


def cauldron(p):
	"""A big pot on three legs over a few coals, with a ladle; for beside a hearth."""
	for k in range(3):
		a = k * 2 * math.pi / 3 + 0.3
		p.beam((math.cos(a) * 0.3, math.sin(a) * 0.3, 0.0), (math.cos(a) * 0.24, math.sin(a) * 0.24, 0.24), 0.04, "dark_iron")
	p.cylinder(0.34, 0.12, (0.0, 0.0, 0.2), "dark_iron", segments=14, top=0.4, tag="belly")
	p.cylinder(0.4, 0.26, (0.0, 0.0, 0.32), "dark_iron", segments=14, top=0.36, tag="pot")
	p.cylinder(0.33, 0.02, (0.0, 0.0, 0.53), "ham", segments=14, tag="stew")
	p.cylinder(0.38, 0.04, (0.0, 0.0, 0.58), "iron", segments=14, top=0.36, tag="rim")
	p.beam((0.1, 0.05, 0.5), (0.32, -0.25, 0.95), 0.025, "light_wood")
	p.cylinder(0.24, 0.05, (0.0, 0.0, 0.0), "soot", segments=10, tag="ash")
	p.lump((0.14, 0.12, 0.06), (0.05, -0.04, 0.05), "ember", tag="coals")
	p.lump((0.1, 0.1, 0.05), (-0.08, 0.06, 0.05), "ember", tag="coals")


def firewood(p):
	"""Split logs stacked between two stakes, with a hatchet in a block and kindling in a basket."""
	for s in (-1.0, 1.0):
		p.box((0.07, 0.07, 1.0), (s * 0.55, 0.0, 0.5), "timber", tag="stake")
	for row in range(5):
		for k in range(5 - row % 2):
			x = -0.44 + k * 0.22 + 0.11 * (row % 2)
			mat = ("wood", "light_wood", "bark")[(k + row) % 3]
			p.cylinder(0.09 + 0.012 * ((k * 7 + row) % 3), 0.42, (x, 0.0, 0.1 + row * 0.17), mat, "Y", 5 + (k + row) % 3,
				tag="log")
	p.cylinder(0.17, 0.32, (0.85, -0.15, 0.0), "wood", segments=9, tag="block")
	p.box((0.05, 0.03, 0.42), (0.85, -0.15, 0.5), "light_wood", rotate=("Y", 18), tag="haft")
	p.box((0.16, 0.025, 0.09), (0.8, -0.15, 0.35), "iron", tag="head")
	p.cylinder(0.2, 0.25, (-0.85, -0.12, 0.0), "skep", segments=10, top=0.24, tag="basket")
	for k in range(5):
		p.beam((-0.95 + k * 0.05, -0.15, 0.2), (-0.8 + k * 0.03, -0.05, 0.42), 0.02, "chips")


def war_table(p):
	"""A heavy table with a map pinned out, figures for armies, a candle and a dagger; about 2.2 by 1.3."""
	for sx in (-1.0, 1.0):
		for sy in (-1.0, 1.0):
			p.box((0.14, 0.14, 0.82), (sx * 0.95, sy * 0.5, 0.41), "timber", tag="leg")
		p.box((0.1, 1.0, 0.1), (sx * 0.95, 0.0, 0.14), "timber", tag="stretcher")
	p.box((2.0, 0.1, 0.1), (0.0, 0.0, 0.14), "timber", tag="stretcher")
	p.box((2.3, 1.35, 0.08), (0.0, 0.0, 0.86), "wood", tag="top")
	p.box((1.7, 1.0, 0.01), (0.0, 0.0, 0.905), "parchment", tag="map")
	for (x, y, w, d) in ((-0.4, 0.15, 0.5, 0.012), (0.3, -0.2, 0.7, 0.012), (0.1, 0.25, 0.012, 0.4)):
		p.box((w, d + 0.012, 0.004), (x, y, 0.912), "earth", tag="road")
	p.lump((0.32, 0.22, 0.01), (0.45, 0.25, 0.912), "water", tag="lake")
	for k, (x, y) in enumerate(((-0.6, -0.3), (-0.5, -0.15), (0.2, 0.3), (0.55, -0.1), (0.65, 0.05), (-0.1, -0.35))):
		mat = "team" if k < 3 else "red_cloth"
		p.cylinder(0.035, 0.08, (x, y, 0.91), mat, segments=6, tag="army")
		p.lump((0.05, 0.05, 0.05), (x, y, 1.0), mat, tag="army_head")
	for (x, y) in ((-0.82, -0.47), (0.82, -0.47), (-0.82, 0.47), (0.82, 0.47)):
		p.cylinder(0.05, 0.05, (x, y, 0.91), "dark_iron", segments=6, tag="weight")
	p.box((0.3, 0.035, 0.012), (-0.2, 0.55, 0.92), "steel", rotate=("Z", -25), tag="dagger")
	p.box((0.08, 0.05, 0.03), (-0.04, 0.48, 0.92), "leather", rotate=("Z", -25), tag="grip")
	p.cylinder(0.06, 0.04, (0.95, 0.5, 0.9), "dark_iron", segments=8, tag="candleholder")
	p.cylinder(0.035, 0.2, (0.95, 0.5, 0.94), "candle", segments=6, tag="candle")
	p.lump((0.06, 0.06, 0.09), (0.95, 0.5, 1.18), "ember", tag="flame")
	p.box((0.35, 0.25, 0.06), (-0.85, 0.45, 0.93), "leather", tag="book")


def brazier(p):
	"""An iron bowl of fire on a tripod, as tall as a man's chest."""
	for k in range(3):
		a = k * 2 * math.pi / 3
		p.beam((math.cos(a) * 0.35, math.sin(a) * 0.35, 0.0), (math.cos(a) * 0.12, math.sin(a) * 0.12, 0.95), 0.04, "dark_iron")
	p.cylinder(0.18, 0.05, (0.0, 0.0, 0.45), "dark_iron", segments=8, tag="ring")
	p.cylinder(0.18, 0.2, (0.0, 0.0, 0.92), "dark_iron", segments=10, top=0.34, tag="bowl")
	p.cylinder(0.35, 0.04, (0.0, 0.0, 1.12), "iron", segments=10, tag="rim")
	p.lump((0.42, 0.42, 0.18), (0.0, 0.0, 1.12), "soot", tag="coals")
	p.lump((0.34, 0.3, 0.42), (0.0, 0.0, 1.3), "ember", tag="flame")
	p.lump((0.2, 0.18, 0.3), (0.1, 0.06, 1.42), "ember", tag="flame")


def _bedroll(p, x, y, turn, mat):
	p.box((0.6, 1.6, 0.06), (x, y, 0.03), mat, rotate=("Z", turn), tag="bedroll")
	p.cylinder(0.12, 0.6, (x - 0.75 * math.sin(math.radians(-turn)), y + 0.75 * math.cos(math.radians(-turn)), 0.12),
		"cloth", "X", 8, tag="roll")


def _fire(p, x, y):
	for k in range(8):
		a = k * math.pi / 4
		p.lump((0.22, 0.18, 0.14), (x + math.cos(a) * 0.48, y + math.sin(a) * 0.48, 0.05), "stone", tag="ringstone")
	p.cylinder(0.4, 0.03, (x, y, 0.0), "soot", segments=10, tag="ash")
	for k in range(4):
		a = k * math.pi / 2 + 0.4
		p.beam((x + math.cos(a) * 0.32, y + math.sin(a) * 0.32, 0.03), (x, y, 0.4), 0.07, "bark")
	p.lump((0.3, 0.28, 0.5), (x, y, 0.28), "ember", tag="flame")
	p.lump((0.18, 0.16, 0.3), (x + 0.1, y - 0.06, 0.22), "ember", tag="flame")


def _tent(p, x, y, length, width, height, mat, door=True):
	"""An A-frame tent along y, its front open towards -y."""
	half = width / 2
	cloth = 0.03
	for s in (-1.0, 1.0):
		angle = math.degrees(math.atan2(height, half))
		slope = math.hypot(half, height)
		p.box((slope, length, cloth), (x + s * half / 2, y, height / 2), mat, rotate=("Y", s * angle), tag="canvas")
	p.slab_y([(x - half, 0.0), (x + half, 0.0), (x, height)], y + length / 2 - 0.02, y + length / 2, mat, tag="back")
	if door:
		for s in (-1.0, 1.0):
			p.slab_y([(x + s * 0.06, 0.0), (x + s * half * 0.95, 0.0), (x + s * 0.06, height * 0.9)],
				y - length / 2 - 0.02 - 0.25 * (s > 0), y - length / 2 - 0.25 * (s > 0), mat, tag="flap")
	for t in (-1.0, 1.0):
		p.beam((x, y + t * (length / 2 + 0.05), 0.0), (x, y + t * (length / 2 + 0.05), height + 0.15), 0.05, "timber")
	p.beam((x, y - length / 2 - 0.1, height + 0.05), (x, y + length / 2 + 0.1, height + 0.05), 0.04, "timber")
	for t in (-1.0, 1.0):
		for s in (-1.0, 1.0):
			p.beam((x, y + t * (length / 2 + 0.05), height + 0.1), (x + s * (half + 0.5), y + t * (length / 2 + 0.6), 0.0),
				0.012, "rope")


def friend_camp(p):
	"""Where an old friend waits, about 6 by 5 m: a tent with the outlaw's old colours inside, a fire with a pot, logs to
	sit on and packs. The tent is behind, towards +y; the fire before it."""
	_tent(p, 0.0, 1.3, 2.4, 2.2, 1.7, "cloth")
	p.box((0.5, 0.02, 0.9), (0.0, 2.45, 0.95), "team_cloth", tag="old_colours")
	p.box((0.18, 0.02, 0.18), (0.0, 2.44, 1.05), "gold", rotate=("Y", 45), tag="device")
	_bedroll(p, -0.45, 1.35, 4, "green_cloth")
	_fire(p, 0.0, -1.0)
	for s in (-1.0, 1.0):
		p.beam((s * 0.75, -1.0, 0.0), (s * 0.7, -1.0, 1.15), 0.04, "timber")
	p.beam((-0.8, -1.0, 1.1), (0.8, -1.0, 1.1), 0.035, "timber")
	p.beam((0.0, -1.0, 1.1), (0.0, -1.0, 0.82), 0.01, "dark_iron")
	p.cylinder(0.16, 0.2, (0.0, -1.0, 0.6), "dark_iron", segments=10, top=0.13, tag="pot")
	for (x, y) in ((-1.4, -1.2), (1.35, -0.6)):
		p.cylinder(0.16, 1.0, (x, y, 0.16), "bark", "Y", 7, tag="seat_log")
	p.cylinder(0.2, 0.4, (0.9, -2.0, 0.0), "wood", segments=8, tag="stump")
	p.lump((0.42, 0.32, 0.45), (1.4, 0.7, 0.22), "leather", tag="pack")
	p.lump((0.36, 0.3, 0.4), (1.7, 0.45, 0.2), "cloth", tag="pack")
	p.box((0.55, 0.4, 0.38), (-1.55, 0.6, 0.19), "wood", tag="box")
	p.cylinder(0.05, 0.9, (-1.75, 0.95, 0.0), "light_wood", segments=6, tag="staff")
	p.beam((-1.95, 0.25, 1.4), (-1.95, 0.25, 0.0), 0.05, "timber")
	p.box((0.36, 0.08, 0.22), (-1.95, 0.22, 1.2), "dark_iron", tag="lantern")
	p.lump((0.1, 0.06, 0.12), (-1.95, 0.17, 1.2), "ember", tag="flame")


def camp_wagon(p):
	"""For the friend who brings a wagon: a covered wagon standing ready, harness on a trestle, a feed sack and a bucket."""
	for s in (-1.0, 1.0):
		p.box((0.08, 2.4, 0.3), (s * 0.62, 0.0, 0.75), "wood", tag="side")
		for t in (-0.75, 0.75):
			p.cylinder(0.42, 0.08, (s * 0.72, t, 0.42), "wood", "X", 12, tag="wheel")
			p.cylinder(0.1, 0.12, (s * 0.72, t, 0.42), "dark_iron", "X", 8, tag="hub")
			p.cylinder(0.43, 0.04, (s * 0.76, t, 0.42), "dark_iron", "X", 12, tag="tyre")
	p.box((1.3, 2.4, 0.08), (0.0, 0.0, 0.62), "light_wood", tag="bed")
	p.box((1.4, 0.06, 0.06), (0.0, -0.75, 0.42), "timber", tag="axle")
	p.box((1.4, 0.06, 0.06), (0.0, 0.75, 0.42), "timber", tag="axle")
	for k in range(5):
		y = -1.0 + k * 0.5
		p.beam((-0.62, y, 0.9), (-0.45, y, 1.55), 0.035, "light_wood")
		p.beam((0.62, y, 0.9), (0.45, y, 1.55), 0.035, "light_wood")
		p.beam((-0.45, y, 1.55), (0.45, y, 1.55), 0.035, "light_wood")
	for s in (-1.0, 1.0):
		p.box((0.03, 2.2, 0.68), (s * 0.55, 0.0, 1.22), "cloth", rotate=("Y", s * 15), tag="cover")
	p.box((0.9, 2.2, 0.03), (0.0, 0.0, 1.58), "cloth", tag="cover")
	p.beam((-0.2, -1.2, 0.55), (-0.25, -2.6, 0.3), 0.06, "wood")
	p.beam((0.2, -1.2, 0.55), (0.25, -2.6, 0.3), 0.06, "wood")
	p.box((0.6, 0.06, 0.06), (0.0, -2.55, 0.32), "wood", tag="yoke_bar")
	for k in range(3):
		p.lump((0.38, 0.3, 0.3), (-0.3 + k * 0.3, 0.6 - 0.2 * k, 0.8), ("cloth", "leather", "cloth")[k], tag="load")
	p.box((0.5, 0.5, 0.4), (0.25, -0.55, 0.86), "wood", tag="crate")
	# Harness on a trestle beside it, and the ox's feed.
	for t in (-0.45, 0.45):
		p.beam((1.6, t - 0.2, 0.0), (1.6, t, 0.95), 0.05, "timber")
		p.beam((1.6, t + 0.2, 0.0), (1.6, t, 0.95), 0.05, "timber")
	p.box((0.08, 1.2, 0.08), (1.6, 0.0, 0.95), "timber", tag="trestle")
	p.cylinder(0.32, 0.12, (1.6, 0.0, 0.7), "leather", "X", 12, top=0.3, tag="collar")
	p.box((0.04, 0.9, 0.06), (1.62, 0.0, 0.6), "leather", tag="strap")
	p.lump((0.4, 0.35, 0.5), (1.55, -1.0, 0.25), "cloth", tag="feed")
	p.cylinder(0.16, 0.3, (1.9, -0.6, 0.0), "wood", segments=10, top=0.18, tag="bucket")
	p.cylinder(0.15, 0.02, (1.9, -0.6, 0.26), "water", segments=10, tag="water")


def camp_scout(p):
	"""For the friend who knows where a wagon is: a lean-to of poles and hides, a board with a map and string, a bow."""
	for t in (-0.9, 0.9):
		p.beam((t, 0.0, 0.0), (t, 0.0, 1.6), 0.06, "bark")
		p.beam((t, 1.3, 0.0), (t, 0.0, 1.6), 0.05, "bark")
	p.beam((-1.0, 0.0, 1.6), (1.0, 0.0, 1.6), 0.06, "bark")
	p.box((2.0, 2.05, 0.04), (0.0, 0.65, 0.8), "raw_hide", rotate=("X", -51), tag="hide")
	for k in range(5):
		p.lump((0.3, 0.2, 0.18), (-0.8 + k * 0.4, 1.3, 0.08), "herbs", tag="spruce")
	_bedroll(p, -0.25, 0.55, 90, "leather")
	p.beam((1.35, -0.3, 0.0), (1.35, -0.3, 1.1), 0.05, "timber")
	p.box((0.7, 0.04, 0.55), (1.35, -0.33, 0.95), "wood", rotate=("X", 12), tag="board")
	p.box((0.6, 0.01, 0.45), (1.35, -0.36, 0.96), "parchment", rotate=("X", 12), tag="map")
	p.box((0.36, 0.005, 0.01), (1.3, -0.37, 1.02), "red_cloth", rotate=("Y", 30), tag="string")
	p.box((0.25, 0.005, 0.01), (1.42, -0.37, 0.9), "red_cloth", rotate=("Y", -40), tag="string")
	p.beam((-1.3, -0.1, 0.05), (-1.15, 0.1, 1.45), 0.025, "light_wood")
	p.beam((-1.3, -0.1, 0.05), (-1.32, -0.05, 0.75), 0.008, "linen")
	p.beam((-1.32, -0.05, 0.75), (-1.15, 0.1, 1.45), 0.008, "linen")
	p.cylinder(0.08, 0.5, (-1.45, 0.15, 0.0), "leather", segments=8, tag="quiver")
	for k in range(4):
		p.beam((-1.47 + k * 0.02, 0.15, 0.45), (-1.5 + k * 0.03, 0.15 + 0.01 * k, 0.72), 0.01, "light_wood")
	p.beam((0.8, -1.4, 0.0), (0.7, -1.4, 1.2), 0.04, "timber")
	p.box((0.03, 0.03, 0.25), (0.72, -1.4, 0.95), "rope", tag="snare")
	p.lump((0.14, 0.1, 0.22), (0.72, -1.4, 0.72), "raw_hide", tag="hare")


def camp_muster(p):
	"""For the friend who gathers men: a second tent, a rack of spears and shields, a banner in the old colours and
	bedrolls around a bigger fire."""
	_tent(p, -1.6, 0.6, 2.0, 1.8, 1.5, "linen")
	_tent(p, 1.5, 1.0, 2.0, 1.8, 1.45, "cloth")
	p.beam((0.0, 2.2, 0.0), (0.0, 2.2, 3.0), 0.06, "timber")
	p.beam((0.0, 2.2, 2.85), (0.75, 2.2, 2.85), 0.04, "timber")
	p.box((0.7, 0.03, 1.1), (0.4, 2.2, 2.25), "team_cloth", tag="banner")
	p.box((0.22, 0.035, 0.22), (0.4, 2.19, 2.35), "gold", rotate=("Y", 45), tag="device")
	for k in range(4):
		x = -1.0 + k * 0.6
		p.beam((x, -1.9, 0.0), (x + 0.08, -1.9, 2.0), 0.03, "light_wood")
		p.cylinder(0.035, 0.18, (x + 0.08, -1.9, 2.0), "steel", segments=4, top=0.0, tag="spearhead")
	p.box((2.2, 0.06, 0.06), (-0.1, -1.9, 1.2), "timber", tag="rail")
	for k, mat in enumerate(("team", "wood", "team")):
		p.cylinder(0.3, 0.05, (-0.7 + k * 0.6, -1.85, 0.32), mat, "Y", 12, tag="shield")
		p.cylinder(0.07, 0.07, (-0.7 + k * 0.6, -1.9, 0.32), "iron", "Y", 8, tag="boss")
	_bedroll(p, 2.0, -1.1, 70, "red_cloth")
	_bedroll(p, -2.1, -1.3, -65, "green_cloth")
	p.cylinder(0.14, 0.9, (1.1, -0.2, 0.14), "bark", "X", 7, tag="seat_log")
	p.lump((0.5, 0.4, 0.45), (-2.4, 1.9, 0.22), "leather", tag="pack")
	p.cylinder(0.25, 0.6, (2.6, 2.1, 0.0), "wood", segments=10, tag="barrel")
	p.box((0.6, 0.4, 0.4), (2.6, 1.4, 0.2), "wood", tag="crate")


PROPS = {
	"barrels": barrels, "crates": crates, "sacks": sacks, "cart": cart, "bench": bench, "tavern_table": tavern_table,
	"torch_post": torch_post, "fire_bowl": fire_bowl, "signpost": signpost, "well": well, "stall": stall, "hay": hay,
	"log_pile": log_pile, "banner_pole": banner_pole, "paddock": paddock, "training_dummy": training_dummy,
	"weapon_rack": weapon_rack, "washing_line": washing_line,
	"armour_stand": armour_stand, "weapon_wall": weapon_wall, "sword_rack": sword_rack, "arrow_barrel": arrow_barrel,
	"anvil": anvil, "forge": forge, "grindstone": grindstone, "fireplace": fireplace, "keg_rack": keg_rack, "shelf": shelf,
	"chandelier": chandelier, "round_table": round_table, "hanging_goods": hanging_goods, "tapestry": tapestry, "bed": bed,
	"wall_shield": wall_shield, "antlers": antlers, "sconce": sconce, "wall_shelf": wall_shelf, "rug": rug, "chest": chest,
	"stool": stool, "candle_stand": candle_stand, "basket": basket, "straw": straw,
	"wall_door": wall_door, "sealed_door": sealed_door, "wall_grate": wall_grate, "cellar_hatch": cellar_hatch,
	"lantern_post": lantern_post, "rune_stone": rune_stone, "fish_rack": fish_rack, "trough": trough,
	"wheelbarrow": wheelbarrow, "chopping_block": chopping_block, "beehives": beehives, "drying_hides": drying_hides,
	"bar_goods": bar_goods, "cauldron": cauldron, "firewood": firewood, "war_table": war_table, "brazier": brazier,
	"friend_camp": friend_camp, "camp_wagon": camp_wagon, "camp_scout": camp_scout, "camp_muster": camp_muster,
}


def build_prop(name):
	old = bpy.data.collections.get(name)
	if old:
		for obj in list(old.objects):
			bpy.data.objects.remove(obj, do_unlink=True)
	else:
		old = bpy.data.collections.new(name)
		bpy.context.scene.collection.children.link(old)
	PROPS[name](Props(name, old))
	return old


def export_all(folder):
	"""Builds every prop, writes folder/<name>.glb, then lays them out in a grid to look at."""
	import contextlib
	import io

	for obj in list(bpy.data.objects):
		bpy.data.objects.remove(obj, do_unlink=True)
	for collection in list(bpy.data.collections):
		bpy.data.collections.remove(collection)
	for mesh in list(bpy.data.meshes):
		bpy.data.meshes.remove(mesh)
	window = bpy.context.window_manager.windows[0] if bpy.context.window_manager.windows else None
	os.makedirs(folder, exist_ok=True)
	made = []
	for name in PROPS:
		collection = build_prop(name)
		for obj in bpy.data.objects:
			obj.select_set(False)
		for obj in collection.objects:
			obj.select_set(True)
		with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
			with bpy.context.temp_override(window=window) if window else contextlib.nullcontext():
				bpy.ops.export_scene.gltf(filepath=f"{folder}/{name}.glb", export_format="GLB", use_selection=True,
					export_apply=True, export_yup=True, export_animations=False, export_extras=True)
		made.append(name)
	for obj in bpy.data.objects:
		obj.select_set(False)
	for i, name in enumerate(made):
		for obj in bpy.data.collections[name].objects:
			obj.location.x += (i % 6) * 2.5
			obj.location.y += (i // 6) * 2.5
	return made
