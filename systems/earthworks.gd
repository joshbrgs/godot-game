class_name Earthworks
extends RefCounted
## Moves the ground: where workers were told to level it, and a little below every wall, so that it stands well.

## How much steeper than level the ground below a section of wall may stay, by its width.
const WALL_SLOPE := 0.3
## Height between neighbouring corners of the grid that everybody can still walk up.
const BANK := 0.9
## How many corners further the banks around may reach.
const BANKS := 8
## One order raises or lowers the ground by so much in all, in metres.
const HIGHEST := 6.0
## What the ground can be made next to where one begins: as high, higher or lower. By how often one turns it.
const LIFTS: Array[float] = [0.0, 1.5, 3.0, -1.5]

var _game: Match


func _init(game: Match) -> void:
	_game = game


## Before a wall goes up. Sections that already stand keep their ground.
func level(wall: Building) -> void:
	var corners := _corners_of(wall.cells)
	var free: Array[Vector2i] = []
	var fixed := PackedFloat32Array()
	var all := PackedFloat32Array()
	for corner in corners:
		all.append(_game.terrain.corner_height(corner))
		if _may_move(corner, wall.entity_id):
			free.append(corner)
		else:
			fixed.append(all[-1])
	if free.is_empty() or Array(all).max() - Array(all).min() < 0.1:
		return
	var middle := _mean(fixed if fixed else all)
	var most := WALL_SLOPE * wall.footprint.size.x / 2.0
	var wanted: Dictionary[Vector2i, float] = {}
	for corner in free:
		wanted[corner] = clampf(_game.terrain.corner_height(corner), middle - most, middle + most)
	# Its top is even between its four corners.
	var from := wall.cells.position
	for corner in free:
		var share := Vector2(corner - from) / Vector2(wall.cells.size)
		if fmod(share.x, 1.0) == 0.0 and fmod(share.y, 1.0) == 0.0:
			continue
		var at := func(x: int, y: int) -> float:
			var end := from + Vector2i(x, y) * wall.cells.size
			return wanted.get(end, _game.terrain.corner_height(end))
		wanted[corner] = lerpf(lerpf(at.call(0, 0), at.call(1, 0), share.x), lerpf(at.call(0, 1), at.call(1, 1), share.x), share.y)
	_move(wanted, wall.entity_id)


## When workers are done with it.
func shape(site: Building) -> void:
	var wanted: Dictionary[Vector2i, float] = {}
	for corner in _corners_of(site.cells):
		if _may_move(corner, site.entity_id):
			wanted[corner] = site.earth_to
	_move(wanted, site.entity_id)


## How high the ground should be if one begins at [param cell].
func height_from(cell: Vector2i, lift: float) -> float:
	return maxf(_mean(_game.terrain.corners_of(cell)) + lift, Terrain.WATER_LEVEL + 0.3)


## Whether there is anything to do, and it is not too much.
func can_shape(cells: Rect2i, to: float) -> bool:
	var most := 0.0
	for corner in _corners_of(cells):
		if _may_move(corner, 0):
			most = maxf(most, absf(_game.terrain.corner_height(corner) - to))
	return most > 0.05 and most <= HIGHEST


## Everything that stands or lies there goes up or down with it.
func _move(wanted: Dictionary[Vector2i, float], id: int) -> void:
	for corner: Vector2i in wanted.keys():
		if absf(wanted[corner] - _game.terrain.corner_height(corner)) < 0.01:
			wanted.erase(corner)
	if wanted.is_empty():
		return
	_add_banks(wanted, id)
	_game.terrain.reshape(wanted)
	var area := Rect2i(wanted.keys()[0], Vector2i.ZERO)
	for corner in wanted:
		area = area.expand(corner)
	area = Rect2i(area.position - Vector2i.ONE, area.size + Vector2i.ONE * 2)
	var settled: Dictionary[int, bool] = {}
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var other := _game.placement.building_id_in(Vector2i(x, y))
			if other and not settled.has(other):
				settled[other] = true
				_game.entities.get_building(other).settle()
	_game.scenery.clear(area)
	_game.forest.settle(area)
	var ground := _game.placement.cells_to_world(area)
	for unit in _game.entities.awake_units():
		var at := Vector2(unit.global_position.x, unit.global_position.z)
		if ground.has_point(at) and not _game.terrain.is_deck(at) and not unit.data.is_boat:
			unit.global_position.y = _game.terrain.height_at(at.x, at.y)
	_game.navigation.refresh_ground(ground)


## The ground around it follows, so that one can walk up there.
func _add_banks(wanted: Dictionary[Vector2i, float], id: int) -> void:
	var edge: Array[Vector2i] = []
	edge.assign(wanted.keys())
	for ring in BANKS:
		var next: Array[Vector2i] = []
		for corner in edge:
			for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var other := corner + way
				if wanted.has(other) or not _game.terrain.has_corner(other):
					continue
				var height := _game.terrain.corner_height(other)
				var eased := clampf(height, wanted[corner] - BANK, wanted[corner] + BANK)
				if eased != height and _may_move(other, id):
					wanted[other] = eased
					next.append(other)
		edge = next


## Not below what already stands, nor at the water's edge or on a mountain.
func _may_move(corner: Vector2i, id: int) -> bool:
	if not _game.terrain.has_corner(corner) or _game.terrain.corner_height(corner) < Terrain.WATER_LEVEL + 0.1:
		return false
	for offset: Vector2i in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.UP, -Vector2i.ONE]:
		var cell := corner + offset
		if _game.terrain.is_mountain(cell):
			return false
		var other := _game.placement.building_id_in(cell)
		if other and other != id:
			var building := _game.entities.get_building(other)
			if building and building.is_started() and not building.data.is_earthwork:
				return false
		var area := _game.placement.cells_to_world(Rect2i(cell, Vector2i.ONE))
		if _game.digs.covers(area) or _game.delves.covers(area) or _game.beasts.covers(area):
			return false
	return true


static func _corners_of(cells: Rect2i) -> Array[Vector2i]:
	var corners: Array[Vector2i] = []
	for y in range(cells.position.y, cells.end.y + 1):
		for x in range(cells.position.x, cells.end.x + 1):
			corners.append(Vector2i(x, y))
	return corners


static func _mean(heights: PackedFloat32Array) -> float:
	var total := 0.0
	for height in heights:
		total += height
	return total / heights.size()
