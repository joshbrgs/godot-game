class_name ArmyBar
extends PanelContainer
## Above the selection, from above: pick the whole army or a kind of it, choose how the selected stand, and save shapes
## of one's own, and give the chosen orders as in a field battle. Folds down to its heading. See [ArmyFormation] and
## [method PlayerController.set_shape].

const CHOSEN := Color("ffd27a")

var _game: Match
var _controller: PlayerController
var _kinds: Array[Button] = []
var _shapes: Array[Button] = []
var _slots: Array[Button] = []
## Which slots hold a shape, looked up now and then rather than read from disk every frame.
var _saved: Array[bool] = []
var _orders: Array[Button] = []
## Whether it shows everything, or only the heading.
var open := false
var _fold := Button.new()
var _body := VBoxContainer.new()


func _ready() -> void:
	set_process(false)


func setup(game: Match, controller: PlayerController) -> void:
	_game = game
	_controller = controller
	mouse_filter = Control.MOUSE_FILTER_STOP
	var column := VBoxContainer.new()
	add_child(column)
	_fold.flat = true
	_fold.focus_mode = Control.FOCUS_NONE
	_fold.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_fold.tooltip_text = "Fold the army orders away, or open them"
	_fold.add_theme_font_size_override(&"font_size", 13)
	_fold.pressed.connect(func() -> void: open = not open)
	column.add_child(_fold)
	var rows := _body
	column.add_child(rows)
	var orders := _row(rows, "Orders")
	for what in PlayerController.ARMY_ORDER_NAMES.size():
		var tip := PlayerController.ARMY_ORDER_TIPS[what]
		if "%d" in tip:
			tip = tip % PlayerController.ARMY_STEP
		var button := _button(orders, PlayerController.ARMY_ORDER_NAMES[what], tip)
		button.pressed.connect(controller.army_order.bind(what))
		_orders.append(button)
	var troops := _row(rows, "Troops")
	for kind: int in [-1, ArmyFormation.Kind.FOOT, ArmyFormation.Kind.SHIELDS, ArmyFormation.Kind.RANGED,
			ArmyFormation.Kind.HORSE, ArmyFormation.Kind.SIEGE]:
		var button := _button(troops, "", "Alt+%d: select them all; Shift adds them" % (_kinds.size() + 1))
		button.pressed.connect(controller.select_kind.bind(kind))
		_kinds.append(button)
	var shapes := _row(rows, "Formation")
	for shape: int in range(ArmyFormation.Shape.CUSTOM):
		var button := _button(shapes, ArmyFormation.NAMES[shape], "Alt+%s. %s." % ["QWERTYU"[shape], Drill.of(shape).says[0].to_upper() + Drill.of(shape).says.substr(1)])
		button.pressed.connect(controller.set_shape.bind(shape))
		_shapes.append(button)
	var own := _row(rows, "Your own")
	for slot in ArmyFormation.SLOTS:
		var button := _button(own, "%d" % (slot + 1), "Alt+%s: your own formation. Ctrl-click or Ctrl+Alt+%s to save how the selected stand now" % ["7890"[slot], "7890"[slot]])
		button.gui_input.connect(_on_slot_input.bind(slot))
		_slots.append(button)
		_saved.append(false)
	set_process(true)


func _process(_delta: float) -> void:
	visible = not _controller.captain.is_active()
	if not visible:
		return
	_fold.text = "%s Army" % ("−" if open else "+")
	_body.visible = open
	if not open:
		return
	var army := _controller.army()
	for i in _kinds.size():
		var kind := i - 1
		var count := army.filter(func(u: Unit) -> bool: return kind < 0 or ArmyFormation.is_of(u.data, kind as ArmyFormation.Kind)).size()
		_kinds[i].text = "%s %d" % ["All" if kind < 0 else ArmyFormation.KIND_NAMES[kind], count]
		_kinds[i].disabled = count == 0
	var chosen := not _controller.selection.unit_ids().is_empty()
	for button in _orders:
		button.disabled = not chosen
	for shape in _shapes.size():
		_shapes[shape].disabled = not chosen
		_shapes[shape].self_modulate = CHOSEN if _controller.shown_shape() == shape else Color.WHITE
	for slot in _slots.size():
		if Engine.get_process_frames() % 60 == slot:
			_saved[slot] = not ArmyFormation.load_slot(slot)[0].is_empty()
		var is_chosen := _controller.army_shape == ArmyFormation.Shape.CUSTOM and _controller.custom_slot == slot
		_slots[slot].self_modulate = CHOSEN if is_chosen else Color.WHITE if _saved[slot] else Color(1, 1, 1, 0.45)


func _on_slot_input(event: InputEvent, slot: int) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	if click.is_command_or_control_pressed():
		_controller.save_shape(slot)
		_saved[slot] = true
	else:
		_controller.set_shape(ArmyFormation.Shape.CUSTOM, slot)
	accept_event()


func _row(parent: Control, title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var label := Label.new()
	label.text = title
	label.custom_minimum_size.x = 76
	label.add_theme_font_size_override(&"font_size", 13)
	row.add_child(label)
	return row


func _button(row: HBoxContainer, text: String, tip: String) -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tip
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override(&"font_size", 13)
	row.add_child(button)
	return button
