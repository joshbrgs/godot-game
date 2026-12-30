# Armour that the people with bones wear up close, one outfit for each piece of armour in data/gear, and each people's
# own cut of some. Run headless:
#   blender -b --python art/blender/outfits.py -- <folder of the project> [names...]
# It writes art/people/outfits/<name>.glb: the mannequin's skeleton and the outfit, weighted to it like the body, so
# that it bends as they walk and fight. tools/bake_outfit.gd then makes the mesh that the game draws.
#
# Each piece is its own clean shape: a shell around the body, made from rings that are measured off the mannequin
# and then kept to their broad shape (the first few harmonics around, smoothed along), so that no muscle or seam of
# the body shows through it. Then it is given a thickness and bevelled edges, and its weights: from the nearest part
# of the body, or all on one bone for what is stiff (bracers, greaves), or between the hips and thighs for skirts.
#
# The mannequin stands in a T-pose, facing -y, arms along x, 1.83 m tall: shoulders at z 1.44, elbows at x 0.47,
# wrists at x 0.74, waist at z 0.93, knees at z 0.53. +x is its left. Angles go round from the front (0) to +x.
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

MANNEQUIN = "art/people/animations/ual/UAL1_Standard.glb"
OUT = "art/people/outfits"

PALETTE = {
	# name: (hex, surface for shaders/model.gdshader, team colour, dyed in the colour of their clothes)
	"dyed": ("ffffff", "CLOTH", False, True),
	"quilt": ("a8875a", "CLOTH", False, False),
	"rags": ("6b5a44", "CLOTH", False, False),
	"leather": ("6a4529", "LEATHER", False, False),
	"dark_leather": ("3a281b", "LEATHER", False, False),
	"hide": ("7a5a3a", "LEATHER", False, False),
	"fur": ("8a7356", "FUR", False, False),
	"dark_fur": ("4a3a2c", "FUR", False, False),
	"rope": ("9a8458", "ROPE", False, False),
	"mail": ("8a8e94", "MAIL", False, False),
	"old_mail": ("5f5c55", "MAIL", False, False),
	"plate": ("b4b8be", "IRON", False, False),
	"dark_plate": ("5e5a54", "IRON", False, False),
	"brass": ("b08a3e", "IRON", False, False),
}

# Around each ring, and how much of its shape is kept.
AROUND = 32
HARMONICS = 4
# Metres between rings when measuring.
STEP = 0.015


def material(name):
	found = bpy.data.materials.get(name)
	if found:
		return found
	hex_colour, surface, team, dyed = PALETTE[name]
	m = bpy.data.materials.new(name)
	rgb = [int(hex_colour[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
	srgb = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in rgb]
	m.diffuse_color = (*srgb, 1.0)
	m.use_nodes = True
	m.node_tree.nodes.get("Principled BSDF").inputs["Base Color"].default_value = (*srgb, 1.0)
	m["skarnhold_surface"] = surface
	if team:
		m["skarnhold_team"] = True
	if dyed:
		m["skarnhold_dyed"] = True
	return m


def _apply(obj, kind, **settings):
	bpy.context.view_layer.objects.active = obj
	modifier = obj.modifiers.new(kind.lower(), kind)
	for key, value in settings.items():
		setattr(modifier, key, value)
	bpy.ops.object.modifier_apply(modifier=modifier.name)


def _only(obj):
	for each in bpy.context.selected_objects:
		each.select_set(False)
	obj.select_set(True)
	bpy.context.view_layer.objects.active = obj


def _copy(body):
	whole = body.copy()
	whole.data = body.data.copy()
	whole.modifiers.clear()
	whole.parent = None
	whole.matrix_world = body.matrix_world
	bpy.context.collection.objects.link(whole)
	return whole


def _weigh(obj, body):
	"""Weights from the nearest part of the body, at most four bones for each point, as Godot wants."""
	_only(obj)
	obj.vertex_groups.clear()
	for group in body.vertex_groups:
		obj.vertex_groups.new(name=group.name)
	transfer = obj.modifiers.new("weights", "DATA_TRANSFER")
	transfer.object = body
	transfer.use_vert_data = True
	transfer.data_types_verts = {"VGROUP_WEIGHTS"}
	transfer.vert_mapping = "POLYINTERP_NEAREST"
	transfer.layers_vgroup_select_src = "ALL"
	transfer.layers_vgroup_select_dst = "NAME"
	bpy.ops.object.modifier_apply(modifier=transfer.name)
	_tidy(obj)


def _tidy(obj):
	_only(obj)
	bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
	bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)


def _weigh_by(obj, bones):
	obj.vertex_groups.clear()
	for v in obj.data.vertices:
		for name, weight in bones(v.co).items():
			group = obj.vertex_groups.get(name) or obj.vertex_groups.new(name=name)
			group.add([v.index], weight, "REPLACE")
	_tidy(obj)


class Body:
	"""The mannequin, smooth and closed, to measure and to take weights from."""

	def __init__(self, mesh):
		dense = _copy(mesh)
		_only(dense)
		_apply(dense, "REMESH", mode="VOXEL", voxel_size=0.008)
		self.points = [dense.matrix_world @ v.co for v in dense.data.vertices]
		bpy.data.objects.remove(dense, do_unlink=True)
		self.weights = _copy(mesh)
		_only(self.weights)
		_apply(self.weights, "REMESH", mode="VOXEL", voxel_size=0.012)
		_apply(self.weights, "SMOOTH", factor=0.5, iterations=3)
		_apply(self.weights, "DECIMATE", ratio=min(1.0, 4000 / len(self.weights.data.polygons)))
		_weigh(self.weights, mesh)
		self._frames = {}

	def frame(self, name):
		if name not in self._frames:
			self._frames[name] = FRAMES[name](self)
		return self._frames[name]


class Frame:
	"""Rings around a line through the body: at each s along it, the radius at each angle around, in the broad shape of
	the body there. place(s, a, out) is the point that far out from the body at s, a. Past either end the rings stay
	as they are there, and go on along the line."""

	def __init__(self, points, start, end, line, across, front, harmonics=HARMONICS, keep=lambda p: True):
		self.start, self.end, self.line, self.across, self.front = start, end, line, across, front
		count = int((end - start) / STEP) + 1
		self.s = [start + i * (end - start) / (count - 1) for i in range(count)]
		slabs = [[] for _ in self.s]
		for p in points:
			if not keep(p):
				continue
			i = round((self.along(p) - start) / (end - start) * (count - 1))
			if 0 <= i < count:
				slabs[i].append(p)
		# The middle of each ring: halfway across what is there, smoothed along.
		centres = []
		for i, slab in enumerate(slabs):
			middle = line(self.s[i])
			if slab:
				u = [(p - middle).dot(across) for p in slab]
				v = [(p - middle).dot(front) for p in slab]
				middle = middle + across * (min(u) + max(u)) / 2 + front * (min(v) + max(v)) / 2
			centres.append(middle)
		self.centres = _smooth(centres, 3)
		rings = []
		for i, slab in enumerate(slabs):
			far = [0.0] * AROUND
			for p in slab:
				d = p - self.centres[i]
				u, v = d.dot(across), d.dot(front)
				j = int((math.atan2(u, v) % math.tau) / math.tau * AROUND + 0.5) % AROUND
				far[j] = max(far[j], math.hypot(u, v))
			rings.append(_low_pass(_fill(far), harmonics) if any(far) else None)
		known = [i for i, r in enumerate(rings) if r is not None]
		rings = [rings[min(known, key=lambda k: abs(k - i))] if r is None else r for i, r in enumerate(rings)]
		self.rings = _smooth(rings, 2)

	def along(self, p):
		return p.z

	def _at(self, s):
		t = min(max((s - self.start) / (self.end - self.start), 0.0), 1.0) * (len(self.s) - 1)
		i = min(int(t), len(self.s) - 2)
		return i, t - i

	def radius(self, s, a):
		i, f = self._at(s)
		j = (a % math.tau) / math.tau * AROUND
		k = int(j) % AROUND
		g = j - int(j)

		def at(ring):
			return ring[k] * (1 - g) + ring[(k + 1) % AROUND] * g
		return at(self.rings[i]) * (1 - f) + at(self.rings[i + 1]) * f

	def centre(self, s):
		i, f = self._at(s)
		kept = min(max(s, self.start), self.end)
		return self.centres[i].lerp(self.centres[i + 1], f) + (self.line(s) - self.line(kept))

	def place(self, s, a, out):
		return self.centre(s) + (self.across * math.sin(a) + self.front * math.cos(a)) * (self.radius(s, a) + out)


class Arm(Frame):
	"""Rings along an arm: s is how far out along x, on the side of [param side] (1 for the left)."""

	def __init__(self, points, side):
		self.side = side
		super().__init__(points, 0.15, 0.75, lambda s: Vector((side * s, 0.067, 1.441)), Vector((0, 0, 1)),
			Vector((0, -1, 0)), keep=lambda p: p.x * side > 0.13 and p.z > 1.25)

	def along(self, p):
		return p.x * self.side


def _fill(ring):
	"""Angles where nothing was found take the radius of the found ones on either side."""
	known = [i for i, r in enumerate(ring) if r > 0]
	out = list(ring)
	for i, r in enumerate(ring):
		if r <= 0:
			before = max((k for k in known if k <= i), default=known[-1] - AROUND)
			after = min((k for k in known if k >= i), default=known[0] + AROUND)
			f = (i - before) / max(after - before, 1)
			out[i] = ring[before % AROUND] * (1 - f) + ring[after % AROUND] * f
	return out


def _low_pass(ring, harmonics):
	n = len(ring)
	out = [sum(ring) / n] * n
	for h in range(1, harmonics + 1):
		c = sum(r * math.cos(math.tau * h * i / n) for i, r in enumerate(ring)) * 2 / n
		s = sum(r * math.sin(math.tau * h * i / n) for i, r in enumerate(ring)) * 2 / n
		for i in range(n):
			out[i] += c * math.cos(math.tau * h * i / n) + s * math.sin(math.tau * h * i / n)
	return out


def _smooth(values, passes):
	for _ in range(passes):
		mixed = []
		for i in range(len(values)):
			a, b, c = values[max(i - 1, 0)], values[i], values[min(i + 1, len(values) - 1)]
			mixed.append([(x + 2 * y + z) / 4 for x, y, z in zip(a, b, c)] if isinstance(b, list) else (a + b * 2 + c) / 4)
		values = mixed
	return values


FRAMES = {
	# Hips, trunk, neck and head: s is the height. Below the hips it hangs as they are, for skirts.
	"trunk": lambda body: Frame(body.points, 0.95, 1.86, lambda s: Vector((0, 0, s)), Vector((1, 0, 0)), Vector((0, -1, 0)),
		keep=lambda p: abs(p.x) < (0.168 if p.z > 1.3 else 0.21)),
	"left_leg": lambda body: Frame(body.points, 0.08, 0.9, lambda s: Vector((0.089, 0.01, s)), Vector((1, 0, 0)),
		Vector((0, -1, 0)), harmonics=3, keep=lambda p: p.x > 0.015 and p.z < 0.93),
	"right_leg": lambda body: Frame(body.points, 0.08, 0.9, lambda s: Vector((-0.089, 0.01, s)), Vector((-1, 0, 0)),
		Vector((0, -1, 0)), harmonics=3, keep=lambda p: p.x < -0.015 and p.z < 0.93),
	"left_arm": lambda body: Arm(body.points, 1),
	"right_arm": lambda body: Arm(body.points, -1),
}

SIDES = (("left", "_l"), ("right", "_r"))
WAIST = 0.97


def shell(body, frame, bottom, top, out, colour, thickness=0.008, around=(-math.pi, math.pi), keep=None, cap=False,
		rows=None, bevel=0.002, bones=None):
	"""A shell around frame from s = bottom(a) to top(a), out(s, a) metres off the body, over the angles around
	(a pair, from the front towards +x), without the faces where keep(s, a) is false. bones(point) gives its weights
	as {bone: weight}; else they come from the nearest part of the body.

	Its texture is unrolled: metres around it, and along it, with the seam at the back."""
	bottom = bottom if callable(bottom) else (lambda a, b=bottom: b)
	top = top if callable(top) else (lambda a, t=top: t)
	out = out if callable(out) else (lambda s, a, o=out: o)
	full = abs(around[1] - around[0] - math.tau) < 1e-6
	columns = AROUND if full else max(4, int(AROUND * (around[1] - around[0]) / math.tau) + 1)

	def angle(j):
		return around[0] + (around[1] - around[0]) * (j / columns if full else j / (columns - 1))
	span = max(top(angle(j)) - bottom(angle(j)) for j in range(columns))
	rows = rows or max(3, int(span / 0.03) + 1)
	mesh = bmesh.new()
	texture = mesh.loops.layers.uv.new("UVMap")
	middle_s = (bottom(0.0) + top(0.0)) / 2
	reach = frame.radius(middle_s, math.pi / 2) + out(middle_s, math.pi / 2)
	grid = []
	heights = []
	for i in range(rows):
		row = []
		level = []
		for j in range(columns):
			a = angle(j)
			s = bottom(a) + (top(a) - bottom(a)) * i / (rows - 1)
			row.append(mesh.verts.new(frame.place(s, a, out(s, a))))
			level.append(s)
		grid.append(row)
		heights.append(level)

	def unrolled(i, j):
		# Past the last column the angle goes on, rather than back to the first.
		return (angle(j) * reach, heights[i][j % columns])

	def add(corners):
		face = mesh.faces.new([grid[i][j % columns] if i >= 0 else corner_middle for i, j in corners])
		for loop, (i, j) in zip(face.loops, corners):
			loop[texture].uv = unrolled(i, j) if i >= 0 else (0.0, heights[-1][0])
	corner_middle = None
	for i in range(rows - 1):
		for j in range(columns if full else columns - 1):
			a = angle(j + 0.5)
			s = bottom(a) + (top(a) - bottom(a)) * (i + 0.5) / (rows - 1)
			if keep is None or keep(s, a):
				add(((i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)))
	if cap and full:
		corner_middle = mesh.verts.new(sum((v.co for v in grid[-1]), Vector()) / columns)
		for j in range(columns):
			add(((rows - 1, j), (rows - 1, j + 1), (-1, 0)))
	return _finish(mesh, body, colour, thickness, bevel, bones, lambda p: frame.centre(min(max(frame.along(p), frame.start), frame.end)))


def _finish(mesh, body, colour, thickness, bevel, bones, inside):
	"""Faces outwards, away from inside(point); then thick, bevelled and weighted."""
	bmesh.ops.delete(mesh, geom=[v for v in mesh.verts if not v.link_faces], context="VERTS")
	mesh.normal_update()
	for face in mesh.faces:
		centre = face.calc_center_median()
		if face.normal.dot(centre - inside(centre)) < 0:
			face.normal_flip()
	data = bpy.data.meshes.new(colour)
	mesh.to_mesh(data)
	mesh.free()
	obj = bpy.data.objects.new(colour, data)
	bpy.context.collection.objects.link(obj)
	data.materials.append(material(colour))
	for poly in data.polygons:
		poly.use_smooth = True
	_only(obj)
	_apply(obj, "SOLIDIFY", thickness=thickness, offset=-1.0, use_rim=True, use_even_offset=True)
	if bevel:
		_apply(obj, "BEVEL", width=bevel, segments=1, limit_method="ANGLE", angle_limit=math.radians(50))
	if bones:
		_weigh_by(obj, bones)
	else:
		_weigh(obj, body.weights)
	return obj


def rigid(bone):
	return lambda co: {bone: 1.0}


def skirt_bones(co):
	"""Hips, and more of the thigh on that side the further down."""
	down = min(max((WAIST - co.z) / 0.3, 0.0), 1.0) ** 0.8 * 0.95
	left = min(max((co.x + 0.04) / 0.08, 0.0), 1.0)
	left = left * left * (3 - 2 * left)
	return {"pelvis": 1.0 - down + 0.001, "thigh_l": down * left + 0.001, "thigh_r": down * (1 - left) + 0.001}


def ragged(a, depth, teeth=14, seed=0.0):
	"""How much longer a ragged hem is at angle a: in tatters of uneven length."""
	x = a / math.tau * teeth + seed
	tooth = 1.0 - abs((x % 1.0) - 0.5) * 2
	return depth * tooth * (0.45 + 0.55 * math.sin(math.floor(x) * 12.9898 + seed * 7.0) ** 2)


# The pieces outfits are made of.

def trunk_layer(body, colour, hem, out, top=1.53, thickness=0.008, flare=0.16, keep=None, hem_ragged=0.0, quilted=0.0):
	"""From the hem up over the shoulders to the neck: tunic, gambeson, hauberk or surcoat. Below the hips it hangs
	straight down and a little out, as a skirt does, and moves between hips and thighs."""
	trunk = body.frame("trunk")

	def lift(s, a):
		return out + quilted * abs(math.sin(a * 9))
	parts = [shell(body, trunk, WAIST - 0.02, top, lift, colour, thickness, keep=keep)]
	if hem < WAIST:
		def hang(s, a):
			# Out over the thighs at once, then falling as the cloth does.
			down = WAIST - s
			return lift(s, a) + 0.035 * min(down / 0.06, 1.0) + flare * down
		bottom = (lambda a: hem - ragged(a, hem_ragged)) if hem_ragged else hem
		parts.append(shell(body, trunk, bottom, WAIST + 0.01, hang, colour, thickness, keep=keep, bones=skirt_bones,
			rows=max(4, int((WAIST - hem) / 0.025))))
	return parts


def sleeves(body, colour, reach, out, thickness=0.008, start=0.15, quilted=0.0):
	return [shell(body, body.frame(side + "_arm"), start, reach, lambda s, a: out + quilted * abs(math.sin(s * 70)),
		colour, thickness) for side, _ in SIDES]


def bracers(body, colour, out=0.012, start=0.5, end=0.71, thickness=0.006):
	def lift(s, a):
		# A rolled edge at each end.
		return out + 0.005 * (math.exp(-((s - start) / 0.01) ** 2) + math.exp(-((s - end) / 0.01) ** 2))
	return [shell(body, body.frame(side + "_arm"), start, end, lift, colour, thickness, bones=rigid("lowerarm" + suffix))
		for side, suffix in SIDES]


def greaves(body, colour, out=0.014, bottom=0.16, top=0.47, around=2.2, thickness=0.006):
	def lift(s, a):
		return out + 0.005 * (math.exp(-((s - bottom) / 0.01) ** 2) + math.exp(-((s - top) / 0.01) ** 2))
	return [shell(body, body.frame(side + "_leg"), bottom, top, lift, colour, thickness, around=(-around, around),
		bones=rigid("calf" + suffix)) for side, suffix in SIDES]


def cuisses(body, colour, out=0.024, bottom=0.6, top=0.86):
	parts = []
	for side, suffix in SIDES:
		leg = body.frame(side + "_leg")
		parts.append(shell(body, leg, bottom, top, out, colour, 0.006, around=(-1.9, 1.9), bones=rigid("thigh" + suffix)))
		# The knee: a cup between the two.
		parts.append(shell(body, leg, 0.46, 0.62, lambda s, a: out + 0.01 * math.exp(-((s - 0.54) / 0.04) ** 2), colour,
			0.006, around=(-1.4, 1.4), bones=lambda co, f=suffix: {"thigh" + f: 0.5, "calf" + f: 0.5}))
	return parts


def boots(body, colour, top=0.36, out=0.012):
	return [shell(body, body.frame(side + "_leg"), 0.2, top, lambda s, a: out + 0.007 * math.exp(-((s - top) / 0.012) ** 2),
		colour, 0.008, bones=rigid("calf" + suffix)) for side, suffix in SIDES]


def belt(body, colour, out, height=1.0, width=0.05, buckle="brass"):
	trunk = body.frame("trunk")
	parts = [shell(body, trunk, height, height + width, out, colour, 0.008, rows=3)]
	if buckle:
		parts.append(_box(body, trunk.place(height + width / 2, 0.0, out + 0.006), (0.05, 0.012, width * 1.1), buckle))
	return parts


def _box(body, middle, size, colour):
	mesh = bmesh.new()
	bmesh.ops.create_cube(mesh, size=1.0)
	for v in mesh.verts:
		v.co = middle + Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
	data = bpy.data.meshes.new(colour)
	mesh.to_mesh(data)
	mesh.free()
	obj = bpy.data.objects.new(colour, data)
	bpy.context.collection.objects.link(obj)
	data.materials.append(material(colour))
	_only(obj)
	_apply(obj, "BEVEL", width=min(size) * 0.3, segments=2)
	_weigh(obj, body.weights)
	return obj


def coif(body, colour, out=0.016, bottom=1.4, drape=0.05):
	"""A hood of mail over head and neck, open for the face, falling over the shoulders."""
	def lift(s, a):
		return out + drape * max(0.0, (1.5 - s) / 0.1)

	def keep(s, a):
		a = (a + math.pi) % math.tau - math.pi
		return (a / 0.72) ** 2 + ((s - 1.655) / 0.095) ** 2 > 1.0
	return [shell(body, body.frame("trunk"), bottom, 1.845, lift, colour, 0.008, keep=keep, cap=True)]


def cuirass(body, colour, out=0.034, bottom=0.97, keel=0.014):
	def top(a):
		# High at the throat and the back, low under the arms.
		return 1.37 + 0.1 * math.cos(a) ** 2

	def lift(s, a):
		front = math.exp(-(((a + math.pi) % math.tau - math.pi) / 0.4) ** 2)
		return out + keel * front * math.sin(min(max((s - bottom) / 0.45, 0.0), 1.0) * math.pi) ** 0.5
	return [shell(body, body.frame("trunk"), bottom, top, lift, colour, 0.008, bevel=0.003)]


def faulds(body, colour, out=0.04, lames=3):
	"""Hoops of plate below the breastplate, each over the next, at the front and sides."""
	parts = []
	for i in range(lames):
		top = 1.0 - i * 0.055
		parts.append(shell(body, body.frame("trunk"), top - 0.07, top,
			lambda s, a, i=i: out + 0.008 * i + 0.1 * (WAIST - min(s, WAIST)), colour, 0.006, around=(-1.9, 1.9),
			bones=skirt_bones))
	return parts


def pauldrons(body, colour, lames=3, size=0.12):
	"""Over each shoulder, lames of plate one over the next from the collarbone down the arm, the lower ones moving
	more with the arm. size is how far the first one reaches out along the arm."""
	parts = []
	for side, suffix in SIDES:
		arm = body.frame(side + "_arm")
		for i in range(lames):
			start = 0.1 + i * size * 0.55
			end = start + size

			def lift(s, a, i=i, start=start, end=end):
				# Domed: highest in the middle of each lame, with a rolled lower edge.
				middle = math.sin(min(max((s - start) / (end - start), 0.0), 1.0) * math.pi)
				return 0.034 + 0.01 * i + 0.012 * middle + 0.005 * math.exp(-((s - end) / 0.01) ** 2)
			arm_share = 0.3 + 0.25 * i
			parts.append(shell(body, arm, start, end, lift, colour, 0.007, around=(-0.5, math.pi + 0.5), bevel=0.003,
				bones=lambda co, a=arm_share, f=suffix: {"upperarm" + f: a, "clavicle" + f: 1.0 - a}))
	return parts


def mantle(body, colour, out=0.03, spread=0.08, bottom=1.3, top=1.58, depth=0.05):
	"""A short cape of fur over the shoulders, thick, and ragged at its edge."""
	def lift(s, a):
		return out + spread * max(0.0, (top - s) / (top - bottom)) ** 0.7
	return [shell(body, body.frame("trunk"), lambda a: bottom - ragged(a, depth, 22), top, lift, colour, 0.03, bevel=0.0)]


def strap(body, colour, start, end, out, width=0.045):
	"""A strap over the trunk from (height, angle) start to end."""
	trunk = body.frame("trunk")
	mesh = bmesh.new()
	steps = 18
	rows = []
	texture = mesh.loops.layers.uv.new("UVMap")
	along = []
	for i in range(steps + 1):
		t = i / steps
		s = start[0] + (end[0] - start[0]) * t
		a = start[1] + (end[1] - start[1]) * t
		here = trunk.place(s, a, out)
		ahead = trunk.place(s + (end[0] - start[0]) * 0.01, a + (end[1] - start[1]) * 0.01, out)
		outward = here - trunk.centre(s)
		outward.z = 0
		side = (ahead - here).cross(outward).normalized() * width / 2
		rows.append((mesh.verts.new(here - side), mesh.verts.new(here + side)))
		along.append(0.0 if not along else along[-1] + (here - (rows[-2][0].co + rows[-2][1].co) / 2).length)
	for i in range(steps):
		face = mesh.faces.new((rows[i][0], rows[i][1], rows[i + 1][1], rows[i + 1][0]))
		for loop, uv in zip(face.loops, ((0, along[i]), (width, along[i]), (width, along[i + 1]), (0, along[i + 1]))):
			loop[texture].uv = uv
	return _finish(mesh, body, colour, 0.008, 0.002, None, lambda p: trunk.centre(min(max(p.z, trunk.start), trunk.end)))


def harness(body, colour, out, crossed=False, boss="brass"):
	"""Straps from the shoulder across the chest and back to the other hip, and the other way too if crossed."""
	parts = [strap(body, colour, (1.5, 0.55), (0.99, -1.3), out),
		strap(body, colour, (1.5, math.pi - 0.55), (0.99, math.pi + 1.3), out)]
	if crossed:
		parts += [strap(body, colour, (1.5, -0.55), (0.99, 1.3), out + 0.005),
			strap(body, colour, (1.5, math.pi + 0.55), (0.99, math.pi - 1.3), out + 0.005)]
	if boss:
		at = (1.245, 0.0) if crossed else (1.32, -0.1)
		parts.append(_box(body, body.frame("trunk").place(at[0], at[1], out + 0.014), (0.055, 0.016, 0.055), boss))
	return parts


def kilt(body, colour, out, hem=0.6, strips=9, depth=0.06):
	"""Strips of hide hanging from the belt, with gaps between them."""
	return trunk_layer(body, colour, hem, out, top=1.03, thickness=0.006, flare=0.14,
		keep=lambda s, a: s > WAIST - 0.03 or (a / math.tau * strips + 0.5) % 1.0 < 0.78, hem_ragged=depth)


def collar(body, colour, out, top=1.6):
	return [shell(body, body.frame("trunk"), 1.5, top, out, colour, 0.01)]


def _split(s, a):
	"""Split front and back below the hips, to ride and stride in."""
	a = (a + math.pi) % math.tau - math.pi
	return s > 0.84 or min(abs(a), abs(abs(a) - math.pi)) > 0.16


def _open_sides(s, a):
	"""A surcoat: front and back, open at the sides below the arms."""
	a = (a + math.pi) % math.tau - math.pi
	return s > 1.3 or abs(abs(a) - math.pi / 2) > 0.3


OUTFITS = {
	# Quilted cloth to the knees, dyed, with a standing collar, leather bracers and boots.
	"padded": lambda b: trunk_layer(b, "dyed", 0.58, 0.018, keep=_split, quilted=0.004) + sleeves(b, "dyed", 0.71, 0.016, quilted=0.003)
		+ collar(b, "dyed", 0.03) + belt(b, "dark_leather", 0.03) + bracers(b, "leather", out=0.026) + boots(b, "leather"),
	# Not armour: a smith's heavy leather apron from the chest to the knees, on a strap round the neck, and gauntlets.
	"apron": lambda b: [shell(b, b.frame("trunk"), 0.56, lambda a: 1.36 - 0.3 * min(max((abs(a) - 0.5) / 0.4, 0.0), 1.0),
		lambda s, a: 0.022 + (0.14 * (WAIST - s) if s < WAIST else 0.0), "leather", 0.01, around=(-1.15, 1.15),
		bones=lambda co: skirt_bones(co) if co.z < WAIST else {"spine_02": 0.5, "spine_01": 0.5})]
		+ [strap(b, "dark_leather", (1.36, 0.45), (1.56, 0.45), 0.024, width=0.03), strap(b, "dark_leather", (1.36, -0.45), (1.56, -0.45), 0.024, width=0.03)]
		+ belt(b, "dark_leather", 0.036, height=1.02, width=0.035, buckle=None) + bracers(b, "dark_leather", out=0.02, start=0.55),
	# A hauberk of mail with sleeves to the elbows, split front and back below the waist, and a coif.
	"mail": lambda b: trunk_layer(b, "mail", 0.56, 0.02, keep=_split) + sleeves(b, "mail", 0.48, 0.018) + coif(b, "mail")
		+ sleeves(b, "dyed", 0.71, 0.01, start=0.44) + belt(b, "dark_leather", 0.032) + bracers(b, "leather")
		+ boots(b, "leather"),
	# Old mail from a barrow, dark with age, under a ragged dyed surcoat.
	"barrow_mail": lambda b: trunk_layer(b, "old_mail", 0.58, 0.02, keep=_split) + sleeves(b, "old_mail", 0.48, 0.018)
		+ coif(b, "old_mail") + trunk_layer(b, "dyed", 0.54, 0.036, top=1.47, flare=0.18, keep=_open_sides, hem_ragged=0.08)
		+ sleeves(b, "dyed", 0.71, 0.01, start=0.44) + belt(b, "dark_leather", 0.045, buckle="dark_plate")
		+ boots(b, "dark_leather"),
	# Plate over mail: breastplate, faulds, pauldrons, bracers, cuisses with knee cups, and greaves.
	"plate": lambda b: trunk_layer(b, "mail", 0.6, 0.02, keep=_split) + sleeves(b, "mail", 0.5, 0.018) + coif(b, "mail")
		+ cuirass(b, "plate") + faulds(b, "plate") + pauldrons(b, "plate") + bracers(b, "plate", out=0.022)
		+ cuisses(b, "plate") + greaves(b, "plate") + belt(b, "dark_leather", 0.048) + boots(b, "dark_leather"),
	# Each people's own cut, with the same stats. Dwarves: a long hauberk to the knees under a broad belt of brass.
	"mail_dwarf": lambda b: trunk_layer(b, "mail", 0.48, 0.02, keep=_split, flare=0.16) + sleeves(b, "mail", 0.5, 0.018) + coif(b, "mail")
		+ sleeves(b, "dyed", 0.71, 0.01, start=0.46) + belt(b, "dark_leather", 0.034, width=0.09)
		+ bracers(b, "brass", out=0.016) + boots(b, "dark_leather"),
	"plate_dwarf": lambda b: trunk_layer(b, "mail", 0.5, 0.02, keep=_split, flare=0.14) + sleeves(b, "mail", 0.5, 0.018) + coif(b, "mail")
		+ cuirass(b, "plate", keel=0.008) + pauldrons(b, "plate", size=0.14) + bracers(b, "plate", out=0.022)
		+ greaves(b, "plate") + belt(b, "dark_leather", 0.048, width=0.09) + boots(b, "dark_leather"),
	# Orcs: bare arms, a harness of straps, a kilt of hide strips, and fur.
	"padded_orc": lambda b: harness(b, "dark_leather", 0.012, crossed=True, boss="dark_plate") + kilt(b, "hide", 0.02)
		+ belt(b, "dark_leather", 0.03, width=0.07, buckle="dark_plate") + bracers(b, "dark_leather", out=0.014)
		+ boots(b, "dark_fur"),
	"mail_orc": lambda b: trunk_layer(b, "old_mail", 0.7, 0.02, top=1.49) + mantle(b, "dark_fur")
		+ kilt(b, "hide", 0.04, hem=0.56) + belt(b, "dark_leather", 0.046, width=0.07, buckle="dark_plate")
		+ bracers(b, "dark_leather") + boots(b, "dark_fur"),
	"plate_orc": lambda b: trunk_layer(b, "dark_leather", 0.66, 0.018, top=1.5) + cuirass(b, "dark_plate", out=0.036, keel=0.0)
		+ pauldrons(b, "dark_plate", lames=2, size=0.16) + mantle(b, "dark_fur", out=0.06, bottom=1.38)
		+ kilt(b, "hide", 0.05, hem=0.56) + bracers(b, "dark_plate", out=0.016) + greaves(b, "dark_plate")
		+ boots(b, "dark_fur"),
	# Goblins: whatever they could find, in rags tied with rope.
	"padded_goblin": lambda b: trunk_layer(b, "rags", 0.62, 0.016, keep=_split, hem_ragged=0.08) + sleeves(b, "rags", 0.4, 0.014)
		+ belt(b, "rope", 0.03, width=0.03, buckle=None) + bracers(b, "rags", out=0.014),
	"mail_goblin": lambda b: trunk_layer(b, "old_mail", 0.72, 0.02) + sleeves(b, "old_mail", 0.36, 0.018)
		+ trunk_layer(b, "rags", 0.6, 0.032, top=1.03, flare=0.18, hem_ragged=0.09)
		+ belt(b, "rope", 0.044, width=0.03, buckle=None),
	# Elves: long slim coats of dyed quilt, and mail under a dyed surcoat to the knees.
	"padded_elf": lambda b: trunk_layer(b, "dyed", 0.48, 0.016, flare=0.06, keep=_split, quilted=0.002)
		+ sleeves(b, "dyed", 0.71, 0.014) + collar(b, "dyed", 0.026, top=1.62) + belt(b, "leather", 0.028, width=0.03)
		+ bracers(b, "leather", out=0.022) + boots(b, "leather", top=0.44),
	"mail_elf": lambda b: trunk_layer(b, "mail", 0.62, 0.02) + sleeves(b, "mail", 0.5, 0.018) + coif(b, "mail")
		+ trunk_layer(b, "dyed", 0.46, 0.036, top=1.47, flare=0.18, keep=_open_sides)
		+ sleeves(b, "dyed", 0.71, 0.01, start=0.46) + belt(b, "leather", 0.046, width=0.03) + bracers(b, "leather")
		+ boots(b, "leather", top=0.44),
	# Vikingr: mail over a dyed tunic whose skirt shows below it, a fur mantle, and no coif.
	"mail_vikingr": lambda b: trunk_layer(b, "dyed", 0.56, 0.014, top=1.03, flare=0.1)
		+ trunk_layer(b, "mail", 0.7, 0.022, top=1.5) + sleeves(b, "mail", 0.48, 0.02)
		+ sleeves(b, "dyed", 0.71, 0.01, start=0.44) + mantle(b, "fur", out=0.04) + belt(b, "dark_leather", 0.04)
		+ bracers(b, "leather") + boots(b, "fur"),
}


def build(root, name):
	for obj in list(bpy.data.objects):
		bpy.data.objects.remove(obj, do_unlink=True)
	for data in list(bpy.data.meshes):
		bpy.data.meshes.remove(data)
	bpy.ops.import_scene.gltf(filepath=os.path.join(root, MANNEQUIN))
	armature = next(o for o in bpy.data.objects if o.type == "ARMATURE")
	mannequin = next(o for o in bpy.data.objects if o.type == "MESH" and o.find_armature() == armature)
	body = Body(mannequin)
	pieces = OUTFITS[name](body)
	for obj in bpy.context.selected_objects:
		obj.select_set(False)
	for each in pieces:
		each.select_set(True)
	bpy.context.view_layer.objects.active = pieces[0]
	bpy.ops.object.join()
	outfit = bpy.context.view_layer.objects.active
	outfit.name = name
	outfit.parent = armature
	bend = outfit.modifiers.new("bones", "ARMATURE")
	bend.object = armature
	_only(outfit)
	armature.select_set(True)
	os.makedirs(os.path.join(root, OUT), exist_ok=True)
	bpy.ops.export_scene.gltf(filepath=os.path.join(root, OUT, name + ".glb"), export_format="GLB", use_selection=True,
		export_yup=True, export_animations=False, export_extras=True, export_skins=True)
	print("OUTFIT %s: %d triangles" % (name, sum(len(p.vertices) - 2 for p in outfit.data.polygons)))


if __name__ == "__main__":
	args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [os.getcwd()]
	for name in args[1:] or OUTFITS:
		build(args[0], name)
