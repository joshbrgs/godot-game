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
	var spot: Variant = controller.aim_point()
	if spot != null:
		_draw_spot(spot, controller.aimed_ability)
	if controller.using_gamepad:
		var center := controller.pointer()
		if controller.is_painting():
			draw_circle(center, PlayerController.PAINT_RADIUS, Color(TINT, 0.12))
			draw_arc(center, PlayerController.PAINT_RADIUS, 0, TAU, 48, TINT, 2.0)
		draw_arc(center, 14, 0, TAU, 24, TINT, 2.0)
		draw_circle(center, 2, TINT)


## Where an ability would land.
func _draw_spot(at: Vector3, ability: Ability) -> void:
	var camera := get_viewport().get_camera_3d()
	var outline := PackedVector2Array()
	for i in 33:
		var edge := at + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 32.0) * maxf(ability.radius, 1.0)
		edge.y = controller.game.terrain.height_at(edge.x, edge.z) + 0.1
		if camera.is_position_behind(edge):
			return
		outline.append(camera.unproject_position(edge))
	draw_colored_polygon(outline.slice(0, 32), Color(ability.color, 0.18))
	draw_polyline(outline, ability.color, 2.0, true)
