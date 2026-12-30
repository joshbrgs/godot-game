class_name ModelKit
extends RefCounted
## Puts low-poly models together from simple shapes, for shaders/model.gdshader.
##
## Vertex colours carry the look: with alpha 1 the colour itself, with alpha 0 a shade of the
## owner's colour. UV and UV2 say what moves: UV.x is a [enum Part], UV.y the height it turns
## about, UV2.x how far forward that point is, and UV2.y how far it swings.

enum Part { STILL, LEG_A, LEG_B, ARM }
## What something is made of, for its texture. Has to match shaders/model.gdshader.
enum Surface { PLAIN, WOOD, STONE, THATCH, SHINGLES, PLASTER, CANVAS, IRON, LEATHER, ROPE, CLOTH, MAIL, FUR, STEEL }
## Surfaces from here on don't fit in the three bits there are for them: they all have this number, and which one they
## are goes in the two bits where wood keeps the way its grain runs, with the way theirs runs in the two above that, and
## the fifth one on (MAIL) and those after it above those again. Older models don't have to be made again.
const MORE := 7
## The way a piece runs (in place of 0 to 2) that says where it is on its picture comes with it, in UV.y and UV2.x, as
## metres across and up the face where it stands still. For meshes on bones, see tools/bake_outfit.gd. Only for [enum
## Part] STILL, since the others keep their pivot there.
const PINNED := 3

const SEGMENTS := 6

var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _uvs := PackedVector2Array()
var _uv2s := PackedVector2Array()
var _part := Part.STILL
var _pivot := Vector2.ZERO
var _swing := 0.0
## Applied to everything added.
var _frame := Transform3D.IDENTITY
## For each vertex, which way the shape it belongs to is longest: 0 to 2.
var _grain := PackedByteArray()
## For each vertex, whether it belongs to a roof (1), or to cloth (2).
var _on_roof := PackedByteArray()


## A shade of the owner's colour.
static func team(brightness := 1.0) -> Color:
	return Color(brightness, brightness, brightness, 0.0)


## What is added next moves as [param part], about a point that high and that far forward (-z).
func moving(part: Part, height: float, forward := 0.0, swing := 0.7) -> ModelKit:
	_part = part
	_pivot = Vector2(height, -forward)
	_swing = swing
	return self


## What is added next bends in the wind, in shaders/foliage.gdshader: so far for each square metre of its height.
func bending(amount: float) -> ModelKit:
	_part = Part.STILL
	_pivot = Vector2.ZERO
	_swing = amount
	return self


func still() -> ModelKit:
	_part = Part.STILL
	_swing = 0.0
	return self


## What is added next is placed, turned and scaled by this as a whole.
func within(frame: Transform3D) -> ModelKit:
	_frame = frame
	return self


## The middle of its bottom is at [param at]; turned by [param turn] degrees around that.
func box(size: Vector3, at: Vector3, color: Color, turn := Vector3.ZERO) -> ModelKit:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _add(mesh, size.y / 2.0, at, color, turn)


func cylinder(top: float, bottom: float, height: float, at: Vector3, color: Color, turn := Vector3.ZERO,
		segments := SEGMENTS) -> ModelKit:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 0
	mesh.cap_top = top > 0.0
	return _add(mesh, height / 2.0, at, color, turn, top == 0.0)


func cone(radius: float, height: float, at: Vector3, color: Color, turn := Vector3.ZERO, segments := SEGMENTS) -> ModelKit:
	return cylinder(0.0, radius, height, at, color, turn, segments)


## A single pointed triangle, for materials that show both sides. Lit like the ground it grows on.
func leaf(width: float, height: float, at: Vector3, color: Color, turn := Vector3.ZERO) -> ModelKit:
	var place := _frame * Transform3D(Basis.from_euler(turn * PI / 180.0), at)
	for point: Vector3 in [Vector3(-width / 2.0, 0, 0), Vector3(0, height, 0), Vector3(width / 2.0, 0, 0)]:
		_vertices.append(place * point)
		_normals.append(Vector3.UP)
		# Darker at the foot.
		_colors.append(color if point.y > 0.0 else color.darkened(0.3))
		_uvs.append(Vector2(_part, _pivot.x))
		_uv2s.append(Vector2(_pivot.y, _swing))
	return self


func ball(radius: float, at: Vector3, color: Color, stretch := 1.0) -> ModelKit:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0 * stretch
	mesh.radial_segments = SEGMENTS
	mesh.rings = 2
	return _add(mesh, radius * stretch, at, color, Vector3.ZERO)


## A gabled roof whose ridge runs along z.
func roof(size: Vector3, at: Vector3, color: Color, turn := Vector3.ZERO) -> ModelKit:
	var mesh := PrismMesh.new()
	mesh.size = size
	return _add(mesh, size.y / 2.0, at, color, turn, true)


## A pole or rope from one point to another.
func rod(from: Vector3, to: Vector3, radius: float, color: Color, segments := 4) -> ModelKit:
	var up := (to - from).normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	var before := _frame
	_frame = before * Transform3D(Basis(side, up, side.cross(up)), from)
	cylinder(radius, radius, from.distance_to(to), Vector3.ZERO, color, Vector3.ZERO, segments)
	_frame = before
	return self


## A sheet of cloth. [param shape] says where a point of it hangs, from two shares of its width and length. Smooth, and
## darker on the side that isn't [param outside], roughly the way that one looks from.
func cloth(shape: Callable, across: int, down: int, color: Color, outside: Vector3) -> ModelKit:
	const STEP := 0.01
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for j in down + 1:
		for i in across + 1:
			var u := float(i) / across
			var v := float(j) / down
			var along: Vector3 = shape.call(minf(u + STEP, 1.0), v) - shape.call(maxf(u - STEP, 0.0), v)
			var below: Vector3 = shape.call(u, minf(v + STEP, 1.0)) - shape.call(u, maxf(v - STEP, 0.0))
			var normal := along.cross(below)
			normal = normal.normalized() if normal.length_squared() > 1e-12 else outside.normalized()
			points.append(shape.call(u, v))
			normals.append(normal if normal.dot(outside) > 0.0 else -normal)
	var turn := _frame.basis.orthonormalized()
	for side: float in [1.0, -1.0]:
		for j in down:
			for i in across:
				var at := j * (across + 1) + i
				var corners: Array[int] = [at, at + 1, at + across + 2, at, at + across + 2, at + across + 1]
				for k in 2:
					var three := corners.slice(k * 3, k * 3 + 3)
					var facing := (points[three[2]] - points[three[0]]).cross(points[three[1]] - points[three[0]])
					if facing.length_squared() < 1e-10:
						continue
					if facing.dot(normals[three[0]] + normals[three[1]] + normals[three[2]]) * side < 0.0:
						three.reverse()
					for index: int in three:
						_vertices.append(_frame * (points[index] - normals[index] * (0.0 if side > 0.0 else 0.015)))
						_normals.append((turn * normals[index] * side).normalized())
						_colors.append(color if side > 0.0 else Color(color.r * 0.55, color.g * 0.55, color.b * 0.55, color.a))
						_uvs.append(Vector2(_part, _pivot.x))
						_uv2s.append(Vector2(_pivot.y, _swing))
						_grain.append(0)
						_on_roof.append(2)
	return self


## Scales everything added so far about the origin, and turns the faces to match. Pivots of moving parts go along.
func stretch(scale: Vector3) -> ModelKit:
	for i in _vertices.size():
		_vertices[i] *= scale
		_normals[i] = (_normals[i] / scale).normalized()
		_uvs[i].y *= scale.y
		_uv2s[i].x *= scale.z
	return self


## How far everything added so far reaches.
func bounds() -> AABB:
	var box := AABB(_vertices[0], Vector3.ZERO) if _vertices else AABB()
	for point in _vertices:
		box = box.expand(point)
	return box


## Gives everything of these colours, or slightly different shades of them, a texture. Roofs in the owner's colour get shingles.
func cover(surfaces: Dictionary[Color, Surface]) -> ModelKit:
	for i in _colors.size():
		var surface := Surface.PLAIN
		if _on_roof[i] == 2:
			surface = Surface.CANVAS
		elif _colors[i].a < 0.5:
			surface = Surface.SHINGLES if _on_roof[i] else Surface.PLAIN
		else:
			var closest := 0.012
			for color in surfaces:
				for lighter: float in [0.0, 0.05, 0.1, 0.15, 0.2]:
					var off := _hue(color.lightened(lighter)).distance_to(_hue(_colors[i]))
					if off < closest:
						closest = off
						surface = surfaces[color]
		_uvs[i].x += code(surface, _grain[i])
	return self


## What goes into UV.x for a surface, and which way the piece runs (0 to 2, along x, y or z), for wood's grain and rope's
## strands.
static func code(surface: Surface, grain: int) -> int:
	if surface >= MORE:
		var kind := surface - MORE
		return 4 * (MORE + 8 * (kind % 4 + 4 * grain + 16 * (kind / 4)))
	return 4 * (surface + 8 * grain)


static func _hue(color: Color) -> Vector3:
	return Vector3(color.r, color.g, color.b) / maxf(maxf(color.r, color.g), maxf(color.b, 0.01))


func build() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	arrays[Mesh.ARRAY_TEX_UV2] = _uv2s
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func triangles() -> int:
	return _vertices.size() / 3


func _add(shape: PrimitiveMesh, lift: float, at: Vector3, color: Color, turn: Vector3,
		is_roof := false) -> ModelKit:
	var basis := Basis.from_euler(turn * PI / 180.0)
	var place := _frame * Transform3D(basis, at) * Transform3D(Basis.IDENTITY, Vector3.UP * lift)
	var arrays := shape.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var grain := _longest(place.basis, shape.get_aabb().size)
	for i in range(0, indices.size(), 3):
		var a := place * points[indices[i]]
		var b := place * points[indices[i + 1]]
		var c := place * points[indices[i + 2]]
		var across := (c - a).cross(b - a)
		if across.length_squared() < 1e-10:
			continue
		var normal := across.normalized()
		for point: Vector3 in [a, b, c]:
			_vertices.append(point)
			_normals.append(normal)
			_colors.append(color)
			_uvs.append(Vector2(_part, _pivot.x))
			_uv2s.append(Vector2(_pivot.y, _swing))
			_grain.append(grain)
			_on_roof.append(int(is_roof))
	return self


static func _longest(turned: Basis, size: Vector3) -> int:
	var side := Vector3.ZERO
	side[size.max_axis_index()] = 1.0
	return (turned * side).abs().max_axis_index()
