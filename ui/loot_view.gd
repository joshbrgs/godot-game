class_name LootView
extends Control
## Going through spoils by hand in first person: what one wears, the squad's pack and a wagon nearby on the left, what
## lies on the ground on the right. Things are dragged from one to the other, or clicked to send them across; a right
## click puts on what can be worn. See [method SpoilsSystem.shift].

const Place := SpoilsSystem.Place
const FULL := Color("ff9d85")
const WEARABLE := Color("ffd97a")
const NOT_FOR_THEM := Color(0.6, 0.6, 0.62)
const ROW_HEIGHT := 38.0
## Closes once one is pushed or thrown this far from where one stood.
const LEEWAY := 1.5
const SLOT_NAMES: Dictionary[GearData.Slot, String] = {
	GearData.Slot.WEAPON: "Weapon", GearData.Slot.ARMOR: "Armour", GearData.Slot.SHIELD: "Shield",
}

var game: Match
var controller: PlayerController

var _worn: VBoxContainer
var _pack: VBoxContainer
var _pack_heading: Label
var _wagon_box: Control
var _wagon: VBoxContainer
var _ground: VBoxContainer
var _ground_heading: Label
var _take_all: Button
var _hint: Label
## What was shown last, so that the rows are only made again when something changed.
var _shown := ""
## Where one stood when it was opened, and in which frame: the key that opens it would close it again.
var _opened_at := Vector3.ZERO
var _opened_frame := -1


func _init(p_game: Match, p_controller: PlayerController) -> void:
	game = p_game
	controller = p_controller
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()


func _ready() -> void:
	if game.is_node_ready():
		controller.captain.searching.connect(open)
	else:
		game.ready.connect(func() -> void: controller.captain.searching.connect(open))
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
	rows.add_theme_constant_override(&"separation", 12)
	page.add_child(rows)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override(&"separation", 34)
	rows.add_child(columns)

	var left := _column(columns)
	_worn = _section(left, "Worn", Place.WORN).get_child(1)
	var pack := _section(left, "", Place.PACK)
	_pack_heading = pack.get_child(0)
	_pack = pack.get_child(1)
	_wagon_box = _section(left, "Wagon", Place.WAGON)
	_wagon = _wagon_box.get_child(1)

	var right := _column(columns)
	var ground := _section(right, "", Place.GROUND)
	ground.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_ground_heading = ground.get_child(0)
	_ground = ground.get_child(1)
	_take_all = Button.new()
	_take_all.text = "Take all"
	_take_all.theme_type_variation = &"Tile"
	_take_all.custom_minimum_size.y = 40.0
	_take_all.pressed.connect(func() -> void:
		game.commands.submit(LootCommand.new(Match.LOCAL_PLAYER, controller.captain.unit_id)))
	right.add_child(_take_all)

	_hint = Label.new()
	_hint.theme_type_variation = &"Quiet"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_hint)


func open() -> void:
	if visible or controller.menu_open or unit() == null:
		return
	_shown = ""
	_opened_at = unit().global_position
	_opened_frame = Engine.get_process_frames()
	show()
	controller.menu_open = true
	_refresh()
	if controller.using_gamepad:
		_take_all.grab_focus()


func close() -> void:
	if not visible:
		return
	hide()
	controller.menu_open = false


## The captain who searches, or null: also while at a ship's helm, where who they lead is the boat.
func unit() -> Unit:
	if not controller.captain.led():
		return null
	var led := controller.captain.unit()
	return null if led == null or led.data.is_boat else led


func _unhandled_input(event: InputEvent) -> void:
	if not visible or Engine.get_process_frames() == _opened_frame:
		return
	if event.is_action_pressed(&"cancel") or event.is_action_pressed(&"pause") or event.is_action_pressed(&"captain_use"):
		close()
		get_viewport().set_input_as_handled()


## A click beside the page closes it.
func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		close()
		accept_event()


func _process(_delta: float) -> void:
	if not visible:
		return
	var who := unit()
	if who == null or who.health.is_dead() or SpoilsSystem._gap(who.global_position, _opened_at) > LEEWAY:
		close()
		return
	_refresh()


func _refresh() -> void:
	var who := unit()
	if who == null:
		return
	var heap := game.spoils.ground_of(who)
	var wagon := game.spoils.wagon_of(who)
	var state := "%s|%s|%s|%d|%s|%s|%s" % [str(who.relic), str(who.gear), str(who.haul), who.arrows,
			heap.describe() if heap else "", str(wagon.haul) if wagon else "-", str(who.squad.alive)]
	if state == _shown:
		return
	_shown = state
	var focused := get_viewport().gui_get_focus_owner()
	var focus_text := (focused as Button).text if focused is Button else ""

	_clear(_worn)
	var worn := game.spoils.worn_by(who)
	for slot: GearData.Slot in SLOT_NAMES:
		var item := _worn_in(worn, slot)
		if item:
			_item_row(_worn, item, Place.WORN, "%s: %s" % [SLOT_NAMES[slot], item.name])
		elif _can_have(who, slot):
			_empty_row(_worn, "%s: —" % SLOT_NAMES[slot])

	var load := SpoilsSystem.weight(who.haul)
	var most := SpoilsSystem.most(who)
	_pack_heading.text = "Pack  %d / %d" % [roundi(load), roundi(most)]
	_pack_heading.modulate = FULL if load >= most - 1.0 else Color.WHITE
	_clear(_pack)
	_haul_rows(_pack, who.haul, Place.PACK)
	if game.spoils.uses_arrows(who):
		_arrow_row(_pack, Place.PACK, "Arrows  %d / %d" % [who.arrows, game.characters.quiver(who.owner_id)], who.arrows)
	if _pack.get_child_count() == 0:
		_empty_row(_pack, "Nothing")

	_wagon_box.visible = wagon != null
	_clear(_wagon)
	if wagon:
		_haul_rows(_wagon, wagon.haul, Place.WAGON)
		if _wagon.get_child_count() == 0:
			_empty_row(_wagon, "Empty, and room for everything")

	_ground_heading.text = "On the ground" if heap else "On the ground: nothing yet"
	_clear(_ground)
	if heap:
		_haul_rows(_ground, heap.haul, Place.GROUND)
		if heap.arrows > 0:
			_arrow_row(_ground, Place.GROUND, "%d arrows" % heap.arrows, heap.arrows)
	if _ground.get_child_count() == 0:
		_empty_row(_ground, "Drag things here to leave them")
	_take_all.disabled = heap == null or not game.spoils.has_use(who, heap)

	var hints := PackedStringArray(["Drag between sides, or click to send across", "Right click: wear it"])
	if wagon:
		hints[1] += " or load the wagon"
	_hint.text = "   ·   ".join(hints)

	if focus_text:
		for button: Button in find_children("*", "Button", true, false):
			if button.text == focus_text and button.focus_mode != Control.FOCUS_NONE:
				button.grab_focus()
				break


func _worn_in(worn: Array[Dictionary], slot: GearData.Slot) -> Dictionary:
	for item in worn:
		if CargoSystem.slot_of(item) == slot:
			return item
	return {}


## Whether there is anything that would fit them there at all.
func _can_have(who: Unit, slot: GearData.Slot) -> bool:
	if slot == GearData.Slot.WEAPON:
		return who.data.can_be_led()
	return CargoSystem.GEAR.any(func(g: GearData) -> bool: return g.slot == slot and CargoSystem.fits(who, g))


func _haul_rows(list: VBoxContainer, haul: Dictionary, place: Place) -> void:
	for kind: String in SpoilsSystem.KINDS:
		var amount: float = haul.get(kind, 0.0)
		if amount >= 1.0:
			_row(list, "%d %s" % [amount, kind], {what = kind, from = place})
	var counted: Dictionary[String, int] = {}
	var items: Dictionary[String, Dictionary] = {}
	for item: Dictionary in haul.get("weapons", []):
		counted[item.name] = counted.get(item.name, 0) + 1
		items[item.name] = item
	for called in counted:
		_item_row(list, items[called], place, called if counted[called] == 1 else "%d × %s" % [counted[called], called])


func _item_row(list: VBoxContainer, item: Dictionary, place: Place, text: String) -> void:
	var row := _row(list, text, {what = item.name, from = place, item = item})
	if place != Place.WORN:
		var fits := game.digs.suits(unit(), item)
		row.self_modulate = WEARABLE if fits else Color.WHITE
		row.tooltip_text = "Right click to wear it" if fits else "Not for this squad; it can still be carried"
		if item.has("arm"):
			row.tooltip_text = "%s\n%s" % [Arms.describe_item(item), row.tooltip_text]
		if not fits:
			row.add_theme_color_override(&"font_color", NOT_FOR_THEM)


func _arrow_row(list: VBoxContainer, place: Place, text: String, count: int) -> void:
	if count > 0:
		_row(list, text, {what = SpoilsSystem.ARROWS, from = place})
	else:
		_empty_row(list, text)


func _row(list: VBoxContainer, text: String, data: Dictionary) -> Button:
	var row := Button.new()
	row.text = text
	row.alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.clip_text = true
	row.custom_minimum_size.y = ROW_HEIGHT
	row.set_drag_forwarding(func(_at: Vector2) -> Variant:
		var preview := Label.new()
		preview.text = text
		preview.theme_type_variation = &"Name"
		set_drag_preview(preview)
		return data,
		_can_drop.bind(list.get_meta(&"place")), _drop.bind(list.get_meta(&"place")))
	row.pressed.connect(func() -> void: _send(data, _across(data.from)))
	row.gui_input.connect(func(event: InputEvent) -> void:
		var mouse := event as InputEventMouseButton
		var pad := event as InputEventJoypadButton
		if (mouse and mouse.pressed and mouse.button_index == MOUSE_BUTTON_RIGHT) or (pad and pad.pressed and pad.button_index == JOY_BUTTON_X):
			_send(data, _second_choice(data))
			row.accept_event())
	list.add_child(row)
	return row


func _empty_row(list: VBoxContainer, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"Quiet"
	label.custom_minimum_size.y = ROW_HEIGHT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	list.add_child(label)


## Where a click sends something: off the ground into the pack, and back.
func _across(from: Place) -> Place:
	return Place.GROUND if from == Place.PACK else Place.PACK


## Where a right click sends something: onto them if it can be worn, else into the wagon.
func _second_choice(data: Dictionary) -> Place:
	if data.has("item") and data.from != Place.WORN:
		return Place.WORN
	if data.from != Place.WAGON and game.spoils.wagon_of(unit()):
		return Place.WAGON
	return _across(data.from)


func _can_drop(_at: Vector2, data: Variant, place: Place) -> bool:
	var what := data as Dictionary
	if what == null or not what.has("from") or what.from == place:
		return false
	if place == Place.WORN:
		return what.has("item") and game.digs.suits(unit(), what.item)
	if place == Place.WAGON:
		return what.what != SpoilsSystem.ARROWS
	return true


func _drop(_at: Vector2, data: Variant, place: Place) -> void:
	_send(data, place)


func _send(data: Dictionary, to: Place) -> void:
	if data.from == to or unit() == null:
		return
	game.commands.submit(ShiftLootCommand.new(Match.LOCAL_PLAYER, controller.captain.unit_id, data.what, data.from, to))


func _column(parent: Container) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 320.0
	column.add_theme_constant_override(&"separation", 14)
	parent.add_child(column)
	return column


## A heading and a list that things can be dropped onto, anywhere in it.
func _section(parent: Container, heading: String, place: Place) -> VBoxContainer:
	var section := VBoxContainer.new()
	section.add_theme_constant_override(&"separation", 6)
	section.mouse_filter = Control.MOUSE_FILTER_STOP
	section.set_drag_forwarding(Callable(), _can_drop.bind(place), _drop.bind(place))
	parent.add_child(section)
	var title := Label.new()
	title.text = heading
	title.theme_type_variation = &"Heading"
	title.add_theme_font_size_override(&"font_size", 20)
	title.mouse_filter = Control.MOUSE_FILTER_PASS
	section.add_child(title)
	var list := VBoxContainer.new()
	list.set_meta(&"place", place)
	list.custom_minimum_size.y = ROW_HEIGHT
	list.mouse_filter = Control.MOUSE_FILTER_PASS
	section.add_child(list)
	return section


func _clear(container: Container) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()
