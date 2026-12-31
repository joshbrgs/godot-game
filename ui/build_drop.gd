class_name BuildDrop
extends Control
## Catches a building dragged off the build bar onto the land, and plans it there. Lets the pointer through at all other
## times.

var _controller: PlayerController


func _init(controller: PlayerController) -> void:
	_controller = controller
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_BEGIN and get_viewport().gui_get_drag_data() is BuildingData:
		mouse_filter = Control.MOUSE_FILTER_PASS
	elif what == NOTIFICATION_DRAG_END:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not get_viewport().gui_is_drag_successful() and _controller.ghost.is_active() and _controller.dragging:
			_controller.ghost.stop() # Let go over the bar, or somewhere else that takes nothing.
		_controller.dragging = false


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return data is BuildingData


func _drop_data(_at: Vector2, _data: Variant) -> void:
	_controller.drop_building()
