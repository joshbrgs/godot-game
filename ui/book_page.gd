class_name BookPage
extends Control
## A page of the book over the match. There are two books: from above, the realm's (army, upgrades, court, notices, captain), and
## in person one's own (inventory, equipment, skills, army, court, notices). A page can be in both. All are the same size and have
## the tabs in the same place, so that turning them moves nothing.

const CHOSEN := Color("ffd97a")
const SIZE := Vector2(1130, 580)

## What the tab says, and the inputs that open it from above and in person. Without one, only its tab does.
var title := ""
var title_in_person := ""
var action := &""
var action_in_person := &""
## Which of the two books it is in.
var is_above := true
var is_in_person := true
var game: Match
var controller: PlayerController
## All of them, in order, this one included.
var pages: Array[BookPage] = []

var _tabs := PageTabs.new()
## What the tabs lead to right now.
var _turns: Array[BookPage] = []
var _page: PanelContainer
var _rows: VBoxContainer
## Where the page's own things go.
var _columns: HBoxContainer


func setup(p_game: Match, p_controller: PlayerController) -> void:
	game = p_game
	controller = p_controller
	controller.page_requested.connect(func(wanted: StringName) -> void:
		if wanted == key():
			toggle())


func bind_to(all: Array[BookPage]) -> void:
	pages = all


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
	_page = PanelContainer.new()
	_page.theme_type_variation = &"Page"
	center.add_child(_page)
	_rows = VBoxContainer.new()
	_rows.custom_minimum_size = SIZE
	_rows.add_theme_constant_override(&"separation", 16)
	_page.add_child(_rows)
	_tabs.turned.connect(func(index: int) -> void: _turn_to(_turns[index]))
	_rows.add_child(_tabs)
	_columns = HBoxContainer.new()
	_columns.alignment = BoxContainer.ALIGNMENT_CENTER
	_columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_columns.add_theme_constant_override(&"separation", 34)
	_rows.add_child(_columns)


## Whether it is in the book that is open now.
func is_offered() -> bool:
	return is_in_person if controller.captain.is_active() else is_above


## The input that opens it now, or empty.
func key() -> StringName:
	return &"" if not is_offered() else action_in_person if controller.captain.is_active() else action


func name_now() -> String:
	return title_in_person if title_in_person and controller.captain.is_active() else title


func open() -> void:
	_turns = pages.filter(func(page: BookPage) -> bool: return page.is_offered())
	_tabs.fill(PackedStringArray(_turns.map(func(page: BookPage) -> String: return page.name_now())), _turns.find(self))
	show()
	controller.menu_open = true
	_opened()
	_refresh()
	if controller.using_gamepad:
		_grab_first()


func close() -> void:
	if visible:
		hide()
		controller.menu_open = false


func toggle() -> void:
	if visible:
		close()
		return
	for page in pages:
		if page.visible:
			page._turn_to(self)
			return
	if not controller.menu_open:
		open()


func _turn_to(page: BookPage) -> void:
	hide()
	page.open()


func _unhandled_input(event: InputEvent) -> void:
	if controller == null:
		return
	var opens := key()
	if (opens and event.is_action_pressed(opens)) or (visible and (event.is_action_pressed(&"cancel") or event.is_action_pressed(&"pause"))):
		toggle()
		get_viewport().set_input_as_handled()


## A click beside the page closes it.
func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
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
