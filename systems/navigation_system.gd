class_name NavigationSystem
extends Node3D
## Navmesh split into square chunks. Changing an obstacle re-bakes only the chunks
## it touches, on a background thread, so building anywhere stays cheap.

signal chunk_baked(chunk: Vector2i)

const CHUNK_SIZE := 32.0
## Extra geometry baked around each chunk, then trimmed, so neighbours line up.
## Must exceed the agent radius.
const BORDER := 2.0
const AGENT_RADIUS := 0.5
## Path searches allowed per tick, where a long one counts for several. Spreads out mass
## orders; the last unit of a big army waits a few ticks, unnoticeably.
const PATH_BUDGET := 20
## Nor for more than this many microseconds, unless a single one takes longer.
const PATH_TIME := 6000
const TRUNK_COST := 10

## Routes longer than this share their middle part, called a trunk, with others that go the
## same way. An army then needs one long search instead of one per unit.
const LONG_DISTANCE := 80.0
## How far from each end of a trunk units join and leave it.
const JOIN_DISTANCE := 24.0
## Routes count as going the same way if both ends share a square of this size.
const TRUNK_CELL := 24.0
## Then look again, since demolished buildings may have opened a shorter way.
const TRUNK_LIFETIME := 30.0
## Map updates arrive a moment after the bake that caused them.
const CHANGE_MEMORY := 0.5


class Trunk:
	var path: PackedVector3Array
	var made_at: float


## Each match has its own map. Sharing the world's default map would let a finished match's
## background update overlap the next match's setup and leave the map stuck.
var map: RID

var _terrain: Terrain
var _path_queue: Array[Mover] = []
var _regions: Dictionary[Vector2i, NavigationRegion3D] = {}
var _obstacles: Dictionary[int, Rect2] = {}
var _dirty: Dictionary[Vector2i, bool] = {}
var _baking: Dictionary[Vector2i, bool] = {}
var _trunks: Dictionary[Vector4i, Trunk] = {}
## Areas baked recently, with the time.
var _changes: Dictionary[Rect2, float] = {}
var _spent := 0
var _time := 0.0


## Bakes the whole map before returning, so units never see a partial navmesh.
func setup(terrain: Terrain) -> void:
	_terrain = terrain
	map = create_map()
	# Apply the first update in one go; see _on_map_changed().
	NavigationServer3D.map_set_use_async_iterations(map, false)
	NavigationServer3D.map_set_active(map, true)
	NavigationServer3D.map_changed.connect(_on_map_changed)
	var chunks := _chunks_in(terrain.bounds())
	var meshes: Array[NavigationMesh] = []
	meshes.resize(chunks.size())
	var task := WorkerThreadPool.add_group_task(func(i: int) -> void:
		var area := _chunk_area(chunks[i]).grow(BORDER)
		meshes[i] = create_mesh(area)
		NavigationServer3D.bake_from_source_geometry_data(meshes[i], create_source(area)), chunks.size())
	WorkerThreadPool.wait_for_group_task_completion(task)
	for i in chunks.size():
		var region := NavigationRegion3D.new()
		# Godot 4.8 drops a navmesh that is assigned while the region's previous async
		# update is still running (NavRegion3D::sync). Chunks are small, so update them
		# synchronously; later bakes and map-wide updates do run on threads.
		NavigationServer3D.region_set_use_async_iterations(region.get_rid(), false)
		region.navigation_mesh = meshes[i]
		region.set_navigation_map(map)
		add_child(region)
		_regions[chunks[i]] = region


## A navigation map with the project's edge-merging setting, which only the world's
## default map gets on its own.
static func create_map() -> RID:
	var new_map := NavigationServer3D.map_create()
	NavigationServer3D.map_set_merge_rasterizer_cell_scale(new_map,
			ProjectSettings.get_setting("navigation/3d/merge_rasterizer_cell_scale"))
	# Chunks line up exactly, so their edges merge. Also connecting edges that are merely
	# close compares each with every other, which takes seconds on a large map.
	NavigationServer3D.map_set_use_edge_connections(new_map, false)
	return new_map


## Queues [method Mover.update_path] for when there is budget.
func request_path(mover: Mover) -> void:
	_path_queue.append(mover)


func cancel_path(mover: Mover) -> void:
	_path_queue.erase(mover)


## The way from [param from] to [param to], or as close as one can get.
func find_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	if _flat_distance(from, to) > LONG_DISTANCE:
		var path := _path_along_trunk(from, to, _get_trunk(from, to))
		if path:
			return path
	return _search(from, to)


## Whether the map changed near [param path] just now, from point [param start] on.
func has_changed_along(path: PackedVector3Array, start: int) -> bool:
	for area: Rect2 in _changes:
		for i in range(maxi(start, 1), path.size()):
			var box := Rect2(Vector2(path[i - 1].x, path[i - 1].z), Vector2.ZERO).expand(Vector2(path[i].x, path[i].z))
			if box.grow(AGENT_RADIUS).intersects(area):
				return true
	return false


func set_obstacle(id: int, area: Rect2) -> void:
	_obstacles[id] = area
	_mark_dirty(area)


func remove_obstacle(id: int) -> void:
	if _obstacles.has(id):
		var area := _obstacles[id]
		_obstacles.erase(id)
		_mark_dirty(area)


func is_busy() -> bool:
	return not (_dirty.is_empty() and _baking.is_empty())


func closest_point(point: Vector3) -> Vector3:
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return point
	return _closest_on_plane(point, func(p: Vector3) -> Vector3:
		return NavigationServer3D.map_get_closest_point(map, p))


## Like [method closest_point] but for points normally on the navmesh already. Looks only
## at the point's own chunk, which is many times cheaper; moving units call this every tick.
func clamp_to_navmesh(point: Vector3) -> Vector3:
	var region: NavigationRegion3D = _regions.get(
			Vector2i((Vector2(point.x, point.z) / CHUNK_SIZE).floor()))
	if region and region.navigation_mesh.get_polygon_count() > 0:
		var nearest := _closest_on_plane(point, func(p: Vector3) -> Vector3:
			return NavigationServer3D.region_get_closest_point(region.get_rid(), p))
		if Vector2(nearest.x, nearest.z).distance_to(Vector2(point.x, point.z)) < AGENT_RADIUS:
			return nearest
	# Well off the mesh, so the nearest spot may be in another chunk.
	return closest_point(point)


## The navmesh floats above the ground. On a slope, the nearest point in 3D is therefore
## a little downhill, which would hold back units trying to climb. Asking again from the
## height of the answer closes in on the point straight above instead.
func _closest_on_plane(point: Vector3, query: Callable) -> Vector3:
	var nearest: Vector3 = query.call(point)
	for i in 4:
		var rise := absf(nearest.y - point.y)
		if rise < 0.01 or Vector2(nearest.x - point.x, nearest.z - point.z).length() < 0.005:
			break
		point.y = nearest.y
		nearest = query.call(point)
	return nearest


func _physics_process(delta: float) -> void:
	_time += delta
	for area: Rect2 in _changes.keys():
		if _time - _changes[area] > CHANGE_MEMORY:
			_changes.erase(area)
	_spent = 0
	var served := 0
	var started := Time.get_ticks_usec()
	while (served < _path_queue.size() and _spent < PATH_BUDGET
			and Time.get_ticks_usec() - started < PATH_TIME):
		_spent += 1
		_path_queue[served].update_path()
		served += 1
	_path_queue = _path_queue.slice(served)
	for chunk: Vector2i in _dirty.keys():
		# A chunk changed mid-bake stays dirty and is baked again afterwards.
		if not _baking.has(chunk):
			_dirty.erase(chunk)
			_bake(chunk)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and map.is_valid():
		NavigationServer3D.free_rid(map)


## The initial navmesh is in place, and nothing is being built: safe to go async.
func _on_map_changed(changed_map: RID) -> void:
	if changed_map == map:
		NavigationServer3D.map_changed.disconnect(_on_map_changed)
		NavigationServer3D.map_set_use_async_iterations(map, true)


func _bake(chunk: Vector2i) -> void:
	_baking[chunk] = true
	var area := _chunk_area(chunk).grow(BORDER)
	var mesh := create_mesh(area)
	NavigationServer3D.bake_from_source_geometry_data_async(
			mesh, create_source(area), _on_baked.bind(chunk, mesh))


## Ground and obstacles touching [param area].
func create_source(area: Rect2) -> NavigationMeshSourceGeometryData3D:
	var source := NavigationMeshSourceGeometryData3D.new()
	var faces := _terrain.get_faces(area, true)
	if faces: # Otherwise it is all water.
		source.add_faces(faces, Transform3D.IDENTITY)
	for obstacle: Rect2 in _obstacles.values():
		if obstacle.intersects(area):
			source.add_projected_obstruction(PackedVector3Array([
				Vector3(obstacle.position.x, 0, obstacle.position.y),
				Vector3(obstacle.end.x, 0, obstacle.position.y),
				Vector3(obstacle.end.x, 0, obstacle.end.y),
				Vector3(obstacle.position.x, 0, obstacle.end.y),
			]), -50.0, 100.0, false)
	return source


## Unbaked navmesh for [param area], which includes the border to trim.
func create_mesh(area: Rect2) -> NavigationMesh:
	var mesh := NavigationMesh.new()
	mesh.agent_radius = AGENT_RADIUS
	mesh.agent_height = 1.5
	mesh.agent_max_climb = 0.5
	mesh.agent_max_slope = 35.0
	mesh.border_size = BORDER
	mesh.filter_baking_aabb = AABB(
			Vector3(area.position.x, -50, area.position.y), Vector3(area.size.x, 100, area.size.y))
	return mesh


func _on_baked(chunk: Vector2i, mesh: NavigationMesh) -> void:
	_baking.erase(chunk)
	_regions[chunk].navigation_mesh = mesh
	var area := _chunk_area(chunk)
	_changes[area] = _time
	for key: Vector4i in _trunks.keys():
		if has_changed_along(_trunks[key].path, 0):
			_trunks.erase(key)
	chunk_baked.emit(chunk)


func _mark_dirty(area: Rect2) -> void:
	for chunk in _chunks_in(area.grow(BORDER)):
		if _regions.has(chunk):
			_dirty[chunk] = true


func _chunk_area(chunk: Vector2i) -> Rect2:
	return Rect2(Vector2(chunk) * CHUNK_SIZE, Vector2.ONE * CHUNK_SIZE)


func _chunks_in(area: Rect2) -> Array[Vector2i]:
	var from := Vector2i((area.position / CHUNK_SIZE).floor())
	var to := Vector2i((area.end / CHUNK_SIZE).ceil())
	var result: Array[Vector2i] = []
	for y in range(from.y, to.y):
		for x in range(from.x, to.x):
			result.append(Vector2i(x, y))
	return result


func _search(from: Vector3, to: Vector3) -> PackedVector3Array:
	return NavigationServer3D.map_get_path(map, from, to, true)


func _get_trunk(from: Vector3, to: Vector3) -> PackedVector3Array:
	var key := Vector4i((Vector4(from.x, from.z, to.x, to.z) / TRUNK_CELL).floor())
	var trunk: Trunk = _trunks.get(key)
	if trunk == null or _time - trunk.made_at > TRUNK_LIFETIME:
		_spent += TRUNK_COST
		trunk = Trunk.new()
		trunk.made_at = _time
		var query := NavigationPathQueryParameters3D.new()
		query.map = map
		query.start_position = from
		query.target_position = to
		# The usual limit gives up halfway across a large map.
		query.path_search_max_polygons = 1000000
		var result := NavigationPathQueryResult3D.new()
		NavigationServer3D.query_path(query, result)
		trunk.path = result.path
		_trunks[key] = trunk
	return trunk.path


## Empty if the trunk is no use from here.
func _path_along_trunk(from: Vector3, to: Vector3, trunk: PackedVector3Array) -> PackedVector3Array:
	var length := _length(trunk)
	if length < JOIN_DISTANCE * 3.0:
		return PackedVector3Array()
	var join := _point_along(trunk, JOIN_DISTANCE)
	var leave := _point_along(trunk, length - JOIN_DISTANCE)
	var path := _search(from, join[0])
	if path.is_empty() or _flat_distance(path[-1], join[0]) > 1.0 or _length(path) > JOIN_DISTANCE * 4.0:
		return PackedVector3Array()
	path.append_array(trunk.slice(join[1], leave[1]))
	path.append_array(_search(leave[0], to))
	return path


## The point that far along [param path], and the index of the point after it.
static func _point_along(path: PackedVector3Array, distance: float) -> Array:
	for i in range(1, path.size()):
		var leg := path[i - 1].distance_to(path[i])
		if leg >= distance:
			return [path[i - 1].lerp(path[i], distance / leg), i]
		distance -= leg
	return [path[-1], path.size()]


static func _length(path: PackedVector3Array) -> float:
	var total := 0.0
	for i in range(1, path.size()):
		total += path[i - 1].distance_to(path[i])
	return total


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
