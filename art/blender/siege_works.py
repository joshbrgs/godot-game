# Builds the Siege Works (tiers 1-3) in Blender, for the Skarnhold Blender MCP: run it with run_python, then
# export_all(folder). siege_works.blend is saved from it; each tier is exported to art/models/buildings/siege_works_<tier>.glb
# and baked to a .res beside it with tools/bake_blender_model.gd.
#
# A wright's yard on a 3 x 3 footprint: a long open shed at the back where engines are framed, timber and tools in the
# yard before it, and a crane to lift what is heavy. Each tier builds bigger: the second has a forge for the ironwork, a
# treadwheel crane and a catapult taking shape; the third a trebuchet standing half built over it all.
#
# Blender axes: x across, -y the front (the game's +z), z up. Metres, at the size of people about 1.1 m tall.
import math
import os
import sys

HERE = globals().get("HERE") or os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
	sys.path.insert(0, HERE)

import bpy
from mathutils import Vector

import house
import props
from props import Props
from town_buildings import gable_roof_x, place

house.PALETTE.update({
	"canvas": ("d6ccb0", "CANVAS", False),
	"hide": ("7a5238", "LEATHER", False),
	"bronze": ("a9793f", "PLAIN", False),
	"team_shingles": ("c4c4c4", "SHINGLES", True),
})

HALF = 2.8  # Half of the 6 m footprint, less a little room at the edge.


def wheel(p, centre, r, width, spokes=8):
	"""A spoked wheel turning about x, as on the engines."""
	c = Vector(centre)
	seg = 12
	rim = [c + Vector((0, math.cos(a) * r, math.sin(a) * r)) for a in (2 * math.pi * k / seg for k in range(seg))]
	for k in range(seg):
		p.beam(rim[k], rim[(k + 1) % seg], r * 0.16, "wood", width)
	for k in range(spokes):
		a = 2 * math.pi * k / spokes
		p.beam(c, c + Vector((0, math.cos(a) * r * 0.92, math.sin(a) * r * 0.92)), r * 0.08, "light_wood")
	p.cylinder(r * 0.22, width * 1.6, c, "timber", "X", 8, tag="hub")


def trestle(p, x, y, height=0.55, length=0.7):
	for s in (-1.0, 1.0):
		p.beam((x + s * 0.25, y - length / 2, 0.0), (x + s * 0.05, y - length / 2, height), 0.06, "timber")
		p.beam((x + s * 0.25, y + length / 2, 0.0), (x + s * 0.05, y + length / 2, height), 0.06, "timber")
	p.box((0.16, length + 0.1, 0.08), (x, y, height), "timber", tag="trestle")


def saw_horse(p, x, y, turn=0.0):
	"""A log on a sawhorse, half sawn, with the saw stuck in it."""
	before = set(p.collection.objects)
	trestle(p, 0.0, -0.35, 0.5, 0.5)
	trestle(p, 0.0, 0.35, 0.5, 0.5)
	p.cylinder(0.17, 1.8, (0.0, 0.0, 0.7), "wood", "Y", 10, tag="log")
	p.cylinder(0.14, 1.82, (0.0, 0.0, 0.7), "light_wood", "Y", 10, tag="logend")
	p.box((0.02, 0.5, 0.18), (0.0, 0.62, 0.92), "steel", ("X", 20.0), tag="saw")
	p.box((0.05, 0.08, 0.2), (0.0, 0.88, 1.02), "timber", ("X", 20.0), tag="sawhandle")
	for k in range(8):
		p.box((0.05, 0.04, 0.02), (-0.3 + 0.08 * k, 0.7 + 0.03 * (k % 3), 0.01), "light_wood", ("Z", 37.0 * k), tag="sawdust")
	frame = house.Matrix.Translation((x, y, 0.0)) @ house.Matrix.Rotation(math.radians(turn), 4, "Z")
	for obj in p.collection.objects:
		if obj not in before:
			obj.data.transform(frame)


def planks(p, x, y, length, rows=4, turn_x=True):
	"""Sawn planks stacked on bearers."""
	for b in (-0.4, 0.0, 0.4):
		p.box((0.1, 1.0, 0.08) if turn_x else (1.0, 0.1, 0.08), (x + (b * length / 1.2 if turn_x else 0.0), y + (0.0 if turn_x else b * length / 1.2), 0.04), "timber", tag="bearer")
	for r in range(rows):
		for i in range(4):
			dy = -0.36 + 0.24 * i
			size = (length, 0.22, 0.06) if turn_x else (0.22, length, 0.06)
			at = (x + (0 if turn_x else dy), y + (dy if turn_x else 0), 0.11 + 0.065 * r)
			p.box(size, at, "light_wood" if (r + i) % 2 else "wood", tag="plank")


def shear_legs(p, x, y, height):
	"""Two poles leaning together over the yard with a block and tackle, lifting a beam."""
	top = Vector((x, y, height))
	for s in (-1.0, 1.0):
		p.beam((x + s * 0.9, y + 0.35, 0.0), top, 0.1, "timber")
	p.beam((x, y + 1.1, 0.0), top, 0.08, "timber")
	p.cylinder(0.1, 0.2, (x, y - 0.05, height - 0.2), "dark_iron", "Y", 8, tag="block")
	p.beam((x, y - 0.05, height - 0.25), (x, y - 0.05, 1.25), 0.025, "rope")
	p.beam((x, y + 0.03, height - 0.25), (x + 0.6, y + 0.9, 0.05), 0.025, "rope")
	p.box((0.16, 0.16, 0.12), (x + 0.6, y + 0.9, 0.06), "timber", tag="cleat")
	p.box((2.0, 0.24, 0.24), (x, y - 0.05, 1.1), "wood", ("Z", 8.0), tag="lifted")
	for s in (-1.0, 1.0):
		p.beam((x, y - 0.05, 1.25), (x + s * 0.5, y - 0.02, 1.2), 0.02, "rope")


def treadwheel(p, x, y, r=1.25):
	"""A crane worked from inside a great wheel: the wheel turns the drum, the jib swings out over the yard."""
	for s in (-1.0, 1.0):
		p.box((0.14, 0.14, r + 0.3), (x + s * 0.55, y, (r + 0.3) / 2), "timber", tag="frame")
		p.beam((x + s * 0.55, y - 0.7, 0.0), (x + s * 0.55, y, r + 0.2), 0.1, "timber")
		p.beam((x + s * 0.55, y + 0.7, 0.0), (x + s * 0.55, y, r + 0.2), 0.1, "timber")
		seg = 14
		rim = [Vector((x + s * 0.45, y + math.cos(a) * r, r + 0.25 + math.sin(a) * r)) for a in (2 * math.pi * k / seg for k in range(seg))]
		for k in range(seg):
			p.beam(rim[k], rim[(k + 1) % seg], 0.1, "wood", 0.12)
		for k in range(6):
			a = math.pi * k / 3
			p.beam((x + s * 0.45, y, r + 0.25), (x + s * 0.45, y + math.cos(a) * r, r + 0.25 + math.sin(a) * r), 0.06, "light_wood")
	for k in range(14):
		a = 2 * math.pi * k / 14
		p.box((0.9, 0.12, 0.04), (x, y + math.cos(a) * (r - 0.05), r + 0.25 + math.sin(a) * (r - 0.05)), "light_wood", ("X", math.degrees(a) + 90), tag="tread")
	p.cylinder(0.12, 1.4, (x, y, r + 0.25), "timber", "X", 8, tag="axle")
	# The mast and jib, and the hook hanging from it with a stone.
	mast_x = x + 1.0
	p.box((0.2, 0.2, 4.4), (mast_x, y, 2.2), "timber", tag="mast")
	end_x = mast_x - 2.0
	p.beam((mast_x, y, 3.9), (end_x - 0.1, y, 3.6), 0.16, "timber")
	p.beam((mast_x, y, 4.35), (end_x, y, 3.65), 0.06, "timber")
	p.beam((x + 0.2, y, r + 0.25), (mast_x, y, 4.1), 0.03, "rope")
	p.beam((end_x, y, 3.55), (end_x, y, 1.4), 0.03, "rope")
	p.box((0.08, 0.08, 0.2), (end_x, y, 1.32), "dark_iron", tag="hook")
	p.lump((0.6, 0.5, 0.45), (end_x, y, 1.0), "pale_stone", tag="stone")
	for s in (-1.0, 1.0):
		p.beam((end_x, y, 1.4), (end_x, y + s * 0.25, 1.18), 0.02, "rope")


def ram_frame(p, x, y):
	"""A ram being framed: its log on trestles, the gallows half up, a pair of wheels waiting."""
	trestle(p, x, y - 0.7, 0.5, 0.6)
	trestle(p, x, y + 0.7, 0.5, 0.6)
	p.cylinder(0.2, 2.4, (x, y, 0.72), "light_wood", "Y", 10, tag="ramlog")
	p.cylinder(0.27, 0.45, (x, y - 1.35, 0.72), "dark_iron", "Y", 8, top=0.08, tag="ramhead")
	for s in (-1.0, 1.0):
		p.box((0.12, 0.12, 1.4), (x + s * 0.55, y + 0.6, 0.7), "timber", tag="gallows")
	p.box((1.25, 0.12, 0.12), (x, y + 0.6, 1.42), "timber", tag="gallowsbeam")
	p.beam((x, y + 0.6, 1.36), (x, y + 0.6, 0.92), 0.025, "rope")


def catapult_frame(p, x, y):
	"""The bed and uprights of a catapult, its arm lying beside it, its wheels leaning on it."""
	for s in (-1.0, 1.0):
		p.box((0.16, 2.1, 0.2), (x + s * 0.5, y, 0.5), "wood", tag="bed")
		p.box((0.14, 0.14, 1.2), (x + s * 0.5, y - 0.3, 1.1), "timber", tag="upright")
	p.box((1.16, 0.14, 0.14), (x, y - 0.3, 1.7), "timber", tag="crossbar")
	for t in (-0.8, 0.8):
		p.box((1.16, 0.16, 0.14), (x, y + t, 0.5), "timber", tag="sill")
	trestle(p, x, y - 0.7, 0.38, 0.5)
	trestle(p, x, y + 0.7, 0.38, 0.5)
	p.box((0.14, 1.9, 0.14), (x + 1.0, y + 0.1, 0.08), "light_wood", tag="arm")
	p.cylinder(0.24, 0.18, (x + 1.0, y + 1.1, 0.0), "timber", segments=8, tag="cup")
	for k, w in enumerate((-1.0, 1.0)):
		wheel(p, (x - 0.95, y + w * 0.55, 0.38), 0.36, 0.1, 6)


def trebuchet_frame(p, x, y):
	"""The great trebuchet of the third tier, half built: its towers up, its arm hoisted, the box for its weight empty."""
	axle = 4.3
	for s in (-1.0, 1.0):
		p.box((0.22, 3.2, 0.24), (x + s * 0.6, y, 0.12), "timber", tag="sole")
		for t in (-1.0, 1.0):
			p.beam((x + s * 0.6, y + t * 1.35, 0.2), (x + s * 0.6, y, axle), 0.2, "timber")
		p.box((0.2, 0.2, axle), (x + s * 0.6, y, axle / 2), "wood", tag="tower")
		for z in (1.3, 2.6):
			p.box((0.12, 0.12, 0.12), (x + s * 0.6, y, z), "dark_iron", tag="bolt")
	for z in (1.5, 3.0):
		p.box((1.36, 0.16, 0.16), (x, y, z), "timber", tag="brace")
	p.cylinder(0.14, 1.5, (x, y, axle), "dark_iron", "X", 8, tag="axle")
	# The arm, lashed at an angle while it is fitted.
	tilt = math.radians(30)
	d = Vector((0, -math.cos(tilt), math.sin(tilt)))
	pivot = Vector((x, y, axle))
	p.beam(pivot - d * 1.0, pivot + d * 2.0, 0.22, "light_wood")
	for k in range(3):
		at = pivot + d * (0.4 + 0.6 * k)
		p.cylinder(0.15, 0.1, at, "rope", "Y", 8, tag="whipping")
	p.box((1.0, 0.9, 0.8), (x, y + 0.9, 0.62), "wood", tag="weightbox")
	for s in (-1.0, 1.0):
		p.box((0.06, 0.94, 0.84), (x + s * 0.52, y + 0.9, 0.62), "dark_iron", tag="weightstrap")
	p.box((0.9, 0.06, 0.4), (x, y + 0.43, 0.62), "team", tag="weightbanner")
	# Ropes from the arm's tip to the ground, staking it while it is built.
	tip = pivot + d * 2.0
	for s in (-1.0, 1.0):
		p.beam(tip, (x + s * 1.4, y - 1.3, 0.05), 0.025, "rope")
		p.box((0.08, 0.08, 0.3), (x + s * 1.4, y - 1.3, 0.1), "timber", tag="stake")


def shed(p, tier):
	"""The long open shed at the back, its roof of shingles, planked at the back and sides, open towards the yard."""
	front, back = -0.1, HALF
	half_y = (back - front) / 2
	mid = (back + front) / 2
	eave = {1: 2.3, 2: 2.5, 3: 2.7}[tier]
	slope = 0.75
	posts = (-HALF + 0.1, -0.9, 0.9, HALF - 0.1)
	for x in posts:
		for y in (front + 0.1, back - 0.1):
			p.box((0.18, 0.18, eave), (x, y, eave / 2), "timber", tag="post")
		p.beam((x, front + 0.1, eave - 0.6), (x + (0.5 if x < 0 else -0.5), front + 0.1, eave - 0.05), 0.1, "timber")
	for y in (front + 0.1, back - 0.1):
		p.box((2 * HALF, 0.2, 0.22), (0.0, y, eave - 0.05), "timber", tag="plate")
	for x in posts:
		p.box((0.14, back - front, 0.16), (x, mid, eave + 0.1), "timber", tag="tiebeam")
	# Planks on the back and the ends, with a stone footing.
	p.box((2 * HALF + 0.1, back - front + 0.1, 0.25), (0.0, mid, 0.12), "stone", tag="footing")
	boards = 14
	for i in range(boards):
		x = -HALF + (i + 0.5) * 2 * HALF / boards
		p.box((2 * HALF / boards - 0.02, 0.06, eave - 0.25), (x, back - 0.02, 0.25 + (eave - 0.25) / 2), "wood" if i % 2 else "light_wood", tag="board")
	for s in (-1.0, 1.0):
		for i in range(6):
			y = front + (i + 0.5) * (back - front) / 6
			p.box((0.06, (back - front) / 6 - 0.02, eave - 0.25), (s * (HALF + 0.02), y, 0.25 + (eave - 0.25) / 2), "wood" if i % 2 else "light_wood", tag="board")
	# The roof, with the owner's colour on the gable boards.
	before = set(p.collection.objects)
	# From the second tier the roof is in the owner's colour, as on a barracks.
	ridge, up = gable_roof_x(p, -HALF - 0.25, HALF + 0.25, half_y, eave, slope, 0.35, 0.12, "shingles" if tier == 1 else "team_shingles")
	for obj in p.collection.objects:
		if obj not in before:
			obj.data.transform(house.Matrix.Translation((0.0, mid, 0.0)))
	for s in (-1.0, 1.0):
		x = s * (HALF + 0.27)
		for t in (-1.0, 1.0):
			p.beam((x, mid + t * (half_y + 0.35), eave + 0.12 - 0.35 * slope), (x, mid, ridge + up), 0.1, "dark_team", 0.05)
		p.box((0.05, 0.8, 0.5), (x, mid, eave + 0.4), "team", tag="gablesign")
	p.box((2 * HALF + 0.6, 0.16, 0.16), (0.0, mid, ridge + up + 0.04), "timber", tag="ridge")
	# Tools on the back wall, a long bench and the work in hand.
	p.box((2.2, 0.6, 0.08), (-1.2, back - 0.45, 0.85), "light_wood", tag="bench")
	for x in (-2.2, -0.2):
		for y in (back - 0.7, back - 0.2):
			p.box((0.08, 0.08, 0.85), (x, y, 0.42), "timber", tag="benchleg")
	p.box((0.3, 0.1, 0.12), (-1.6, back - 0.4, 0.95), "iron", tag="plane")
	p.box((0.05, 0.05, 0.5), (-0.9, back - 0.45, 0.92), "timber", ("Y", 80.0), tag="mallet")
	p.box((0.16, 0.12, 0.12), (-0.65, back - 0.45, 0.93), "wood", tag="malleth")
	for k, (x, tool) in enumerate(((-2.2, "axe"), (-1.7, "saw"), (-1.2, "adze"), (-0.7, "auger"))):
		p.box((0.04, 0.04, 0.75), (x, back - 0.1, 1.6), "timber", tag="haft")
		if tool == "saw":
			p.box((0.36, 0.02, 0.6), (x, back - 0.09, 1.65), "steel", tag="sawblade")
		else:
			p.box((0.18, 0.04, 0.12), (x + 0.05, back - 0.1, 1.95), "iron", tag="toolhead")
	place(p, props.barrels, (2.2, back - 0.5, 0.25), 0.0)
	return eave


def yard(p, tier):
	"""Timber in the yard, a crane, and the engines taking shape: a ram under the shed, then a catapult, then a trebuchet."""
	place(p, props.log_pile, (-2.0, -1.4, 0.0), 0.0)
	ram_frame(p, 1.3, 1.3)
	if tier == 1:
		planks(p, 0.2, -2.0, 1.9, 4)
		saw_horse(p, -0.6, -0.9, 75.0)
		shear_legs(p, 1.9, -1.2, 3.2)
		place(p, props.crates, (2.2, -2.3, 0.0), 10.0)
		return
	place(p, props.forge, (-1.6, 1.6, 0.25), 0.0)
	props._barrel(p, -0.6, 2.3, 0.25, radius=0.22, height=0.5)
	place(p, props.anvil, (-0.5, 1.2, 0.25), 90.0)
	if tier == 2:
		planks(p, 0.2, -2.2, 1.9, 5)
		catapult_frame(p, -0.2, -0.4)
		treadwheel(p, 1.6, -1.6, 1.0)
		return
	trebuchet_frame(p, 0.0, -1.2)
	place(p, props.banner_pole, (2.4, -2.4, 0.0), 0.0)
	place(p, props.banner_pole, (-2.4, -2.4, 0.0), 0.0)
	place(p, props.crates, (1.7, -2.1, 0.0), 10.0)
	wheel(p, (2.2, -0.6, 0.42), 0.42, 0.1)
	wheel(p, (2.3, -1.1, 0.42), 0.42, 0.1)


def siege_works(p, tier):
	shed(p, tier)
	yard(p, tier)
	# Shavings and chips over the yard.
	for k in range(18):
		a = 2.4 * k
		r = 0.4 + (k * 0.37) % 2.0
		p.box((0.08, 0.05, 0.015), (math.cos(a) * r * 0.9, -1.0 + math.sin(a) * r * 0.6, 0.008), "light_wood", ("Z", 47.0 * k), tag="chip")
	# A low fence of stakes along the sides of the yard, and the owner's colour on a board by the way in.
	for s in (-1.0, 1.0):
		for i in range(6):
			y = -HALF + 0.1 + i * 0.5
			p.box((0.08, 0.08, 0.7), (s * HALF, y, 0.35), "timber", tag="stake")
		p.box((0.05, 2.8, 0.08), (s * HALF, -HALF + 1.35, 0.55), "wood", tag="rail")
		p.box((0.05, 2.8, 0.08), (s * HALF, -HALF + 1.35, 0.25), "wood", tag="rail")
	p.box((0.12, 0.12, 1.7), (-0.9, -HALF + 0.05, 0.85), "timber", tag="signpost")
	p.box((0.9, 0.06, 0.5), (-0.9, -HALF, 1.45), "team", tag="sign")
	p.box((0.5, 0.07, 0.1), (-0.9, -HALF - 0.01, 1.45), "dark_team", tag="signmark")
	p.box((0.08, 0.07, 0.4), (-0.9, -HALF - 0.01, 1.45), "dark_team", tag="signmark")


BUILDINGS = {f"siege_works_{tier}": (siege_works, tier) for tier in (1, 2, 3)}


def build(name):
	collection = bpy.data.collections.new(name)
	bpy.context.scene.collection.children.link(collection)
	make, tier = BUILDINGS[name]
	make(Props(name, collection), tier)
	return collection


def export_all(folder):
	"""Builds every tier, writes folder/<name>.glb, then lays them out in a row to look at."""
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
	for name in BUILDINGS:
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
	for k, name in enumerate(BUILDINGS):
		for obj in bpy.data.collections[name].objects:
			obj.location.x += 7.5 * k
	return list(BUILDINGS)
