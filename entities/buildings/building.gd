class_name Building
extends StaticBody3D
## A placed building. It reserves its cells immediately, but only blocks movement
## once a builder starts work, so distant sites can't be used as instant walls.

signal construction_started
signal completed

## Gap between footprint edge and visible walls.
const MARGIN := 0.2
const FOUNDATION_DEPTH := 3.0

var data: BuildingData
var entity_id: int
var owner_id: int
## Occupied cells of the build grid.
var cells: Rect2i
## Footprint on the world XZ plane.
var footprint: Rect2

var _work := 0.0

@onready var selectable: Selectable = $Selectable
@onready var _body: MeshInstance3D = $Body
@onready var _foundation: MeshInstance3D = $Foundation
@onready var _shape: CollisionShape3D = $CollisionShape3D


## Call after adding to the tree.
func setup(game: Match, p_data: BuildingData, p_entity_id: int, p_owner_id: int, p_cells: Rect2i) -> void:
	data = p_data
	entity_id = p_entity_id
	owner_id = p_owner_id
	cells = p_cells
	footprint = game.placement.cells_to_world(cells)
	var center := footprint.get_center()
	global_position = Vector3(center.x, game.terrain.height_range(footprint).y, center.y)

	var size := Vector3(footprint.size.x - MARGIN * 2, data.height, footprint.size.y - MARGIN * 2)
	var walls := BoxMesh.new()
	walls.size = size
	_body.mesh = walls
	_body.material_override = game.get_player_material(owner_id)
	# Hides the gap to the ground on uneven terrain.
	var base := BoxMesh.new()
	base.size = Vector3(footprint.size.x, FOUNDATION_DEPTH, footprint.size.y)
	_foundation.mesh = base
	_foundation.position.y = 0.1 - FOUNDATION_DEPTH / 2
	var box := BoxShape3D.new()
	box.size = size
	_shape.shape = box
	_shape.position.y = data.height / 2
	selectable.setup(self, entity_id, owner_id, data.id, footprint.size.length() / 2)
	_update_body()


func is_started() -> bool:
	return _work > 0.0


func is_complete() -> bool:
	return _work >= data.build_time


func progress() -> float:
	return clampf(_work / data.build_time, 0.0, 1.0)


func add_work(seconds: float) -> void:
	if is_complete():
		return
	var was_started := is_started()
	_work += seconds
	_update_body()
	if not was_started:
		construction_started.emit()
	if is_complete():
		completed.emit()


## Distance from the footprint edge; zero inside.
func distance_to(point: Vector3) -> float:
	var flat := Vector2(point.x, point.z)
	return flat.distance_to(flat.clamp(footprint.position, footprint.end))


## The spot nearest to [param from] that is [param gap] metres outside the footprint.
func approach_point(from: Vector3, gap: float) -> Vector3:
	var area := footprint.grow(gap)
	var point := Vector2(from.x, from.z)
	if area.has_point(point):
		var to_left := point.x - area.position.x
		var to_right := area.end.x - point.x
		var to_top := point.y - area.position.y
		var to_bottom := area.end.y - point.y
		var nearest := minf(minf(to_left, to_right), minf(to_top, to_bottom))
		if nearest == to_left:
			point.x = area.position.x
		elif nearest == to_right:
			point.x = area.end.x
		elif nearest == to_top:
			point.y = area.position.y
		else:
			point.y = area.end.y
	else:
		point = point.clamp(area.position, area.end)
	return Vector3(point.x, from.y, point.y)


func _update_body() -> void:
	var amount := maxf(progress(), 0.05)
	_body.scale.y = amount
	_body.position.y = data.height * amount / 2
