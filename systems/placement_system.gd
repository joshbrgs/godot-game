class_name PlacementSystem
extends Node
## The build grid: which cells are taken, and whether a building may go somewhere.

enum Result { OK, OUT_OF_BOUNDS, UNEXPLORED, OCCUPIED, WATER, ENEMY_UNITS, TOO_STEEP, TOO_FAR, ROAD, LAND, NO_RAMPART, NO_WATER, DAYLIGHT, NEAR_KEEP, DUG_ALREADY, NOBODY_FELL }

## How far from a boathouse's edge the water may begin, in metres.
const SHORE := 6.0

## Sections of wall or road in one order.
const MAX_LINE := 40
const CELL := float(Terrain.SPACING)

var _game: Match
## Id of a building that is about to move, and so is not in the way. Set it only while asking.
var ignoring := 0
var _occupied: Dictionary[Vector2i, int] = {}


func setup(game: Match) -> void:
	_game = game


static func describe(result: Result) -> String:
	match result:
		Result.OUT_OF_BOUNDS: return "Outside the map"
		Result.UNEXPLORED: return "You have not explored this ground"
		Result.OCCUPIED: return "Something is already built here"
		Result.WATER: return "Can't build on water"
		Result.ENEMY_UNITS: return "Enemy units are in the way"
		Result.TOO_FAR: return "Too far from a finished keep or village"
		Result.ROAD: return "There is a paved road here already"
		Result.LAND: return "Bridges go over water: drag from one bank to the other"
		Result.NO_RAMPART: return "Stairs lead up to a rampart: place them alongside one"
		Result.NO_WATER: return "This has to stand at the water's edge, by a lake or a river"
		Result.DAYLIGHT: return "Too early to make camp: wait for the evening"
		Result.NEAR_KEEP: return "People have always lived here, and found all there was: dig further from your keeps"
		Result.DUG_ALREADY: return "Somebody digs there already"
		Result.NOBODY_FELL: return "It has to stand next to a fallen enemy of rank"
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


## The cells of anything that is drawn in lines, or the first cell of each section where those are bigger.
## Bridges are straight and two cells wide.
static func sections(data: BuildingData, from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	if data.is_rampart() or data.is_earthwork:
		var blocks := line(Vector2i.ZERO, Vector2i((Vector2(to - from) / Vector2(data.size)).round()))
		for i in blocks.size():
			blocks[i] = from + blocks[i] * data.size
		return blocks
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
			if data.is_bridge and result in [Result.OK, Result.WATER]:
				result = Result.OK if result == Result.WATER else Result.LAND
			if data.is_shore and result == Result.WATER and _game.terrain.height_range(cells_to_world(Rect2i(x, y, 1, 1))).x > Terrain.WADING_LEVEL:
				result = Result.OK # The shallows.
			if result != Result.OK:
				return result
	if data.is_dig and _game.digs.is_taken(cells_to_world(cells)):
		return Result.DUG_ALREADY
	if data.is_dig and is_in_reach(cells_to_world(cells).get_center(), player_id):
		return Result.NEAR_KEEP
	if data.is_camp and not _game.rest.is_evening() and not _game.outlaw.is_active_for(player_id) and not _game.wanderer.is_active_for(player_id):
		return Result.DAYLIGHT
	if data.is_effigy and _game.burials.enemy_near(middle_of(cells), player_id, BurialSystem.NEXT_TO_IT) == null:
		return Result.NOBODY_FELL
	if data.is_road and _game.roads.road_in(cell) == RoadSystem.Kind.PAVED:
		return Result.ROAD
	var area := cells_to_world(cells)
	for unit in _game.entities.awake_units():
		# Hidden enemies must not be given away; they get shoved aside once work starts.
		if unit.owner_id != player_id and _game.fog.can_see(player_id, unit.global_position) and area.has_point(Vector2(unit.global_position.x, unit.global_position.z)):
			return Result.ENEMY_UNITS
	var heights := _game.terrain.height_range(area)
	if data.is_earthwork:
		return Result.OK
	if not data.is_bridge and heights.y - heights.x > data.max_unevenness:
		return Result.TOO_STEEP
	if data.is_shore and way_to_water(cells) == Vector2i.ZERO:
		return Result.NO_WATER
	if data.is_stairs and stairs_facing(cells, player_id) == Vector2i.ZERO:
		return Result.NO_RAMPART
	if not data.stands_alone and not is_in_reach(area.get_center(), player_id, data.is_rural):
		return Result.TOO_FAR
	return Result.OK


func middle_of(cells: Rect2i) -> Vector3:
	var middle := cells_to_world(cells).get_center()
	return Vector3(middle.x, 0, middle.y)


## How many caravans it takes there. Workers can build a village by themselves where a keep covers the ground.
func caravans_needed(data: BuildingData, cells: Rect2i, player_id: int) -> int:
	if data.caravans > 0 and not data.is_base and is_in_reach(cells_to_world(cells).get_center(), player_id):
		return 0
	return data.caravans


## Those that could found [param data], and aren't on their way to a site. One that carries something can only
## go into a keep, which takes in what is on it.
func free_caravans(player_id: int, data: BuildingData = null) -> Array[Unit]:
	return _game.entities.units_of(player_id).filter(func(u: Unit) -> bool:
		return u.data.is_caravan and (u.haul.is_empty() or (data != null and data.is_base)) and not (u.order and u.order.state == &"Build"))


## Those stand in the way of boats.
func is_shore_building_near(area: Rect2) -> bool:
	var from := Vector2i((area.position / CELL).floor())
	var to := Vector2i((area.end / CELL).floor())
	for y in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			var id: int = _occupied.get(Vector2i(x, y), 0)
			if id and _game.entities.get_building(id).data.is_shore:
				return true
	return false


## On which side of a boathouse there the water is. Zero if there is none close enough.
func way_to_water(cells: Rect2i) -> Vector2i:
	var area := cells_to_world(cells)
	var middle := Vector3(area.get_center().x, 0, area.get_center().y)
	var nearest := _game.water.closest(middle, 0, area.size.x / 2.0 + SHORE)
	if nearest == WaterSystem.NOWHERE:
		return Vector2i.ZERO
	var offset := nearest - middle
	return Vector2i(int(signf(offset.x)), 0) if absf(offset.x) > absf(offset.z) else Vector2i(0, 1 if offset.z > 0.0 else -1)


## Which way stairs there would climb, along one of the player's ramparts. Zero if there is none beside the upper
## half of them. If both ways are possible, that is the way with an open foot, and else decided by [param reverse].
func stairs_facing(cells: Rect2i, player_id: int, reverse := false) -> Vector2i:
	var along := Vector2i.DOWN if cells.size.y > cells.size.x else Vector2i.RIGHT
	var best := Vector2i.ZERO
	for direction: Vector2i in ([-along, along] if reverse else [along, -along]):
		if wall_beside_stairs(cells, direction, player_id) == Vector2i.ZERO:
			continue
		var foot := stairs_landing(cells, -direction) - direction
		if not _occupied.has(foot) or _occupied[foot] == building_id_in(cells.position):
			return direction
		if best == Vector2i.ZERO:
			best = direction
	return best


## On which side of stairs the rampart is that they lead to. Zero if there is none.
func wall_beside_stairs(cells: Rect2i, facing: Vector2i, player_id: int) -> Vector2i:
	var landing := stairs_landing(cells, facing)
	for side: Vector2i in [Vector2i(facing.y, facing.x), -Vector2i(facing.y, facing.x)]:
		if [landing, landing - facing].all(func(cell: Vector2i) -> bool:
				var building := _game.entities.get_building(building_id_in(cell + side))
				return building != null and building.data.is_rampart() and building.owner_id == player_id):
			return side
	return Vector2i.ZERO


## The cell at the top, from where one steps onto the rampart beside it.
static func stairs_landing(cells: Rect2i, facing: Vector2i) -> Vector2i:
	return cells.end - Vector2i.ONE if facing.x + facing.y > 0 else cells.position


## Finished ramparts that share an edge with this one.
func joined_ramparts(rampart: Building) -> Array[Building]:
	var found: Array[Building] = []
	var cells := rampart.cells
	for i in cells.size.x:
		for cell: Vector2i in [Vector2i(cells.position.x + i, cells.position.y - 1), Vector2i(cells.position.x + i, cells.end.y),
				Vector2i(cells.position.x - 1, cells.position.y + i), Vector2i(cells.end.x, cells.position.y + i)]:
			var other := _game.entities.get_building(building_id_in(cell))
			if other and other.data.is_rampart() and other.is_complete() and other not in found:
				found.append(other)
	return found


## The finished rampart that someone at this spot stands on, or null.
func rampart_at(point: Vector3) -> Building:
	var id := building_id_at(point)
	var building := _game.entities.get_building(id) if id else null
	return building if building and building.data.is_rampart() and building.is_complete() else null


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
		return (b.owner_id == player_id and b.is_complete() and b.is_ruled() and b.data.build_radius > 0.0
				and (rural or b.data.is_base)))


## Finished ones with a lord only, and not while they are breached.
func keeps_of(player_id: int) -> Array[Building]:
	return _game.entities.all_buildings().filter(func(b: Building) -> bool:
		return b.owner_id == player_id and b.data.is_base and b.is_complete() and b.is_ruled())


## Only what can be decided for a single cell: map bounds, exploration and occupancy.
func check_cell(cell: Vector2i, player_id: int) -> Result:
	var area := cells_to_world(Rect2i(cell, Vector2i.ONE))
	if not _game.terrain.bounds().encloses(area):
		return Result.OUT_OF_BOUNDS
	var center := area.get_center()
	if not _game.fog.is_explored(player_id, Vector3(center.x, 0, center.y)):
		return Result.UNEXPLORED
	if _occupied.has(cell) and _occupied[cell] != ignoring:
		return Result.OCCUPIED
	if _game.digs.covers(area) or _game.delves.covers(area) or _game.beasts.covers(area):
		return Result.OCCUPIED
	if _game.terrain.height_range(area).x < Terrain.WATER_LEVEL or _game.terrain.is_brook(cell) or _game.terrain.is_swamp(center.x, center.y):
		return Result.WATER
	if _game.terrain.is_mountain(cell):
		return Result.TOO_STEEP
	return Result.OK


## Trees aren't in the way of anything: they go when a building is placed. But some would rather leave them.
func has_trees(cells: Rect2i) -> bool:
	for y in range(cells.position.y, cells.end.y):
		for x in range(cells.position.x, cells.end.x):
			if _game.forest.has_tree(Vector2i(x, y)):
				return true
	return false


## Whether wheat could grow there.
func is_open_field(cell: Vector2i) -> bool:
	var area := cells_to_world(Rect2i(cell, Vector2i.ONE))
	if not _game.terrain.bounds().encloses(area) or _occupied.has(cell) or _game.forest.has_tree(cell) or _game.terrain.is_mountain(cell):
		return false
	if _game.blight.is_barren(area.get_center()) or _game.terrain.is_brook(cell):
		return false
	var heights := _game.terrain.height_range(area)
	return heights.x > Terrain.WATER_LEVEL and heights.y - heights.x < 1.2 and heights.y < Terrain.SNOW_FROM


## Those with a cell within [param reach] metres along the axes.
func buildings_around(point: Vector3, reach: float) -> Array[Building]:
	var found: Array[Building] = []
	var from := Vector2i((Vector2(point.x - reach, point.z - reach) / CELL).floor())
	var to := Vector2i((Vector2(point.x + reach, point.z + reach) / CELL).floor())
	for y in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			var building := _game.entities.get_building(building_id_in(Vector2i(x, y)))
			if building and building not in found:
				found.append(building)
	return found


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
