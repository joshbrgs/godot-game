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
	"iron": ("7d858c", "PLAIN", False),
	"dark_iron": ("4b5157", "PLAIN", False),
	"cloth": ("b9ad92", "PLAIN", False),
	"linen": ("dcd8cc", "PLAIN", False),
	"red_cloth": ("8a3a32", "PLAIN", False),
	"green_cloth": ("5b6e45", "PLAIN", False),
	"rope": ("a8956c", "PLAIN", False),
	"hay": ("cfa84a", "THATCH", False),
	"straw": ("b8995a", "THATCH", False),
	"apple": ("a8402f", "PLAIN", False),
	"cabbage": ("7e9a4e", "PLAIN", False),
	"water": ("3e5866", "PLAIN", False),
	"earth": ("5d4a36", "PLAIN", False),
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
		p.box((0.3, 1.36, 0.04), (-0.71 + i * 0.284, 0.0, 1.86), "team" if i % 2 == 0 else "linen", ("X", -8.5), tag="awning")
	for i in range(6):
		p.box((0.29, 0.03, 0.18), (-0.71 + i * 0.284, -0.69, 1.66), "team" if i % 2 == 0 else "linen", tag="valance")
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
	p.box((0.6, 0.04, 1.3), (0.0, -0.42, 2.65), "team", tag="banner")
	p.box((0.6, 0.05, 0.16), (0.0, -0.42, 2.2), "dark_team", tag="stripe")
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


PROPS = {
	"barrels": barrels, "crates": crates, "sacks": sacks, "cart": cart, "bench": bench, "tavern_table": tavern_table,
	"torch_post": torch_post, "fire_bowl": fire_bowl, "signpost": signpost, "well": well, "stall": stall, "hay": hay,
	"log_pile": log_pile, "banner_pole": banner_pole, "paddock": paddock, "training_dummy": training_dummy,
	"weapon_rack": weapon_rack, "washing_line": washing_line,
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
