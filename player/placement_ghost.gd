class_name PlacementGhost
extends Node3D
## Preview of the building about to be placed, with one coloured tile per cell.

const GOOD := Color(0.3, 0.9, 0.4, 0.45)
## Metres between the marks around a keep's land.
const BORDER_SPACING := 2.5
const BAD := Color(0.95, 0.25, 0.2, 0.55)

var data: BuildingData
var turns := 0
## Id of the building that is being moved, or 0.
var moves := 0
var cells: Rect2i
var result := PlacementSystem.Result.OK
## The sections of a wall being drawn. For other buildings, empty.
var line: Array[Vector2i] = []

## Where the line starts, if it has been started.
var _line_from: Variant = null

## What the border was last drawn for.
var _border_of := PackedVector3Array()

@onready var _box: MeshInstance3D = $Box
@onready var _tiles: MultiMeshInstance3D = $Tiles
@onready var _border: MultiMeshInstance3D = $Border
@onready var _yield: Label3D = $Yield


## With [param moved], that building is what is going to stand there.
func start(p_data: BuildingData, moved: Building = null) -> void:
	data = p_data
	moves = moved.entity_id if moved else 0
	if moved:
		turns = moved.turns
	show()


func stop() -> void:
	data = null
	moves = 0
	line = []
	_line_from = null
	hide()


func is_active() -> bool:
	return data != null


## Starts drawing a wall from the cell pointed at now.
func begin_line() -> void:
	_line_from = cells.position


func end_line() -> void:
	_line_from = null


func is_drawing() -> bool:
	return _line_from != null


## How many sections of the line can be built.
func good_sections(game: Match, player_id: int) -> int:
	return line.filter(func(cell: Vector2i) -> bool:
		return game.placement.check(data, cell, 0, player_id) == PlacementSystem.Result.OK).size()


func update(game: Match, point: Vector3, player_id: int) -> void:
	game.placement.ignoring = moves
	_update(game, point, player_id)
	game.placement.ignoring = 0


func _update(game: Match, point: Vector3, player_id: int) -> void:
	cells = game.placement.cells_at(data, point, turns)
	result = game.placement.check(data, cells.position, turns, player_id)
	if data.is_stairs and result == PlacementSystem.Result.NO_RAMPART:
		# Turn by themselves if that helps.
		var turned := game.placement.cells_at(data, point, turns + 1)
		if game.placement.check(data, turned.position, turns + 1, player_id) == PlacementSystem.Result.OK:
			turns = (turns + 1) % 4
			cells = turned
			result = PlacementSystem.Result.OK
	if data.is_line():
		line = PlacementSystem.sections(data, _line_from if is_drawing() else cells.position, cells.position)
		if good_sections(game, player_id) > 0:
			result = PlacementSystem.Result.OK
	var area := game.placement.cells_to_world(cells)
	var center := area.get_center()
	var ground := game.terrain.height_range(area).y
	if not is_finite(ground): # Entirely off the map.
		ground = 0.0
	global_position = Vector3(center.x, ground, center.y)

	_box.mesh = data.model(1)
	_box.basis = Basis.IDENTITY
	_box.rotation.y = 0.0 if data.is_line() or data.is_stairs else PI / 2.0 * turns
	if data.is_shore:
		_box.rotation.y = Building.shore_turn(game.placement.way_to_water(cells))
	var facing := game.placement.stairs_facing(cells, player_id, turns >= 2) if data.is_stairs else Vector2i.ZERO
	if facing:
		_box.basis = Building.stairs_turn(facing, game.placement.wall_beside_stairs(cells, facing, player_id))
	var material: StandardMaterial3D = _box.material_override
	material.albedo_color = GOOD if result == PlacementSystem.Result.OK else BAD
	if data.is_line():
		_update_line(game, player_id)
	else:
		_update_tiles(game, area, player_id)
	_update_border(game, player_id)
	_update_yield(game, area, player_id)
	if data.is_earthwork:
		_show_height(game)


## What it would earn here, right where the player is looking.
func _update_yield(game: Match, area: Rect2, player_id: int) -> void:
	var caravans := game.placement.caravans_needed(data, cells, player_id)
	_yield.visible = (data.earns() or data.caravans > 0) and result == PlacementSystem.Result.OK
	_yield.position.y = data.height + 2.0
	if data.caravans > 0:
		_yield.text = "Takes %d caravan%s" % [caravans, "" if caravans == 1 else "s"] if caravans else "Workers can build it here"
		_yield.modulate = Color("ffe2a0")
	elif _yield.visible:
		_yield.text = "+%.1f %s" % [game.economy.income_at(data, area, player_id), Account.NAMES[data.income_kind]]
		_yield.modulate = Account.COLORS[data.income_kind].lightened(0.35)


## How high the ground is going to be.
func _show_height(game: Match) -> void:
	var from := line[0] if line else cells.position
	var lift := Earthworks.LIFTS[turns]
	var change := game.earthworks.height_from(from, lift) - game.terrain.height_at(global_position.x, global_position.z)
	_yield.visible = true
	_yield.text = "%s\nhere: %+.1f m" % ["Level with where you begin" if lift == 0.0 else "%+.1f m from where you begin" % lift, change]
	_yield.modulate = Color("ffe2a0")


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


func _update_line(game: Match, player_id: int) -> void:
	var tiles := _tiles.multimesh
	var per_section := data.size.x * data.size.y
	tiles.instance_count = line.size() * per_section
	for i in line.size():
		var bad := game.placement.check(data, line[i], 0, player_id) != PlacementSystem.Result.OK
		for j in per_section:
			var cell := line[i] + Vector2i(j % data.size.x, j / data.size.x)
			var at := (Vector2(cell) + Vector2.ONE / 2.0) * PlacementSystem.CELL
			var ground := Vector3(at.x, maxf(game.terrain.height_at(at.x, at.y), Terrain.WATER_LEVEL) + 0.15, at.y)
			tiles.set_instance_transform(i * per_section + j, Transform3D(Basis.IDENTITY, ground - global_position))
			tiles.set_instance_color(i * per_section + j, BAD if bad else GOOD)


func _update_tiles(game: Match, area: Rect2, player_id: int) -> void:
	var tiles := _tiles.multimesh
	tiles.instance_count = cells.size.x * cells.size.y
	# Slope and enemies apply to the footprint as a whole, so they turn every tile red.
	var all_bad := result in [PlacementSystem.Result.TOO_STEEP, PlacementSystem.Result.ENEMY_UNITS,
			PlacementSystem.Result.TOO_FAR, PlacementSystem.Result.NO_WATER]
	for i in tiles.instance_count:
		var offset := Vector2i(i % cells.size.x, i / cells.size.x)
		var bad := all_bad or result != PlacementSystem.Result.OK and game.placement.check_cell(cells.position + offset, player_id) != PlacementSystem.Result.OK
		var at := (Vector2(offset) + Vector2(0.5, 0.5)) * PlacementSystem.CELL - area.size / 2
		tiles.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(at.x, 0.15, at.y)))
		tiles.set_instance_color(i, BAD if bad else GOOD)
