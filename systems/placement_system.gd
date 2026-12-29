class_name PlacementSystem
extends Node
## The build grid: which cells are taken, and whether a building may go somewhere.

enum Result { OK, OUT_OF_BOUNDS, UNEXPLORED, OCCUPIED, WATER, TREES, ENEMY_UNITS, TOO_STEEP, TOO_FAR, ROAD, LAND }

## Sections of wall or road in one order.
const MAX_LINE := 40
const CELL := float(Terrain.SPACING)

var _game: Match
var _occupied: Dictionary[Vector2i, int] = {}


func setup(game: Match) -> void:
	_game = game


static func describe(result: Result) -> String:
	match result:
		Result.OUT_OF_BOUNDS: return "Outside the map"
		Result.UNEXPLORED: return "You have not explored this ground"
		Result.OCCUPIED: return "Something is already built here"
		Result.WATER: return "Can't build on water"
		Result.TREES: return "Trees are in the way: chop them first"
		Result.ENEMY_UNITS: return "Enemy units are in the way"
		Result.TOO_FAR: return "Too far from a finished keep or village"
		Result.ROAD: return "There is a paved road here already"
		Result.LAND: return "Bridges go over water: drag from one bank to the other"
		Result.TOO_STEEP: return "Ground is too steep"
	return ""


## Cells covered by a building whose footprint is centred as near as possible to [param point].
func cells_at(data: BuildingData, point: Vector3, turns: int) -> Rect2i:
	var size := data.rotated_size(turns)
	var corner := Vector2(point.x, point.z) / CELL - Vector2(size) / 2.0
	return Rect2i(Vector2i(corner.round()), size)


## Cells of a wall or road from one to the other. Each shares an edge with the next, so that nothing
## slips through diagonally.
static func line(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = [from]
	var steps := (to - from).abs()
	var direction := (to - from).sign()
	var at := from
	var gone := Vector2i.ZERO
	while at != to and cells.size() < MAX_LINE:
		# Along whichever axis is further behind.
		if (gone.x + 0.5) * steps.y < (gone.y + 0.5) * steps.x:
			at.x += direction.x
			gone.x += 1
		else:
			at.y += direction.y
			gone.y += 1
		cells.append(at)
	return cells


## The cells of anything that is drawn in lines. Bridges are straight and two cells wide.
static func sections(data: BuildingData, from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	if not data.is_bridge:
		return line(from, to)
	var along := Vector2i.RIGHT if absi(to.x - from.x) >= absi(to.y - from.y) else Vector2i.DOWN
	var way := (to - from) * along
	var direction := along * (1 if way.x + way.y >= 0 else -1)
	var cells: Array[Vector2i] = []
	for i in mini(absi(way.x + way.y) + 1, MAX_LINE):
		cells.append(from + direction * i)
		cells.append(from + direction * i + Vector2i(along.y, along.x))
	return cells


func cells_to_world(cells: Rect2i) -> Rect2:
	return Rect2(Vector2(cells.position) * CELL, Vector2(cells.size) * CELL)


func check(data: BuildingData, cell: Vector2i, turns: int, player_id: int) -> Result:
	var cells := Rect2i(cell, data.rotated_size(turns))
	for y in range(cells.position.y, cells.end.y):
		for x in range(cells.position.x, cells.end.x):
			var result := check_cell(Vector2i(x, y), player_id)
			if data.is_bridge and result in [Result.OK, Result.TREES, Result.WATER]:
				result = Result.OK if result == Result.WATER else Result.LAND
			if result != Result.OK:
				return result
	if data.is_road and _game.roads.road_in(cell) == RoadSystem.Kind.PAVED:
		return Result.ROAD
	var area := cells_to_world(cells)
	for unit in _game.entities.awake_units():
		# Hidden enemies must not be given away; they get shoved aside once work starts.
		if unit.owner_id != player_id and _game.fog.can_see(player_id, unit.global_position) and area.has_point(Vector2(unit.global_position.x, unit.global_position.z)):
			return Result.ENEMY_UNITS
	var heights := _game.terrain.height_range(area)
	if not data.is_bridge and heights.y - heights.x > data.max_unevenness:
		return Result.TOO_STEEP
	if not data.stands_alone and not is_in_reach(area.get_center(), player_id, data.is_rural):
		return Result.TOO_FAR
	return Result.OK


## Whether one of the player's finished keeps, or with [param rural] village halls, covers this
## spot on the ground plane.
func is_in_reach(point: Vector2, player_id: int, rural := false) -> bool:
	for center in centers_of(player_id, rural):
		if center.footprint.get_center().distance_to(point) <= center.build_radius():
			return true
	return false


## Finished keeps, and with [param rural] also village halls.
func centers_of(player_id: int, rural: bool) -> Array[Building]:
	return _game.entities.all_buildings().filter(func(b: Building) -> bool:
		return (b.owner_id == player_id and b.is_complete() and not b.needs_lord() and b.data.build_radius > 0.0
				and (rural or b.data.is_base)))


## Finished ones with a lord only.
func keeps_of(player_id: int) -> Array[Building]:
	return _game.entities.all_buildings().filter(func(b: Building) -> bool:
		return b.owner_id == player_id and b.data.is_base and b.is_complete() and not b.needs_lord())


## Only what can be decided for a single cell: map bounds, exploration and occupancy.
func check_cell(cell: Vector2i, player_id: int) -> Result:
	var area := cells_to_world(Rect2i(cell, Vector2i.ONE))
	if not _game.terrain.bounds().encloses(area):
		return Result.OUT_OF_BOUNDS
	var center := area.get_center()
	if not _game.fog.is_explored(player_id, Vector3(center.x, 0, center.y)):
		return Result.UNEXPLORED
	if _occupied.has(cell):
		return Result.OCCUPIED
	if _game.terrain.height_range(area).x < Terrain.WATER_LEVEL:
		return Result.WATER
	return Result.TREES if _game.forest.has_tree(cell) else Result.OK


## Whether wheat could grow there.
func is_open_field(cell: Vector2i) -> bool:
	var area := cells_to_world(Rect2i(cell, Vector2i.ONE))
	if not _game.terrain.bounds().encloses(area) or _occupied.has(cell) or _game.forest.has_tree(cell):
		return false
	var heights := _game.terrain.height_range(area)
	return heights.x > Terrain.WATER_LEVEL and heights.y - heights.x < 1.2 and heights.y < Terrain.SNOW_FROM


## Id of the building standing there, or 0.
func building_id_at(point: Vector3) -> int:
	return building_id_in(Vector2i((Vector2(point.x, point.z) / CELL).floor()))


func building_id_in(cell: Vector2i) -> int:
	return _occupied.get(cell, 0)


func reserve(cells: Rect2i, entity_id: int) -> void:
	for y in range(cells.position.y, cells.end.y):
		for x in range(cells.position.x, cells.end.x):
			_occupied[Vector2i(x, y)] = entity_id


func release(cells: Rect2i) -> void:
	for y in range(cells.position.y, cells.end.y):
		for x in range(cells.position.x, cells.end.x):
			_occupied.erase(Vector2i(x, y))
