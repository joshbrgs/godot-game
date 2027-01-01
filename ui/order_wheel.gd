class_name OrderWheel
extends Control
## The wheel of a captain's orders around the middle of the view, and a ring on the ground where they would go.
## See [CaptainOrders].

const RADIUS := 128.0
const INNER := 62.0
const DARK := Color(0.07, 0.075, 0.09, 0.78)
const LIT := Color(0.62, 0.45, 0.16, 0.92)
const EDGE := Color(1, 0.9, 0.65, 0.35)
const TEXT := Color("f3e9d2")

var _controller: PlayerController


func _init(controller: PlayerController) -> void:
	_controller = controller
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(_delta: float) -> void:
	visible = _controller.captain.is_active() and _controller.captain.orders != null and _controller.captain.orders.open
	if visible:
		queue_redraw()


func _draw() -> void:
	var orders := _controller.captain.orders
	var middle := size / 2.0
	var names := orders.entries()
	var chosen := orders.chosen()
	var font := get_theme_default_font()
	var slice := TAU / names.size()
	if not orders.shaping and chosen == CaptainOrders.Entry.GO:
		_draw_spot(orders.spot())
	for i in names.size():
		var from := -PI / 2.0 + (i - 0.5) * slice + 0.02
		var outline := PackedVector2Array()
		for step in 11:
			outline.append(middle + Vector2.from_angle(from + (slice - 0.04) * step / 10.0) * RADIUS)
		for step in 11:
			outline.append(middle + Vector2.from_angle(from + (slice - 0.04) * (10 - step) / 10.0) * INNER)
		draw_colored_polygon(outline, LIT if i == chosen else DARK)
		outline.append(outline[0])
		draw_polyline(outline, EDGE, 1.0, true)
		var at := middle + Vector2.from_angle(-PI / 2.0 + i * slice) * (RADIUS + INNER) / 2.0
		var words := names[i].split(" ", true, 1)
		for line in words.size():
			var wide := font.get_string_size(words[line], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			draw_string(font, at + Vector2(-wide / 2.0, 5.0 + (line - (words.size() - 1) / 2.0) * 15.0), words[line], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, TEXT)
	var who := "All" if orders.section == 0 else Sections.NUMERALS[orders.section]
	draw_circle(middle, INNER - 6.0, DARK)
	var wide := font.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	draw_string(font, middle + Vector2(-wide / 2.0, 4.0), who, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, TEXT)
	if orders.shaping and chosen >= 0:
		var says := Drill.of(CaptainOrders.SHAPES[chosen]).says
		var broad := font.get_string_size(says, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var at := middle + Vector2(-broad / 2.0, RADIUS + 54.0)
		draw_rect(Rect2(at + Vector2(-10.0, -17.0), Vector2(broad + 20.0, 24.0)), DARK)
		draw_string(font, at, says, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, TEXT)
	var count := 0
	for unit in orders.hearers(orders.section):
		count += unit.squad.alive
	var told := "%d hear" % count
	wide = font.get_string_size(told, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	draw_string(font, middle + Vector2(-wide / 2.0, 22.0), told, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(TEXT, 0.75))
	var hint := ("D-pad: which section   A: give the order   LB: close" if _controller.using_gamepad
			else "1-8: which section, 0: all   Click: give the order   Tab: close")
	wide = font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	draw_rect(Rect2(middle + Vector2(-wide / 2.0 - 10.0, RADIUS + 12.0), Vector2(wide + 20.0, 23.0)), DARK)
	draw_string_outline(font, middle + Vector2(-wide / 2.0, RADIUS + 28.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 5, Color(0, 0, 0, 0.8))
	draw_string(font, middle + Vector2(-wide / 2.0, RADIUS + 28.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, TEXT)
	draw_line(middle, middle + orders.pointer, Color(TEXT, 0.5), 1.5, true)
	draw_circle(middle + orders.pointer, 4.0, TEXT)


func _draw_spot(at: Vector3) -> void:
	var camera := get_viewport().get_camera_3d()
	var ring := PackedVector2Array()
	for i in 25:
		var edge := at + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 24.0) * 1.6 + Vector3.UP * 0.1
		if camera.is_position_behind(edge):
			return
		ring.append(camera.unproject_position(edge))
	draw_polyline(ring, LIT.lightened(0.3), 3.0, true)
