class_name PlayerVision
extends RefCounted
## What one player sees now and has ever seen, as a grid of cells.
## Kept in images because filling rectangles in them is native code.

const CELL := 2.0
## Red: visible now. Green: explored.
const VISIBLE := Color(1, 1, 0)
const EXPLORED := Color(0, 1, 0)

## Remembered enemy buildings by entity id.
var known: Dictionary[int, BuildingSighting] = {}
## For drawing: the current state as an RG8 image.
var image: Image

## Areas in view after the last update; they may overlap.
var viewed: Array[Rect2] = []

var _size: int
var _explored: Image
var _bytes: PackedByteArray
## Half-widths of the rows of a circle, by radius.
static var _circles: Dictionary[float, PackedInt32Array] = {}


func _init(map_size: float) -> void:
	_size = int(map_size / CELL)
	_explored = Image.create_empty(_size, _size, false, Image.FORMAT_RG8)
	image = _explored.duplicate()
	_bytes = image.get_data()


## [param viewers] maps a cell to the largest vision radius from there.
func update(viewers: Dictionary[Vector2i, float]) -> void:
	viewed.clear()
	for cell in viewers:
		viewed.append(Rect2(Vector2(cell - Vector2i.ONE * (_size / 2)) * CELL, Vector2.ZERO).grow(viewers[cell] + CELL))
		_fill_circle(_explored, cell, viewers[cell], EXPLORED)
	image = _explored.duplicate()
	for cell in viewers:
		_fill_circle(image, cell, viewers[cell], VISIBLE)
	_bytes = image.get_data()


## Marks ground as explored, from the next update on.
func explore(center: Vector3, radius: float) -> void:
	_fill_circle(_explored, cell_of(center), radius, EXPLORED)


func cell_of(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / CELL), floori(point.z / CELL)) + Vector2i.ONE * (_size / 2)


func is_visible(cell: Vector2i) -> bool:
	return _has(cell, 0)


func is_explored(cell: Vector2i) -> bool:
	return _has(cell, 1)


func _has(cell: Vector2i, channel: int) -> bool:
	if cell.x < 0 or cell.y < 0 or cell.x >= _size or cell.y >= _size:
		return false
	return _bytes[(cell.y * _size + cell.x) * 2 + channel] > 0


static func _fill_circle(target: Image, center: Vector2i, radius: float, color: Color) -> void:
	if not _circles.has(radius):
		var rows := PackedInt32Array()
		var cells := radius / CELL
		for y in ceili(cells):
			rows.append(int(sqrt(cells * cells - y * y)))
		_circles[radius] = rows
	var half_widths := _circles[radius]
	for y in half_widths.size():
		var half := half_widths[y]
		target.fill_rect(Rect2i(center.x - half, center.y - y, half * 2 + 1, 1), color)
		if y > 0:
			target.fill_rect(Rect2i(center.x - half, center.y + y, half * 2 + 1, 1), color)


func save_state() -> Dictionary:
	return {
		explored = _explored.get_data(),
		known = known.values().map(func(each: BuildingSighting) -> Array: return each.save_state()),
	}


func load_state(state: Dictionary, game: Match) -> void:
	_explored = Image.create_from_data(_size, _size, false, Image.FORMAT_RG8, state.explored)
	for each: Array in state.known:
		var sighting := BuildingSighting.from_state(each, game)
		known[sighting.entity_id] = sighting
