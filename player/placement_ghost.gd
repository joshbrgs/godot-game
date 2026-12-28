class_name PlacementGhost
extends Node3D
## Preview of the building about to be placed, with one coloured tile per cell.

const GOOD := Color(0.3, 0.9, 0.4, 0.45)
## Metres between the marks around a keep's land.
const BORDER_SPACING := 2.5
const BAD := Color(0.95, 0.25, 0.2, 0.55)

var data: BuildingData
var turns := 0
var cells: Rect2i
var result := PlacementSystem.Result.OK

## What the border was last drawn for.
var _border_of := PackedVector3Array()

@onready var _box: MeshInstance3D = $Box
@onready var _tiles: MultiMeshInstance3D = $Tiles
@onready var _border: MultiMeshInstance3D = $Border


func start(p_data: BuildingData) -> void:
	data = p_data
	show()


func stop() -> void:
	data = null
	hide()


func is_active() -> bool:
	return data != null


func update(game: Match, point: Vector3, player_id: int) -> void:
	cells = game.placement.cells_at(data, game.economy.snap(data, point, player_id), turns)
	result = game.placement.check(data, cells.position, turns, player_id)
	var area := game.placement.cells_to_world(cells)
	var center := area.get_center()
	var ground := game.terrain.height_range(area).y
	if not is_finite(ground): # Entirely off the map.
		ground = 0.0
	global_position = Vector3(center.x, ground, center.y)

	var box: BoxMesh = _box.mesh
	box.size = Vector3(area.size.x - 0.4, data.height, area.size.y - 0.4)
	_box.position.y = data.height / 2
	var material: StandardMaterial3D = _box.material_override
	material.albedo_color = GOOD if result == PlacementSystem.Result.OK else BAD
	_update_tiles(game, area, player_id)
	_update_border(game, player_id)


## Marks the edge of the land that the player's keeps cover.
func _update_border(game: Match, player_id: int) -> void:
	_border.visible = not data.stands_alone
	var circles := PackedVector3Array()
	for keep in game.placement.keeps_of(player_id):
		var middle := keep.footprint.get_center()
		circles.append(Vector3(middle.x, keep.build_radius(), middle.y))
	if circles == _border_of:
		return
	_border_of = circles
	var marks: Array[Vector3] = []
	for circle in circles:
		var count := int(TAU * circle.y / BORDER_SPACING)
		for i in count:
			var at := Vector2(circle.x, circle.z) + Vector2.from_angle(TAU * i / count) * circle.y
			if game.terrain.bounds().has_point(at) and not _is_inside_another(at, circle, circles):
				marks.append(Vector3(at.x, game.terrain.height_at(at.x, at.y) + 0.3, at.y))
	_border.multimesh.instance_count = marks.size()
	for i in marks.size():
		_border.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, marks[i]))


func _is_inside_another(at: Vector2, circle: Vector3, circles: PackedVector3Array) -> bool:
	for other in circles:
		if other != circle and Vector2(other.x, other.z).distance_to(at) < other.y:
			return true
	return false


func _update_tiles(game: Match, area: Rect2, player_id: int) -> void:
	var tiles := _tiles.multimesh
	tiles.instance_count = cells.size.x * cells.size.y
	# Slope and enemies apply to the footprint as a whole, so they turn every tile red.
	var all_bad := result in [PlacementSystem.Result.TOO_STEEP, PlacementSystem.Result.ENEMY_UNITS,
			PlacementSystem.Result.TOO_FAR]
	for i in tiles.instance_count:
		var offset := Vector2i(i % cells.size.x, i / cells.size.x)
		var bad := all_bad or game.placement.check_cell(cells.position + offset, player_id) != PlacementSystem.Result.OK
		var at := (Vector2(offset) + Vector2(0.5, 0.5)) * PlacementSystem.CELL - area.size / 2
		tiles.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(at.x, 0.15, at.y)))
		tiles.set_instance_color(i, BAD if bad else GOOD)
