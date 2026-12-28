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
## Path searches allowed per tick. Spreads out mass orders and the re-pathing after a
## building changes the map; the last unit of a big army waits a few ticks, unnoticeably.
const PATHS_PER_TICK := 20

## Each match has its own map. Sharing the world's default map would let a finished match's
## background update overlap the next match's setup and leave the map stuck.
var map: RID

var _terrain: Terrain
var _path_queue: Array[Mover] = []
var _regions: Dictionary[Vector2i, NavigationRegion3D] = {}
var _obstacles: Dictionary[int, Rect2] = {}
var _dirty: Dictionary[Vector2i, bool] = {}
var _baking: Dictionary[Vector2i, bool] = {}


## Bakes the whole map before returning, so units never see a partial navmesh.
func setup(terrain: Terrain) -> void:
	_terrain = terrain
	map = create_map()
	# Apply the first update in one go; see _on_map_changed().
	NavigationServer3D.map_set_use_async_iterations(map, false)
	NavigationServer3D.map_set_active(map, true)
	NavigationServer3D.map_changed.connect(_on_map_changed)
	for chunk in _chunks_in(terrain.bounds()):
		var region := NavigationRegion3D.new()
		# Godot 4.8 drops a navmesh that is assigned while the region's previous async
		# update is still running (NavRegion3D::sync). Chunks are small, so update them
		# synchronously; later bakes and map-wide updates do run on threads.
		NavigationServer3D.region_set_use_async_iterations(region.get_rid(), false)
		var area := _chunk_area(chunk).grow(BORDER)
		var mesh := create_mesh(area)
		NavigationServer3D.bake_from_source_geometry_data(mesh, create_source(area))
		region.navigation_mesh = mesh
		region.set_navigation_map(map)
		add_child(region)
		_regions[chunk] = region


## A navigation map with the project's edge-merging settings, which only the world's
## default map gets on its own.
static func create_map() -> RID:
	var new_map := NavigationServer3D.map_create()
	NavigationServer3D.map_set_merge_rasterizer_cell_scale(new_map,
			ProjectSettings.get_setting("navigation/3d/merge_rasterizer_cell_scale"))
	NavigationServer3D.map_set_edge_connection_margin(new_map,
			ProjectSettings.get_setting("navigation/3d/default_edge_connection_margin"))
	return new_map


## Queues [method Mover.update_path] for when there is budget.
func request_path(mover: Mover) -> void:
	_path_queue.append(mover)


func cancel_path(mover: Mover) -> void:
	_path_queue.erase(mover)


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


func _physics_process(_delta: float) -> void:
	var due := _path_queue.slice(0, PATHS_PER_TICK)
	_path_queue = _path_queue.slice(PATHS_PER_TICK)
	for mover in due:
		mover.update_path()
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
	source.add_faces(_terrain.get_faces(area), Transform3D.IDENTITY)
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
