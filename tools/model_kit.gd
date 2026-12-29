class_name ModelKit
extends RefCounted
## Puts low-poly models together from simple shapes, for shaders/model.gdshader.
##
## Vertex colours carry the look: with alpha 1 the colour itself, with alpha 0 a shade of the
## owner's colour. UV and UV2 say what moves: UV.x is a [enum Part], UV.y the height it turns
## about, UV2.x how far forward that point is, and UV2.y how far it swings.

enum Part { STILL, LEG_A, LEG_B, ARM }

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


## A shade of the owner's colour.
static func team(brightness := 1.0) -> Color:
	return Color(brightness, brightness, brightness, 0.0)


## What is added next moves as [param part], about a point that high and that far forward (-z).
func moving(part: Part, height: float, forward := 0.0, swing := 0.7) -> ModelKit:
	_part = part
	_pivot = Vector2(height, -forward)
	_swing = swing
	return self


func still() -> ModelKit:
	_part = Part.STILL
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
	return _add(mesh, height / 2.0, at, color, turn)


func cone(radius: float, height: float, at: Vector3, color: Color, turn := Vector3.ZERO, segments := SEGMENTS) -> ModelKit:
	return cylinder(0.0, radius, height, at, color, turn, segments)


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
	return _add(mesh, size.y / 2.0, at, color, turn)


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


func _add(shape: PrimitiveMesh, lift: float, at: Vector3, color: Color, turn: Vector3) -> ModelKit:
	var basis := Basis.from_euler(turn * PI / 180.0)
	var place := _frame * Transform3D(basis, at) * Transform3D(Basis.IDENTITY, Vector3.UP * lift)
	var arrays := shape.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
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
	return self
