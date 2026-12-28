class_name Mover
extends NavigationAgent3D
## Moves its parent along the navmesh with avoidance, and keeps it on the navmesh
## even when a building appears on top of it.
##
## Deliberately avoids move_and_slide(): the navmesh already keeps units out of
## obstacles, and physics sweeps for whole armies are expensive on weak hardware.

signal arrived

## Give up on reaching the exact spot after making no progress for this long.
const STUCK_TIME := 1.0
const STUCK_DISTANCE := 0.3
const TURN_SPEED := 10.0

var speed := 5.0
var terrain: Terrain
var navigation: NavigationSystem

var _body: Node3D
var _moving := false
var _navmesh_changed := true
var _stuck_origin := Vector3.ZERO
var _stuck_timer := 0.0


func _ready() -> void:
	_body = get_parent()
	velocity_computed.connect(_on_velocity_computed)
	NavigationServer3D.map_changed.connect(_on_map_changed)


func _exit_tree() -> void:
	NavigationServer3D.map_changed.disconnect(_on_map_changed)


func move_to(target: Vector3) -> void:
	target_position = target
	_moving = true
	_stuck_timer = 0.0
	_stuck_origin = _body.global_position


func stop() -> void:
	_moving = false


func is_moving() -> bool:
	return _moving


func face(point: Vector3, delta: float) -> void:
	_turn_towards(point - _body.global_position, delta)


func _physics_process(delta: float) -> void:
	if not _navmesh_ready():
		return
	var desired := Vector3.ZERO
	if _moving:
		# Also refreshes the path, so it has to come before get_final_position().
		var next := get_next_path_position()
		# Compare on the ground plane: the baked navmesh floats up to half a metre above
		# the terrain, which the agent's own 3D arrival check can never close.
		var remaining := _flat_offset(get_final_position()).length()
		if remaining <= target_desired_distance or is_navigation_finished() or _is_stuck(delta):
			_moving = false
			arrived.emit()
		else:
			desired = _flat_offset(next).normalized() * minf(speed, remaining / delta)
	velocity = desired


func _flat_offset(to: Vector3) -> Vector3:
	return (to - _body.global_position) * Vector3(1, 0, 1)


func _navmesh_ready() -> bool:
	return NavigationServer3D.map_get_iteration_id(get_navigation_map()) > 0


func _is_stuck(delta: float) -> bool:
	if _body.global_position.distance_to(_stuck_origin) > STUCK_DISTANCE:
		_stuck_origin = _body.global_position
		_stuck_timer = 0.0
	_stuck_timer += delta
	return _stuck_timer > STUCK_TIME


func _on_map_changed(map: RID) -> void:
	if map == get_navigation_map():
		_navmesh_changed = true


func _on_velocity_computed(safe_velocity: Vector3) -> void:
	if not _navmesh_ready():
		return
	safe_velocity.y = 0.0
	if safe_velocity.length() < 0.05 and not _navmesh_changed:
		return
	var delta := get_physics_process_delta_time()
	var from := _body.global_position
	var wanted := from + safe_velocity * delta
	var on_mesh := navigation.clamp_to_navmesh(wanted)
	on_mesh.y = from.y
	# A unit caught under a new building is far off the mesh: walk it out rather than teleport.
	var next := from.move_toward(on_mesh, speed * delta)
	_navmesh_changed = not next.is_equal_approx(on_mesh)
	next.y = terrain.height_at(next.x, next.z)
	_body.global_position = next
	_turn_towards(safe_velocity, delta)


func _turn_towards(direction: Vector3, delta: float) -> void:
	if Vector2(direction.x, direction.z).length() > 0.2:
		var yaw := atan2(-direction.x, -direction.z)
		_body.rotation.y = lerp_angle(_body.rotation.y, yaw, minf(TURN_SPEED * delta, 1.0))
