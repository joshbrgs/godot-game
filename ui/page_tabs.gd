class_name PageTabs
extends HBoxContainer
## The row of tabs at the top of every page: the book over a match, the settings and the controls. LB and RB turn them
## with a gamepad.

signal turned(index: int)

var chosen := 0
var _buttons: Array[Button] = []
## The names of the two buttons that turn it, on either side. Only while a gamepad is in use.
var _marks: Array[Label] = []


func _init() -> void:
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override(&"separation", 6)


func fill(names: PackedStringArray, p_chosen := 0) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_buttons.clear()
	_marks.clear()
	_mark("LB")
	for i in names.size():
		var tab := Button.new()
		tab.text = names[i]
		tab.toggle_mode = true
		tab.focus_mode = Control.FOCUS_NONE
		tab.theme_type_variation = &"Tab"
		tab.pressed.connect(func() -> void: turn_to(i))
		add_child(tab)
		_buttons.append(tab)
	_mark("RB")
	choose(p_chosen)


## Shows which one is open, without a word to anybody.
func choose(index: int) -> void:
	chosen = index
	for i in _buttons.size():
		_buttons[i].set_pressed_no_signal(i == index)


func turn_to(index: int) -> void:
	choose(index)
	turned.emit(index)


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or event is InputEventKey or event is InputEventMouseButton:
		for mark in _marks:
			mark.modulate.a = 1.0 if event is InputEventJoypadButton else 0.0


func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventJoypadButton
	if button and button.pressed and is_visible_in_tree() and _buttons.size() > 1 \
			and button.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		get_viewport().set_input_as_handled()
		turn_to(posmod(chosen + (1 if button.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1), _buttons.size()))


func _mark(text: String) -> void:
	var mark := Label.new()
	mark.text = text
	mark.theme_type_variation = &"Quiet"
	mark.modulate.a = 1.0 if Input.get_connected_joypads().size() > 0 else 0.0
	add_child(mark)
	_marks.append(mark)
