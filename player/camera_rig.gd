class_name CameraRig
extends Node3D
## Sits on the ground at the point being looked at; the camera hangs off it.

const PAN_SPEED := 1.1
const ROTATE_SPEED := 2.0
const ZOOM_SPEED := 1.2
const WHEEL_STEP := 0.08
const EDGE_PIXELS := 6.0

@export var terrain: Terrain
@export var edge_scroll := true

var using_gamepad := false

## Hears from halfway between the camera and what it looks at.
var _ears := AudioListener3D.new()
## 0 is closest, 1 is furthest.
var _zoom := 0.45
var _smooth_zoom := 0.45

@onready var camera: Camera3D = $Camera3D


func _ready() -> void:
	add_child(_ears)
	_ears.make_current()
	_place_camera()


func _process(delta: float) -> void:
	var pan := Input.get_vector(&"cam_left", &"cam_right", &"cam_up", &"cam_down")
	if pan == Vector2.ZERO:
		pan = _edge_direction()
	var distance := camera.position.length()
	var movement := Vector3(pan.x, 0, pan.y).rotated(Vector3.UP, rotation.y) * distance * PAN_SPEED * Settings.CAMERA_SPEEDS[Settings.camera_speed] * delta
	var area := terrain.bounds()
	position.x = clampf(position.x + movement.x, area.position.x, area.end.x)
	position.z = clampf(position.z + movement.z, area.position.y, area.end.y)
	position.y = lerpf(position.y, terrain.height_at(position.x, position.z), 1.0 - exp(-6.0 * delta))

	rotation.y += Input.get_axis(&"cam_rotate_right", &"cam_rotate_left") * ROTATE_SPEED * delta
	_zoom = clampf(_zoom + Input.get_axis(&"cam_zoom_in", &"cam_zoom_out") * ZOOM_SPEED * delta, 0.0, 1.0)
	_smooth_zoom = lerpf(_smooth_zoom, _zoom, 1.0 - exp(-12.0 * delta))
	_place_camera()


## Looks and listens from here again, after [Captain] did.
func take_view() -> void:
	camera.make_current()
	_ears.make_current()


## Moves the map along with the pointer, so that what was below it stays there.
func drag(from: Vector2, to: Vector2) -> void:
	var ground := Plane(Vector3.UP, position.y)
	var before: Variant = ground.intersects_ray(camera.project_ray_origin(from), camera.project_ray_normal(from))
	var now: Variant = ground.intersects_ray(camera.project_ray_origin(to), camera.project_ray_normal(to))
	if before == null or now == null:
		return
	var moved: Vector3 = before - now
	var area := terrain.bounds()
	position.x = clampf(position.x + moved.x, area.position.x, area.end.x)
	position.z = clampf(position.z + moved.z, area.position.y, area.end.y)


## Jumps there at once.
func look_at_point(point: Vector3) -> void:
	position = Vector3(point.x, terrain.height_at(point.x, point.z), point.z)


func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button and button.pressed:
		if button.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom = maxf(_zoom - WHEEL_STEP, 0.0)
		elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom = minf(_zoom + WHEEL_STEP, 1.0)


func _place_camera() -> void:
	var pitch := deg_to_rad(lerpf(42.0, 62.0, _smooth_zoom))
	var distance := lerpf(12.0, 60.0, _smooth_zoom)
	camera.position = Vector3(0, sin(pitch), cos(pitch)) * distance
	camera.rotation.x = -pitch
	_ears.position = camera.position * 0.4


func _edge_direction() -> Vector2:
	if not edge_scroll or Settings.edge_scroll == 0 or using_gamepad or not get_window().has_focus():
		return Vector2.ZERO
	var mouse := get_viewport().get_mouse_position()
	var screen := get_viewport().get_visible_rect()
	if not screen.has_point(mouse):
		return Vector2.ZERO
	var direction := Vector2.ZERO
	direction.x = float(mouse.x > screen.end.x - EDGE_PIXELS) - float(mouse.x < EDGE_PIXELS)
	direction.y = float(mouse.y > screen.end.y - EDGE_PIXELS) - float(mouse.y < EDGE_PIXELS)
	return direction.normalized()


func save_state() -> Dictionary:
	return {position = position, yaw = rotation.y, zoom = _zoom}


func load_state(state: Dictionary) -> void:
	position = state.position
	rotation.y = state.yaw
	_zoom = state.zoom
	_smooth_zoom = _zoom
