class_name RoadSystem
extends Node
## Dirt roads that come with the map and paved ones that players build. Everybody moves faster on
## them, whoever they belong to, and [method route] finds out when a detour over them saves time.
## Roads are plain data on the build grid, not entities; only unfinished stretches are buildings.

## A cell looks different on the local player's map.
signal shown(cell: Vector2i)

enum Kind { NONE, DIRT, PAVED }

## How much faster than on open ground.
const PACE: Dictionary[Kind, float] = {Kind.NONE: 1.0, Kind.DIRT: 1.25, Kind.PAVED: 1.5}
const CELL := float(Terrain.SPACING)
## A dirt road's strength from which it counts.
const DIRT_STRENGTH := 0.4
const MAX_UNEVENNESS := 1.5
## Shorter trips don't look for a road.
const MIN_TRIP := 20.0
## Roads further than this from both ends of a trip aren't considered.
const REACH := 48.0
## Side of the squares that roads are sorted into, to find those nearby.
const BUCKET := 8
## Directions in which to look for the nearest road.
const SECTORS := 8
## Trips that start and end in the same squares of this size share a route.
const SHARED := 8.0
const MAX_ROUTES := 400
## A road must save at least this share of the time.
const WORTHWHILE := 0.04
const NEIGHBOURS: Array[Vector2i] = [
	Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 0),
	Vector2i(1, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1),
]
## Seconds between looking for roads that came into view.
const LOOK_INTERVAL := 0.5

var _game: Match
var _half: int
var _roads: Dictionary[Vector2i, Kind] = {}
## Dirt roads that something was built on.
var _lost: Dictionary[Vector2i, bool] = {}
## By cell. Next to a road counts too, or an army would have to walk in single file.
var _paces := PackedFloat32Array()
var _graph := AStar2D.new()
var _buckets: Dictionary[Vector2i, Dictionary] = {}
var _routes: Dictionary[Vector4i, PackedVector3Array] = {}
## Paved cells as the local player knows them, and those that may have changed since.
var _known: Dictionary[Vector2i, bool] = {}
var _changed: Dictionary[Vector2i, bool] = {}
var _until_look := 0.0


func setup(game: Match) -> void:
	_game = game
	_half = game.terrain.size / Terrain.SPACING / 2
	_paces.resize(_half * _half * 4)
	_paces.fill(1.0)
	for y in range(-_half, _half):
		for x in range(-_half, _half):
			var cell := Vector2i(x, y)
			if game.terrain.dirt_at(cell) >= DIRT_STRENGTH and _is_walkable(cell):
				_set_road(cell, Kind.DIRT)


func road_in(cell: Vector2i) -> Kind:
	return _roads.get(cell, Kind.NONE)


func pave(cell: Vector2i) -> void:
	_set_road(cell, Kind.PAVED)
	_changed[cell] = true


## Something was built there.
func remove(cells: Rect2i) -> void:
	for y in range(cells.position.y, cells.end.y):
		for x in range(cells.position.x, cells.end.x):
			var cell := Vector2i(x, y)
			if _roads.has(cell):
				if _game.terrain.dirt_at(cell) >= DIRT_STRENGTH:
					_lost[cell] = true
				_set_road(cell, Kind.NONE)
				_changed[cell] = true


## What to multiply a unit's speed by.
func pace_at(point: Vector3) -> float:
	var x := floori(point.x / CELL) + _half
	var y := floori(point.z / CELL) + _half
	if x < 0 or y < 0 or x >= _half * 2 or y >= _half * 2:
		return 1.0
	return _paces[y * _half * 2 + x]


## The part of the way that is best walked on a road, from where to join it to where to leave
## it. Empty if going straight is as good. Doesn't know about obstacles off the road.
func route(from: Vector3, to: Vector3) -> PackedVector3Array:
	if _roads.is_empty() or Vector2(from.x - to.x, from.z - to.z).length() < MIN_TRIP:
		return PackedVector3Array()
	var key := Vector4i((Vector4(from.x, from.z, to.x, to.z) / SHARED).floor())
	if not _routes.has(key):
		if _routes.size() >= MAX_ROUTES:
			_routes.clear()
		_routes[key] = _find_route(Vector2(from.x, from.z), Vector2(to.x, to.z))
	return _routes[key]


## Whether [method route] has the answer already.
func is_route_known(from: Vector3, to: Vector3) -> bool:
	return _roads.is_empty() or _routes.has(Vector4i((Vector4(from.x, from.z, to.x, to.z) / SHARED).floor()))


func save_state() -> Dictionary:
	return {
		paved = _roads.keys().filter(func(cell: Vector2i) -> bool: return _roads[cell] == Kind.PAVED),
		lost = _lost.keys(),
		known = _known.keys(),
	}


func load_state(state: Dictionary) -> void:
	for cell: Vector2i in state.lost:
		_lost[cell] = true
		_set_road(cell, Kind.NONE)
	for cell: Vector2i in state.paved:
		pave(cell)
	for cell: Vector2i in state.known:
		_changed[cell] = true
		_show(cell, true)


func _physics_process(delta: float) -> void:
	_until_look -= delta
	if _until_look > 0.0 or _changed.is_empty():
		return
	_until_look = LOOK_INTERVAL
	for cell: Vector2i in _changed.keys():
		if _game.fog.can_see(Match.LOCAL_PLAYER, _middle(cell)):
			_changed.erase(cell)
			_show(cell, _roads.get(cell) == Kind.PAVED)


func _show(cell: Vector2i, paved: bool) -> void:
	if paved == _known.has(cell):
		return
	if paved:
		_known[cell] = true
		_game.scenery.clear(Rect2i(cell, Vector2i.ONE))
	else:
		_known.erase(cell)
	_game.terrain.show_paved(cell, paved)
	shown.emit(cell)


func _set_road(cell: Vector2i, kind: Kind) -> void:
	_routes.clear()
	var id := _id_of(cell)
	var bucket: Dictionary = _buckets.get_or_add(_bucket_of(cell), {})
	if kind == Kind.NONE:
		_roads.erase(cell)
		bucket.erase(cell)
		if _graph.has_point(id):
			_graph.remove_point(id)
	else:
		_roads[cell] = kind
		bucket[cell] = true
		_graph.add_point(id, _middle_2d(cell), PACE[Kind.PAVED] / PACE[kind])
		for step in NEIGHBOURS:
			if _roads.has(cell + step):
				_graph.connect_points(id, _id_of(cell + step))
	for step: Vector2i in NEIGHBOURS + [Vector2i.ZERO]:
		_update_pace(cell + step)


func _update_pace(cell: Vector2i) -> void:
	var at := cell + Vector2i.ONE * _half
	if at.x < 0 or at.y < 0 or at.x >= _half * 2 or at.y >= _half * 2:
		return
	var best := PACE[road_in(cell)]
	for step in NEIGHBOURS:
		best = maxf(best, PACE[road_in(cell + step)])
	_paces[at.y * _half * 2 + at.x] = best


func _is_walkable(cell: Vector2i) -> bool:
	var heights := _game.terrain.height_range(Rect2(Vector2(cell) * CELL, Vector2.ONE * CELL))
	return heights.x > Terrain.WADING_LEVEL and heights.y - heights.x < MAX_UNEVENNESS and not _game.terrain.is_mountain(cell)


func _find_route(from: Vector2, to: Vector2) -> PackedVector3Array:
	var straight := from.distance_to(to) * PACE[Kind.PAVED]
	var on := _nearest_roads(from)
	var off := _nearest_roads(to)
	if on.is_empty() or off.is_empty():
		return PackedVector3Array()
	# Costs are metres of paved road. The way to and from the road counts as open ground, and so
	# does going straight there, which is one more way for the search to choose.
	var start := _half * _half * 4
	var end := start + 1
	_graph.add_point(start, from)
	_graph.add_point(end, to, PACE[Kind.PAVED])
	_graph.connect_points(start, end, false)
	for i in on.size():
		_graph.add_point(end + 1 + i, _middle_2d(on[i]), PACE[Kind.PAVED])
		_graph.connect_points(start, end + 1 + i, false)
		_graph.connect_points(end + 1 + i, _id_of(on[i]), false)
	for cell in off:
		_graph.connect_points(_id_of(cell), end, false)
	var path := _graph.get_id_path(start, end)
	for id in range(start, end + 1 + on.size()):
		_graph.remove_point(id)
	if path.size() < 5:
		return PackedVector3Array()
	return _shorten(from, to, path.slice(2, -1), straight)


## Joins and leaves the road where that is quickest, and cuts its corners.
func _shorten(from: Vector2, to: Vector2, ids: PackedInt64Array, straight: float) -> PackedVector3Array:
	var cells: Array[Vector2i] = []
	# Cost from the first cell up to each.
	var costs := PackedFloat32Array([0.0])
	for id in ids:
		cells.append(_cell_of(id))
	for i in range(1, cells.size()):
		costs.append(costs[-1] + Vector2(cells[i] - cells[i - 1]).length() * CELL * PACE[Kind.PAVED] / PACE[_roads[cells[i]]])
	var first := 0
	var last := cells.size() - 1
	var best_on := INF
	var best_off := INF
	for i in cells.size():
		var on := from.distance_to(_middle_2d(cells[i])) * PACE[Kind.PAVED] - costs[i]
		if on < best_on:
			best_on = on
			first = i
		var off := to.distance_to(_middle_2d(cells[i])) * PACE[Kind.PAVED] + costs[i]
		if off < best_off:
			best_off = off
			last = i
	if last - first < 2 or best_on + best_off > straight * (1.0 - WORTHWHILE):
		return PackedVector3Array()
	var points := PackedVector3Array([_middle(cells[first])])
	var corner := first
	for i in range(first + 2, last + 1):
		if not _is_all_road(cells[corner], cells[i]):
			corner = i - 1
			points.append(_middle(cells[corner]))
	points.append(_middle(cells[last]))
	return points


func _is_all_road(from: Vector2i, to: Vector2i) -> bool:
	var steps := maxi(absi(to.x - from.x), absi(to.y - from.y)) * 2
	for i in range(1, steps):
		var at := Vector2(from).lerp(Vector2(to), float(i) / steps) + Vector2.ONE * 0.5
		if not _roads.has(Vector2i(at.floor())):
			return false
	return true


## The closest one in each direction, since the closest of all may lead nowhere.
func _nearest_roads(point: Vector2) -> Array[Vector2i]:
	var found: Dictionary[int, Vector2i] = {}
	var distances: Dictionary[int, float] = {}
	var middle := _bucket_of(Vector2i((point / CELL).floor()))
	var reach := ceili(REACH / CELL / BUCKET)
	for y in range(middle.y - reach, middle.y + reach + 1):
		for x in range(middle.x - reach, middle.x + reach + 1):
			for cell: Vector2i in _buckets.get(Vector2i(x, y), {}):
				var offset := _middle_2d(cell) - point
				var sector := int(posmod(floori(offset.angle() / TAU * SECTORS), SECTORS))
				var distance := offset.length()
				if distance < distances.get(sector, REACH):
					distances[sector] = distance
					found[sector] = cell
	var cells: Array[Vector2i] = []
	for cell: Vector2i in found.values():
		if cell not in cells:
			cells.append(cell)
	return cells


func _id_of(cell: Vector2i) -> int:
	return (cell.y + _half) * _half * 2 + cell.x + _half


func _cell_of(id: int) -> Vector2i:
	return Vector2i(id % (_half * 2) - _half, id / (_half * 2) - _half)


func _middle_2d(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2.ONE * 0.5) * CELL


func _middle(cell: Vector2i) -> Vector3:
	var at := _middle_2d(cell)
	return Vector3(at.x, _game.terrain.height_at(at.x, at.y), at.y)


func _bucket_of(cell: Vector2i) -> Vector2i:
	return Vector2i((Vector2(cell) / BUCKET).floor())
