# Builds the plain House (tiers 1 and 2) in Blender, alone or joined to neighbours along x, for the Skarnhold Blender MCP:
# run it with run_python, then build_house(tier, joined) for each variant. house.blend is saved from it, and each variant
# is exported to art/models/buildings/house/house_<tier>_<joined>.glb and baked to a .res beside it (0 = standing alone).
#
# Joined is a bit mask as in Building._goes_on() and BuildingData.row_models: 1 = the row goes on towards -x, 2 = towards
# +x. On a joined side the walls and roof run to the edge of the 4 m footprint and meet the next home's under a low stone
# coping, so a row reads as one terrace.
#
# Blender axes: x across, -y the front (the game's +z, where the door is), z up. Metres. People are about 1.1 m tall.
import bmesh
import bpy
from mathutils import Matrix, Vector

EDGE = 2.0  # Half the footprint: two cells of 2 m.
FREE = 1.8  # Half width on a side that is not joined.

PALETTE = {
	# name: (hex, surface for shaders/model.gdshader, team colour)
	"plaster": ("d6cfbd", "PLASTER", False),
	"timber": ("4e3724", "WOOD", False),
	"wood": ("7a5735", "WOOD", False),
	"light_wood": ("a07a4c", "WOOD", False),
	"stone": ("85878a", "STONE", False),
	"pale_stone": ("a5a6a3", "STONE", False),
	"dark_stone": ("5d6066", "STONE", False),
	"thatch": ("9c8350", "THATCH", False),
	"old_thatch": ("7f6a42", "THATCH", False),
	"shingles": ("5e4c3b", "SHINGLES", False),
	"hollow": ("1d1a18", "PLAIN", False),
	"ember": ("ffb347", "PLAIN", False),
	# Window glass: glows at night like ember, and model.gdshader leads and glazes it (it tells it by its green).
	"window": ("ffc85a", "PLAIN", False),
	"dark_iron": ("4b5157", "IRON", False),
	"team": ("e6e6e6", "PLAIN", True),
	"dark_team": ("b4b4b4", "PLAIN", True),
	"team_cloth": ("e6e6e6", "CLOTH", True),
	"dark_team_cloth": ("b4b4b4", "CLOTH", True),
}


def material(name):
	found = bpy.data.materials.get(name)
	if found:
		return found
	hex_colour, surface, team = PALETTE[name]
	m = bpy.data.materials.new(name)
	rgb = [int(hex_colour[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
	srgb = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in rgb]
	m.diffuse_color = (*srgb, 1.0)
	m.use_nodes = True
	bsdf = m.node_tree.nodes.get("Principled BSDF")
	bsdf.inputs["Base Color"].default_value = (*srgb, 1.0)
	bsdf.inputs["Roughness"].default_value = 0.9
	m["skarnhold_surface"] = surface
	if team:
		m["skarnhold_team"] = True
	return m


class House:
	def __init__(self, name, collection):
		self.name = name
		self.collection = collection
		self.count = 0

	def _object(self, bm, mat, tag):
		self.count += 1
		mesh = bpy.data.meshes.new(f"{self.name}_{tag}")
		bm.to_mesh(mesh)
		bm.free()
		mesh.materials.append(material(mat))
		obj = bpy.data.objects.new(f"{self.name}_{tag}_{self.count:03d}", mesh)
		self.collection.objects.link(obj)
		return obj

	def box(self, size, centre, mat, rotate=None, tag="box"):
		"""size (x, y, z); centre of the box; rotate (axis, degrees) about the centre."""
		bm = bmesh.new()
		bmesh.ops.create_cube(bm, size=1.0)
		frame = Matrix.Translation(Vector(centre))
		if rotate:
			frame = frame @ Matrix.Rotation(rotate[1] * 3.14159265 / 180.0, 4, rotate[0])
		frame = frame @ Matrix.Diagonal((*size, 1.0))
		bmesh.ops.transform(bm, matrix=frame, verts=bm.verts)
		return self._object(bm, mat, tag)

	def beam(self, a, b, thick, mat, depth=None):
		"""A square beam from point a to point b."""
		a, b = Vector(a), Vector(b)
		length = (b - a).length
		bm = bmesh.new()
		bmesh.ops.create_cube(bm, size=1.0)
		axis = (b - a).normalized()
		turn = Vector((0, 0, 1)).rotation_difference(axis).to_matrix().to_4x4()
		frame = Matrix.Translation((a + b) / 2.0) @ turn @ Matrix.Diagonal((thick, depth or thick, length, 1.0))
		bmesh.ops.transform(bm, matrix=frame, verts=bm.verts)
		return self._object(bm, mat, "beam")

	def prism(self, profile, x0, x1, mat, tag="prism"):
		"""A profile of (y, z) points, counter-clockwise seen from +x, run along x from x0 to x1."""
		bm = bmesh.new()
		near = [bm.verts.new((x0, y, z)) for y, z in profile]
		far = [bm.verts.new((x1, y, z)) for y, z in profile]
		bm.faces.new(list(reversed(near)))
		bm.faces.new(far)
		n = len(profile)
		for i in range(n):
			j = (i + 1) % n
			bm.faces.new((near[i], near[j], far[j], far[i]))
		bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
		return self._object(bm, mat, tag)

	def slab_y(self, profile, y0, y1, mat, tag="slab"):
		"""A profile of (x, z) points, run along y from y0 to y1."""
		bm = bmesh.new()
		near = [bm.verts.new((x, y0, z)) for x, z in profile]
		far = [bm.verts.new((x, y1, z)) for x, z in profile]
		bm.faces.new(near)
		bm.faces.new(list(reversed(far)))
		n = len(profile)
		for i in range(n):
			j = (i + 1) % n
			bm.faces.new((near[i], far[i], far[j], near[j]))
		bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
		return self._object(bm, mat, tag)


# Pieces shared by both tiers ---------------------------------------------------------------------------------------------

def roof(h, left, right, half_y, eave, slope, over_eave, over_gable, thick, mat, joined):
	"""Two slabs meeting at a ridge along x. Ends flush with the footprint on a joined side."""
	x0 = -EDGE if joined & 1 else left - over_gable
	x1 = EDGE if joined & 2 else right + over_gable
	run = half_y + over_eave
	ridge = eave + half_y * slope
	low = ridge - run * slope
	up = thick * (1.0 + slope * slope) ** 0.5
	for side in (-1.0, 1.0):
		pts = [(0.0, ridge), (side * run, low), (side * run, low + up), (0.0, ridge + up)]
		if side > 0:
			pts.reverse()
		h.prism(pts, x0, x1, mat, "roof")
	return x0, x1, ridge, up


def party_wall(h, side, half_y, eave, slope, up):
	"""Where the row goes on: a low stone coping over the end of the roof, so that each home in a row can still be told apart.
	Rows only join homes of the same tier, so the roofs meet without a gap below it."""
	ridge = eave + half_y * slope
	top = up + 0.08
	x = side * (EDGE - 0.1)
	for s in (-1.0, 1.0):
		a = Vector((x, s * (half_y + 0.02), eave + top - 0.02 * slope))
		b = Vector((x, 0.0, ridge + top))
		h.beam(a, b, 0.2, "stone", 0.12)
	h.box((0.24, 0.24, 0.2), (x, 0.0, ridge + top + 0.04), "stone", tag="kneeler")


def window(h, x, y, z, facing, w=0.5, hgt=0.6, shutters=True):
	"""A lit window in a wall facing -y (facing=-1) or +y, or along x when facing is 'x+'/'x-': leaded glass set back in
	a frame of jambs and a head under a lintel, a cross of mullion and transom, a sill with a drip, and plank shutters on
	iron hinges."""
	along_x = facing not in ("x+", "x-")
	out = facing if along_x else (1.0 if facing == "x+" else -1.0)

	def put(size, at, mat, tag):
		"""size and at are (along the wall, out of it, up); out is from the wall's face."""
		if along_x:
			h.box((size[0], size[1], size[2]), (x + at[0], y + out * at[1], z + at[2]), mat, tag=tag)
		else:
			h.box((size[1], size[0], size[2]), (x + out * at[1], y + at[0], z + at[2]), mat, tag=tag)

	put((w + 0.04, 0.08, hgt + 0.04), (0.0, -0.01, 0.0), "window", "glass")
	put((w + 0.24, 0.12, 0.09), (0.0, 0.05, hgt / 2 + 0.045), "timber", "head")
	for s in (-1.0, 1.0):
		put((0.09, 0.12, hgt + 0.1), (s * (w / 2 + 0.045), 0.05, 0.0), "timber", "jamb")
	put((w + 0.02, 0.05, 0.045), (0.0, 0.035, 0.0), "timber", "transom")
	put((0.045, 0.05, hgt + 0.02), (0.0, 0.035, 0.0), "timber", "mullion")
	put((w + 0.44, 0.16, 0.13), (0.0, 0.07, hgt / 2 + 0.16), "timber", "lintel")
	put((w + 0.34, 0.17, 0.06), (0.0, 0.09, -hgt / 2 - 0.07), "timber", "sill")
	put((w + 0.3, 0.03, 0.035), (0.0, 0.17, -hgt / 2 - 0.115), "timber", "drip")
	# Windows on the ends have no room for shutters beside them.
	if shutters and along_x:
		board = (w / 2 + 0.04) / 2
		for s in (-1.0, 1.0):
			middle = s * (w * 0.75 + 0.14)
			for k in (-0.5, 0.5):
				put((board - 0.012, 0.045, hgt + 0.06), (middle + k * board, 0.07, 0.0), "team", "shutter")
			for zz in (-hgt * 0.3, hgt * 0.3):
				put((board * 2, 0.025, 0.07), (middle, 0.1, zz), "timber", "ledge")
				put((board * 1.6, 0.02, 0.03), (middle - s * board * 0.35, 0.115, zz), "dark_iron", "hinge")
			put((0.03, 0.03, 0.03), (middle - s * board * 0.85, 0.12, -hgt * 0.3), "dark_iron", "pin")


def door(h, x, y, facing, w, hgt, base, lintel="timber"):
	h.box((w + 0.26, 0.14, hgt + 0.16), (x, y + facing * 0.02, base + (hgt + 0.16) / 2), "timber", tag="doorframe")
	h.box((w, 0.16, hgt), (x, y + facing * 0.03, base + hgt / 2), "wood", tag="door")
	for i in range(3):
		h.box((w + 0.02, 0.18, 0.06), (x, y + facing * 0.035, base + 0.25 + i * (hgt - 0.5) / 2), "timber", tag="ledge")
	h.box((0.06, 0.2, 0.06), (x + w * 0.32, y + facing * 0.04, base + hgt * 0.5), "dark_stone", tag="handle")
	h.box((w + 0.5, 0.24, 0.16), (x, y + facing * 0.04, base + hgt + 0.16), lintel, tag="lintel")
	h.box((w + 0.4, 0.5, 0.1), (x, y + facing * 0.3, 0.05 + base * 0.0), "pale_stone", tag="step")


def chimney(h, x, y, bottom, top):
	h.box((0.6, 0.6, top - bottom), (x, y, (top + bottom) / 2), "dark_stone", tag="chimney")
	h.box((0.72, 0.72, 0.12), (x, y, top - 0.25), "pale_stone", tag="chimneyband")
	h.box((0.7, 0.7, 0.1), (x, y, top + 0.05), "pale_stone", tag="chimneycap")
	h.box((0.34, 0.34, 0.1), (x, y, top + 0.02), "hollow", tag="flue")


def woodpile(h, x, y, length):
	h.box((length, 0.45, 0.06), (x, y, 0.03), "timber", tag="woodbase")
	rows = 3
	for r in range(rows):
		n = int(length / 0.16)
		for i in range(n - r):
			cx = x - length / 2 + 0.08 + (i + r * 0.5) * 0.16
			h.box((0.14, 0.42, 0.14), (cx, y, 0.13 + r * 0.13), "light_wood" if (i + r) % 3 else "wood", tag="log")
	h.box((length + 0.2, 0.5, 0.06), (x, y, 0.62), "shingles", ("X", 12.0), tag="woodroof")


# Tier 1: a timber-framed cottage under a steep thatch -------------------------------------------------------------------

def cottage(h, joined):
	left = -EDGE if joined & 1 else -FREE
	right = EDGE if joined & 2 else FREE
	half_y = 1.55
	plinth = 0.45
	eave = 2.35
	slope = 1.3
	mid = (left + right) / 2.0
	width = right - left

	grow_l = 0.0 if joined & 1 else 0.06
	grow_r = 0.0 if joined & 2 else 0.06
	h.box((width + grow_l + grow_r, half_y * 2 + 0.12, plinth), (mid + (grow_r - grow_l) / 2, 0, plinth / 2), "stone", tag="plinth")
	h.box((width, half_y * 2, eave - plinth), (mid, 0, (eave + plinth) / 2), "plaster", tag="walls")

	# The frame on the long walls: sill, rail, plate, posts and braces.
	posts = []
	n = max(2, round(width / 0.95))
	for i in range(n + 1):
		x = left + width * i / n
		end = (i == 0 and joined & 1) or (i == n and joined & 2)
		if not end:
			posts.append(x)
	for side in (-1.0, 1.0):
		y = side * (half_y + 0.03)
		h.box((width, 0.12, 0.18), (mid, y, plinth + 0.09), "timber", tag="sill")
		h.box((width, 0.12, 0.14), (mid, y, 1.45), "timber", tag="rail")
		h.box((width + (0 if joined & 2 else 0.1) + (0 if joined & 1 else 0.1), 0.14, 0.2), (mid, y, eave - 0.1), "timber", tag="plate")
		for x in posts:
			corner = abs(abs(x) - FREE) < 0.01 and abs(x) > 1.0
			h.box((0.2 if corner else 0.14, 0.12 if not corner else 0.2, eave - plinth), (x, y, (eave + plinth) / 2), "timber", tag="post")
		# Braces in the end bays that are not joined.
		if not joined & 1:
			h.beam((left + 0.1, y, plinth + 0.15), (left + width / n - 0.05, y, 1.4), 0.1, "timber", 0.12)
		if not joined & 2:
			h.beam((right - 0.1, y, plinth + 0.15), (right - width / n + 0.05, y, 1.4), 0.1, "timber", 0.12)

	x0, x1, ridge, up = roof(h, left, right, half_y, eave, slope, 0.4, 0.2, 0.32, "thatch", joined)
	# A bound ridge of older thatch, and a fringe along the eaves.
	h.box((x1 - x0 + 0.04, 0.42, 0.42), ((x0 + x1) / 2, 0, ridge + up - 0.04), "old_thatch", ("X", 45.0), tag="ridge")
	run = half_y + 0.4
	for side in (-1.0, 1.0):
		h.box((x1 - x0, 0.16, 0.22), ((x0 + x1) / 2, side * (run - 0.04), ridge - run * slope + 0.12), "old_thatch", tag="fringe")

	# Gable ends: plaster triangles with a king post and collar, or party walls.
	for end, s in ((2, 1.0), (1, -1.0)):
		x = right if s > 0 else left
		if joined & end:
			party_wall(h, s, half_y, eave, slope, up)
			continue
		tri = [(-half_y, eave), (half_y, eave), (0.0, ridge)]
		h.prism(tri, min(x, x - s * 0.2), max(x, x - s * 0.2), "plaster", "gable")
		fx = x + s * 0.03
		h.box((0.12, 0.16, ridge - eave - 0.1), (fx, 0, (ridge + eave) / 2 - 0.05), "timber", tag="kingpost")
		h.box((0.12, half_y * 1.1, 0.14), (fx, 0, eave + (ridge - eave) * 0.45), "timber", tag="collar")
		for t in (-1.0, 1.0):
			h.beam((fx, t * half_y * 0.95, eave + 0.05), (fx, t * 0.1, eave + (ridge - eave) * 0.45), 0.1, "timber", 0.12)
		# Barge boards under the thatch edge.
		for t in (-1.0, 1.0):
			h.beam((x + s * 0.17, t * (half_y + 0.4), eave - 0.4 * slope + 0.05), (x + s * 0.3, 0.0, ridge + 0.05), 0.08, "timber", 0.24)
		window(h, x + s * 0.02, 0.0, 1.35, "x+" if s > 0 else "x-", 0.45, 0.55)
		h.box((0.14, 0.16, eave - plinth), (x + s * 0.03, -half_y + 0.08, (eave + plinth) / 2), "timber", tag="cornerpost")
		h.box((0.14, 0.16, eave - plinth), (x + s * 0.03, half_y - 0.08, (eave + plinth) / 2), "timber", tag="cornerpost")
		h.box((0.12, half_y * 2, 0.14), (x + s * 0.03, 0, 1.45), "timber", tag="endrail")

	# Front: door, windows, a lantern; back: chimney and a woodpile.
	front = -half_y - 0.03
	door_x = mid - width * 0.18
	door(h, door_x, front, -1, 0.78, 1.55, plinth - 0.05)
	window(h, mid + width * 0.24, front, 1.5, -1)
	h.box((0.06, 0.3, 0.06), (door_x + 0.62, front - 0.15, 1.95), "timber", tag="lanternarm")
	h.box((0.16, 0.16, 0.22), (door_x + 0.62, front - 0.3, 1.82), "ember", tag="lantern")
	window(h, mid - width * 0.2, half_y + 0.03, 1.5, 1)
	chimney(h, mid + width * 0.25, half_y * 0.45, eave - 0.3, ridge + 0.75)
	woodpile(h, mid - 0.1, half_y + 0.22, min(width - 0.6, 2.0))


# Tier 2: a longhouse with a stone ground floor and a jettied timber storey ----------------------------------------------

def longhouse(h, joined):
	left = -EDGE if joined & 1 else -FREE
	right = EDGE if joined & 2 else FREE
	mid = (left + right) / 2.0
	width = right - left
	ground_y = 1.42
	upper_y = 1.7
	floor_z = 2.15
	eave = 3.85
	slope = 1.05

	# Stone ground floor, with dressed corners.
	h.box((width, ground_y * 2, floor_z), (mid, 0, floor_z / 2), "stone", tag="ground")
	h.box((width + 0.06, ground_y * 2 + 0.06, 0.3), (mid, 0, 0.15), "dark_stone", tag="footing")
	for end, s in ((2, 1.0), (1, -1.0)):
		if joined & end:
			continue
		x = right if s > 0 else left
		for t in (-1.0, 1.0):
			for k in range(5):
				long_x = k % 2 == 0
				h.box((0.42 if long_x else 0.26, 0.26 if long_x else 0.42, 0.36),
					(x - s * (0.17 if long_x else 0.1), t * (ground_y - (0.1 if long_x else 0.17)), 0.3 + 0.18 + k * 0.38),
					"pale_stone", tag="quoin")

	# Joists poke out under the jetty, front and back, and a beam carries the storey above.
	n = max(3, round(width / 0.5))
	for side in (-1.0, 1.0):
		for i in range(n):
			x = left + width * (i + 0.5) / n
			h.box((0.14, upper_y - ground_y + 0.08, 0.16), (x, side * (ground_y + (upper_y - ground_y) / 2), floor_z - 0.06), "timber", tag="joist")
	h.box((width, upper_y * 2, 0.18), (mid, 0, floor_z + 0.09), "timber", tag="floor")

	# The timber storey: plaster panels, studs and crossed braces.
	h.box((width, upper_y * 2, eave - floor_z - 0.18), (mid, 0, (eave + floor_z + 0.18) / 2), "plaster", tag="upper")
	bays = max(2, round(width / 1.25))
	for side in (-1.0, 1.0):
		y = side * (upper_y + 0.03)
		h.box((width, 0.13, 0.16), (mid, y, floor_z + 0.26), "timber", tag="sill")
		h.box((width, 0.13, 0.18), (mid, y, eave - 0.09), "timber", tag="plate")
		for i in range(bays + 1):
			x = left + width * i / bays
			if (i == 0 and joined & 1) or (i == bays and joined & 2):
				continue
			h.box((0.16, 0.13, eave - floor_z - 0.3), (x, y, (eave + floor_z + 0.18) / 2), "timber", tag="stud")
		for i in range(bays):
			a, b = left + width * i / bays + 0.1, left + width * (i + 1) / bays - 0.1
			lo, hi = floor_z + 0.34, eave - 0.18
			if side > 0 or i % 2 == 0:
				h.beam((a, y, lo), (b, y, hi), 0.1, "timber", 0.12)
				h.beam((b, y, lo), (a, y, hi), 0.1, "timber", 0.12)

	x0, x1, ridge, up = roof(h, left, right, upper_y, eave, slope, 0.28, 0.2, 0.2, "shingles", joined)
	h.box((x1 - x0 + 0.02, 0.26, 0.26), ((x0 + x1) / 2, 0, ridge + up - 0.02), "timber", ("X", 45.0), tag="ridge")

	for end, s in ((2, 1.0), (1, -1.0)):
		x = right if s > 0 else left
		if joined & end:
			party_wall(h, s, upper_y, eave, slope, up)
			continue
		tri = [(-upper_y, eave), (upper_y, eave), (0.0, ridge)]
		h.prism(tri, min(x, x - s * 0.2), max(x, x - s * 0.2), "plaster", "gable")
		fx = x + s * 0.04
		# The end of the storey: posts and a cross, and boards up the gable.
		for t in (-1.0, 1.0):
			h.box((0.16, 0.16, eave - floor_z - 0.18), (fx, t * (upper_y - 0.08), (eave + floor_z + 0.18) / 2), "timber", tag="cornerpost")
		h.box((0.13, upper_y * 2, 0.16), (fx, 0, floor_z + 0.26), "timber", tag="endsill")
		h.box((0.13, upper_y * 2, 0.18), (fx, 0, eave - 0.09), "timber", tag="endplate")
		for k in range(-2, 3):
			yk = k * upper_y * 0.36
			top = ridge - abs(yk) * slope - 0.12
			h.box((0.06, 0.16, top - eave), (fx, yk, (top + eave) / 2), "timber", tag="gableboard")
		window(h, x + s * 0.02, 0.0, floor_z + 0.95, "x+" if s > 0 else "x-", 0.6, 0.6)
		window(h, x + s * 0.02, 0.0, 1.15, "x+" if s > 0 else "x-", 0.4, 0.5)
		# Carved barge boards that cross above the ridge, ending in horns.
		bx = x + s * 0.16
		for t in (-1.0, 1.0):
			low = Vector((bx, t * (upper_y + 0.28), eave - 0.28 * slope + 0.1))
			cross = Vector((bx, -t * 0.4, ridge + up + 0.4 * slope + 0.05))
			h.beam(low, cross, 0.08, "light_wood", 0.26)
			h.beam(cross, cross + Vector((0, -t * 0.1, 0.3)), 0.09, "light_wood", 0.2)

	# Front: a door under a small porch roof, windows with shutters, and a banner in the owner's colour.
	front = -ground_y - 0.03
	door_x = mid - width * 0.15
	door(h, door_x, front, -1, 0.85, 1.65, 0.3, "pale_stone")
	h.box((1.5, 0.1, 0.08), (door_x, front - 0.05, 2.0), "timber", tag="porchbeam")
	for s in (-1.0, 1.0):
		h.box((0.12, 0.12, 2.0), (door_x + s * 0.7, front - 0.44, 1.0), "timber", tag="porchpost")
		h.beam((door_x + s * 0.7, front - 0.44, 1.6), (door_x + s * 0.7, front - 0.05, 2.0), 0.09, "timber", 0.09)
	for s in (-1.0, 1.0):
		h.box((0.86, 0.56, 0.08), (door_x + s * 0.4, front - 0.28, 2.12 + 0.14), "shingles", ("Y", -s * 22.0), tag="porchroof")
	window(h, mid + width * 0.25, front, 1.25, -1, 0.5, 0.55)
	for x in (mid - width * 0.18, mid + width * 0.27):
		window(h, x, -upper_y - 0.03, floor_z + 0.95, -1, 0.5, 0.6)
	banner_x = mid - width * 0.45 if not joined & 1 else mid - width * 0.42
	h.box((0.06, 0.6, 0.06), (banner_x, -upper_y - 0.3, eave - 0.3), "timber", tag="bannerpole")
	h.box((0.5, 0.04, 1.1), (banner_x, -upper_y - 0.55, eave - 0.9), "team_cloth", tag="banner")
	h.box((0.5, 0.05, 0.14), (banner_x, -upper_y - 0.55, eave - 1.25), "dark_team_cloth", tag="bannerstripe")
	# Back: chimney and a lean-to over a woodpile.
	chimney(h, mid + width * 0.22, upper_y * 0.4, eave - 0.3, ridge + 0.6)
	window(h, mid - width * 0.1, upper_y + 0.03, floor_z + 0.95, 1, 0.5, 0.6)
	woodpile(h, mid - width * 0.05, ground_y + 0.28, min(width - 0.8, 2.2))


def build_house(tier, joined, collection_name=None):
	"""Builds one variant into its own collection, and returns the collection."""
	name = collection_name or f"house_{tier}_{joined}"
	old = bpy.data.collections.get(name)
	if old:
		for obj in list(old.objects):
			bpy.data.objects.remove(obj, do_unlink=True)
	else:
		old = bpy.data.collections.new(name)
		bpy.context.scene.collection.children.link(old)
	h = House(name, old)
	(cottage if tier == 1 else longhouse)(h, joined)
	return old


def export_all(folder):
	"""Builds every variant, writes each to folder/house_<tier>_<joined>.glb, then lays them out side by side to look at.
	Bake them afterwards with tools/bake_blender_model.gd."""
	import contextlib
	import io

	for obj in list(bpy.data.objects):
		bpy.data.objects.remove(obj, do_unlink=True)
	for collection in list(bpy.data.collections):
		bpy.data.collections.remove(collection)
	for mesh in list(bpy.data.meshes):
		bpy.data.meshes.remove(mesh)
	window = bpy.context.window_manager.windows[0] if bpy.context.window_manager.windows else None
	made = []
	for tier in (1, 2):
		for joined in range(4):
			collection = build_house(tier, joined)
			for obj in bpy.data.objects:
				obj.select_set(False)
			for obj in collection.objects:
				obj.select_set(True)
			with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
				with bpy.context.temp_override(window=window) if window else contextlib.nullcontext():
					bpy.ops.export_scene.gltf(filepath=f"{folder}/{collection.name}.glb", export_format="GLB",
						use_selection=True, export_apply=True, export_yup=True, export_animations=False, export_extras=True)
			made.append(collection.name)
	for obj in bpy.data.objects:
		obj.select_set(False)
	for i, name in enumerate(made):
		for obj in bpy.data.collections[name].objects:
			obj.location.x += (i % 4) * 6.0
			obj.location.y += (i // 4) * 8.0
	return made
