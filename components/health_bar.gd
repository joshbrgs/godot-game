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


func _refresh() -> void:
	visible = _selectable.visible or _health.current < _health.maximum
	set_instance_shader_parameter(&"fill", _health.fraction())
