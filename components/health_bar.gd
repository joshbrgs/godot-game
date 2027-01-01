class_name HealthBar
extends MeshInstance3D
## Shown while its entity is selected or hurt.

var _health: Health
var _selectable: Selectable


func setup(health: Health, selectable: Selectable, height: float, width: float) -> void:
	_health = health
	_selectable = selectable
	position.y = height
	var quad := QuadMesh.new()
	quad.size = Vector2(width, 0.16)
	mesh = quad
	health.changed.connect(_refresh)
	selectable.visibility_changed.connect(_refresh)
	_refresh()


## Shows something else than health for a while; 0 goes back.
func show_progress(amount: float) -> void:
	_refresh()
	if amount > 0.0:
		visible = true
		set_instance_shader_parameter(&"fill", amount)


## Red from the start, where it isn't plain who is on whose side.
func mark_foe() -> void:
	set_instance_shader_parameter(&"foe", 1.0)


func _refresh() -> void:
	visible = _selectable.visible or _health.current < _health.maximum
	set_instance_shader_parameter(&"fill", _health.fraction())
