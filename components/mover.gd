class_name Mover
extends NavigationAgent3D
## Moves its parent along the navmesh with avoidance, and keeps it on the navmesh
## even when a building appears on top of it.
##
## Of NavigationAgent3D only the avoidance is used. Its own path following measures in 3D,
## and the baked navmesh floats up to half a metre above the terrain, so it either never
## reaches waypoints or cuts corners into walls. This follows paths on the ground plane.
##
## Deliberately avoids move_and_slide(): the navmesh already keeps units out of
## obstacles, and physics sweeps for whole armies are expensive on weak hardware.

signal arrived

## Give up on reaching the exact spot after making no progress for this long.
const STUCK_TIME := 1.0
const STUCK_DISTANCE := 0.3
const TURN_SPEED := 10.0
const BOAT_TURN_SPEED := 2.5
const ARRIVE_DISTANCE := 0.3
const WAYPOINT_DISTANCE := 0.35
## A waypoint also counts once passed, if avoidance pushed us no further off than this.
const WAYPOINT_PASS_DISTANCE := 1.5
## When stuck further than this from the end, look for a new path before giving up.
const RETRY_DISTANCE := 4.0
const MAX_RETRIES := 8
## Nobody is pushed off a rampart, or stairs, that is this much higher than what is beside it.
const DROP := 1.2
## Seconds that one step of footwork lasts unless the next one follows; see [method shuffle].
const SHUFFLE_TIME := 0.15
const SLIPS_WITHIN := 12.0

## On open ground.
var speed := 5.0
var terrain: Terrain
var navigation: NavigationSystem
## Whose gates it can pass.
var player_id := NavigationSystem.NOBODY
## For boats, which follow this instead of the navmesh. Null for everyone else.
var water: WaterSystem:
	set(value):
		water = value
		water.changed.connect(func() -> void:
			if _moving:
				_request_path())

## Goes where [member steering] says rather than along a path, and looks wherever it is turned.
var steered := false:
	set(value):
		steered = value
		avoidance_priority = 1.0 if steered else 0.5 # Others make way.
## Direction on the ground, up to 1 long.
var steering := Vector3.ZERO

## Goes between others to its place in a formation, for the last [constant SLIPS_WITHIN].
var slips := false

var _body: Node3D
var _moving := false
var _target := Vector3.ZERO
var _path := PackedVector3Array()
## Index of the waypoint being walked to.
var _waypoint := 0
## Waiting for our turn to search. Meanwhile, keep walking the way we were.
var _path_pending := false
var _retries := 0
var _heading := Vector3.ZERO
var _off_navmesh := true
var _stuck_timer := 0.0
## For those who climb walls with their bare hands: how fast, as a share of their speed.
var climbing_pace := 1.0
var _is_climbing := false
## Holding back for the others, or hurrying after them, as a share of its speed; see [Marches].
var in_step := 1.0
## What the ground under it does to its speed.
var _pace := 1.0
var _closest := INF
## Footwork in a fight: which way, for how much longer, and where to keep looking meanwhile.
var _shuffle := Vector3.ZERO
var _shuffle_left := 0.0
var _shuffle_face := Vector3.ZERO


func _ready() -> void:
	_body = get_parent()
	# The agent ignores velocities until it has been given some target. It is never asked
	# for a path, so this doesn't trigger a search.
	target_position = Vector3.ZERO
	velocity_computed.connect(_on_velocity_computed)
	NavigationServer3D.map_changed.connect(_on_map_changed)


func _exit_tree() -> void:
	NavigationServer3D.map_changed.disconnect(_on_map_changed)
	if _path_pending:
		navigation.cancel_path(self)


func move_to(target: Vector3) -> void:
	if not _moving:
		_heading = Vector3.ZERO
	_target = target
	_moving = true
	_retries = 0
	_reset_stuck()
	_request_path()


func stop() -> void:
	_moving = false
	_shuffle_left = 0.0


## For a moment, steps that way, no more than its speed and without a path, while it keeps looking at [param facing]:
## stepping back and sideways in a fight. It stops by itself unless called again.
func shuffle(direction: Vector3, facing: Vector3) -> void:
	_moving = false
	_shuffle = (direction * Vector3(1, 0, 1)).limit_length(1.0)
	_shuffle_left = SHUFFLE_TIME
	_shuffle_face = facing


func is_shuffling() -> bool:
	return _shuffle_left > 0.0


func is_moving() -> bool:
	return _moving or steering.length_squared() > 0.0004 or (_shuffle_left > 0.0 and _shuffle.length_squared() > 0.0004)


## False while waiting for a path, when it is not yet known where it will lead.
func has_path() -> bool:
	return not _path_pending


## Whether the latest path leads to within [param tolerance] of [param point].
func path_ends_near(point: Vector3, tolerance: float) -> bool:
	return not _path.is_empty() and ((point - _path[-1]) * Vector3(1, 0, 1)).length() <= tolerance


## Whether it leads up onto the rampart, or down from it, where [param point] is.
func path_ends_level(point: Vector3) -> bool:
	return not _path.is_empty() and absf(point.y - _path[-1].y) < Attacker.ARMS_LENGTH


## Whether the latest path ends further than that from where it should lead, or below a rampart that is the goal.
func falls_short(tolerance: float) -> bool:
	return (not _path_pending and not _path.is_empty() and water == null and (not path_ends_near(_target, tolerance)
			or (absf(_target.y - _path[-1].y) > DROP and terrain.is_deck(Vector2(_target.x, _target.z)))))


## Where the latest path leads. Ask [method falls_short] first.
func way_ends() -> Vector3:
	return _path[-1]


## Called by [NavigationSystem] when it is this unit's turn.
func update_path() -> void:
	_path_pending = false
	if _moving:
		_path = (water.find_path(_body.global_position, _target) if water
				else navigation.find_path(_body.global_position, _target, player_id))
		_waypoint = 1


## Swamps don't slow these.
var wades := false


func face(point: Vector3, delta: float) -> void:
	_turn_towards(point - _body.global_position, delta)


func _physics_process(delta: float) -> void:
	if not _navmesh_ready():
		return
	_pace = navigation.pace_at(_body.global_position) if is_moving() and water == null and not wades else 1.0
	if _is_climbing:
		_pace *= climbing_pace
	if _moving:
		_pace *= in_step
	if _moving and not _path_pending:
		_heading = _follow_path(delta)
	_shuffle_left -= delta
	# While waiting for a path, keep going the way we were.
	velocity = (steering * speed * _pace if steered else _heading if _moving
			else _shuffle * speed * _pace if _shuffle_left > 0.0 else Vector3.ZERO)


func _follow_path(delta: float) -> Vector3:
	if _path.is_empty():
		return _arrive()
	var last := _path.size() - 1
	while _waypoint < last and _has_reached(_waypoint):
		_waypoint += 1
		_reset_stuck()
	var remaining := _flat_offset(_path[last]).length()
	if remaining <= ARRIVE_DISTANCE:
		return _arrive()
	var to_waypoint := _flat_offset(_path[mini(_waypoint, last)])
	if _is_stuck(delta, to_waypoint.length()):
		if (remaining < RETRY_DISTANCE and path_ends_level(_body.global_position)) or _retries >= MAX_RETRIES:
			return _arrive()
		_retries += 1
		_reset_stuck()
		_request_path()
	return to_waypoint.normalized() * minf(speed * _pace, remaining / delta)


func _has_reached(index: int) -> bool:
	var offset := _flat_offset(_path[index])
	if offset.length() <= WAYPOINT_DISTANCE:
		return true
	var leg := (_path[index] - _path[index - 1]) * Vector3(1, 0, 1)
	return offset.length() <= WAYPOINT_PASS_DISTANCE and offset.dot(leg) <= 0.0


func _arrive() -> Vector3:
	_moving = false
	arrived.emit()
	return Vector3.ZERO


func _request_path() -> void:
	if not _path_pending:
		_path_pending = true
		navigation.request_path(self)


func _reset_stuck() -> void:
	_stuck_timer = 0.0
	_closest = INF


func _flat_offset(to: Vector3) -> Vector3:
	return (to - _body.global_position) * Vector3(1, 0, 1)


func _navmesh_ready() -> bool:
	return NavigationServer3D.map_get_iteration_id(get_navigation_map()) > 0


## Only getting closer to the current waypoint counts as progress; circling a spot that
## other units are standing on does not.
func _is_stuck(delta: float, to_waypoint: float) -> bool:
	if to_waypoint < _closest - STUCK_DISTANCE:
		_closest = to_waypoint
		_stuck_timer = 0.0
	_stuck_timer += delta
	return _stuck_timer > STUCK_TIME


func _on_map_changed(map: RID) -> void:
	if map == get_navigation_map() and water == null:
		_off_navmesh = true # Maybe; check again.
		# Also when we couldn't get there before: there may be a way now.
		if _moving and (navigation.has_changed_along(_path, _waypoint) or not path_ends_near(_target, 1.0)):
			_request_path()


func _on_velocity_computed(safe_velocity: Vector3) -> void:
	if not is_physics_processing() or not _navmesh_ready(): # In the air.
		return
	if steered or (slips and _moving and _flat_offset(_target).length() < SLIPS_WITHIN):
		safe_velocity = velocity
	safe_velocity.y = 0.0
	if safe_velocity.length() < 0.05 and not _off_navmesh:
		return
	var delta := get_physics_process_delta_time()
	var from := _body.global_position
	var wanted := from + safe_velocity * delta
	if water:
		_body.global_position = water.clamp_to_water(wanted)
		_off_navmesh = false
		if not steered: # Its captain turns it, and it may go astern.
			_turn_towards(safe_velocity, delta)
		return
	var on_mesh := navigation.clamp_to_navmesh(wanted, player_id)
	on_mesh.y = from.y
	# A unit caught under a new building is far off the mesh: walk it out rather than teleport.
	var next := from.move_toward(on_mesh, speed * _pace * delta)
	_off_navmesh = not next.is_equal_approx(on_mesh)
	var lift := navigation.lift_at(next, player_id)
	next.y = terrain.height_at(next.x, next.z) + lift
	_is_climbing = lift > 0.3
	if lift == 0.0 and absf(next.y - from.y) > DROP and absf(terrain.height_at(from.x, from.z) - from.y) < 0.1:
		return
	_body.global_position = next
	if _shuffle_left > 0.0 and not _moving:
		face(_shuffle_face, delta)
	elif not steered:
		_turn_towards(safe_velocity, delta)


func _turn_towards(direction: Vector3, delta: float) -> void:
	if Vector2(direction.x, direction.z).length() > 0.2:
		var yaw := atan2(-direction.x, -direction.z)
		_body.rotation.y = lerp_angle(_body.rotation.y, yaw, minf((BOAT_TURN_SPEED if water else TURN_SPEED) * delta, 1.0))
