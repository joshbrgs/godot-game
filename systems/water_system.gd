class_name WaterSystem
extends Node3D
## Where boats can go: a coarse grid over all water that is deep enough, fords included. Bridges are in the way.
## Also knows the shoals where there is fish, and which land hangs together.

## Some way that boats used may be blocked now, or open.
signal changed

const CELL := 4.0
## Boats need the ground to be lower than this. Shallower than what stops walkers, so both can use a ford.
const DRAFT := -0.6
## And that far around them, give or take a corner.
const CLEARANCE := 1.9
const NOWHERE := Vector3.INF

## Metres between shoals.
const SHOAL_SPACING := 36.0
## How close a boat has to be, and how many can fish in one without getting in each other's way.
const SHOAL_REACH := 5.0
const SHOAL_BOATS := 2
## Metres between the spots of [method coasts_near], and how many it looks for.
const COAST_STEP := 10.0
const COASTS := 12
const FISH_SHOWN := 5
const SHOW_INTERVAL := 30
## The outermost share of the sea around the land belongs to the [Kraken]. Boats rather go so many times as far than through.
const OPEN_SEA := 0.3
const DREADED := 15.0
const NEIGHBOURS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]

var shoals := PackedVector3Array()

var _game: Match
## Null when there is no water.
var _grid: AStarGrid2D
## Which water each sailable cell belongs to, counted from 1.
var _bodies: Dictionary[Vector2i, int] = {}
var _bodies_stale := false
## The largest one; 0 when it isn't known.
var _main := 0
## The same for land, only on maps where not all of it hangs together.
var _lands: Dictionary[Vector2i, int] = {}
var _lands_stale := false
var _shown := 0

@onready var _fish: MultiMeshInstance3D = $Fish


func setup(game: Match) -> void:
	_game = game
	var side := floori(game.terrain.size / CELL)
	var free := PackedByteArray()
	free.resize(side * side)
	if game.terrain.has_water():
		var task := WorkerThreadPool.add_group_task(func(y: int) -> void:
			for x in side:
				if _is_deep(Vector2i(x - side / 2, y - side / 2)):
					free[y * side + x] = 1, side)
		WorkerThreadPool.wait_for_group_task_completion(task)
	if free.count(1) == 0:
		return
	_grid = AStarGrid2D.new()
	_grid.region = Rect2i(-side / 2, -side / 2, side, side)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	_grid.fill_solid_region(_grid.region)
	for i in free.size():
		if free[i]:
			var cell := Vector2i(i % side, i / side) - Vector2i.ONE * (side / 2)
			_grid.set_point_solid(cell, false)
			if is_open_sea(_middle_of(cell)):
				_grid.set_point_weight_scale(cell, DREADED)
			_bodies[cell] = 0
	_label(_bodies)
	if is_split():
		_find_lands()
	_add_shoals()


func exists() -> bool:
	return _grid != null


func is_sailable(point: Vector3) -> bool:
	return _bodies.has(_cell_of(point))


## Out at the edge of the world.
func is_open_sea(point: Vector3) -> bool:
	if not _game.terrain.has_coast():
		return false
	var land := Coast.margin_of(_game.plan.land_size)
	return not _game.terrain.bounds().grow(-land * OPEN_SEA).has_point(_flat(point))


## Which water that is, or 0 for land.
func body_at(point: Vector3) -> int:
	if _bodies_stale:
		_bodies_stale = false
		_label(_bodies)
		_main = 0
	return _bodies.get(_cell_of(point), 0)


## The nearest spot for a boat, in [param body] if that isn't 0. [constant NOWHERE] if there is none within [param radius].
func closest(point: Vector3, body := 0, radius := INF) -> Vector3:
	if body_at(point) and body in [0, body_at(point)]:
		return Vector3(point.x, Terrain.WATER_LEVEL, point.z)
	var best := NOWHERE
	var best_distance := radius
	if _grid == null:
		return best
	var middle := _cell_of(point)
	for ring in range(1, _grid.region.size.x):
		if (ring - 1) * CELL > best_distance:
			break
		for cell in _ring(middle, ring):
			if _bodies.has(cell) and body in [0, _bodies[cell]]:
				var spot := _nearest_in(cell, point)
				var distance := _flat(spot).distance_to(_flat(point))
				if distance < best_distance:
					best = spot
					best_distance = distance
	return best


## For boats on their way: the same point if it is sailable, or one next to it.
func clamp_to_water(point: Vector3) -> Vector3:
	if is_sailable(point):
		return Vector3(point.x, Terrain.WATER_LEVEL, point.z)
	var near := closest(point, 0, CELL * 4.0)
	return near if near != NOWHERE else point


## As close as one can get by boat. Empty if [param from] isn't near water.
func find_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var start := closest(from, 0, CELL * 4.0)
	if start == NOWHERE:
		return PackedVector3Array()
	var goal := closest(to, body_at(start))
	var cells := _grid.get_id_path(_cell_of(start), _cell_of(goal), true)
	var points := PackedVector3Array([start])
	for cell in cells.slice(1, -1):
		points.append(_middle_of(cell))
	points.append(goal if cells and cells[-1] == _cell_of(goal) else _middle_of(cells[-1]) if cells else start)
	# Straight wherever nothing is in between.
	var path := PackedVector3Array([start])
	var at := 0
	while at < points.size() - 1:
		var next := at + 1
		while next + 1 < points.size() and _is_open(points[at], points[next + 1]) and not (is_open_sea(points[next + 1]) and not is_open_sea(points[at])):
			next += 1
		path.append(points[next])
		at = next
	return path


## Call when a bridge there was finished, or fell, and for whatever else stands in the water.
func refresh(area: Rect2) -> void:
	if _grid == null:
		return
	var near := area.grow(CLEARANCE + 0.2)
	var from := Vector2i((near.position / CELL).floor())
	var to := Vector2i((near.end / CELL).floor())
	for y in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			var cell := Vector2i(x, y)
			if not _grid.region.has_point(cell):
				continue
			var deep := _is_deep(cell)
			_grid.set_point_solid(cell, not deep)
			if deep:
				_bodies[cell] = 0
			else:
				_bodies.erase(cell)
	_bodies_stale = true
	_lands_stale = true
	changed.emit()


## Whether that is part of the largest water, rather than of some pond.
func is_main_water(point: Vector3) -> bool:
	var body := body_at(point)
	return body > 0 and body == main_body()


## The number of the largest water, or 0.
func main_body() -> int:
	if _bodies_stale or _main == 0:
		body_at(Vector3.ZERO)
		var sizes: Dictionary[int, int] = {}
		for each: int in _bodies.values():
			sizes[each] = sizes.get(each, 0) + 1
		_main = sizes.find_key(sizes.values().max()) if sizes else 0
	return _main


## Spots at the edge of the water, nearest first and some way apart.
func coasts_near(point: Vector3, radius: float, main_only := false) -> PackedVector3Array:
	var main := main_body() if main_only else 0
	var cells := _bodies.keys().filter(func(cell: Vector2i) -> bool:
		return ((main == 0 or _bodies[cell] == main) and _flat(_middle_of(cell)).distance_to(_flat(point)) < radius
				and NEIGHBOURS.any(func(step: Vector2i) -> bool: return not _bodies.has(cell + step))))
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return _middle_of(a).distance_squared_to(point) < _middle_of(b).distance_squared_to(point))
	var spots := PackedVector3Array()
	for cell: Vector2i in cells:
		var at := _middle_of(cell)
		if not Array(spots).any(func(other: Vector3) -> bool: return other.distance_to(at) < COAST_STEP):
			spots.append(at)
			if spots.size() == COASTS:
				break
	return spots


## Whether one can walk from one to the other, cliffs aside.
func is_same_land(a: Vector3, b: Vector3) -> bool:
	if not is_split():
		return true
	if _lands_stale:
		_find_lands()
	return land_at(a) == land_at(b)


## Those in the shallows count as on the land next to them.
func land_at(point: Vector3) -> int:
	var cell := _cell_of(point)
	if _lands.has(cell):
		return _lands[cell]
	for ring in range(1, 4):
		for near in _ring(cell, ring):
			if _lands.has(near):
				return _lands[near]
	return 0


## The nearest shoal in [param body], or else in the water nearest to there. [constant NOWHERE] if it has none.
func shoal_near(point: Vector3, radius := INF, body := 0) -> Vector3:
	var best := NOWHERE
	if body == 0:
		body = body_at(closest(point, 0, radius))
	for shoal in shoals:
		var distance := _flat(shoal).distance_to(_flat(point))
		if distance < radius and (best == NOWHERE or distance < _flat(best).distance_to(_flat(point))) and (body_at(shoal) == body or body == 0):
			best = shoal
	return best


## What share of its usual catch each boat there gets.
func catch_at(shoal: Vector3) -> float:
	var boats := 0
	for unit in _game.combat.units_near(shoal, SHOAL_REACH * 2.0):
		boats += int(unit.data.fish_rate > 0.0 and unit.is_working())
	return minf(float(SHOAL_BOATS) / maxf(boats, 1), 1.0)


func _physics_process(_delta: float) -> void:
	if shoals and Engine.get_physics_frames() % SHOW_INTERVAL == 0:
		_show_shoals()


## Whether there are places that one can't walk to.
func is_split() -> bool:
	return _game.plan != null and _game.plan.isles


func _is_deep(cell: Vector2i) -> bool:
	var middle := _middle_of(cell)
	if _game.placement.is_shore_building_near(Rect2(middle.x, middle.z, 0, 0).grow(CLEARANCE)):
		return false
	for offset: Vector2 in [Vector2.ZERO, Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1),
			Vector2(0, 1), Vector2(1, 0), Vector2(0, -1), Vector2(-1, 0)]:
		if _game.terrain.height_at(middle.x + offset.x * CLEARANCE, middle.z + offset.y * CLEARANCE) > DRAFT:
			return false
	return true


func _find_lands() -> void:
	_lands_stale = false
	_lands.clear()
	var half := floori(_game.terrain.size / CELL / 2.0)
	for y in range(-half, half):
		for x in range(-half, half):
			var middle := _middle_of(Vector2i(x, y))
			for offset: Vector2 in [Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1)]:
				if _game.terrain.height_at(middle.x + offset.x, middle.z + offset.y) > Terrain.WADING_LEVEL:
					_lands[Vector2i(x, y)] = 0
					break
	_label(_lands)


## Gives cells that touch the same number.
static func _label(cells: Dictionary[Vector2i, int]) -> void:
	for cell in cells:
		cells[cell] = 0
	var count := 0
	for first: Vector2i in cells:
		if cells[first] > 0:
			continue
		count += 1
		cells[first] = count
		var open: Array[Vector2i] = [first]
		while open:
			var cell: Vector2i = open.pop_back()
			for step in NEIGHBOURS:
				if cells.get(cell + step, 1) == 0:
					cells[cell + step] = count
					open.append(cell + step)


## The same ones each time the map is played.
func _add_shoals() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = _bodies.size()
	var cells: Array = _bodies.keys()
	for attempt in cells.size() / 2:
		var cell: Vector2i = cells[random.randi() % cells.size()]
		var at := _middle_of(cell)
		if NEIGHBOURS.all(func(step: Vector2i) -> bool: return _bodies.has(cell + step)) and not is_open_sea(at) and not Array(shoals).any(
				func(other: Vector3) -> bool: return other.distance_to(at) < SHOAL_SPACING):
			shoals.append(at)
	_fish.multimesh = MultiMesh.new()
	_fish.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_fish.multimesh.mesh = preload("res://art/models/nature/fish.res")
	_fish.multimesh.instance_count = shoals.size() * FISH_SHOWN
	_fish.custom_aabb = AABB(Vector3(-0.5, 0, -0.5) * _game.terrain.size + Vector3.DOWN * 3.0, Vector3(_game.terrain.size, 6, _game.terrain.size))


## Those that the local player has found.
func _show_shoals() -> void:
	var found := Array(shoals).filter(func(at: Vector3) -> bool: return _game.fog.is_explored(Match.LOCAL_PLAYER, at))
	if found.size() == _shown:
		return
	_shown = found.size()
	for i in found.size() * FISH_SHOWN:
		var turn := Basis(Vector3.UP, i * 2.4)
		_fish.multimesh.set_instance_transform(i, Transform3D(turn, found[i / FISH_SHOWN] + turn * Vector3(0.9 + 0.5 * (i % FISH_SHOWN), 0, 0)))
	_fish.multimesh.visible_instance_count = found.size() * FISH_SHOWN


func _is_open(a: Vector3, b: Vector3) -> bool:
	var steps := ceili(a.distance_to(b) / (CELL / 4.0))
	for i in steps + 1:
		if not _bodies.has(_cell_of(a.lerp(b, float(i) / maxi(steps, 1)))):
			return false
	return true


static func _ring(middle: Vector2i, radius: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for i in range(-radius, radius + 1):
		cells.append(middle + Vector2i(i, -radius))
		cells.append(middle + Vector2i(i, radius))
	for i in range(1 - radius, radius):
		cells.append(middle + Vector2i(-radius, i))
		cells.append(middle + Vector2i(radius, i))
	return cells


static func _cell_of(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / CELL), floori(point.z / CELL))


static func _middle_of(cell: Vector2i) -> Vector3:
	return Vector3((cell.x + 0.5) * CELL, Terrain.WATER_LEVEL, (cell.y + 0.5) * CELL)


static func _nearest_in(cell: Vector2i, point: Vector3) -> Vector3:
	var middle := _middle_of(cell)
	var room := CELL / 2.0 - 0.1
	return Vector3(clampf(point.x, middle.x - room, middle.x + room), middle.y, clampf(point.z, middle.z - room, middle.z + room))


static func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)
