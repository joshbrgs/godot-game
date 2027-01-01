class_name LootView
extends BookPage
## The inventory, and going through spoils by hand in first person, laid out as in Mount & Blade: the squad's pack (and a wagon nearby)
## on the left as a list, the captain in the middle with what they wear in slots around them, what lies on the ground on the
## right. Things are dragged between them; a double click puts on what can be worn or takes it off, a right click
## sends it across. Pointing at something sets what it does beside what is worn in its place. See
## [method SpoilsSystem.shift] and [ItemCompare]. Beside somebody who trades, what they have takes the place of what lies on the ground,
## with its price, and what is in the pack shows what they would pay; see [TradeSystem].

const Place := SpoilsSystem.Place
const FULL := Color("ff9d85")
const WEARABLE := Color("ffd97a")
const NOT_FOR_THEM := Color(0.6, 0.6, 0.62)
const BETTER := Color("8fdc7a")
const WORSE := Color("ff8a75")
const TILE := Vector2(104, 82)
const ACROSS := 3
const ROW_HEIGHT := 40.0
## What the lists can be narrowed down to.
const FILTERS: PackedStringArray = ["All", "Arms", "Armour", "Goods"]
## How much of the pack or ground shows before it scrolls.
const LIST_HEIGHT := 300.0
const FIGURE := Vector2i(400, 310)
## Closes once one is pushed or thrown this far from where one stood.
const LEEWAY := 1.5
const SLOT_NAMES: Dictionary[GearData.Slot, String] = {
	GearData.Slot.WEAPON: "Weapon", GearData.Slot.ARMOR: "Armour", GearData.Slot.SHIELD: "Shield",
}
const GOODS_ICONS: Dictionary[String, Texture2D] = {
	"gold": preload("res://art/icons/symbols/gold.svg"), "wood": preload("res://art/icons/symbols/wood.svg"),
	"ore": preload("res://art/icons/symbols/ore.svg"), "food": preload("res://art/icons/symbols/food.svg"),
	SpoilsSystem.ARROWS: preload("res://art/icons/symbols/volley.svg"),
}
const SLOT_ICONS: Dictionary[GearData.Slot, Texture2D] = {
	GearData.Slot.WEAPON: preload("res://art/icons/symbols/sword.svg"),
	GearData.Slot.ARMOR: preload("res://art/icons/symbols/armor.svg"),
	GearData.Slot.SHIELD: preload("res://art/icons/symbols/shield.svg"),
}
const KIND_ICONS: Dictionary[AttackData.Kind, Texture2D] = {
	AttackData.Kind.ARROW: preload("res://art/icons/symbols/bow.svg"),
	AttackData.Kind.MAGIC: preload("res://art/icons/symbols/fire.svg"),
	AttackData.Kind.CRUSHING: preload("res://art/icons/symbols/hammer.svg"),
}
const MUTED := "9a9a9e"

var _pack: GridContainer
var _pack_heading: Label
var _wagon_box: Control
var _wagon: GridContainer
var _ground: GridContainer
var _ground_heading: Label
var _take_all: Button
## Whom one trades with, by the id of their building, or 0.
var _seller_id := 0
var _filter := 0
var _filters: Array[Button] = []
var _hint: Label
var _who: Label
var _slots: Dictionary[GearData.Slot, Container] = {}
var _quiver: Container
var _figure := CaptainFigure.new()
var _details_title: Label
var _details: RichTextLabel
## What the pointer or focus is on, so that what it does stays shown until it moves on.
var _pointed: Dictionary = {}
## What was shown last, so that the tiles are only made again when something changed.
var _shown := ""
## Where one stood when it was opened, and in which frame: the key that opens it would close it again.
var _opened_at := Vector3.ZERO
var _opened_frame := -1


func _init() -> void:
	title = "Inventory"
	action_in_person = &"army"
	is_above = false


func setup(p_game: Match, p_controller: PlayerController) -> void:
	super(p_game, p_controller)
	controller.captain.searching.connect(open)
	controller.captain.trading.connect(func(with: Building) -> void:
		_seller_id = with.entity_id
		open())


func _ready() -> void:
	super()
	_columns.add_theme_constant_override(&"separation", 26)
	_rows.add_child(_make_filters())
	_rows.move_child(_rows.get_child(-1), _columns.get_index())
	var left := _side(_columns)
	var pack := _section(left, "", Place.PACK, LIST_HEIGHT)
	_pack_heading = pack.get_meta(&"heading")
	_pack = pack.get_meta(&"grid")
	_wagon_box = _section(left, "Wagon", Place.WAGON, 90.0)
	_wagon = _wagon_box.get_meta(&"grid")

	_columns.add_child(_make_figure())

	var right := _side(_columns)
	var ground := _section(right, "", Place.GROUND, LIST_HEIGHT + 60.0)
	_ground_heading = ground.get_meta(&"heading")
	_ground = ground.get_meta(&"grid")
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
	_rows.add_child(_hint)


## Not at a ship's helm, where one's hands are full.
func is_offered() -> bool:
	return super() and unit() != null


## Whom one trades with right now, or null.
func seller() -> Building:
	var with := game.entities.get_building(_seller_id) if _seller_id else null
	return with if with and unit() and game.trade.seller_near(unit()) == with else null


func close() -> void:
	_seller_id = 0
	super()


func open() -> void:
	if not visible and unit():
		super()


func _opened() -> void:
	_shown = ""
	_pointed = {}
	_opened_at = unit().global_position
	_opened_frame = Engine.get_process_frames()


func _grab_first() -> void:
	if not _take_all.disabled:
		_take_all.grab_focus()
	else:
		super()


## The captain who searches, or null: also while at a ship's helm, where who they lead is the boat.
func unit() -> Unit:
	if not controller.captain.led():
		return null
	var led := controller.captain.unit()
	return null if led == null or led.data.is_boat else led


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		super(event)
	elif Engine.get_process_frames() != _opened_frame: # The key that opened it would close it again.
		if event.is_action_pressed(&"captain_use"):
			close()
			get_viewport().set_input_as_handled()
		else:
			super(event)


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
	var with := seller()
	var stock := game.trade.stock_of(with) if with else {}
	var gold := floori(game.economy.account(who.owner_id).gold)
	var state := "%s|%d|%d|%s|%s|%s|%d|%s|%s|%s" % [str(stock), gold if with else 0, _filter, str(who.relic), str(who.gear), str(who.haul), who.arrows,
			heap.describe() if heap else "", str(wagon.haul) if wagon else "-", str(who.squad.alive)]
	if state == _shown:
		return
	_shown = state
	var focused := get_viewport().gui_get_focus_owner()
	var focus_text := (focused as Button).text if focused is Button else ""

	_who.text = who.data.display_name
	_figure.pose(who)
	var worn := game.spoils.worn_by(who)
	for slot: GearData.Slot in SLOT_NAMES:
		_fill_slot(slot, _worn_in(worn, slot), _can_have(who, slot))
	_quiver.visible = game.spoils.uses_arrows(who)
	_clear(_quiver)
	if _quiver.visible:
		var arrows := "%d / %d arrows" % [who.arrows, game.characters.quiver(who.owner_id)]
		if who.arrows > 0:
			_tile(_quiver, arrows, GOODS_ICONS[SpoilsSystem.ARROWS], {what = SpoilsSystem.ARROWS, from = Place.PACK})
		else:
			_empty_tile(_quiver, arrows)

	var load := SpoilsSystem.weight(who.haul)
	var most := SpoilsSystem.most(who)
	_pack_heading.text = "Pack  %d / %d" % [roundi(load), roundi(most)]
	_pack_heading.modulate = FULL if load >= most - 1.0 else Color.WHITE
	_clear(_pack)
	_haul_tiles(_pack, who.haul, Place.PACK)
	if _pack.get_child_count() == 0:
		_empty_tile(_pack, "Nothing")

	_wagon_box.visible = wagon != null
	_clear(_wagon)
	if wagon:
		_haul_tiles(_wagon, wagon.haul, Place.WAGON)
		if _wagon.get_child_count() == 0:
			_empty_tile(_wagon, "Empty")

	_take_all.visible = with == null
	if with:
		_ground_heading.text = "%s · you have %d gold" % [Tradesfolk.keeper_name(with).capitalize(), gold]
		_clear(_ground)
		_haul_tiles(_ground, stock.goods.merged({weapons = stock.items}), Place.GROUND)
		if _ground.get_child_count() == 0:
			_empty_tile(_ground, "Sold out until tomorrow")
	else:
		_show_ground(heap)
	_take_all.disabled = heap == null or not game.spoils.has_use(who, heap)

	var hints := PackedStringArray(["Drag between sides", "Double click: buy or sell" if with else "Double click: wear it or take it off", "Right click: send across"])
	if wagon:
		hints[2] += " or to the wagon"
	_hint.text = "   ·   ".join(hints)
	_show_details(_pointed)

	if focus_text:
		for button: Button in find_children("*", "Button", true, false):
			if button.text == focus_text and button.focus_mode != Control.FOCUS_NONE:
				button.grab_focus()
				break


func _show_ground(heap: Spoils) -> void:
	_ground_heading.text = (DiplomacySystem.at_start(heap.title()) if heap.is_body() else "On the ground") if heap else "On the ground: nothing yet"
	_clear(_ground)
	if heap:
		_haul_tiles(_ground, heap.haul, Place.GROUND)
		if heap.arrows > 0 and _filter in [0, 1]:
			_tile(_ground, "%d arrows" % heap.arrows, GOODS_ICONS[SpoilsSystem.ARROWS], {what = SpoilsSystem.ARROWS, from = Place.GROUND})
	if _ground.get_child_count() == 0:
		_empty_tile(_ground, "Drag here to leave it")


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


func _fill_slot(slot: GearData.Slot, item: Dictionary, can_have: bool) -> void:
	var holder := _slots[slot]
	_clear(holder)
	holder.visible = can_have or not item.is_empty()
	if item:
		_tile(holder, item.name, _icon_of(item), {what = item.name, from = Place.WORN, item = item})
	else:
		_empty_tile(holder, SLOT_NAMES[slot]).add_theme_stylebox_override(&"normal", _slot_box())


func _haul_tiles(grid: GridContainer, haul: Dictionary, place: Place) -> void:
	for kind: String in SpoilsSystem.KINDS:
		var amount: float = haul.get(kind, 0.0)
		if amount >= 1.0 and _filter in [0, 3]:
			_say(_tile(grid, "%d %s" % [amount, kind], GOODS_ICONS.get(kind), {what = kind, from = place}), _price(kind, {}, place))
	var counted: Dictionary[String, int] = {}
	var items: Dictionary[String, Dictionary] = {}
	for item: Dictionary in haul.get("weapons", []):
		var is_arm := CargoSystem.slot_of(item) == GearData.Slot.WEAPON
		if _filter == 3 or (_filter == 1 and not is_arm) or (_filter == 2 and is_arm):
			continue
		counted[item.name] = counted.get(item.name, 0) + 1
		items[item.name] = item
	for called in counted:
		var text := called if counted[called] == 1 else "%d × %s" % [counted[called], called]
		var tile := _tile(grid, text, _icon_of(items[called]), {what = called, from = place, item = items[called]})
		var fits := game.digs.suits(unit(), items[called])
		var lines := ItemCompare.lines(items[called], {})
		_say(tile, _price(called, items[called], place) if seller() else "%s %s" % [lines[0].label.to_lower(), lines[0].value] if lines else "")
		tile.self_modulate = WEARABLE if fits else Color.WHITE
		if not fits:
			tile.add_theme_color_override(&"font_color", NOT_FOR_THEM)


## What it costs, or what they would pay for it; empty if nobody trades.
func _price(what: String, item: Dictionary, place: Place) -> String:
	var with := seller()
	if with == null or place not in [Place.GROUND, Place.PACK] or not game.trade.deals_in(with, what):
		return ""
	var buying := place == Place.GROUND
	if item:
		return "%d gold" % game.trade.price(with, what, item, 1, buying)
	return "%d for %d gold" % [TradeSystem.LOT, game.trade.price(with, what, {}, TradeSystem.LOT, buying)]


func _icon_of(item: Dictionary) -> Texture2D:
	var slot := CargoSystem.slot_of(item)
	if slot != GearData.Slot.WEAPON:
		return SLOT_ICONS[slot]
	return KIND_ICONS.get(Relics.of(item).kind, SLOT_ICONS[GearData.Slot.WEAPON])


func _tile(holder: Container, text: String, icon: Texture2D, data: Dictionary) -> Button:
	var tile := _tile_look(text, icon)
	if holder is GridContainer:
		_make_row(tile)
	tile.set_drag_forwarding(func(_at: Vector2) -> Variant:
		var preview := _tile_look(text, icon)
		preview.modulate.a = 0.85
		set_drag_preview(preview)
		return data,
		_can_drop.bind(holder.get_meta(&"place")), _drop.bind(holder.get_meta(&"place")))
	# A pad or keys press it; the mouse uses double and right clicks, so that a single click can begin a drag.
	tile.pressed.connect(func() -> void: _send(data, _first_choice(data)))
	tile.gui_input.connect(func(event: InputEvent) -> void:
		var mouse := event as InputEventMouseButton
		var pad := event as InputEventJoypadButton
		if mouse and mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
			if mouse.double_click:
				_send(data, _first_choice(data))
			tile.accept_event()
		elif (mouse and mouse.pressed and mouse.button_index == MOUSE_BUTTON_RIGHT) or (pad and pad.pressed and pad.button_index == JOY_BUTTON_X):
			_send(data, _second_choice(data))
			tile.accept_event())
	tile.mouse_entered.connect(_point.bind(data))
	tile.focus_entered.connect(_point.bind(data))
	tile.mouse_exited.connect(func() -> void:
		if _pointed == data:
			_point({}))
	holder.add_child(tile)
	return tile


func _tile_look(text: String, icon: Texture2D) -> Button:
	var tile := Button.new()
	tile.text = text
	tile.icon = icon
	tile.theme_type_variation = &"Tile"
	tile.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tile.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	tile.expand_icon = true
	tile.add_theme_constant_override(&"icon_max_width", 30)
	tile.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tile.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tile.custom_minimum_size = TILE
	return tile


## In the lists: a line across with its picture in front.
func _make_row(tile: Button) -> void:
	tile.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tile.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	tile.alignment = HORIZONTAL_ALIGNMENT_LEFT
	tile.autowrap_mode = TextServer.AUTOWRAP_OFF
	tile.add_theme_constant_override(&"icon_max_width", 24)
	tile.add_theme_constant_override(&"h_separation", 10)
	tile.custom_minimum_size = Vector2(ACROSS * (TILE.x + 6) - 6, ROW_HEIGHT)


## At the end of such a line: the first thing that matters about it.
func _say(tile: Button, what: String) -> void:
	var label := Label.new()
	label.text = what
	label.add_theme_font_size_override(&"font_size", 13)
	label.modulate.a = 0.75
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	label.offset_left = -170.0
	label.offset_right = -10.0
	tile.add_child(label)


## What to show on both sides: everything, or only arms, armour or goods.
func _make_filters() -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 6)
	for i in FILTERS.size():
		var button := Button.new()
		button.text = FILTERS[i]
		button.theme_type_variation = &"Tile"
		button.custom_minimum_size = Vector2(92, 30)
		button.toggle_mode = true
		button.button_pressed = i == 0
		button.pressed.connect(func() -> void:
			_filter = i
			for other in _filters.size():
				_filters[other].set_pressed_no_signal(other == i))
		row.add_child(button)
		_filters.append(button)
	return row


func _empty_tile(holder: Container, text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"Quiet"
	label.custom_minimum_size = Vector2(ACROSS * (TILE.x + 6) - 6, ROW_HEIGHT) if holder is GridContainer else TILE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	holder.add_child(label)
	return label


## An empty slot on the figure: a dark, outlined square to drop onto.
func _slot_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0, 0, 0, 0.45)
	box.border_color = Color(0.93, 0.81, 0.53, 0.5)
	box.set_border_width_all(1)
	box.set_corner_radius_all(4)
	return box


## What a double click or a pad press does: puts on what can be worn, takes off what is worn, else sends it across.
func _first_choice(data: Dictionary) -> Place:
	if data.from == Place.WORN:
		return Place.PACK
	if data.has("item") and seller() == null and game.digs.suits(unit(), data.item):
		return Place.WORN
	return _across(data.from)


## What a right click does: into the wagon if there is one and it isn't there, else across.
func _second_choice(data: Dictionary) -> Place:
	if data.from not in [Place.WAGON, Place.WORN] and data.what != SpoilsSystem.ARROWS and seller() == null and game.spoils.wagon_of(unit()):
		return Place.WAGON
	return _across(data.from)


## Off the ground into the pack, and back.
func _across(from: Place) -> Place:
	return Place.GROUND if from == Place.PACK else Place.PACK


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
	var with := seller()
	if with and Place.GROUND in [data.from, to]:
		if data.from == Place.WORN:
			to = Place.PACK # Off first, then sold.
		else:
			game.commands.submit(TradeCommand.new(Match.LOCAL_PLAYER, controller.captain.unit_id, with.entity_id, data.what, data.from == Place.GROUND))
			return
	game.commands.submit(ShiftLootCommand.new(Match.LOCAL_PLAYER, controller.captain.unit_id, data.what, data.from, to))


func _point(data: Dictionary) -> void:
	_pointed = data
	_show_details(data)


## What the thing pointed at does, beside what is worn in its place; with nothing pointed at, what they wear.
func _show_details(data: Dictionary) -> void:
	var who := unit()
	if who == null:
		return
	_details.clear()
	if data.is_empty():
		_details_title.text = "What they wear"
		var worn := game.spoils.worn_by(who)
		if worn.is_empty():
			_details.append_text("[color=#%s]Nothing of note. Point at something to see what it does.[/color]" % MUTED)
		for item in worn:
			_details.append_text("[b]%s[/b]  %s\n" % [item.name, _summary(item)])
		return
	if not data.has("item"):
		_details_title.text = str(data.what).capitalize()
		var why := "For the quiver." if data.what == SpoilsSystem.ARROWS else "Goods, for home. They weigh on the pack."
		_details.append_text("[color=#%s]%s[/color]" % [MUTED, why])
		return
	var item: Dictionary = data.item
	_details_title.text = item.name
	var on_them := {} if data.from == Place.WORN else _worn_in(game.spoils.worn_by(who), CargoSystem.slot_of(item))
	for line in ItemCompare.lines(item, on_them):
		var change: float = line.change
		var mark := ""
		if not on_them.is_empty() and absf(change) >= 0.5:
			mark = "  [color=#%s](%+d)[/color]" % [(BETTER if change > 0.0 else WORSE).to_html(false), roundi(change)]
		_details.append_text("%s  [b]%s[/b]%s\n" % [line.label, line.value, mark])
	if not on_them.is_empty():
		_details.append_text("[color=#%s]Beside the %s they wear[/color]\n" % [MUTED, on_them.name])
	if data.from != Place.WORN and not game.digs.suits(who, item):
		_details.append_text("[color=#%s]Not for this squad; it can still be carried[/color]" % WORSE.to_html(false))


func _summary(item: Dictionary) -> String:
	var said := PackedStringArray()
	for line in ItemCompare.lines(item, {}):
		said.append("%s %s" % [line.label.to_lower(), line.value])
	return ", ".join(said)


func _make_figure() -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 8)
	_who = Label.new()
	_who.theme_type_variation = &"Heading"
	_who.add_theme_font_size_override(&"font_size", 20)
	_who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_who)

	var doll := Control.new()
	doll.custom_minimum_size = Vector2(FIGURE)
	doll.mouse_filter = Control.MOUSE_FILTER_STOP
	doll.set_drag_forwarding(Callable(), _can_drop.bind(Place.WORN), _drop.bind(Place.WORN))
	column.add_child(doll)
	_figure.set_anchors_preset(Control.PRESET_FULL_RECT)
	doll.add_child(_figure)

	for slot: GearData.Slot in SLOT_NAMES:
		_slots[slot] = _slot_holder(doll, Place.WORN)
	_quiver = _slot_holder(doll, Place.PACK)
	# Armour by the chest, the weapon by the right hand, the shield by the left, arrows by the shoulder.
	var low := 40.0 + TILE.y + 16.0
	_slots[GearData.Slot.ARMOR].position = Vector2(8, 40)
	_slots[GearData.Slot.WEAPON].position = Vector2(8, low)
	_slots[GearData.Slot.SHIELD].position = Vector2(FIGURE.x - TILE.x - 8, low)
	_quiver.position = Vector2(FIGURE.x - TILE.x - 8, 40)

	var details := PanelContainer.new()
	details.custom_minimum_size = Vector2(FIGURE.x, 136)
	column.add_child(details)
	var lines := VBoxContainer.new()
	details.add_child(lines)
	_details_title = Label.new()
	_details_title.theme_type_variation = &"Heading"
	lines.add_child(_details_title)
	_details = RichTextLabel.new()
	_details.bbcode_enabled = true
	_details.fit_content = true
	_details.scroll_active = false
	_details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_details.add_theme_font_size_override(&"normal_font_size", 14)
	_details.add_theme_font_size_override(&"bold_font_size", 14)
	lines.add_child(_details)
	return column


func _slot_holder(doll: Control, place: Place) -> Container:
	var holder := MarginContainer.new()
	holder.size = TILE
	holder.set_meta(&"place", place)
	holder.mouse_filter = Control.MOUSE_FILTER_PASS
	holder.set_drag_forwarding(Callable(), _can_drop.bind(place), _drop.bind(place))
	doll.add_child(holder)
	return holder


func _side(parent: Container) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = ACROSS * (TILE.x + 6) + 14
	column.add_theme_constant_override(&"separation", 14)
	parent.add_child(column)
	return column


## A heading and a grid of tiles that things can be dropped onto, anywhere in it.
func _section(parent: Container, heading: String, place: Place, height: float) -> VBoxContainer:
	var section := VBoxContainer.new()
	section.add_theme_constant_override(&"separation", 6)
	section.mouse_filter = Control.MOUSE_FILTER_STOP
	section.set_drag_forwarding(Callable(), _can_drop.bind(place), _drop.bind(place))
	parent.add_child(section)
	var above := Label.new()
	above.text = heading
	above.theme_type_variation = &"Heading"
	above.add_theme_font_size_override(&"font_size", 20)
	above.mouse_filter = Control.MOUSE_FILTER_PASS
	section.add_child(above)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = height
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	section.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 1
	grid.set_meta(&"place", place)
	grid.add_theme_constant_override(&"h_separation", 6)
	grid.add_theme_constant_override(&"v_separation", 3)
	grid.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.add_child(grid)
	section.set_meta(&"heading", above)
	section.set_meta(&"grid", grid)
	return section
