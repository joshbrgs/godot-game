# The country buildings of the other peoples, in Blender, for the Skarnhold Blender MCP: each of outbuildings.py's
# Watchtower, Mine, Shrine, Village, Boathouse, Lumber Yard, Lodge and Camp, built of what that people builds with and
# dressed with their marks. Run it with run_python, then export_all(<project>/art/models/buildings); each is written to
# <people>_<name>.glb there and baked to the .res beside it with tools/bake_blender_model.gd. data/factions/<people>.tres
# puts them in place of the plain ones (Faction.models).
#
# The Vikingr build of dark timber under turf, with beasts carved on the gables and shields along the walls; the elves of
# pale wood under leaves, with vines and crystal lamps; the dwarves of crag and slate, with runes and brass; the orcs of
# bark and hides, with bones, skulls and totems; the goblins of clay and moss, with rags on poles and junk piled about.
import math
import os
import sys

HERE = globals().get("HERE") or os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
	sys.path.insert(0, HERE)

import bpy

import outbuildings
import peoples
import props
from peoples import Kit

# What each people builds with instead of the plain materials; anything not named stays as it is.
MATERIALS = {
	"vikingr": {
		"thatch": "turf", "old_thatch": "dry_turf", "slate": "turf", "plaster": "wood", "timber": "dark_timber",
		"pale_stone": "stone", "gold": "brass",
	},
	"elves": {
		"thatch": "leaves", "old_thatch": "dark_leaves", "slate": "leaves", "plaster": "pale_wood", "timber": "birch",
		"wood": "pale_wood", "light_wood": "birch", "stone": "pale_stone", "dark_stone": "stone", "earth": "moss",
	},
	"dwarves": {
		"thatch": "slate", "old_thatch": "dark_stone", "plaster": "crag", "timber": "dark_timber", "light_wood": "wood",
		"stone": "crag", "pale_stone": "light_crag", "gold": "brass",
	},
	"orcs": {
		"thatch": "hide", "old_thatch": "dark_hide", "slate": "dark_hide", "shingles": "hide", "plaster": "daub",
		"timber": "bark", "light_wood": "wood", "stone": "crag", "pale_stone": "crag", "gold": "bone", "cloth": "pale_hide",
		"linen": "pale_hide", "team_slate": "team_hide",
	},
	"goblins": {
		"thatch": "moss", "old_thatch": "turf", "slate": "turf", "plaster": "clay", "timber": "dark_timber",
		"light_wood": "wood", "stone": "moss_stone", "pale_stone": "crag", "gold": "brass", "cloth": "hide",
		"team_slate": "team_hide",
	},
}


class PeopleKit(Kit):
	"""A Kit that builds with one people's materials."""

	def __init__(self, name, collection, people):
		super().__init__(name, collection)
		self.people = people

	def _object(self, bm, mat, tag):
		return super()._object(bm, MATERIALS[self.people].get(mat, mat), tag)


# Where each building takes a people's marks: ridges [(from, to, across, z, along)] along the tops of roofs, along x or y,
# peaks [(x, y, z)] on roofs and posts, walls [(x, y, z)] facing -y (with False after, too shallow for a lamp), and
# ground [(x, y, z)] beside it, all in outbuildings.py's frame. A watchtower has no room on the ground in its one cell.
SPOTS = {
	"watchtower_1": {"peaks": [(0.95, 0.95, 6.26), (-0.95, 0.95, 6.26)], "walls": [(0.62, -1.13, 4.62, False)],
		"ground": []},
	"watchtower_2": {"peaks": [(0.95, 0.95, 5.72), (-0.95, 0.95, 5.72)], "walls": [(-0.45, -0.89, 1.5)],
		"ground": []},
	"mine_1": {"peaks": [(-0.9, -0.48, 1.72), (0.3, -0.48, 1.72)], "walls": [(-0.3, -0.64, 1.95)],
		"ground": [(1.75, -1.75, 0.0), (-1.75, 0.0, 0.0)]},
	"mine_2": {
		"ridges": [(0.4, 2.0, -1.3, 2.22, "x")],
		"peaks": [(-0.9, -0.48, 1.72), (0.3, -0.48, 1.72), (-1.45, -0.85, 3.3)], "walls": [(-0.3, -0.64, 1.95)],
		"ground": [(-1.8, 0.35, 0.0)]},
	"shrine_1": {"peaks": [], "walls": [], "ground": [(1.6, 1.55, 0.0), (-1.6, 1.55, 0.0)]},
	"shrine_2": {"peaks": [(0.0, -1.32, 3.36)], "walls": [], "ground": [(1.6, 1.55, 0.0), (-1.6, 1.55, 0.0)]},
	"lumber_yard_1": {
		"ridges": [],
		"peaks": [(-1.95, -0.95, 1.3), (-0.15, -0.95, 1.3)], "walls": [], "ground": [(1.75, 0.75, 0.0)]},
	"lodge_1": {
		"ridges": [(-1.9, 1.2, 0.1, 3.62, "x")],
		"peaks": [(-1.95, 0.1, 3.3), (1.25, 0.1, 3.3)], "walls": [(0.35, -1.14, 1.2)],
		"ground": [(1.55, -1.6, 0.0)]},
	"camp_1": {"peaks": [(-1.2, 0.2, 1.25), (1.25, 0.25, 1.2)], "walls": [], "ground": [(1.75, 0.2, 0.0)]},
	"village_1": {
		"ridges": [(-2.55, 2.55, 1.05, 4.16, "x")],
		"peaks": [(-2.6, 1.05, 3.6), (2.6, 1.05, 3.6), (-1.75, -1.05, 5.9)], "walls": [(1.05, -0.47, 1.9)],
		"ground": [(2.4, -1.0, 0.0), (-0.9, -2.7, 0.0)]},
	"village_2": {
		"ridges": [(-2.55, 2.55, 1.05, 4.1, "x")],
		"peaks": [(-2.6, 1.05, 3.9), (2.6, 1.05, 3.9), (-1.75, -1.05, 7.5)], "walls": [(1.05, -0.47, 2.0)],
		"ground": [(2.4, -1.0, 0.0), (-0.9, -2.7, 0.0)]},
	"boathouse_1": {
		"ridges": [(-1.3, 2.45, -0.9, 4.14, "y")],
		"peaks": [(-0.9, -1.25, 3.85), (-0.9, 2.45, 3.85)], "walls": [(-0.2, -1.14, 1.35)],
		"ground": [(1.6, -4.6, 0.26), (1.55, -1.2, 0.26)]},
	"boathouse_2": {
		"ridges": [(-1.3, 2.45, -0.9, 3.98, "y")],
		"peaks": [(-0.9, -1.25, 3.85), (-0.9, 2.45, 3.85)], "walls": [(-0.2, -1.14, 1.35)],
		"ground": [(1.6, -4.6, 0.26), (1.55, -1.2, 0.26)]},
}


# The marks of each people: one for a peak, one for a wall and one for the ground ----------------------------------------

def vikingr_peak(k, x, y, z):
	"""A beast's head carved on a post, looking out."""
	k.rod((x, y, z), (x, y, z + 0.45), 0.06, "dark_timber", 6)
	k.bent([(x, y, z + 0.4), (x, y - 0.08, z + 0.7), (x, y - 0.14, z + 0.82)], 0.07, "dark_timber", 0.05, 6, "neck")
	k.box((0.12, 0.26, 0.14), (x, y - 0.22, z + 0.86), "dark_timber", ("X", -12.0), tag="head")
	k.box((0.13, 0.1, 0.05), (x, y - 0.28, z + 0.78), "dark_timber", tag="jaw")
	for s in (-1.0, 1.0):
		k.box((0.03, 0.04, 0.03), (x + s * 0.065, y - 0.25, z + 0.92), "ember", tag="eye")
		k.bent([(x + s * 0.04, y - 0.12, z + 0.92), (x + s * 0.08, y - 0.06, z + 1.07)], 0.025, "dark_timber", 0.008, 5,
			"ear")


def vikingr_wall(k, x, y, z, lit=True):
	peoples.shield(k, x, y - 0.03, z, 0.3)


def vikingr_ground(k, x, y, z):
	"""A rune stone, or a rack of oars and spears."""
	outbuildings.place(k, props.rune_stone, (x, y, z), 20.0)


def elves_peak(k, x, y, z):
	"""A clump of leaves with a crystal lamp hanging under it."""
	k.rock((0.55, 0.5, 0.35), (x, y, z + 0.1), "leaves", int(x * 100 + y * 10), 0, 0.12, 2, "leafclump")
	k.rock((0.35, 0.32, 0.25), (x + 0.12, y - 0.1, z + 0.28), "light_leaves", int(x * 77), 0, 0.12, 2, "leafclump")
	k.rod((x, y - 0.1, z - 0.05), (x, y - 0.1, z - 0.3), 0.008, "brass", 4)
	k.cylinder(0.06, 0.18, (x, y - 0.1, z - 0.48), "pale_crystal", segments=5, top=0.0, tag="lamp")
	k.box((0.05, 0.05, 0.08), (x, y - 0.1, z - 0.42), "ember", tag="glow")


def elves_wall(k, x, y, z, lit=True):
	"""A vine climbing the wall, with leaves along it, and a lamp."""
	pts = [(x - 0.3, y, z - 1.0), (x - 0.15, y - 0.02, z - 0.4), (x - 0.25, y - 0.02, z + 0.1), (x + 0.1, y - 0.02, z + 0.45)]
	k.bent(pts, 0.03, "elder_bark", 0.015, 5, "vine")
	for i, (px, py, pz) in enumerate(pts[1:]):
		k.rock((0.2, 0.08, 0.14), (px + 0.08, py - 0.03, pz), "leaves" if i % 2 else "light_leaves", i + 3, 30, 0.1, 1,
			"leaf")
	if lit:
		peoples.lamp(k, x + 0.3, y, z - 0.2)


def elves_ground(k, x, y, z):
	"""A young tree of pale bark, with ferns at its foot."""
	k.rod((x, y, z), (x + 0.05, y, z + 1.6), 0.07, "birch", 6, 0.04)
	for i, (dx, dz, s) in enumerate(((0.0, 1.75, 0.7), (0.2, 1.45, 0.5), (-0.2, 1.5, 0.45))):
		k.rock((s, s, s * 0.8), (x + dx, y, z + dz), ("leaves", "light_leaves", "dark_leaves")[i], i + 11, 0, 0.15, 2, "crown")
	for i in range(3):
		k.rock((0.3, 0.3, 0.12), (x + 0.2 * math.cos(i * 2.1), y + 0.2 * math.sin(i * 2.1), z + 0.06), "dark_leaves", i + 21,
			0, 0.2, 1, "fern")


def dwarves_peak(k, x, y, z):
	"""A squared stone finial with a band of brass."""
	k.box((0.24, 0.24, 0.3), (x, y, z + 0.15), "light_crag", tag="finial")
	k.box((0.28, 0.28, 0.05), (x, y, z + 0.22), "brass", tag="band")
	k.cylinder(0.12, 0.25, (x, y, z + 0.3), "crag", segments=4, top=0.0, tag="cap")


def dwarves_wall(k, x, y, z, lit=True):
	"""A carved plaque of runes in a brass frame, and a lamp beside it."""
	k.box((0.55, 0.08, 0.4), (x, y - 0.02, z), "brass", tag="frame")
	k.box((0.47, 0.1, 0.32), (x, y - 0.03, z), "light_crag", tag="plaque")
	for i in range(4):
		k.box((0.03, 0.11, 0.18), (x - 0.15 + i * 0.1, y - 0.04, z), "rune_red", ("Y", 20.0 if i % 2 else -20.0), tag="rune")
	if lit:
		peoples.lamp(k, x + 0.5, y, z - 0.1)


def dwarves_ground(k, x, y, z):
	"""A squat stone post with a brass lamp on it, as along the halls under the mountains."""
	k.box((0.4, 0.4, 0.15), (x, y, z + 0.075), "dark_stone", tag="foot")
	k.box((0.28, 0.28, 0.9), (x, y, z + 0.6), "crag", tag="post")
	k.box((0.34, 0.34, 0.08), (x, y, z + 1.08), "light_crag", tag="top")
	k.box((0.18, 0.18, 0.22), (x, y, z + 1.23), "ember", tag="lamp")
	k.box((0.24, 0.24, 0.05), (x, y, z + 1.36), "brass", tag="lampcap")


def orcs_peak(k, x, y, z):
	"""A skull on a stake, with tusks and a rag."""
	k.rod((x, y, z - 0.1), (x, y, z + 0.6), 0.04, "bark", 5, 0.02)
	k.box((0.22, 0.24, 0.2), (x, y, z + 0.55), "bone", tag="skull")
	for s in (-1.0, 1.0):
		k.box((0.05, 0.06, 0.05), (x + s * 0.05, y - 0.12, z + 0.57), "soot", tag="eye")
		k.bent([(x + s * 0.06, y - 0.1, z + 0.46), (x + s * 0.1, y - 0.2, z + 0.52), (x + s * 0.1, y - 0.24, z + 0.62)],
			0.025, "bone", 0.008, 5, "tusk")


def orcs_wall(k, x, y, z, lit=True):
	"""A hide stretched on a frame of sticks, and bones hung under it."""
	k.box((0.7, 0.04, 0.6), (x, y - 0.03, z), "team_hide", ("Y", 4.0), tag="hide")
	for s in (-1.0, 1.0):
		k.rod((x + s * 0.38, y - 0.05, z - 0.36), (x + s * 0.34, y - 0.05, z + 0.36), 0.025, "bark", 5)
	k.rod((x - 0.4, y - 0.05, z + 0.32), (x + 0.4, y - 0.05, z + 0.3), 0.025, "bark", 5)
	for i in range(3):
		k.rod((x - 0.2 + i * 0.2, y - 0.06, z - 0.32), (x - 0.2 + i * 0.2, y - 0.06, z - 0.55), 0.004, "rope", 3)
		k.box((0.05, 0.05, 0.14), (x - 0.2 + i * 0.2, y - 0.06, z - 0.62), "bone", tag="bone")


def orcs_ground(k, x, y, z):
	peoples.totem(k, x, y, 1.9)


def goblins_peak(k, x, y, z):
	"""A crooked stick with a rag and a tin cup tied to it."""
	k.rod((x, y, z - 0.05), (x + 0.08, y, z + 0.7), 0.025, "dark_timber", 5)
	k.box((0.03, 0.3, 0.26), (x + 0.08, y - 0.16, z + 0.55), "team_cloth", ("X", 10.0), tag="rag")
	k.cylinder(0.04, 0.07, (x + 0.06, y + 0.05, z + 0.3), "iron", segments=6, tag="cup")


def goblins_wall(k, x, y, z, lit=True):
	"""Boards nailed over a hole, every which way, and a round window glowing beside them."""
	for i, (dx, turn) in enumerate(((-0.12, 12.0), (0.05, -8.0), (0.18, 20.0))):
		k.box((0.14, 0.05, 0.5), (x + dx, y - 0.03 - i * 0.005, z), ("wood", "light_wood", "dark_timber")[i], ("Y", turn),
			tag="board")
	peoples.round_window(k, x + 0.45, y - 0.02, z + 0.05, -1)


def goblins_ground(k, x, y, z):
	"""A heap of junk: a broken barrel, a crate, a pot and mushrooms."""
	k.cylinder(0.2, 0.35, (x, y, z), "wood", segments=8, top=0.17, tag="barrel")
	k.box((0.38, 0.32, 0.3), (x + 0.32, y + 0.15, z + 0.15), "light_wood", ("Z", 25.0), tag="crate")
	k.cylinder(0.1, 0.12, (x + 0.3, y + 0.15, z + 0.3), "clay", segments=7, top=0.07, tag="pot")
	for i in range(4):
		mx, my = x - 0.25 + 0.12 * i, y - 0.25 + 0.05 * (i % 2)
		k.cylinder(0.02, 0.08 + 0.02 * (i % 2), (mx, my, z), "bone", segments=5, tag="stalk")
		k.dome(0.07, 0.05, (mx, my, z + 0.08 + 0.02 * (i % 2)), "rune_red" if i % 2 else "pale_hide", 8, 2, tag="cap")


# What runs along a ridge, at points a little apart.

def vikingr_ridge(k, x, y, z, i):
	k.rock((0.28, 0.24, 0.16), (x, y, z), "turf" if i % 2 else "moss", i + 31, 0, 0.25, 1, "tuft")
	if i % 3 == 0:
		k.cylinder(0.02, 0.12, (x + 0.08, y, z + 0.05), "light_leaves", segments=4, top=0.0, tag="grass")


def elves_ridge(k, x, y, z, i):
	k.rock((0.3, 0.26, 0.2), (x, y, z), ("leaves", "light_leaves", "dark_leaves")[i % 3], i + 41, 0, 0.12, 2, "garland")
	if i % 2 == 0:
		k.lump((0.06, 0.06, 0.04), (x + 0.06, y - 0.08, z + 0.1), "linen", tag="flower")


def dwarves_ridge(k, x, y, z, i):
	k.box((0.3, 0.3, 0.22 if i % 2 else 0.14), (x, y, z + 0.05), "light_crag" if i % 2 else "crag", tag="crest")


def orcs_ridge(k, x, y, z, i):
	if i % 2 == 0:
		k.bent([(x, y, z), (x, y - 0.04, z + 0.25), (x + 0.03, y - 0.1, z + 0.42)], 0.05, "bone", 0.01, 5, "spike")
	else:
		k.patch((x, y, z + 0.02), (0, 0, 1), (0.35, 0.3, 0.05), "dark_hide", i * 17.0, "patch")


def goblins_ridge(k, x, y, z, i):
	k.rock((0.3, 0.26, 0.14), (x, y, z), "moss", i + 51, 0, 0.3, 1, "moss")
	if i % 4 == 1:
		k.box((0.03, 0.18, 0.22), (x, y - 0.1, z + 0.05), "team_cloth", ("X", 25.0), tag="rag")


RIDGES = {"vikingr": vikingr_ridge, "elves": elves_ridge, "dwarves": dwarves_ridge, "orcs": orcs_ridge,
	"goblins": goblins_ridge}


MARKS = {
	"vikingr": (vikingr_peak, vikingr_wall, vikingr_ground),
	"elves": (elves_peak, elves_wall, elves_ground),
	"dwarves": (dwarves_peak, dwarves_wall, dwarves_ground),
	"orcs": (orcs_peak, orcs_wall, orcs_ground),
	"goblins": (goblins_peak, goblins_wall, goblins_ground),
}


def build(people, name):
	full = f"{people}_{name}"
	old = bpy.data.collections.get(full)
	if old:
		for obj in list(old.objects):
			bpy.data.objects.remove(obj, do_unlink=True)
	else:
		old = bpy.data.collections.new(full)
		bpy.context.scene.collection.children.link(old)
	k = PeopleKit(full, old, people)
	make, tier = outbuildings.BUILDINGS[name]
	make(k, tier)
	peak, wall, ground = MARKS[people]
	for a, b, across, z, along in SPOTS[name].get("ridges", []):
		n = max(2, round((b - a) / 0.45))
		for i in range(n + 1):
			t = a + (b - a) * i / n
			RIDGES[people](k, *((t, across) if along == "x" else (across, t)), z, i)
	for at in SPOTS[name]["peaks"]:
		peak(k, *at)
	for at in SPOTS[name]["walls"]:
		wall(k, *at)
	for at in SPOTS[name]["ground"]:
		ground(k, *at)
	return old


def export_all(folder, only=None):
	"""Builds each people's country buildings, writes folder/<people>_<name>.glb, then lays them out, a people to a row."""
	import contextlib
	import io

	for obj in list(bpy.data.objects):
		bpy.data.objects.remove(obj, do_unlink=True)
	for collection in list(bpy.data.collections):
		bpy.data.collections.remove(collection)
	for mesh in list(bpy.data.meshes):
		bpy.data.meshes.remove(mesh)
	window_ = bpy.context.window_manager.windows[0] if bpy.context.window_manager.windows else None
	made = []
	for row, people in enumerate(only or peoples.PEOPLES):
		for i, name in enumerate(outbuildings.BUILDINGS):
			collection = build(people, name)
			for obj in bpy.data.objects:
				obj.select_set(False)
			for obj in collection.objects:
				obj.select_set(True)
			with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
				with bpy.context.temp_override(window=window_) if window_ else contextlib.nullcontext():
					bpy.ops.export_scene.gltf(filepath=f"{folder}/{collection.name}.glb", export_format="GLB",
						use_selection=True, export_apply=True, export_yup=True, export_animations=False, export_extras=True)
			for obj in collection.objects:
				obj.location.x += i * 6.5
				obj.location.y += row * 10.0
			made.append(collection.name)
	for obj in bpy.data.objects:
		obj.select_set(False)
	return made
