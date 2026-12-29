class_name BookPage
extends Control
## A page over the match, next to others that one can turn to: the captain, the army, the court.

const CHOSEN := Color("ffd97a")

## What the tab says, and the input that opens it.
var title := ""
var action := &""
var game: Match
var controller: PlayerController
## All of them, in order, this one included.
var pages: Array[BookPage] = []

var _tabs: HBoxContainer
## Where the page's own things go.
var _columns: HBoxContainer


func setup(p_game: Match, p_controller: PlayerController) -> void:
	game = p_game
	controller = p_controller
	controller.page_requested.connect(func(wanted: StringName) -> void:
		if wanted == action:
			toggle())


func bind_to(all: Array[BookPage]) -> void:
	pages = all
	for page in pages:
		var tab := Button.new()
		tab.text = page.title
		tab.focus_mode = Control.FOCUS_NONE
		tab.theme_type_variation = &"Tile"
		tab.custom_minimum_size = Vector2(120, 34)
		tab.self_modulate = CHOSEN if page == self else Color.WHITE
		tab.disabled = page == self
		tab.pressed.connect(func() -> void:
			hide()
			page.open())
		_tabs.add_child(tab)


func _ready() -> void:
	hide()
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.45)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var page := PanelContainer.new()
	page.theme_type_variation = &"Page"
	center.add_child(page)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 14)
	page.add_child(rows)
	_tabs = HBoxContainer.new()
	_tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	rows.add_child(_tabs)
	_columns = HBoxContainer.new()
	_columns.add_theme_constant_override(&"separation", 34)
	rows.add_child(_columns)


func open() -> void:
	show()
	controller.menu_open = true
	_opened()
	_refresh()
	if controller.using_gamepad:
		_grab_first()


func close() -> void:
	hide()
	controller.menu_open = false


func toggle() -> void:
	if visible:
		close()
		return
	for page in pages:
		if page.visible:
			page.hide()
			open()
			return
	if not controller.menu_open:
		open()


func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventJoypadButton
	if visible and button and button.pressed and button.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		hide()
		pages[posmod(pages.find(self) + (1 if button.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1), pages.size())].open()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(action) or (visible and (event.is_action_pressed(&"cancel")
			or event.is_action_pressed(&"skills") or event.is_action_pressed(&"pause"))):
		toggle()
		get_viewport().set_input_as_handled()


## A click beside the page closes it.
func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button and button.pressed:
		close()
		accept_event()


func _process(_delta: float) -> void:
	if visible:
		_refresh()


func _opened() -> void:
	pass


func _refresh() -> void:
	pass


## Somewhere to start from, with a gamepad.
func _grab_first() -> void:
	for control: Control in _columns.find_children("*", "Button", true, false):
		if control.is_visible_in_tree() and control.focus_mode == Control.FOCUS_ALL and not (control as Button).disabled:
			control.grab_focus()
			return


func _column(parent: Container, heading: String, width: float) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = width
	column.add_theme_constant_override(&"separation", 10)
	parent.add_child(column)
	_label(column, heading, &"Heading").add_theme_font_size_override(&"font_size", 20)
	return column


func _label(parent: Container, text: String, kind: StringName) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = kind
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


func _row(parent: Container, picture: Texture2D, text: String) -> Button:
	var row := Button.new()
	row.text = text
	row.icon = picture
	row.alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_theme_constant_override(&"icon_max_width", 26)
	row.clip_text = true
	row.custom_minimum_size.y = 42.0
	parent.add_child(row)
	return row


func _clear(container: Container) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()
