# The tools that storybook.py makes its models with: everything is rounded first and cut into facets after, and its
# colours are painted on, a little different on every face, lighter above and with cool shade where light can't reach.
#
# Colours are kept the way they look (not linear), as shaders/storybook.gdshader expects; alpha 0 shines in the dark.
# Blender axes: z up, metres, the front towards -y (the game's +z).
import math
import os
import random

import bpy  # Before bmesh, which comes with it.
import bmesh
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree

TAU = math.tau
# What shade turns colours towards: not black, but the blue and violet of an evening.
SHADE = (0.46, 0.44, 0.68)


def rgb(colour):
	return tuple(int(colour[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


def mix(a, b, t):
	t = min(max(t, 0.0), 1.0)
	return tuple(x + (y - x) * t for x, y in zip(a, b))


def rise(low, high, value):
	t = min(max((value - low) / (high - low), 0.0), 1.0)
	return t * t * (3.0 - 2.0 * t)


def along(path, t):
	"""A smooth curve through points of any size (Catmull-Rom), t from 0 to 1."""
	at = t * (len(path) - 1)
	i = min(int(at), len(path) - 2)
	u = at - i
	p = [path[min(max(i + k, 0), len(path) - 1)] for k in (-1, 0, 1, 2)]
	return tuple(0.5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u * u + (3 * b - a - 3 * c + d) * u ** 3)
		for a, b, c, d in zip(*p))


# What a face of a person can be dyed as, in their own colours; its own colour is then only how light it is. The number of
# it, in sixteenths, is in UV.x. See shaders/person.gdshader. Buildings only have team, stone and wood (tools/bake_storybook.gd).
DYES = ["", "skin", "shirt", "sleeves", "trousers", "boots", "team", "hair", "eyes", "cloak", "stone", "wood"]


class Model:
	"""Pieces are added one by one. paint is a hex colour, two of them from bottom to top, or a function of a face's
	middle and normal. weights, for people, is a function from a point to how much each bone moves it."""

	def __init__(self, name, seed=1):
		self.name = name
		self.dice = random.Random(seed)
		self.points, self.faces, self.colours, self.bones = [], [], [], []
		self.dyes = []
		# What moves by itself, as tools/model_kit.gd has it: (kind, pivot up, pivot along the game's z, swing), and which of them each
		# face belongs to. See moving().
		self.parts, self.part, self.part_of = [(0, 0.0, 0.0, 0.0)], 0, []
		# Where points go in each shape the model can take on, by its name.
		self.shapes = {}

	def add(self, mesh, paint, jitter=0.05, glow=False, weights=None, frame=None, dye="", shapes=None):
		"""Takes a bmesh in, and frees it. dye is one of DYES, or a function like paint; shapes are functions from a point
		to where it goes, by name."""
		if frame is not None:
			mesh.transform(frame)
		mesh.normal_update()
		mesh.verts.ensure_lookup_table()
		mesh.verts.index_update()
		first = len(self.points)
		low = min(v.co.z for v in mesh.verts)
		tall = max(max(v.co.z for v in mesh.verts) - low, 1e-5)
		for v in mesh.verts:
			self.points.append(v.co.copy())
			self.bones.append(weights(v.co) if weights else None)
			for name, move in (shapes or {}).items():
				self.shapes.setdefault(name, {})[len(self.points) - 1] = Vector(move(v.co.copy()))
		for face in mesh.faces:
			middle = face.calc_center_median()
			if callable(paint):
				colour = paint(middle, face.normal)
				colour = rgb(colour) if isinstance(colour, str) else colour
			elif isinstance(paint, (tuple, list)):
				colour = mix(rgb(paint[0]), rgb(paint[1]), (middle.z - low) / tall)
			else:
				colour = rgb(paint)
			if not glow:
				light = 1.0 + self.dice.uniform(-jitter, jitter) + 0.07 * face.normal.z
				colour = tuple(c * light for c in colour)
			self.dyes.append(DYES.index(dye(middle, face.normal) if callable(dye) else dye))
			self.faces.append([first + v.index for v in face.verts])
			self.part_of.append(self.part)
			self.colours.append((*colour, 0.0 if glow else 1.0))
		mesh.free()

	def moving(self, kind="", up=0.0, along=0.0, swing=0.0):
		"""What is added from now on turns about a point that high and that far along y: LEG_A, LEG_B, ARM, or WHEEL, whose swing is
		how far it turns in a second. WING, made as it is when spread out, folds and beats from that far off the middle, which is its swing.
		Nothing for what stands still."""
		if not kind:
			self.part = 0
			return
		if kind == "WHEEL":
			kind, swing = "LEG_A", 100.0 + swing
		if kind == "WING":
			kind, swing = "LEG_A", 200.0 + swing
		part = ({"LEG_A": 1, "LEG_B": 2, "ARM": 3}[kind], up, -along, swing)
		if part not in self.parts:
			self.parts.append(part)
		self.part = self.parts.index(part)

	# Shapes ------------------------------------------------------------------------------------------------------------

	def box(self, size, at, paint, turn=(0, 0, 0), bevel=0.18, wobble=0.0, **more):
		"""With its edges taken off, and never quite straight."""
		mesh = bmesh.new()
		bmesh.ops.create_cube(mesh, size=1.0)
		for v in mesh.verts:
			v.co = Vector(v.co[i] * size[i] * (1.0 + self.dice.uniform(-wobble, wobble)) for i in range(3))
		if bevel:
			bmesh.ops.bevel(mesh, geom=mesh.edges[:], offset=bevel * min(size), segments=1, affect="EDGES")
		frame = Matrix.Translation(at) @ _turned(turn)
		self.add(mesh, paint, frame=frame, **more)

	def beam(self, start, end, thick, paint, bevel=0.22, wobble=0.06, **more):
		start, end = Vector(start), Vector(end)
		way = end - start
		mesh = bmesh.new()
		bmesh.ops.create_cube(mesh, size=1.0)
		wide = thick if isinstance(thick, (tuple, list)) else (thick, thick)
		for v in mesh.verts:
			v.co = Vector((v.co.x * wide[0] * (1 + self.dice.uniform(-wobble, wobble)),
				v.co.y * wide[1] * (1 + self.dice.uniform(-wobble, wobble)), v.co.z * way.length))
		bmesh.ops.bevel(mesh, geom=mesh.edges[:], offset=bevel * min(wide), segments=1, affect="EDGES")
		self.add(mesh, paint, frame=Matrix.Translation((start + end) / 2) @ _facing(way), **more)

	def tube(self, path, paint, sides=8, rings=8, twist=0.0, rough=0.0, flat=1.0, cap=True, **more):
		"""Round and tapering along a curve through path, a list of (x, y, z, radius)."""
		mesh = bmesh.new()
		loops = []
		across = None
		for i in range(rings + 1):
			t = i / rings
			here = along(path, t)
			ahead = Vector(along(path, min(t + 0.02, 1.0))[:3]) - Vector(along(path, max(t - 0.02, 0.0))[:3])
			ahead.normalize()
			if across is None:
				across = ahead.orthogonal().normalized() if abs(ahead.z) < 0.9 else Vector((1, 0, 0))
			across = (across - ahead * across.dot(ahead)).normalized()
			other = ahead.cross(across)
			loop = []
			for k in range(sides):
				angle = TAU * (k + 0.5 * (i % 2)) / sides + twist * t
				r = max(here[3], 0.002) * (1.0 + self.dice.uniform(-rough, rough))
				loop.append(mesh.verts.new(Vector(here[:3]) + across * math.cos(angle) * r + other * math.sin(angle) * r * flat))
			loops.append(loop)
		for a, b, i in zip(loops, loops[1:], range(rings)):
			for k in range(sides):
				n = (k + 1) % sides
				# Triangles that lean one way on one ring and the other on the next.
				if i % 2 == 0:
					mesh.faces.new((a[k], a[n], b[k]))
					mesh.faces.new((a[n], b[n], b[k]))
				else:
					mesh.faces.new((a[k], a[n], b[n]))
					mesh.faces.new((a[k], b[n], b[k]))
		if cap:
			mesh.faces.new(loops[0][::-1])
			mesh.faces.new(loops[-1])
		self.add(mesh, paint, **more)

	def lathe(self, rings, paint, sides=12, at=(0, 0, 0), turn=(0, 0, 0), stretch=(1, 1), rough=0.0, close=(True, True), **more):
		"""Round about z: rings of (radius, height), or (radius, height, x, y) where the middle strays."""
		mesh = bmesh.new()
		loops = []
		for i, ring in enumerate(rings):
			x, y = ring[2:4] if len(ring) > 2 else (0.0, 0.0)
			loop = []
			for k in range(sides):
				angle = TAU * (k + 0.5 * (i % 2)) / sides
				r = max(ring[0], 0.001) * (1.0 + self.dice.uniform(-rough, rough))
				loop.append(mesh.verts.new((x + math.cos(angle) * r * stretch[0], y + math.sin(angle) * r * stretch[1], ring[1])))
			loops.append(loop)
		for a, b, i in zip(loops, loops[1:], range(len(loops))):
			for k in range(sides):
				n = (k + 1) % sides
				if i % 2 == 0:
					mesh.faces.new((a[k], a[n], b[k]))
					mesh.faces.new((a[n], b[n], b[k]))
				else:
					mesh.faces.new((a[k], a[n], b[n]))
					mesh.faces.new((a[k], b[n], b[k]))
		if close[0]:
			mesh.faces.new(loops[0][::-1])
		if close[1]:
			mesh.faces.new(loops[-1])
		self.add(mesh, paint, frame=Matrix.Translation(at) @ _turned(turn), **more)

	def ball(self, size, at, paint, fine=2, rough=0.0, grain=1.0, turn=(0, 0, 0), **more):
		"""A ball, squashed to size (radii), and lumpy."""
		mesh = bmesh.new()
		bmesh.ops.create_icosphere(mesh, subdivisions=fine, radius=1.0)
		size = size if isinstance(size, (tuple, list)) else (size,) * 3
		stray = Vector((self.dice.uniform(-50, 50), self.dice.uniform(-50, 50), 0))
		for v in mesh.verts:
			push = 1.0 + rough * noise.noise(v.co * grain + stray)
			v.co = Vector(v.co[i] * size[i] * push for i in range(3))
		self.add(mesh, paint, frame=Matrix.Translation(at) @ _turned(turn), **more)

	def clump(self, balls, paint, triangles, voxel=0.16, rough=0.25, grain=1.2, floor=None, **more):
		"""Balls grown into one thing, (x, y, z, radius) or with three radii, and then cut into that many facets. Nothing is left below floor."""
		mesh = bmesh.new()
		stray = Vector((self.dice.uniform(-50, 50), 0, 7))
		for ball in balls:
			radii = ball[3] if isinstance(ball[3], (tuple, list)) else (ball[3],) * 3
			made = bmesh.ops.create_icosphere(mesh, subdivisions=3, radius=1.0)
			for v in made["verts"]:
				v.co = Vector(v.co[i] * radii[i] + ball[i] for i in range(3))
		obj = _object(mesh)
		_apply(obj, "REMESH", mode="VOXEL", voxel_size=voxel)
		for v in obj.data.vertices:
			v.co += v.normal * noise.noise(v.co * grain + stray) * rough
		count = sum(len(p.vertices) - 2 for p in obj.data.polygons)
		_apply(obj, "DECIMATE", ratio=min(1.0, triangles / count))
		made = bmesh.new()
		made.from_mesh(obj.data)
		_drop(obj)
		if floor is not None:
			bmesh.ops.bisect_plane(made, geom=made.verts[:] + made.edges[:] + made.faces[:], plane_co=(0, 0, floor), plane_no=(0, 0, 1), clear_inner=True)
		self.add(made, paint, **more)

	# Done --------------------------------------------------------------------------------------------------------------

	def finish(self, folder, shade=1.0, reach=1.2, ground=True, angle=50.0, armature=None, scale=1.0):
		"""Paints the shade on, and writes folder/<name>.glb."""
		data = bpy.data.meshes.new(self.name)
		data.from_pydata(self.points, [], self.faces)
		data.update()
		dark = self._shade(data, reach, ground) if shade else [0.0] * len(self.points)
		layer = data.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
		for face, colour in zip(data.polygons, self.colours):
			for k in face.loop_indices:
				d = dark[data.loops[k].vertex_index] * shade if colour[3] > 0.5 else 0.0
				layer.data[k].color = (*(c * (1.0 - d * (1.0 - s)) for c, s in zip(colour, SHADE)), colour[3])
		data.color_attributes.active_color = layer
		if scale != 1.0:
			data.transform(Matrix.Scale(scale, 4))
		if any(self.dyes) or len(self.parts) > 1:
			uv = data.uv_layers.new(name="Dye")
			for face, code, part in zip(data.polygons, self.dyes, self.part_of):
				for k in face.loop_indices:
					uv.data[k].uv = ((code + 0.5) / 16.0, (part + 0.5) / 64.0 if len(self.parts) > 1 else 0.5)
		obj = bpy.data.objects.new(self.name, data)
		if len(self.parts) > 1:
			obj["parts"] = [float(x) for part in self.parts for x in part]
		bpy.context.collection.objects.link(obj)
		_only(obj)
		bpy.ops.object.shade_smooth_by_angle(angle=math.radians(angle))
		if self.shapes:
			obj.shape_key_add(name="Basis")
			for name, moved in self.shapes.items():
				key = obj.shape_key_add(name=name)
				for index, at in moved.items():
					key.data[index].co = at
		paint = bpy.data.materials.new("storybook")
		data.materials.append(paint)
		if armature:
			for index, weights in enumerate(self.bones):
				total = sum(weights.values())
				for bone, weight in weights.items():
					if weight > 0.001:
						group = obj.vertex_groups.get(bone) or obj.vertex_groups.new(name=bone)
						group.add([index], weight / total, "REPLACE")
			obj.parent = armature
			obj.modifiers.new("bones", "ARMATURE").object = armature
			armature.select_set(True)
		path = os.path.join(folder, self.name + ".glb")
		bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True,
			export_animations=False, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_extras=True, export_skins=bool(armature))
		print("STORYBOOK %s: %d triangles" % (self.name, sum(len(f) - 2 for f in self.faces)))
		_drop(obj)

	def _shade(self, data, reach, ground):
		"""From 0 in the open to 1 where nothing gets in."""
		tree = BVHTree.FromPolygons([v.co for v in data.vertices], [p.vertices[:] for p in data.polygons])
		rays = []
		for i in range(40):
			z = 1.0 - 2.0 * (i + 0.5) / 40
			across = math.sqrt(1.0 - z * z)
			rays.append(Vector((math.cos(i * 2.39996) * across, math.sin(i * 2.39996) * across, z)))
		dark = []
		for v in data.vertices:
			start = v.co + v.normal * 0.012
			total = hidden = 0.0
			for ray in rays:
				facing = ray.dot(v.normal)
				if facing < 0.05:
					continue
				# The sky matters more than what is below.
				facing *= 1.0 + 0.5 * ray.z
				total += facing
				_, _, _, distance = tree.ray_cast(start, ray, reach)
				if distance is None and ground and ray.z < -0.05 and start.z > 0:
					under = start.z / -ray.z
					distance = under if under < reach else None
				if distance is not None:
					hidden += facing * (1.0 - distance / reach) ** 0.7
			dark.append(min(1.0, 1.25 * hidden / total) if total else 0.0)
		return dark


def _turned(degrees):
	x, y, z = (math.radians(d) for d in degrees)
	return Matrix.Rotation(z, 4, "Z") @ Matrix.Rotation(y, 4, "Y") @ Matrix.Rotation(x, 4, "X")


def _facing(way):
	return way.to_track_quat("Z", "Y").to_matrix().to_4x4()


def _object(mesh):
	data = bpy.data.meshes.new("piece")
	mesh.to_mesh(data)
	mesh.free()
	obj = bpy.data.objects.new("piece", data)
	bpy.context.collection.objects.link(obj)
	return obj


def _only(obj):
	for each in bpy.context.selected_objects:
		each.select_set(False)
	obj.select_set(True)
	bpy.context.view_layer.objects.active = obj


def _apply(obj, kind, **settings):
	_only(obj)
	modifier = obj.modifiers.new(kind, kind)
	for key, value in settings.items():
		setattr(modifier, key, value)
	bpy.ops.object.modifier_apply(modifier=modifier.name)


def _drop(obj):
	data = obj.data
	bpy.data.objects.remove(obj, do_unlink=True)
	bpy.data.meshes.remove(data)
