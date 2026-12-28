extends Control
## Draws the drag box for the mouse, and the reticle and paint brush for a gamepad.

const TINT := Color(0.95, 0.9, 0.7)

## Set by the HUD.
var controller: PlayerController


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var box := controller.drag_rect()
	if box.has_area():
		draw_rect(box, Color(TINT, 0.15))
		draw_rect(box, TINT, false, 1.5)
	if controller.using_gamepad:
		var center := controller.pointer()
		if controller.is_painting():
			draw_circle(center, PlayerController.PAINT_RADIUS, Color(TINT, 0.12))
			draw_arc(center, PlayerController.PAINT_RADIUS, 0, TAU, 48, TINT, 2.0)
		draw_arc(center, 14, 0, TAU, 24, TINT, 2.0)
		draw_circle(center, 2, TINT)
