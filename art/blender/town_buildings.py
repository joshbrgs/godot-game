# Builds the Tavern (tiers 1-2), the Market (tiers 1-2) and the Smithy (tiers 1-3) in Blender, for the Skarnhold Blender MCP:
# run it with run_python, then export_all(folder). town_buildings.blend is saved from it; each one is exported to
# art/models/buildings/<name>_<tier>.glb and baked to a .res beside it with tools/bake_blender_model.gd.
#
# They go with the House (house.py): timber frames over stone, plaster, thatch for the first tier and shingles after, and
# the owner's colours on signs, awnings and banners. Props from props.py stand in and around them.
#
# Blender axes: x across, -y the front (the game's +z), z up. Metres, at the size of people about 1.1 m tall.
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
from house import chimney, door, material, window
from props import Props


def place(p, build, at, turn=0.0):
	"""Builds a prop from props.py into p, turned by turn degrees about z and moved to at."""
	before = set(p.collection.objects)
	build(p)
	frame = Matrix.Translation(at) @ Matrix.Rotation(math.radians(turn), 4, "Z")
	for obj in p.collection.objects:
		if obj not in before:
			obj.data.transform(frame)


def gable_roof_x(p, x0, x1, half_y, eave, slope, over_eave, thick, mat):
	"""Two slabs meeting at a ridge along x. Returns the ridge and how thick the roof is upright."""
	run = half_y + over_eave
	ridge = eave + half_y * slope
	low = ridge - run * slope
	up = thick * (1.0 + slope * slope) ** 0.5
	for side in (-1.0, 1.0):
		pts = [(0.0, ridge), (side * run, low), (side * run, low + up), (0.0, ridge + up)]
		if side > 0:
			pts.reverse()
		p.prism(pts, x0, x1, mat, "roof")
	return ridge, up


def gable_roof_y(p, y0, y1, half_x, eave, slope, over_eave, thick, mat, x=0.0):
	"""The same, with its ridge along y, for a cross gable."""
	run = half_x + over_eave
	ridge = eave + half_x * slope
	low = ridge - run * slope
	up = thick * (1.0 + slope * slope) ** 0.5
	for side in (-1.0, 1.0):
		pts = [(x, ridge), (x + side * run, low), (x + side * run, low + up), (x, ridge + up)]
		p.slab_y(pts, y0, y1, mat, "roof")
	return ridge, up


def gable(p, x, half_y, eave, ridge, mat="plaster", s=1.0, frame=True):
	"""The triangle at the end of a roof along x, at x, with a king post and braces."""
	p.prism([(-half_y, eave), (half_y, eave), (0.0, ridge)], min(x, x - s * 0.18), max(x, x - s * 0.18), mat, "gable")
	if not frame:
		return
	fx = x + s * 0.03
	p.box((0.12, 0.16, ridge - eave - 0.1), (fx, 0, (ridge + eave) / 2 - 0.05), "timber", tag="kingpost")
	for t in (-1.0, 1.0):
		p.beam((fx, t * half_y * 0.95, eave + 0.05), (fx, t * 0.1, eave + (ridge - eave) * 0.5), 0.1, "timber", 0.12)


def barge(p, x, half_y, over, eave, slope, ridge, s=1.0, crossed=False):
	"""Barge boards along the edge of a roof at x, crossed above the ridge as on the longhouse."""
	for t in (-1.0, 1.0):
		top = (x + s * 0.06, 0.0, ridge + 0.1)
		p.beam((x + s * 0.06, t * (half_y + over), eave - over * slope + 0.05), top, 0.08, "timber", 0.26)
		if crossed:
			p.beam(top, (x + s * 0.06, -t * 0.55, ridge + 0.1 + 0.55 * slope), 0.08, "timber", 0.2)


def framed_wall_y(p, y, x0, x1, z0, z1, mat="plaster", bays=None, braces=True):
	"""A wall facing along y at y from x0 to x1, z0 to z1, with posts, a rail and braces over it."""
	s = 1.0 if y > 0 else -1.0
	p.box((x1 - x0, 0.2, z1 - z0), ((x0 + x1) / 2, y - s * 0.1, (z0 + z1) / 2), mat, tag="wall")
	n = bays or max(2, round((x1 - x0) / 1.0))
	fy = y + s * 0.03
	p.box((x1 - x0 + 0.1, 0.12, 0.16), ((x0 + x1) / 2, fy, z0 + 0.08), "timber", tag="sill")
	p.box((x1 - x0 + 0.1, 0.12, 0.18), ((x0 + x1) / 2, fy, z1 - 0.09), "timber", tag="plate")
	p.box((x1 - x0, 0.12, 0.12), ((x0 + x1) / 2, fy, z0 + (z1 - z0) * 0.48), "timber", tag="rail")
	for i in range(n + 1):
		x = x0 + (x1 - x0) * i / n
		p.box((0.14, 0.12, z1 - z0), (x, fy, (z0 + z1) / 2), "timber", tag="post")
	if braces:
		step = (x1 - x0) / n
		p.beam((x0 + 0.08, fy, z0 + 0.15), (x0 + step - 0.06, fy, z0 + (z1 - z0) * 0.46), 0.1, "timber", 0.12)
		p.beam((x1 - 0.08, fy, z0 + 0.15), (x1 - step + 0.06, fy, z0 + (z1 - z0) * 0.46), 0.1, "timber", 0.12)


def framed_wall_x(p, x, y0, y1, z0, z1, mat="plaster"):
	"""The same, facing along x."""
	s = 1.0 if x > 0 else -1.0
	p.box((0.2, y1 - y0, z1 - z0), (x - s * 0.1, (y0 + y1) / 2, (z0 + z1) / 2), mat, tag="wall")
	fx = x + s * 0.03
	p.box((0.12, y1 - y0 + 0.1, 0.16), (fx, (y0 + y1) / 2, z0 + 0.08), "timber", tag="sill")
	p.box((0.12, y1 - y0 + 0.1, 0.18), (fx, (y0 + y1) / 2, z1 - 0.09), "timber", tag="plate")
	p.box((0.12, y1 - y0, 0.12), (fx, (y0 + y1) / 2, z0 + (z1 - z0) * 0.48), "timber", tag="rail")
	n = max(2, round((y1 - y0) / 1.0))
	for i in range(n + 1):
		p.box((0.12, 0.14, z1 - z0), (fx, y0 + (y1 - y0) * i / n, (z0 + z1) / 2), "timber", tag="post")


def hanging_sign(p, x, y, z, length, emblem):
	"""A board in the owner's colours on a bracket out from a wall at y, readable from along the street."""
	s = -1.0 if y < 0 else 1.0
	p.box((0.1, length + 0.15, 0.1), (x, y + s * (length + 0.15) / 2, z), "timber", tag="bracket")
	p.beam((x, y, z - 0.5), (x, y + s * length * 0.6, z - 0.03), 0.07, "timber")
	for t in (0.25, 0.75):
		p.box((0.02, 0.02, 0.14), (x, y + s * length * t + s * 0.1, z - 0.1), "dark_iron", tag="chain")
	board_y = y + s * (length / 2 + 0.1)
	p.box((0.07, length * 0.85, 0.5), (x, board_y, z - 0.43), "team", tag="sign")
	p.box((0.08, length * 0.85 + 0.06, 0.06), (x, board_y, z - 0.17), "timber", tag="signrim")
	p.box((0.08, length * 0.85 + 0.06, 0.06), (x, board_y, z - 0.69), "timber", tag="signrim")
	if emblem == "tankard":
		p.cylinder(0.11, 0.24, (x, board_y, z - 0.55), "gold", segments=8, tag="emblem")
		p.box((0.2, 0.05, 0.12), (x, board_y + 0.13, z - 0.43), "gold", tag="handle")
	elif emblem == "hammer":
		p.box((0.12, 0.08, 0.3), (x, board_y, z - 0.45), "light_wood", tag="emblem")
		p.box((0.12, 0.26, 0.11), (x, board_y, z - 0.31), "steel", tag="emblem")
	elif emblem == "horseshoe":
		for t in (-1.0, 1.0):
			p.beam((x, board_y + t * 0.12, z - 0.55), (x, board_y + t * 0.15, z - 0.3), 0.1, "steel", 0.05)
		p.box((0.1, 0.24, 0.05), (x, board_y, z - 0.57), "steel", tag="emblem")
	elif emblem == "scales":
		p.box((0.11, 0.04, 0.26), (x, board_y, z - 0.43), "gold", tag="emblem")
		p.box((0.11, 0.34, 0.03), (x, board_y, z - 0.31), "gold", tag="emblem")
		for t in (-1.0, 1.0):
			p.cylinder(0.07, 0.03, (x, board_y + t * 0.16, z - 0.5), "gold", segments=8, tag="emblem")


def lantern(p, x, y, z, s=-1.0):
	p.box((0.05, 0.3, 0.05), (x, y + s * 0.15, z + 0.16), "dark_iron", tag="lanternarm")
	p.box((0.17, 0.17, 0.24), (x, y + s * 0.3, z), "ember", tag="lantern")
	p.box((0.22, 0.22, 0.05), (x, y + s * 0.3, z + 0.14), "dark_iron", tag="lanterncap")


def pennant(p, x, y, base, top):
	p.cylinder(0.05, top - base, (x, y, base), "timber", segments=6, tag="pole")
	p.cylinder(0.07, 0.14, (x, y, top), "gold", segments=6, top=0.0, tag="finial")
	p.box((0.04, 0.8, 0.42), (x, y - 0.42, top - 0.35), "team_cloth", tag="pennant")
	p.box((0.045, 0.3, 0.2), (x, y - 0.93, top - 0.33), "dark_team_cloth", tag="pennant")


def awning(p, x0, x1, y_wall, z_wall, y_out, z_out, stripes=None):
	"""A striped awning in the owner's colours, from a wall out to y_out, with a fringe."""
	n = stripes or max(3, round((x1 - x0) / 0.35))
	step = (x1 - x0) / n
	for i in range(n):
		cx = x0 + step * (i + 0.5)
		mat = "team" if i % 2 == 0 else "linen"
		p.prism([(y_wall, z_wall), (y_out, z_out), (y_out, z_out + 0.05), (y_wall, z_wall + 0.05)], cx - step / 2, cx + step / 2, mat,
			"awning")
		p.box((step * 0.9, 0.04, 0.16), (cx, y_out, z_out - 0.06), mat, tag="fringe")


def goods(p, x0, x1, y, z):
	"""Things for sale along a counter top at height z."""
	kinds = ["cheese", "herbs", "red_cloth", "ham", "light_wood", "gold", "herbs", "cheese"]
	n = max(2, int((x1 - x0) / 0.32))
	for i in range(n):
		x = x0 + (x1 - x0) * (i + 0.5) / n
		k = kinds[i % len(kinds)]
		if k == "cheese":
			p.cylinder(0.12, 0.1, (x, y, z), k, segments=10, tag="cheese")
		elif k == "light_wood":
			p.box((0.24, 0.18, 0.08), (x, y, z + 0.04), "wood", tag="tray")
			for t in (-1.0, 1.0):
				p.lump((0.08, 0.08, 0.07), (x + t * 0.06, y, z + 0.11), "apple", tag="apples")
		elif k == "gold":
			p.box((0.22, 0.16, 0.12), (x, y, z + 0.06), "wood", tag="box")
			p.lump((0.16, 0.12, 0.06), (x, y, z + 0.14), "gold", tag="coins")
		else:
			p.lump((0.2, 0.16, 0.14), (x, y, z + 0.07), k, tag="goods")


def counter(p, x0, x1, y, depth=0.55, height=0.85):
	p.box((x1 - x0, depth, height - 0.08), ((x0 + x1) / 2, y, (height - 0.08) / 2), "wood", tag="counter")
	p.box((x1 - x0 + 0.08, depth + 0.08, 0.08), ((x0 + x1) / 2, y, height - 0.04), "light_wood", tag="countertop")
	goods(p, x0 + 0.05, x1 - 0.05, y, height)


# The Tavern: a stone taproom under a jettied, timber-framed storey, with a porch, a sign and a smoking chimney -----------

def tavern(p, tier):
	half_x, half_y = 2.5, 1.9
	ground = 2.3
	jetty = 0.25
	upper_y = half_y + jetty
	eave = 4.4 if tier == 1 else 4.6
	slope = 1.1 if tier == 1 else 1.25
	roof_mat = "thatch" if tier == 1 else "shingles"

	p.box((half_x * 2 + 0.2, half_y * 2 + 0.2, 0.3), (0, 0, 0.15), "dark_stone", tag="plinth")
	p.box((half_x * 2, half_y * 2, ground), (0, 0, ground / 2), "stone", tag="taproom")
	for sx in (-1.0, 1.0):
		for sy in (-1.0, 1.0):
			p.box((0.36, 0.36, ground + 0.05), (sx * (half_x - 0.1), sy * (half_y - 0.1), (ground + 0.05) / 2), "pale_stone",
				tag="quoin")
	# Joists that carry the jetty, and the storey above.
	for i in range(11):
		x = -half_x + 0.25 + i * (half_x * 2 - 0.5) / 10
		for sy in (-1.0, 1.0):
			p.box((0.12, jetty + 0.1, 0.14), (x, sy * (half_y + jetty / 2 - 0.05), ground + 0.07), "timber", tag="joist")
	p.box((half_x * 2 + 0.1, upper_y * 2, 0.16), (0, 0, ground + 0.14 + 0.08), "timber", tag="floor")
	z0 = ground + 0.22
	for sy in (-1.0, 1.0):
		framed_wall_y(p, sy * upper_y, -half_x, half_x, z0, eave, bays=5)
	for sx in (-1.0, 1.0):
		framed_wall_x(p, sx * half_x, -upper_y, upper_y, z0, eave)

	over = 0.35
	ridge, up = gable_roof_x(p, -half_x - 0.3, half_x + 0.3, upper_y, eave, slope, over, 0.3 if tier == 1 else 0.18, roof_mat)
	if tier == 1:
		p.box((half_x * 2 + 0.64, 0.44, 0.44), (0, 0, ridge + up - 0.05), "old_thatch", ("X", 45.0), tag="ridge")
		for sy in (-1.0, 1.0):
			p.box((half_x * 2 + 0.6, 0.16, 0.22), (0, sy * (upper_y + over - 0.04), ridge - (upper_y + over) * slope + 0.12),
				"old_thatch", tag="fringe")
	else:
		p.box((half_x * 2 + 0.64, 0.24, 0.16), (0, 0, ridge + up - 0.02), "timber", tag="ridge")
	for sx in (-1.0, 1.0):
		gable(p, sx * half_x, upper_y, eave, ridge, s=sx)
		barge(p, sx * (half_x + 0.3), upper_y, over, eave, slope, ridge, sx, crossed=tier == 2)
		window(p, sx * (half_x + 0.02), 0.0, eave + (ridge - eave) * 0.3, "x+" if sx > 0 else "x-", 0.42, 0.5)
		window(p, sx * (half_x + 0.02), 0.6, 1.35, "x+" if sx > 0 else "x-", 0.5, 0.6, shutters=False)

	# The front: a door under a porch, windows, lanterns and the sign.
	front = -half_y - 0.02
	door(p, -0.5, front, -1, 1.0, 1.75, 0.25, lintel="pale_stone")
	for x in (1.25, -1.85):
		window(p, x, front, 1.3, -1, 0.6, 0.65, shutters=False)
	for x in (-1.6, 0.0, 1.6):
		window(p, x, -upper_y - 0.02, 3.45, -1, 0.5, 0.6)
	for x in (-1.6, 0.0, 1.6):
		window(p, x, upper_y + 0.02, 3.45, 1, 0.5, 0.6)
	window(p, 0.9, half_y + 0.02, 1.3, 1, 0.6, 0.6, shutters=False)
	porch_y = -half_y - 0.9
	for x in (-2.35, 0.35, 2.35):
		p.box((0.16, 0.16, 2.2), (x, porch_y + 0.08, 1.1 + 0.15), "timber", tag="porchpost")
		p.beam((x, porch_y + 0.08, 1.85), (x, -half_y, 2.25), 0.1, "timber", 0.1)
	p.box((half_x * 2 + 0.1, 0.16, 0.16), (0, porch_y + 0.08, 2.32), "timber", tag="porchbeam")
	p.prism([(-half_y + 0.02, 2.72), (porch_y - 0.1, 2.3), (porch_y - 0.1, 2.42), (-half_y + 0.02, 2.84)], -half_x - 0.1, half_x + 0.1,
		"shingles" if tier == 2 else "wood", "porchroof")
	p.box((half_x * 2, 0.95, 0.12), (0, -half_y - 0.45, 0.06), "wood", tag="porchfloor")
	lantern(p, -1.25, front, 2.0)
	lantern(p, 0.25, front, 2.0)
	hanging_sign(p, 2.1, -upper_y, 3.25, 0.85, "tankard")
	props._barrel(p, -2.0, -half_y - 0.45, 0.12, radius=0.24, height=0.56)
	props._barrel(p, -1.5, -half_y - 0.5, 0.12, radius=0.22, height=0.5)
	p.box((1.3, 0.32, 0.08), (1.25, -half_y - 0.5, 0.52), "light_wood", tag="bench")
	for t in (-0.5, 0.5):
		p.box((0.08, 0.28, 0.4), (1.25 + t, -half_y - 0.5, 0.32), "wood", tag="benchleg")

	chimney(p, -1.4, 0.75, eave - 0.5, ridge + 0.85)
	if tier == 2:
		chimney(p, 1.55, -0.6, eave - 0.5, ridge + 0.7)
		# A cross gable over the door, and a banner up on the ridge.
		cx = 0.0
		half_c = 1.05
		yc = -upper_y - 0.3
		framed_wall_y(p, yc, cx - half_c, cx + half_c, z0, eave, bays=2, braces=False)
		for sx in (-1.0, 1.0):
			p.box((0.2, 0.32, eave - z0), (cx + sx * half_c - sx * 0.1, yc + 0.16, (eave + z0) / 2), "plaster", tag="wing")
		c_ridge, c_up = gable_roof_y(p, yc - 0.35, 0.0, half_c, eave, slope, 0.3, 0.18, "shingles", cx)
		p.slab_y([(cx - half_c, eave), (cx + half_c, eave), (cx, c_ridge)], yc - 0.18, yc, "plaster", "gable")
		p.box((0.12, 0.14, c_ridge - eave - 0.1), (cx, yc - 0.21, (c_ridge + eave) / 2 - 0.05), "timber", tag="kingpost")
		for t in (-1.0, 1.0):
			p.beam((cx + t * (half_c + 0.3), yc - 0.4, eave - 0.3 * slope + 0.05), (cx, yc - 0.4, c_ridge + 0.1), 0.08, "timber", 0.26)
			p.beam((cx, yc - 0.4, c_ridge + 0.1), (cx - t * 0.5, yc - 0.4, c_ridge + 0.1 + 0.5 * slope), 0.08, "timber", 0.2)
		window(p, cx, yc - 0.2, eave + 0.55, -1, 0.42, 0.5)
		p.box((0.9, 0.05, 1.3), (cx, yc - 0.06, 3.35), "team_cloth", tag="banner")
		p.box((0.9, 0.06, 0.18), (cx, yc - 0.07, 3.95), "dark_team_cloth", tag="band")
		p.box((0.36, 0.07, 0.36), (cx, yc - 0.08, 3.3), "gold", ("Y", 45.0), tag="device")
		pennant(p, half_x + 0.1, 0.0, ridge + up - 0.1, ridge + 2.1)


# The Market: stalls under a canopy, then a hall with an open arcade below and a guild room above -----------------------------

def market(p, tier):
	edge = 1.9
	p.box((edge * 2, edge * 2, 0.14), (0, 0, 0.07), "pale_stone", tag="square")
	for i in range(5):
		for j in range(5):
			if (i + j) % 2:
				p.box((0.7, 0.7, 0.02), (-1.5 + i * 0.75, -1.5 + j * 0.75, 0.145), "stone", tag="flag")
	posts_x = (-1.7, 0.0, 1.7)
	posts_y = (-1.5, 1.5)
	if tier == 1:
		eave, slope, half_y = 2.35, 0.95, 1.5
		for x in posts_x:
			for y in posts_y:
				p.box((0.18, 0.18, eave), (x, y, eave / 2 + 0.14), "timber", tag="post")
				for t in (-1.0, 1.0):
					if abs(x + t * 0.55) < 1.8:
						p.beam((x, y, eave - 0.6), (x + t * 0.5, y, eave + 0.08), 0.1, "timber", 0.1)
		for y in posts_y:
			p.box((3.6, 0.16, 0.2), (0, y, eave + 0.18), "timber", tag="plate")
		for x in posts_x:
			p.box((0.14, 3.2, 0.16), (x, 0, eave + 0.18), "timber", tag="tiebeam")
		ridge, up = gable_roof_x(p, -1.95, 1.95, half_y, eave + 0.28, slope, 0.4, 0.16, "shingles")
		p.box((3.95, 0.2, 0.14), (0, 0, ridge + up - 0.02), "timber", tag="ridge")
		for sx in (-1.0, 1.0):
			x = sx * 1.7
			p.box((0.12, 0.14, ridge - eave - 0.35), (x, 0, (ridge + eave + 0.28) / 2), "timber", tag="kingpost")
			barge(p, sx * 1.95, half_y, 0.4, eave + 0.28, slope, ridge, sx, crossed=True)
		counter(p, -1.5, -0.15, -0.95)
		counter(p, 0.15, 1.5, -0.95)
		awning(p, -1.85, 1.85, -1.55, eave + 0.05, -2.15, eave - 0.45)
		props._crate(p, -1.3, 0.6, 0.14, 0.5)
		props._crate(p, -1.25, 0.65, 0.64, 0.38, 20.0)
		props._barrel(p, 1.2, 0.8, 0.14)
		props._barrel(p, 0.65, 1.0, 0.14, radius=0.22, height=0.5)
		for x in (-0.2, 0.25):
			p.lump((0.42, 0.34, 0.5), (x, 0.9, 0.39), "cloth", tag="sack")
		hanging_sign(p, 1.7, -1.6, eave - 0.15, 0.6, "scales")
		pennant(p, 1.85, 0.0, ridge + up - 0.1, ridge + 1.0)
		return

	# Tier 2: a market hall. Stone piers and an open arcade below, a framed guild room above, a bell turret on top.
	arcade = 2.2
	half = 1.75
	for x in posts_x:
		for y in (-half, half):
			p.box((0.42, 0.42, arcade), (x, y, arcade / 2 + 0.14), "stone", tag="pier")
			p.box((0.52, 0.52, 0.16), (x, y, arcade + 0.06), "pale_stone", tag="capital")
	for y in (-half, half):
		for x0, x1 in ((-1.7, 0.0), (0.0, 1.7)):
			mid = (x0 + x1) / 2
			p.box((x1 - x0, 0.42, 0.3), (mid, y, arcade - 0.05), "pale_stone", tag="lintel")
			for t in (-1.0, 1.0):
				p.beam((mid + t * 0.68, y, arcade - 0.55), (mid + t * 0.3, y, arcade - 0.2), 0.14, "pale_stone", 0.42)
	for sx in (-1.0, 1.0):
		p.box((0.42, half * 2, arcade), (sx * 1.7, 0, arcade / 2 + 0.14), "stone", tag="endwall")
		window(p, sx * 1.93, 0.0, 1.25, "x+" if sx > 0 else "x-", 0.5, 0.75, shutters=False)
	upper = half + 0.2
	z0 = arcade + 0.14 + 0.14
	eave = z0 + 1.7
	p.box((3.9, upper * 2, 0.16), (0, 0, z0 - 0.08), "timber", tag="floor")
	for sy in (-1.0, 1.0):
		framed_wall_y(p, sy * upper, -1.9, 1.9, z0, eave, bays=4)
		for x in (-0.95, 0.95):
			window(p, x, sy * (upper + 0.02), z0 + 0.9, sy, 0.45, 0.55)
	for sx in (-1.0, 1.0):
		framed_wall_x(p, sx * 1.9, -upper, upper, z0, eave)
	slope = 1.0
	ridge, up = gable_roof_x(p, -2.1, 2.1, upper, eave, slope, 0.3, 0.18, "shingles")
	p.box((4.2, 0.22, 0.16), (0, 0, ridge + up - 0.02), "timber", tag="ridge")
	for sx in (-1.0, 1.0):
		gable(p, sx * 1.9, upper, eave, ridge, s=sx)
		barge(p, sx * 2.1, upper, 0.3, eave, slope, ridge, sx, crossed=True)
		window(p, sx * 1.92, 0.0, eave + 0.5, "x+" if sx > 0 else "x-", 0.36, 0.42)
	# The bell turret.
	tz = ridge - 0.2
	p.box((0.7, 0.7, 0.75), (0, 0, tz + 0.375), "timber", tag="turret")
	for sx in (-1.0, 1.0):
		for sy in (-1.0, 1.0):
			p.box((0.1, 0.1, 0.7), (sx * 0.3, sy * 0.3, tz + 1.1), "timber", tag="turretpost")
	p.cylinder(0.15, 0.32, (0, 0, tz + 0.85), "gold", segments=8, top=0.08, tag="bell")
	p.cylinder(0.6, 0.5, (0, 0, tz + 1.45), "shingles", segments=4, top=0.0, tag="turretroof")
	p.cylinder(0.05, 0.3, (0, 0, tz + 1.95), "gold", segments=6, top=0.0, tag="finial")
	counter(p, -1.45, -0.25, -1.0)
	counter(p, 0.25, 1.45, -1.0)
	counter(p, -1.2, 1.2, 0.95, depth=0.5)
	awning(p, -1.9, -0.25, -half - 0.22, arcade - 0.2, -2.15, arcade - 0.65, 4)
	awning(p, 0.25, 1.9, -half - 0.22, arcade - 0.2, -2.15, arcade - 0.65, 4)
	props._crate(p, -1.25, 0.1, 0.14, 0.45)
	props._barrel(p, 1.25, 0.15, 0.14, radius=0.22, height=0.52)
	hanging_sign(p, 0.0, -upper, z0 - 0.08, 0.55, "scales")


# The Smithy: a workshop with an open front, the forge glowing at the back under its own chimney ----------------------------

def smithy(p, tier):
	edge = 1.85
	back = 0.1
	roof_mat = "thatch" if tier == 1 else "shingles"
	eave = 2.3 + 0.15 * (tier - 1)
	slope = 1.1 if tier == 1 else 1.0
	low_wall = {1: 0.4, 2: 1.0, 3: eave}[tier]
	p.box((edge * 2 + 0.2, edge * 2 + 0.2, 0.2), (0, 0, 0.1), "dark_stone", tag="plinth")
	p.box((edge * 2, edge * 2, 0.04), (0, 0, 0.21), "earth", tag="floor")
	# The workshop at the back, closed on three sides; stone below, framed above.
	p.box((edge * 2, 0.24, low_wall), (0, edge - 0.12, 0.2 + low_wall / 2), "stone", tag="backwall")
	for sx in (-1.0, 1.0):
		p.box((0.24, edge - back + 0.0, low_wall), (sx * (edge - 0.12), (edge + back) / 2, 0.2 + low_wall / 2), "stone", tag="sidewall")
	if tier < 3:
		framed_wall_y(p, edge, -edge, edge, 0.2 + low_wall, eave, mat="plaster", bays=3)
		for sx in (-1.0, 1.0):
			framed_wall_x(p, sx * edge, back, edge, 0.2 + low_wall, eave)
	else:
		for sx in (-1.0, 1.0):
			for sy in (back + 0.12, edge - 0.12):
				p.box((0.34, 0.34, eave + 0.05), (sx * (edge - 0.12), sy, (eave + 0.05) / 2 + 0.1), "pale_stone", tag="quoin")
	# The open front: posts, braces and a beam; a low stone wall at the sides.
	for x in (-edge + 0.1, 0.55, edge - 0.1):
		p.box((0.18, 0.18, eave - 0.2), (x, -edge + 0.1, eave / 2 + 0.1), "timber", tag="post")
	p.box((edge * 2, 0.18, 0.2), (0, -edge + 0.1, eave), "timber", tag="beam")
	for x, t in ((-edge + 0.1, 1.0), (0.55, -1.0), (0.55, 1.0), (edge - 0.1, -1.0)):
		p.beam((x, -edge + 0.1, eave - 0.55), (x + t * 0.45, -edge + 0.1, eave - 0.08), 0.1, "timber", 0.12)
	for sx in (-1.0, 1.0):
		p.box((0.2, edge - back, 0.7), (sx * (edge - 0.1), (-edge + back) / 2, 0.55), "stone", tag="lowwall")
		p.box((0.14, 0.14, eave - 0.9), (sx * (edge - 0.1), back, (eave + 0.9) / 2), "timber", tag="post")
	for x in (-1.1, 1.1):
		p.box((0.14, edge * 2, 0.16), (x, 0, eave + 0.1), "timber", tag="tiebeam")

	over = 0.32
	ridge, up = gable_roof_x(p, -edge - 0.25, edge + 0.25, edge, eave + 0.2, slope, over, 0.28 if tier == 1 else 0.16, roof_mat)
	if tier == 1:
		p.box((edge * 2 + 0.54, 0.4, 0.4), (0, 0, ridge + up - 0.05), "old_thatch", ("X", 45.0), tag="ridge")
	else:
		p.box((edge * 2 + 0.54, 0.22, 0.16), (0, 0, ridge + up - 0.02), "timber", tag="ridge")
	for sx in (-1.0, 1.0):
		gable(p, sx * edge, edge, eave + 0.2, ridge, mat="plaster" if tier < 3 else "stone", s=sx, frame=tier < 3)
		barge(p, sx * (edge + 0.25), edge, over, eave + 0.2, slope, ridge, sx, crossed=tier > 1)

	# The forge against the back wall, its hood and the chimney through the roof.
	fx = -0.85
	p.box((1.5, 1.05, 0.8), (fx, edge - 0.75, 0.6), "stone", tag="hearth")
	p.box((1.3, 0.85, 0.06), (fx, edge - 0.78, 1.02), "hollow", tag="bed")
	for k in range(6):
		p.lump((0.2, 0.2, 0.1), (fx - 0.4 + (k % 3) * 0.4, edge - 1.0 + (k // 3) * 0.35, 1.05), "ember", tag="coal")
	p.lump((0.4, 0.35, 0.34), (fx, edge - 0.8, 1.12), "ember", tag="glow")
	p.cylinder(0.85, 0.6, (fx, edge - 0.6, 1.75), "dark_stone", segments=4, top=0.32, tag="hood")
	top = {1: 6.8, 2: 7.5, 3: 8.3}[tier]
	p.box((0.62, 0.62, top - 2.3), (fx, edge - 0.45, (top + 2.3) / 2), "dark_stone", tag="flue")
	for z in (ridge + 0.2, top - 0.3):
		p.box((0.74, 0.74, 0.12), (fx, edge - 0.45, z), "pale_stone", tag="band")
	p.box((0.36, 0.36, 0.1), (fx, edge - 0.45, top + 0.02), "hollow", tag="smoke")
	p.box((0.6, 0.4, 0.24), (fx + 1.05, edge - 0.75, 0.85), "leather", ("Y", 14.0), tag="bellows")
	p.box((0.06, 0.06, 0.5), (fx + 1.4, edge - 0.75, 1.0), "timber", ("Y", 60.0), tag="bellowshandle")
	# Tools on the back wall, the anvil and a quench tub in front, coal and iron at the side.
	tx = 1.0
	p.box((1.2, 0.08, 0.08), (tx, edge - 0.3, 1.75), "timber", tag="toolrail")
	for i, (mat, w, h) in enumerate((("steel", 0.14, 0.4), ("dark_iron", 0.06, 0.6), ("steel", 0.18, 0.3), ("dark_iron", 0.06, 0.55))):
		x = tx - 0.45 + i * 0.3
		p.box((0.04, 0.04, 0.12), (x, edge - 0.32, 1.66), "dark_iron", tag="hook")
		p.box((w, 0.05, h), (x, edge - 0.36, 1.6 - h / 2), mat, tag="tool")
	place(p, props.anvil, (0.1, -0.55, 0.2), 180.0)
	p.lump((0.7, 0.5, 0.35), (1.3, 0.55, 0.38), "soot", tag="coal")
	for i in range(3):
		p.box((0.9, 0.08, 0.05), (1.25, 0.95 + i * 0.07, 0.25 + i * 0.05), "dark_iron", tag="bar")
	hanging_sign(p, edge - 0.1, -edge + 0.1, eave - 0.1, 0.6, "hammer")
	if tier >= 2:
		place(p, props.sword_rack, (-1.25, -0.3, 0.2), 90.0)
	if tier == 3:
		place(p, props.armour_stand, (-1.3, -1.2, 0.2), 60.0)
		pennant(p, edge + 0.2, 0.0, ridge + up - 0.1, ridge + 1.6)
		for sx in (-1.0, 1.0):
			window(p, sx * (edge + 0.02), (edge + back) / 2, 1.5, "x+" if sx > 0 else "x-", 0.45, 0.55, shutters=False)


# The Barracks: a long hall for the garrison, then a stone one with a watch tower at its corner --------------------------

def crenels(p, cx, cy, half, z, mat="stone"):
	"""A parapet with merlons around a square top of half width half at height z."""
	p.box((half * 2 + 0.2, half * 2 + 0.2, 0.18), (cx, cy, z + 0.09), "pale_stone", tag="corbel")
	n = 3
	for side in range(4):
		for i in range(n):
			t = -half + (i + 0.5) * (half * 2) / n
			x, y = [(t, -half), (half, t), (t, half), (-half, t)][side]
			p.box((0.32, 0.32, 0.42), (cx + x, cy + y, z + 0.39), mat, tag="merlon")


def barracks(p, tier):
	half_x, half_y = 2.85, 1.8
	stone = 1.0 if tier == 1 else 2.2
	eave = 2.9 if tier == 1 else 3.4
	slope = 0.95
	p.box((half_x * 2 + 0.2, half_y * 2 + 0.2, 0.3), (0, 0, 0.15), "dark_stone", tag="plinth")
	p.box((half_x * 2, half_y * 2, stone), (0, 0, 0.3 + stone / 2 - 0.15), "stone", tag="lower")
	for sx in (-1.0, 1.0):
		for sy in (-1.0, 1.0):
			p.box((0.34, 0.34, stone + 0.1), (sx * (half_x - 0.1), sy * (half_y - 0.1), stone / 2 + 0.2), "pale_stone", tag="quoin")
	z0 = stone + 0.15
	for sy in (-1.0, 1.0):
		framed_wall_y(p, sy * half_y, -half_x, half_x, z0, eave, bays=6)
	for sx in (-1.0, 1.0):
		framed_wall_x(p, sx * half_x, -half_y, half_y, z0, eave)
	over = 0.35
	ridge, up = gable_roof_x(p, -half_x - 0.3, half_x + 0.3, half_y, eave, slope, over, 0.18, "shingles")
	p.box((half_x * 2 + 0.64, 0.24, 0.16), (0, 0, ridge + up - 0.02), "timber", tag="ridge")
	for sx in (-1.0, 1.0):
		gable(p, sx * half_x, half_y, eave, ridge, s=sx)
		barge(p, sx * (half_x + 0.3), half_y, over, eave, slope, ridge, sx, crossed=True)
	# Doors, windows like arrow slits below and shuttered above, shields along the front.
	front = -half_y - 0.02
	door(p, -0.35, front, -1, 1.3, 1.9, 0.3, lintel="pale_stone")
	p.box((0.06, 0.18, 1.9), (-0.35, front - 0.05, 1.25), "timber", tag="doorsplit")
	for x in (-2.1, 1.3, 2.2):
		if tier == 1:
			window(p, x, front, 1.7, -1, 0.45, 0.55)
		else:
			p.box((0.14, 0.1, 0.65), (x, front - 0.02, 1.3), "hollow", tag="slit")
			p.box((0.36, 0.12, 0.1), (x, front - 0.03, 1.68), "pale_stone", tag="slithead")
			window(p, x, front, 2.95, -1, 0.42, 0.5)
	for x in (-2.1, -0.35, 1.3, 2.2):
		window(p, x, half_y + 0.02, z0 + 0.8 if tier == 2 else 1.7, 1, 0.42, 0.5)
	for i, x in enumerate((-1.6, -0.95, -0.3, 0.35, 0.95)):
		zc = eave - 0.42
		p.cylinder(0.24, 0.06, (x, front - 0.06, zc), "team" if i % 2 == 0 else "wood", "Y", 10, tag="shield")
		p.cylinder(0.07, 0.08, (x, front - 0.09, zc), "iron", "Y", 6, tag="boss")
	for x in (-1.25, 0.55):
		p.box((0.5, 0.05, 1.3), (x, front - 0.04, 1.6), "team_cloth", tag="banner")
		p.box((0.5, 0.06, 0.12), (x, front - 0.05, 2.2), "dark_team_cloth", tag="band")
		p.box((0.62, 0.08, 0.06), (x, front - 0.06, 2.28), "timber", tag="banner_rod")
		for t in (-1.0, 1.0):
			p.box((0.16, 0.05, 0.18), (x + t * 0.17, front - 0.04, 0.88), "team_cloth", tag="tail")
	lantern(p, -1.25 + 0.65, front, 2.35)
	chimney(p, 1.6, 0.6, eave - 0.4, ridge + 0.6)
	place(p, props.weapon_rack, (-2.3, -half_y - 0.3, 0.0), 0.0)
	if tier == 1:
		pennant(p, half_x + 0.15, 0.0, ridge + up - 0.1, ridge + 1.2)
		return
	# A square watch tower at the back corner, above the roof.
	tx, ty, th = half_x - 0.75, half_y - 0.65, 0.75
	top = 6.6
	p.box((th * 2, th * 2, top), (tx, ty, top / 2 + 0.15), "stone", tag="tower")
	for z in (2.3, 4.5):
		p.box((th * 2 + 0.08, th * 2 + 0.08, 0.12), (tx, ty, z), "pale_stone", tag="string")
	p.box((0.14, 0.1, 0.6), (tx, ty - th - 0.02, top - 0.8), "hollow", tag="slit")
	p.box((0.1, 0.14, 0.6), (tx + th + 0.02, ty, top - 0.8), "hollow", tag="slit")
	window(p, tx + th + 0.02, ty, 3.6, "x+", 0.32, 0.5, shutters=False)
	crenels(p, tx, ty, th, top + 0.15)
	pennant(p, tx, ty, top + 0.3, top + 1.3)


# The Stable: a timber barn with stalls open to the front under a lean-to, and a hay loft ----------------------------------

def stable(p, tier):
	half_x = 2.85
	back0, back1 = -0.2, 1.8
	eave = 2.6
	slope = 1.15
	p.box((half_x * 2 + 0.2, 4.0, 0.16), (0, 0.0, 0.08), "dark_stone", tag="plinth")
	p.box((half_x * 2, 3.8, 0.04), (0, 0.0, 0.18), "straw", tag="floor")
	# The barn: closed, with a loft under the roof.
	cy = (back0 + back1) / 2
	half_y = (back1 - back0) / 2
	for sy, y in ((-1.0, back0), (1.0, back1)):
		p.box((half_x * 2, 0.16, eave - 0.16), (0, y - sy * 0.08, (eave + 0.16) / 2), "wood", tag="boards")
		for i in range(9):
			x = -half_x + 0.1 + i * (half_x * 2 - 0.2) / 8
			p.box((0.12, 0.08, eave - 0.2), (x, y + sy * 0.02, (eave + 0.2) / 2), "light_wood", tag="batten")
		p.box((half_x * 2 + 0.1, 0.12, 0.16), (0, y + sy * 0.04, eave - 0.08), "timber", tag="plate")
	for sx in (-1.0, 1.0):
		p.box((0.16, back1 - back0, eave - 0.16), (sx * (half_x - 0.08), cy, (eave + 0.16) / 2), "wood", tag="boards")
	over = 0.35
	ridge = eave + half_y * slope
	run = half_y + over
	up = 0.3 * (1 + slope * slope) ** 0.5
	for side in (-1.0, 1.0):
		pts = [(cy, ridge), (cy + side * run, ridge - run * slope), (cy + side * run, ridge - run * slope + up), (cy, ridge + up)]
		if side > 0:
			pts.reverse()
		p.prism(pts, -half_x - 0.25, half_x + 0.25, "thatch", "roof")
	p.box((half_x * 2 + 0.54, 0.4, 0.4), (0, cy, ridge + up - 0.05), "old_thatch", ("X", 45.0), tag="ridge")
	for sx in (-1.0, 1.0):
		x = sx * half_x
		p.prism([(back0, eave), (back1, eave), (cy, ridge)], min(x, x - sx * 0.16), max(x, x - sx * 0.16), "wood", "gable")
		for t in (-1.0, 1.0):
			p.beam((x + sx * 0.12, cy + t * run, eave - over * slope + 0.05), (x + sx * 0.12, cy, ridge + 0.1), 0.08, "timber", 0.24)
	# The loft door in one gable, with a beam and a pulley, and hay in it.
	lx = half_x + 0.02
	p.box((0.1, 0.8, 0.8), (lx, cy, eave + 0.45), "hollow", tag="loft")
	p.box((0.12, 0.95, 0.1), (lx + 0.02, cy, eave + 0.9), "timber", tag="lofthead")
	p.lump((0.3, 0.7, 0.4), (lx - 0.05, cy, eave + 0.28), "straw", tag="hay")
	p.box((0.7, 0.12, 0.12), (lx + 0.35, cy, eave + 1.05), "timber", tag="hoist")
	p.box((0.02, 0.02, 0.9), (lx + 0.62, cy, eave + 0.55), "rope", tag="rope")
	# The stalls: a lean-to on posts in front, half doors between partitions.
	front = -1.85
	low = 1.95
	p.prism([(back0, eave - 0.25), (front - 0.2, low), (front - 0.2, low + 0.12), (back0, eave - 0.13)], -half_x - 0.15, half_x + 0.15,
		"thatch", "leanto")
	p.box((half_x * 2 + 0.3, 0.16, 0.12), (0, front - 0.15, low + 0.08), "old_thatch", tag="fringe")
	stalls = 4
	for i in range(stalls + 1):
		x = -half_x + 0.1 + i * (half_x * 2 - 0.2) / stalls
		p.box((0.16, 0.16, low - 0.1), (x, front, (low - 0.1) / 2 + 0.1), "timber", tag="post")
		p.box((0.08, abs(front - back0) - 0.1, 1.2), (x, (front + back0) / 2, 0.75), "wood", tag="partition")
	p.box((half_x * 2, 0.14, 0.16), (0, front, low - 0.05), "timber", tag="beam")
	for i in range(stalls):
		x = -half_x + 0.1 + (i + 0.5) * (half_x * 2 - 0.2) / stalls
		w = (half_x * 2 - 0.2) / stalls - 0.2
		p.box((w * 0.5, 0.08, 0.75), (x - w * 0.25, front + 0.02, 0.6), "light_wood", tag="halfdoor")
		p.beam((x - w * 0.5, front - 0.02, 0.3), (x, front - 0.02, 0.9), 0.06, "timber", 0.05)
		p.box((w * 0.8, 0.3, 0.25), (x, back0 - 0.25, 0.5), "wood", tag="manger")
		p.lump((w * 0.6, 0.25, 0.2), (x, back0 - 0.25, 0.68), "straw", tag="hay")
		p.lump((w * 0.7, 0.5, 0.18), (x + 0.1, front + 0.55, 0.25), "straw", tag="bedding")
		p.box((0.05, 0.05, 0.08), (x + w * 0.3, front - 0.03, 1.55), "dark_iron", tag="hook")
		p.box((0.06, 0.04, 0.3), (x + w * 0.3, front - 0.05, 1.38), "leather", tag="bridle")
	# A sign with a horseshoe, a trough and bales out front, and a fence at the side.
	hanging_sign(p, -half_x + 0.15, front - 0.05, low - 0.05, 0.55, "horseshoe")
	p.box((1.3, 0.45, 0.4), (1.6, front - 0.55, 0.2), "wood", tag="trough")
	p.box((1.2, 0.35, 0.04), (1.6, front - 0.55, 0.38), "water", tag="water")
	for x, z in ((-1.9, 0.0), (-1.3, 0.0), (-1.6, 0.42)):
		p.box((0.55, 0.38, 0.4), (x, front - 0.6, z + 0.2), "straw", tag="bale")
		p.box((0.56, 0.02, 0.41), (x, front - 0.6, z + 0.2), "rope", tag="twine")
	pennant(p, half_x + 0.2, back1 - 0.2, ridge - 0.8, ridge + 0.9)


# The Mill: sails in the owner's colours, on a timber smock mill and then a taller stone tower mill ----------------------

def sails(p, hub, radius, width):
	"""Four sails turning in the x-z plane at hub, which faces -y; cloth in the owner's colours on every other one."""
	hx, hy, hz = hub
	p.cylinder(0.18, 0.5, (hx, hy + 0.15, hz), "timber", "Y", 8, tag="windshaft")
	p.cylinder(0.24, 0.16, (hx, hy - 0.12, hz), "dark_iron", "Y", 8, tag="hub")
	for i in range(4):
		a = math.radians(45 + 90 * i)
		d = (math.cos(a), 0.0, math.sin(a))
		n = (-math.sin(a), 0.0, math.cos(a))
		tip = (hx + d[0] * radius, hy - 0.2, hz + d[2] * radius)
		p.beam((hx, hy - 0.2, hz), tip, 0.12, "timber", 0.1)
		inner, outer = 0.45, radius - 0.1
		# A lattice on one side of the arm, with cloth over it.
		for k in range(6):
			r = inner + (outer - inner) * k / 5
			a0 = (hx + d[0] * r, hy - 0.22, hz + d[2] * r)
			a1 = (a0[0] + n[0] * width, hy - 0.22, a0[2] + n[2] * width)
			p.beam(a0, a1, 0.04, "light_wood", 0.04)
		e0 = (hx + d[0] * inner + n[0] * width, hy - 0.22, hz + d[2] * inner + n[2] * width)
		e1 = (hx + d[0] * outer + n[0] * width, hy - 0.22, hz + d[2] * outer + n[2] * width)
		p.beam(e0, e1, 0.05, "light_wood", 0.05)
		m = (inner + outer) / 2
		centre = (hx + d[0] * m + n[0] * width / 2, hy - 0.25, hz + d[2] * m + n[2] * width / 2)
		p.box((outer - inner, 0.03, width - 0.06), centre, "team_cloth" if i % 2 == 0 else "linen", ("Y", -math.degrees(a)), tag="sail")


def mill(p, tier):
	if tier == 1:
		# A smock mill: an eight-sided timber tower on a stone base, under a thatched cap.
		base_r, base_h = 1.45, 0.9
		p.cylinder(base_r, base_h, (0, 0.2, 0), "stone", segments=8, tag="base")
		p.cylinder(base_r + 0.08, 0.12, (0, 0.2, base_h), "pale_stone", segments=8, tag="sill")
		body_top = 4.6
		p.cylinder(1.3, body_top - base_h, (0, 0.2, base_h + 0.1), "wood", segments=8, top=0.9, tag="smock")
		for k in range(8):
			a = math.radians(22.5 + 45 * k)
			p.beam((math.cos(a) * 1.33, 0.2 + math.sin(a) * 1.33, base_h + 0.1), (math.cos(a) * 0.93, 0.2 + math.sin(a) * 0.93, body_top),
				0.1, "timber", 0.1)
		p.cylinder(1.05, 0.14, (0, 0.2, body_top), "timber", segments=8, tag="curb")
		p.cylinder(1.15, 1.2, (0, 0.2, body_top + 0.1), "thatch", segments=8, top=0.12, tag="cap")
		p.cylinder(0.16, 0.2, (0, 0.2, body_top + 1.25), "old_thatch", segments=8, top=0.0, tag="capknob")
		hub = (0.0, -0.95, body_top + 0.15)
		sails(p, hub, 2.05, 0.55)
		door(p, 0.0, 0.2 - base_r + 0.06, -1, 0.75, 1.3, 0.1, lintel="pale_stone")
		window(p, 0.0, 0.2 - 1.15, 2.7, -1, 0.35, 0.45)
		# The tail pole that turns the cap into the wind.
		p.beam((0, 1.25, body_top + 0.35), (0, 2.0, 0.3), 0.1, "timber", 0.1)
	else:
		# A tower mill of stone, taller, with a stage around it and a shingled cap.
		base_r = 1.45
		top = 5.6
		p.cylinder(base_r + 0.1, 0.3, (0, 0.2, 0), "dark_stone", segments=10, tag="plinth")
		p.cylinder(base_r, top - 0.3, (0, 0.2, 0.3), "pale_stone", segments=10, top=1.0, tag="tower")
		for z in (1.9, 3.8):
			r = base_r - (base_r - 1.0) * (z - 0.3) / (top - 0.3)
			p.cylinder(r + 0.06, 0.1, (0, 0.2, z), "stone", segments=10, tag="band")
		# The stage: a ring of planks on brackets, with a rail.
		sz = 2.4
		p.cylinder(1.9, 0.1, (0, 0.2, sz), "wood", segments=12, tag="stage")
		for k in range(8):
			a = math.radians(45 * k)
			x, y = math.cos(a), math.sin(a)
			p.beam((x * 1.3, 0.2 + y * 1.3, sz - 0.7), (x * 1.8, 0.2 + y * 1.8, sz), 0.08, "timber", 0.08)
			p.box((0.07, 0.07, 0.6), (x * 1.85, 0.2 + y * 1.85, sz + 0.35), "timber", tag="rail")
		p.cylinder(1.88, 0.06, (0, 0.2, sz + 0.62), "timber", segments=12, tag="handrail")
		p.cylinder(1.12, 0.16, (0, 0.2, top), "timber", segments=10, tag="curb")
		p.cylinder(1.2, 1.1, (0, 0.2, top + 0.12), "shingles", segments=10, top=0.15, tag="cap")
		p.cylinder(0.1, 0.25, (0, 0.2, top + 1.2), "gold", segments=6, top=0.0, tag="finial")
		hub = (0.0, -0.95, top + 0.3)
		sails(p, hub, 2.3, 0.62)
		door(p, 0.0, 0.2 - base_r + 0.04, -1, 0.8, 1.45, 0.3, lintel="pale_stone")
		door(p, 0.0, 0.2 - 1.32, -1, 0.6, 1.0, sz + 0.1)
		for z in (1.35, 4.4):
			r = base_r - (base_r - 1.0) * (z - 0.3) / (top - 0.3)
			window(p, r + 0.02, 0.2, z, "x+", 0.3, 0.42, shutters=False)
			window(p, -r - 0.02, 0.2, z, "x-", 0.3, 0.42, shutters=False)
	# Sacks of flour and a cart at the door either way.
	for x, y in ((0.9, -1.45), (1.2, -1.2), (1.05, -1.3)):
		p.lump((0.36, 0.3, 0.42), (x, y, 0.3 if y != -1.3 else 0.62), "cloth", tag="sack")
	p.box((0.6, 0.5, 0.08), (-1.15, -1.45, 0.42), "wood", tag="barrowbed")
	p.cylinder(0.2, 0.06, (-1.15, -1.75, 0.2), "timber", "Y", 8, tag="wheel")
	for t in (-0.2, 0.2):
		p.beam((-1.15 + t, -1.2, 0.42), (-1.15 + t * 1.2, -0.75, 0.55), 0.05, "timber", 0.05)
	p.lump((0.42, 0.34, 0.3), (-1.15, -1.45, 0.6), "cloth", tag="sack")


# The Keep: a stone great hall with its gable to the street and a tall tower behind, under roofs in the owner's colours ----

def pyramid(p, cx, cy, half, base, height, mat, tag="spire"):
	"""A square spire of half width half, sides along x and y."""
	obj = p.cylinder(half * math.sqrt(2.0), height, (cx, cy, base), mat, segments=4, top=0.0, tag=tag)
	obj.data.transform(Matrix.Translation((cx, cy, 0)) @ Matrix.Rotation(math.radians(45), 4, "Z") @ Matrix.Translation((-cx, -cy, 0)))
	return obj


def arch_door(p, x, y, w, h, base):
	"""A double door under a pointed stone arch, in a wall facing -y at y."""
	p.box((w + 0.5, 0.3, h + 0.3), (x, y - 0.05, base + (h + 0.3) / 2), "pale_stone", tag="surround")
	p.box((w, 0.34, h), (x, y - 0.08, base + h / 2), "wood", tag="door")
	p.box((0.06, 0.36, h), (x, y - 0.09, base + h / 2), "timber", tag="doorsplit")
	for i in range(3):
		p.box((w + 0.02, 0.37, 0.08), (x, y - 0.1, base + 0.35 + i * (h - 0.7) / 2), "dark_iron", tag="strap")
	for t in (-1.0, 1.0):
		p.box((w / 2 + 0.35, 0.32, 0.3), (x + t * (w / 4 + 0.05), y - 0.07, base + h + 0.32), "pale_stone", ("Y", t * 32.0), tag="arch")
		p.box((0.08, 0.38, 0.08), (x + t * 0.2, y - 0.12, base + h * 0.5), "gold", tag="ring")
	p.box((0.3, 0.33, 0.36), (x, y - 0.08, base + h + 0.55), "pale_stone", tag="keystone")


def keep(p, tier):
	edge = 3.9
	p.box((edge * 2, edge * 2, 0.4), (0, 0, 0.2), "dark_stone", tag="plinth")
	# The great hall.
	hx = 3.0
	y0, y1 = -3.35, 1.0
	eave = 5.6 if tier == 1 else 6.2
	p.box((hx * 2, y1 - y0, eave - 0.4), (0, (y0 + y1) / 2, 0.4 + (eave - 0.4) / 2), "stone", tag="hall")
	p.box((hx * 2 + 0.16, y1 - y0 + 0.16, 0.5), (0, (y0 + y1) / 2, 0.65), "pale_stone", tag="base")
	p.box((hx * 2 + 0.14, y1 - y0 + 0.14, 0.16), (0, (y0 + y1) / 2, eave - 0.1), "pale_stone", tag="cornice")
	slope = 1.05
	ridge, up = gable_roof_y(p, y0 - 0.35, y1 + 0.2, hx, eave, slope, 0.3, 0.2, "slate")
	p.box((0.26, y1 - y0 + 0.55, 0.18), (0, (y0 + y1) / 2 - 0.07, ridge + up - 0.02), "pale_stone", tag="ridge")
	# The front gable, in stone, with a round window and the banner of the house over the door.
	p.slab_y([(-hx, eave), (hx, eave), (0.0, ridge)], y0 - 0.25, y0, "stone", "gable")
	for t in (-1.0, 1.0):
		p.beam((t * (hx + 0.22), y0 - 0.28, eave - 0.05), (0.0, y0 - 0.28, ridge + 0.2), 0.3, "pale_stone", 0.22)
	# The arms of the house: a great shield on the gable, with swords crossed behind it.
	sz = eave + 1.15
	for t in (-1.0, 1.0):
		p.box((0.12, 0.08, 1.9), (0, y0 - 0.27, sz), "steel", ("Y", t * 38.0), tag="sword")
		p.box((0.42, 0.1, 0.08), (t * 0.62, y0 - 0.28, sz - t * 0.0 + 0.78), "gold", ("Y", t * 38.0), tag="crossguard")
	p.cylinder(0.72, 0.12, (0, y0 - 0.3, sz), "dark_iron", "Y", 14, tag="shieldrim")
	p.cylinder(0.64, 0.14, (0, y0 - 0.32, sz), "team", "Y", 14, tag="shield")
	p.box((0.16, 0.16, 1.15), (0, y0 - 0.4, sz), "dark_team", tag="pale")
	p.box((0.44, 0.18, 0.44), (0, y0 - 0.41, sz), "gold", ("Y", 45.0), tag="device")
	p.box((1.3, 0.06, 1.9), (0, y0 - 0.06, eave - 1.15), "team_cloth", tag="banner")
	p.box((1.3, 0.07, 0.18), (0, y0 - 0.07, eave - 0.3), "dark_team_cloth", tag="band")
	p.box((0.28, 0.07, 1.55), (0, y0 - 0.08, eave - 1.2), "dark_team_cloth", tag="stripe")
	p.box((0.5, 0.08, 0.5), (0, y0 - 0.09, eave - 1.05), "gold", ("Y", 45.0), tag="device")
	p.box((1.5, 0.1, 0.1), (0, y0 - 0.1, eave - 0.18), "dark_iron", tag="bannerrod")
	for t in (-1.0, 1.0):
		p.box((0.34, 0.06, 0.36), (t * 0.46, y0 - 0.06, eave - 2.26), "team_cloth", tag="tail")
	arch_door(p, 0.0, y0, 1.5, 2.5, 0.4)
	for i in range(3):
		p.box((2.6 - 0.3 * i, 0.32, 0.14), (0, y0 - 0.65 + i * 0.3, 0.07 + i * 0.13 + 0.2), "pale_stone", tag="step")
	for t in (-1.0, 1.0):
		lantern(p, t * 1.25, y0 - 0.15, 2.4)
		place(p, props.fire_bowl, (t * 2.2, y0 - 0.55, 0.4), 0.0)
	# Buttresses and tall windows along the sides, slits low on the front.
	for sx in (-1.0, 1.0):
		x = sx * hx
		for y in (-2.6, -0.85, 0.75):
			p.box((0.42, 0.5, eave - 1.0), (x + sx * 0.18, y, 0.4 + (eave - 1.0) / 2), "pale_stone", tag="buttress")
			p.beam((x + sx * 0.39, y, eave - 0.6), (x + sx * 0.05, y, eave - 0.05), 0.5, "pale_stone", 0.36)
		for y in (-1.72, 0.0):
			p.box((0.14, 0.62, 1.7), (x + sx * 0.02, y, 3.2), "pale_stone", tag="windowsurround")
			p.box((0.16, 0.4, 1.45), (x + sx * 0.03, y, 3.2), "window", tag="window")
			p.box((0.18, 0.42, 0.05), (x + sx * 0.04, y, 3.2), "dark_iron", tag="transom")
	for t in (-1.0, 1.0):
		p.box((0.14, 0.12, 0.7), (t * 2.1, y0 - 0.02, 1.9), "hollow", tag="slit")
		p.box((0.6, 0.3, 1.2), (t * 2.1, y0 - 0.05, eave - 1.6), "pale_stone", tag="niche")
		p.box((0.36, 0.32, 0.9), (t * 2.1, y0 - 0.07, eave - 1.7), "window", tag="niche_window")
	# The tower at the back.
	tx, ty, th = 0.0, 2.4, 1.5
	top = {1: 12.2, 2: 14.6, 3: 16.6}[tier]
	p.box((th * 2, th * 2, top - 0.4), (tx, ty, 0.4 + (top - 0.4) / 2), "stone", tag="tower")
	for sx in (-1.0, 1.0):
		for sy in (-1.0, 1.0):
			p.box((0.36, 0.36, top - 0.4), (tx + sx * (th - 0.08), ty + sy * (th - 0.08), 0.4 + (top - 0.4) / 2), "pale_stone", tag="quoin")
	for z in (eave + 0.6, top - 2.6):
		p.box((th * 2 + 0.12, th * 2 + 0.12, 0.16), (tx, ty, z), "pale_stone", tag="string")
	for z in (eave + 1.7, top - 1.4):
		for face, (x, y) in (("y-", (tx, ty - th)), ("x+", (tx + th, ty)), ("x-", (tx - th, ty)), ("y+", (tx, ty + th))):
			if face in ("x+", "x-"):
				s_ = 1.0 if face == "x+" else -1.0
				p.box((0.12, 0.5, 1.0), (x + s_ * 0.02, y, z), "pale_stone", tag="windowsurround")
				p.box((0.14, 0.3, 0.8), (x + s_ * 0.03, y, z), "window" if z > eave + 2 else "hollow", tag="window")
			else:
				s_ = 1.0 if face == "y+" else -1.0
				p.box((0.5, 0.12, 1.0), (x, y + s_ * 0.02, z), "pale_stone", tag="windowsurround")
				p.box((0.3, 0.14, 0.8), (x, y + s_ * 0.03, z), "window" if z > eave + 2 else "hollow", tag="window")
	# Machicolations, battlements, and the roof.
	for i in range(7):
		t = -th + 0.2 + i * (th * 2 - 0.4) / 6
		for x, y in ((tx + t, ty - th - 0.12), (tx + t, ty + th + 0.12), (tx - th - 0.12, ty + t), (tx + th + 0.12, ty + t)):
			p.box((0.2, 0.2, 0.36), (x, y, top - 0.22), "pale_stone", tag="corbel")
	p.box((th * 2 + 0.36, th * 2 + 0.36, 0.3), (tx, ty, top + 0.05), "stone", tag="gallery")
	crenels(p, tx, ty, th + 0.08, top + 0.1)
	roof_h = {1: 2.5, 2: 4.4, 3: 5.8}[tier]
	pyramid(p, tx, ty, th - 0.05, top + 0.2, roof_h, "team_slate")
	spire_top = top + 0.2 + roof_h
	p.cylinder(0.06, 0.5, (tx, ty, spire_top - 0.1), "gold", segments=6, top=0.0, tag="finial")
	if tier == 1:
		# Square towers with battlements at the front corners of the hall.
		for sx in (-1.0, 1.0):
			cx, cy = sx * (hx - 0.05), y0 + 0.3
			h_t = eave + 1.0
			p.box((1.1, 1.1, h_t - 0.4), (cx, cy, 0.4 + (h_t - 0.4) / 2), "stone", tag="corner")
			p.box((0.14, 0.1, 0.6), (cx, cy - 0.57, eave - 1.2), "hollow", tag="slit")
			crenels(p, cx, cy, 0.5, h_t)
	if tier >= 2:
		pennant(p, tx, ty, spire_top - 0.2, spire_top + 1.0)
		# Round turrets at the front corners of the hall.
		for sx in (-1.0, 1.0):
			cx, cy = sx * (hx + 0.05), y0 + 0.05
			h_t = eave + 1.4
			p.cylinder(0.62, h_t - 0.4, (cx, cy, 0.4), "stone", segments=10, tag="turret")
			p.cylinder(0.72, 0.22, (cx, cy, h_t - 0.2), "pale_stone", segments=10, tag="turretband")
			p.cylinder(0.08, 0.6, (cx + sx * 0.6, cy, eave - 1.0), "hollow", "Y", 4, tag="slit")
			p.cylinder(0.78, 1.8 + 0.4 * (tier - 2), (cx, cy, h_t), "team_slate", segments=10, top=0.0, tag="cap")
			p.cylinder(0.05, 0.45, (cx, cy, h_t + 1.75 + 0.4 * (tier - 2)), "gold" if tier == 3 else "dark_iron", segments=6, top=0.0,
				tag="finial")
	if tier == 3:
		p.box((th * 2 - 0.05, th * 2 - 0.05, 0.12), (tx, ty, top + 0.25), "gold", tag="gilding")
		for sx in (-1.0, 1.0):
			for sy in (-1.0, 1.0):
				p.cylinder(0.32, 1.4, (tx + sx * (th + 0.05), ty + sy * (th + 0.05), top + 0.25), "team_slate", segments=8, top=0.0,
					tag="pinnacle")
		for sx in (-1.0, 1.0):
			pennant(p, sx * (hx + 0.05), y0 + 0.05, eave + 3.4, eave + 4.4)


BUILDINGS = {
	"tavern_1": (tavern, 1), "tavern_2": (tavern, 2),
	"market_1": (market, 1), "market_2": (market, 2),
	"smithy_1": (smithy, 1), "smithy_2": (smithy, 2), "smithy_3": (smithy, 3),
	"barracks_1": (barracks, 1), "barracks_2": (barracks, 2), "stable_1": (stable, 1),
	"mill_1": (mill, 1), "mill_2": (mill, 2),
	"keep_1": (keep, 1), "keep_2": (keep, 2), "keep_3": (keep, 3),
}

house.PALETTE.update({
	"apple": ("b23a2a", "PLAIN", False),
	"slate": ("5f6670", "SHINGLES", False),
	"team_slate": ("c8c8c8", "SHINGLES", True),
})


def build(name):
	collection = bpy.data.collections.new(name)
	bpy.context.scene.collection.children.link(collection)
	make, tier = BUILDINGS[name]
	p = Props(name, collection)
	make(p, tier)
	return collection


def export_all(folder):
	"""Builds every building, writes folder/<name>.glb, then lays them out in a row to look at."""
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
	layout(list(BUILDINGS))
	return list(BUILDINGS)


def layout(names):
	x = 0.0
	for name in names:
		for obj in bpy.data.collections[name].objects:
			obj.location.x += x
		x += 9.0 if name.startswith("keep") else 7.0 if name.startswith(("tavern", "barracks", "stable")) else 5.5
