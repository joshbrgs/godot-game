class_name Stepper
extends Button
## A setting with a few choices. Pressing it goes to the next one, or back on its left half and with the right button.
## Left and right go either way on a keyboard and a gamepad.

signal stepped(index: int)

## Share of it that shows what is chosen.
const WIDE := 0.56
const TITLE_COLOR := Color(0.68, 0.69, 0.71)

@export var title := ""
var choices := PackedStringArray()
var index := 0
## Which way the next press goes.
var _way := 1


static func create(p_title: String, p_choices: PackedStringArray, p_index: int, on_step: Callable) -> Stepper:
	var stepper := Stepper.new()
	stepper.title = p_title
	stepper.choices = p_choices
	stepper.index = p_index
	stepper.stepped.connect(on_step)
	return stepper


func _ready() -> void:
	custom_minimum_size = Vector2(maxf(custom_minimum_size.x, 440.0), 42)
	pressed.connect(func() -> void:
		step(_way)
		_way = 1)


func step(by: int) -> void:
	index = posmod(index + by, choices.size())
	stepped.emit(index)
	queue_redraw()


func select(p_index: int) -> void:
	index = p_index
	queue_redraw()


## Which way a click there goes: back on the left of what is chosen.
func way_at(x: float) -> int:
	return -1 if x < size.x - 12.0 - size.x * WIDE / 2.0 else 1


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and click.button_index == MOUSE_BUTTON_LEFT:
		_way = way_at(click.position.x)
	elif click and click.pressed and click.button_index == MOUSE_BUTTON_RIGHT:
		step(-1)
		accept_event()
	for direction: Array in [[&"ui_left", -1], [&"ui_right", 1]]:
		if event.is_action_pressed(direction[0]):
			step(direction[1])
			accept_event()


func _draw() -> void:
	if choices.is_empty():
		return
	var font := get_theme_font(&"font")
	var font_size := get_theme_font_size(&"font_size")
	var y := (size.y + font.get_ascent(font_size) - font.get_descent(font_size)) / 2.0
	draw_string(font, Vector2(16, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, TITLE_COLOR)
	var color := get_theme_color(&"font_focus_color" if has_focus() or is_hovered() else &"font_color")
	var width := size.x * WIDE
	var left := size.x - width - 12.0
	draw_string(font, Vector2(left + 20.0, y), choices[index], HORIZONTAL_ALIGNMENT_CENTER, width - 40.0, font_size, color)
	# An arrow on either side.
	for side: float in [-1.0, 1.0]:
		var tip := Vector2(left + 6.0 if side < 0.0 else left + width - 6.0, size.y / 2.0)
		draw_colored_polygon(PackedVector2Array([
			tip, tip + Vector2(-side * 7.0, -5.0), tip + Vector2(-side * 7.0, 5.0)]), Color(color, 0.7))
