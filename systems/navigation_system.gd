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
## A search goes no further from its start than the distance to the target times this, plus
## [constant MIN_SEARCH] metres.
const DETOUR := 2.0
const MIN_SEARCH := 80.0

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

const NOBODY := -1
## How far the way through a passage reaches past either side of it, onto the navmesh.
const PASSAGE_OVERLAP := 1.2
## How wide the way up onto a rampart is.
const LADDER_WIDTH := 2.0


class Passage:
	var area: Rect2
	var player_id: int
	## Lets everybody through, not just that player.
	var is_public := false
	## How high it leads over what is there.
	var lift: float
	## For one that leads up onto a rampart rather than across: which way, from the outside.
	var onto := Vector2.ZERO
	## How wide the way up is.
	var width := LADDER_WIDTH
	## One strip for each way through that isn't blocked.
	var lanes: Array[Rect2] = []
	## The part of each lane to keep to, away from the walls beside it.
	var tracks: Array[Rect2] = []
	var links: Array[RID] = []

	func admits(player: int) -> bool:
		return player == player_id or (is_public and player != NOBODY)


class Trunk:
	var path: PackedVector3Array
	var made_at: float


## Each match has its own map. Sharing the world's default map would let a finished match's
## background update overlap the next match's setup and leave the map stuck.
var map: RID

## How much further than the straight line the way to or from a road may be.
const ROAD_DETOUR := 1.25
const ROAD_SLACK := 6.0

## How fast one gets through a swamp, next to firm ground.
const SWAMP_PACE := 0.5

var _terrain: Terrain
var _roads: RoadSystem
var _path_queue: Array[Mover] = []
var _regions: Dictionary[Vector2i, NavigationRegion3D] = {}
var _obstacles: Dictionary[int, Rect2] = {}
var _dirty: Dictionary[Vector2i, bool] = {}
var _baking: Dictionary[Vector2i, bool] = {}
## By both ends and the navigation layers searched.
var _trunks: Dictionary[Array, Trunk] = {}
## Gates and docked siege towers, by entity id. Only one player's units can use each.
var _passages: Dictionary[int, Passage] = {}
## Areas baked recently, with the time.
var _changes: Dictionary[Rect2, float] = {}
var _spent := 0
var _time := 0.0


## Bakes the whole map before returning, so units never see a partial navmesh.
func setup(terrain: Terrain, roads: RoadSystem = null) -> void:
	_terrain = terrain
	_roads = roads
	map = create_map()
	# Apply the first update in one go; see _on_map_changed().
	NavigationServer3D.map_set_use_async_iterations(map, false)
	NavigationServer3D.map_set_active(map, true)
	NavigationServer3D.map_changed.connect(_on_map_changed)
	var chunks := _chunks_in(terrain.bounds())
	var meshes: Array[NavigationMesh] = []
	meshes.resize(chunks.size())
	# On threads of its own: in the shared pool only one chunk at a time gets baked, which takes several times as long.
	var threads: Array[Thread] = []
	var count := clampi(OS.get_processor_count(), 1, 8)
	for n in count:
		threads.append(Thread.new())
		threads[n].start(func() -> void:
			for i in range(n, chunks.size(), count):
				var area := _chunk_area(chunks[i]).grow(BORDER)
				var mesh := create_mesh(area)
				NavigationServer3D.bake_from_source_geometry_data(mesh, create_source(area))
				meshes[i] = mesh)
	for thread in threads:
		thread.wait_to_finish()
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


## The way from [param from] to [param to], or as close as one can get. It may lead through
## gates of [param player_id].
func find_path(from: Vector3, to: Vector3, player_id := NOBODY) -> PackedVector3Array:
	from = _out_of_tunnel(from, to, player_id)
	var layers := _layers_of(player_id)
	var by_road := _path_by_road(from, to, layers) if _roads else PackedVector3Array()
	if by_road:
		return by_road
	if _flat_distance(from, to) > LONG_DISTANCE:
		var path := _path_along_trunk(from, to, _get_trunk(from, to, layers), layers)
		if path:
			return path
	var found := _search(from, to, layers)
	# It may lead nowhere if the target is out of reach. Then at least go that way.
	var share := 0.8
	while share > 0.1 and _flat_distance(from, to) > 4.0 and (found.is_empty() or _flat_distance(found[-1], from) < 1.0):
		found = _search(from, closest_point(from.lerp(to, share)), layers)
		share -= 0.2
	return found


## What to multiply a unit's speed by there.
func pace_at(point: Vector3) -> float:
	var pace := _roads.pace_at(point) if _roads else 1.0
	# A road through a swamp is as good as any.
	return pace * SWAMP_PACE if pace <= 1.0 and _terrain.is_swamp(point.x, point.z) else pace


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
	_update_passages_near(area)


## The ground itself changed: a bridge was finished, or fell.
func refresh_ground(area: Rect2) -> void:
	_mark_dirty(area)
	_update_passages_near(area)


func remove_obstacle(id: int) -> void:
	if _obstacles.has(id):
		var area := _obstacles[id]
		_obstacles.erase(id)
		_mark_dirty(area)
		_update_passages_near(area)


## Lets one player's units through an obstacle, straight across from side to side. With
## [param lift], they climb over it at that height, or below it if that is negative, or with [param onto] up to the walkway there, in that
## direction. Returns false if all sides are blocked.
func open_passage(id: int, area: Rect2, player_id: int, lift := 0.0, onto := Vector2.ZERO, is_public := false, width := LADDER_WIDTH) -> bool:
	close_passage(id)
	var passage := Passage.new()
	passage.area = area
	passage.player_id = player_id
	passage.lift = lift
	passage.onto = onto
	passage.width = width
	passage.is_public = is_public
	_passages[id] = passage
	_connect_passage(passage)
	return not passage.lanes.is_empty()


## From the middle of a wall there, the side closest to [param from] that somebody could climb from. With [param over], they
## have to come down on the other side. Zero if there is no such side.
func side_to_climb(area: Rect2, from: Vector3, over: bool) -> Vector2:
	var best := Vector2.ZERO
	var closest := INF
	for side: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var reach := side * (area.size / 2.0 + Vector2.ONE * PASSAGE_OVERLAP)
		var foot := area.get_center() + reach
		var far := area.get_center() - reach
		if _is_obstructed(foot) or _terrain.is_deck(foot) or (over and (_is_obstructed(far) or _terrain.is_deck(far))):
			continue
		var distance := foot.distance_to(Vector2(from.x, from.z))
		if distance < closest:
			best = side
			closest = distance
	return best


func has_passage(id: int) -> bool:
	return _passages.has(id)


func close_passage(id: int) -> void:
	if _passages.has(id):
		_disconnect_passage(_passages[id])
		_passages.erase(id)


## How far above the ground a unit is while climbing through a passage there.
func lift_at(point: Vector3, player_id: int) -> float:
	for passage: Passage in _passages.values():
		if passage.lift < 0.0:
			if passage.admits(player_id) and _is_below(passage, point) and _lane_at(passage, point) >= 0:
				return passage.lift
			continue
		if passage.lift > 0.0 and passage.admits(player_id) and _lane_at(passage, point) >= 0:
			var flat := Vector2(point.x, point.z)
			var outside := flat.distance_to(flat.clamp(passage.area.position, passage.area.end))
			if passage.onto and outside == 0.0:
				return 0.0 # Up there already.
			return passage.lift * (1.0 - smoothstep(0.0, PASSAGE_OVERLAP, outside))
	return 0.0


## Whether that is in a gate below a walkway rather than on top.
func is_in_tunnel(point: Vector3, player_id: int) -> bool:
	return lift_at(point, player_id) < 0.0


## From below a walkway, a search would begin on top of it. This is the end of the gate to begin from instead.
func _out_of_tunnel(from: Vector3, to: Vector3, player_id: int) -> Vector3:
	for passage: Passage in _passages.values():
		if passage.lift >= 0.0 or not passage.admits(player_id) or not _is_below(passage, from):
			continue
		var best := from
		for lane in passage.lanes:
			if lane.has_point(Vector2(from.x, from.z)):
				for side: float in [-0.5, 0.5]:
					var along := Vector2.RIGHT * lane.size.x if lane.size.x > lane.size.y else Vector2.DOWN * lane.size.y
					var end := _on_ground(lane.get_center() + along * side)
					if best == from or _flat_distance(end, to) < _flat_distance(best, to):
						best = end
		return best
	return from


## In the opening of a gate below a walkway, at its foot.
func _is_below(passage: Passage, point: Vector3) -> bool:
	return (passage.area.has_point(Vector2(point.x, point.z))
			and point.y < _terrain.height_at(point.x, point.z) + passage.lift / 2.0)


## A level floor outside of the map, in a chunk of its own, with [param holes] where furniture is.
func add_room(chunk: Vector2i, floor_area: Rect2, holes: Array[Rect2]) -> void:
	var source := NavigationMeshSourceGeometryData3D.new()
	var corners: Array[Vector3] = []
	for corner: Vector2 in [floor_area.position, Vector2(floor_area.end.x, floor_area.position.y), floor_area.end, Vector2(floor_area.position.x, floor_area.end.y)]:
		corners.append(_on_ground(corner))
	source.add_faces(PackedVector3Array([corners[0], corners[1], corners[2], corners[0], corners[2], corners[3]]), Transform3D.IDENTITY)
	for hole in holes:
		source.add_projected_obstruction(PackedVector3Array([
			Vector3(hole.position.x, 0, hole.position.y), Vector3(hole.end.x, 0, hole.position.y),
			Vector3(hole.end.x, 0, hole.end.y), Vector3(hole.position.x, 0, hole.end.y),
		]), -50.0, 100.0, false)
	var mesh := create_mesh(_chunk_area(chunk).grow(BORDER))
	NavigationServer3D.bake_from_source_geometry_data(mesh, source)
	var region := NavigationRegion3D.new()
	NavigationServer3D.region_set_use_async_iterations(region.get_rid(), false)
	region.navigation_mesh = mesh
	region.set_navigation_map(map)
	add_child(region)
	_regions[chunk] = region


func remove_room(chunk: Vector2i) -> void:
	_regions[chunk].queue_free()
	_regions.erase(chunk)


## Whether one can walk around in there yet.
func is_room_ready(chunk: Vector2i) -> bool:
	var middle := _on_ground(_chunk_area(chunk).get_center())
	return NavigationServer3D.region_get_closest_point(_regions[chunk].get_rid(), middle).distance_to(middle) < CHUNK_SIZE / 2.0


## The same for one of several chunks, at a point that one can stand on.
func is_room_at(point: Vector3) -> bool:
	var region: NavigationRegion3D = _regions.get(Vector2i((Vector2(point.x, point.z) / CHUNK_SIZE).floor()))
	return region != null and NavigationServer3D.region_get_closest_point(region.get_rid(), point).distance_to(point) < 1.5


## Whether anybody can ask for a way yet.
func is_ready() -> bool:
	return NavigationServer3D.map_get_iteration_id(map) > 0


static func length_of(path: PackedVector3Array) -> float:
	return _length(path)


static func point_along(path: PackedVector3Array, distance: float) -> Vector3:
	return _point_along(path, distance)[0]


func is_busy() -> bool:
	return not (_dirty.is_empty() and _baking.is_empty())


func closest_point(point: Vector3) -> Vector3:
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return point
	# Asking the whole map takes milliseconds on a large one, so try the chunks around first.
	var chunk := Vector2i((Vector2(point.x, point.z) / CHUNK_SIZE).floor())
	var around: Array[RID] = []
	for y in range(-1, 2):
		for x in range(-1, 2):
			var region: NavigationRegion3D = _regions.get(chunk + Vector2i(x, y))
			if region and region.navigation_mesh.get_polygon_count() > 0:
				around.append(region.get_rid())
	if around:
		var nearest := _closest_on_plane(point, func(p: Vector3) -> Vector3:
			var best := Vector3.INF
			for region in around:
				var candidate := NavigationServer3D.region_get_closest_point(region, p)
				if candidate.distance_squared_to(p) < best.distance_squared_to(p):
					best = candidate
			return best)
		# Anything outside of those chunks is at least this far away.
		if _flat_distance(nearest, point) < CHUNK_SIZE:
			return nearest
	return _closest_on_plane(point, func(p: Vector3) -> Vector3:
		return NavigationServer3D.map_get_closest_point(map, p))


## Like [method closest_point] but for points normally on the navmesh already. Looks only
## at the point's own chunk, which is many times cheaper; moving units call this every tick.
## Points in a gate of [param player_id] also count as on the navmesh.
func clamp_to_navmesh(point: Vector3, player_id := NOBODY) -> Vector3:
	if player_id != NOBODY and _passages:
		for passage: Passage in _passages.values():
			if passage.admits(player_id):
				var lane := _lane_at(passage, point)
				if lane >= 0:
					var area := passage.tracks[lane]
					var flat := Vector2(point.x, point.z).clamp(area.position, area.end)
					return Vector3(flat.x, point.y, flat.y)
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
		for passage: Passage in _passages.values():
			for link in passage.links:
				NavigationServer3D.free_rid(link)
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
	for key: Array in _trunks.keys():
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


func _search(from: Vector3, to: Vector3, layers: int) -> PackedVector3Array:
	var query := NavigationPathQueryParameters3D.new()
	query.map = map
	query.start_position = from
	query.target_position = to
	query.navigation_layers = layers
	# Limited by distance, because the usual limit on polygons breaks when the target is walled
	# off: Godot 4.8 doesn't reset its count before looking for the nearest reachable point.
	query.path_search_max_polygons = 0
	query.path_search_max_distance = _flat_distance(from, to) * DETOUR + MIN_SEARCH
	var result := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(query, result)
	return result.path


## The ground, plus the passages of one player.
func _layers_of(player_id: int) -> int:
	return 1 if player_id == NOBODY else 1 | 2 << player_id


func _connect_passage(passage: Passage) -> void:
	if passage.onto:
		_connect_ladder(passage)
		_on_passage_changed(passage)
		return
	for axis: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
		var reach := axis * (passage.area.size / 2.0 + Vector2.ONE * PASSAGE_OVERLAP)
		var center := passage.area.get_center()
		if _is_obstructed(center - reach) or _is_obstructed(center + reach):
			continue
		if passage.lift < 0.0 and (_terrain.is_deck(center - reach) or _terrain.is_deck(center + reach)):
			continue # The wall goes on there.
		var margin := (Vector2.ONE - axis) * 0.4
		var lane := passage.area.grow_individual(axis.x * PASSAGE_OVERLAP, axis.y * PASSAGE_OVERLAP,
				axis.x * PASSAGE_OVERLAP, axis.y * PASSAGE_OVERLAP)
		passage.lanes.append(lane)
		passage.tracks.append(Rect2(lane.position + margin, lane.size - margin * 2.0))
		_link(passage, center - reach, center + reach)
	_on_passage_changed(passage)


## From in front of a rampart to its walkway, which begins at the agents' radius from the edge.
func _connect_ladder(passage: Passage) -> void:
	var edge := passage.area.get_center() - passage.onto * passage.area.size / 2.0
	var outside := edge - passage.onto * PASSAGE_OVERLAP
	if _is_obstructed(outside):
		return
	var beside := passage.onto.orthogonal().abs() * passage.width / 2.0
	var lane := Rect2(outside - beside, beside * 2.0).expand(edge + passage.onto * AGENT_RADIUS + beside)
	passage.lanes.append(lane.abs())
	passage.tracks.append(lane.abs())
	_link(passage, outside, edge + passage.onto * (AGENT_RADIUS + 0.4))


func _link(passage: Passage, from: Vector2, to: Vector2) -> void:
	var link := NavigationServer3D.link_create()
	NavigationServer3D.link_set_map(link, map)
	NavigationServer3D.link_set_navigation_layers(link, 0xfffffffe if passage.is_public else _layers_of(passage.player_id) & ~1)
	NavigationServer3D.link_set_start_position(link, _on_ground(from))
	NavigationServer3D.link_set_end_position(link, _on_ground(to))
	NavigationServer3D.link_set_bidirectional(link, true)
	passage.links.append(link)


func _disconnect_passage(passage: Passage) -> void:
	for link in passage.links:
		NavigationServer3D.free_rid(link)
	passage.links.clear()
	passage.lanes.clear()
	passage.tracks.clear()
	_on_passage_changed(passage)


func _on_passage_changed(passage: Passage) -> void:
	_changes[passage.area] = _time
	_trunks.clear()


func _update_passages_near(area: Rect2) -> void:
	for passage: Passage in _passages.values():
		if passage.area.grow(PASSAGE_OVERLAP).intersects(area) and passage.area != area:
			_disconnect_passage(passage)
			_connect_passage(passage)


## Index of the lane that covers [param point], or -1.
func _lane_at(passage: Passage, point: Vector3) -> int:
	if passage.lift < 0.0 and passage.area.has_point(Vector2(point.x, point.z)) and not _is_below(passage, point):
		return -1 # On top of it.
	for i in passage.lanes.size():
		if passage.lanes[i].has_point(Vector2(point.x, point.z)):
			return i
	return -1


func _is_obstructed(point: Vector2) -> bool:
	return _obstacles.values().any(func(area: Rect2) -> bool: return area.has_point(point))


func _on_ground(point: Vector2) -> Vector3:
	return Vector3(point.x, _terrain.height_at(point.x, point.y), point.y)


func _get_trunk(from: Vector3, to: Vector3, layers: int) -> PackedVector3Array:
	var key := [Vector4i((Vector4(from.x, from.z, to.x, to.z) / TRUNK_CELL).floor()), layers]
	var trunk: Trunk = _trunks.get(key)
	if trunk == null or _time - trunk.made_at > TRUNK_LIFETIME:
		_spent += TRUNK_COST
		trunk = Trunk.new()
		trunk.made_at = _time
		var query := NavigationPathQueryParameters3D.new()
		query.map = map
		query.start_position = from
		query.target_position = to
		query.navigation_layers = layers
		# The usual limit gives up halfway across a large map.
		query.path_search_max_polygons = 1000000
		var result := NavigationPathQueryResult3D.new()
		NavigationServer3D.query_path(query, result)
		trunk.path = result.path
		_trunks[key] = trunk
	return trunk.path


## Empty if no road is quicker, or if the way to it is blocked.
func _path_by_road(from: Vector3, to: Vector3, layers: int) -> PackedVector3Array:
	if not _roads.is_route_known(from, to):
		_spent += TRUNK_COST
	var route := _roads.route(from, to)
	if route.is_empty():
		return route
	_spent += 1
	var path := _search(from, route[0], layers)
	var rest := _search(route[-1], to, layers)
	if not (_leads_straight(path, from, route[0]) and _leads_straight(rest, route[-1], to)):
		return PackedVector3Array()
	path.append_array(route.slice(1))
	path.append_array(rest.slice(1))
	return path


static func _leads_straight(path: PackedVector3Array, from: Vector3, to: Vector3) -> bool:
	return (not path.is_empty() and _flat_distance(path[-1], to) < 1.0
			and _length(path) < _flat_distance(from, to) * ROAD_DETOUR + ROAD_SLACK)


## Empty if the trunk is no use from here.
func _path_along_trunk(from: Vector3, to: Vector3, trunk: PackedVector3Array, layers: int) -> PackedVector3Array:
	var length := _length(trunk)
	if length < JOIN_DISTANCE * 3.0:
		return PackedVector3Array()
	var join := _point_along(trunk, JOIN_DISTANCE)
	var leave := _point_along(trunk, length - JOIN_DISTANCE)
	var path := _search(from, join[0], layers)
	if path.is_empty() or _flat_distance(path[-1], join[0]) > 1.0 or _length(path) > JOIN_DISTANCE * 4.0:
		return PackedVector3Array()
	path.append_array(trunk.slice(join[1], leave[1]))
	path.append_array(_search(leave[0], to, layers))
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
