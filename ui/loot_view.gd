class_name LootView
extends Control
## Going through spoils by hand in first person, laid out as in Mount & Blade: the squad's pack (and a wagon nearby)
## on the left, the captain in the middle with what they wear in slots around them, what lies on the ground on the
## right. Things are dragged between them; a double click puts on what can be worn or takes it off, a right click
## sends it across. Pointing at something sets what it does beside what is worn in its place. See
## [method SpoilsSystem.shift] and [ItemCompare].

const Place := SpoilsSystem.Place
const FULL := Color("ff9d85")
const WEARABLE := Color("ffd97a")
const NOT_FOR_THEM := Color(0.6, 0.6, 0.62)
const BETTER := Color("8fdc7a")
const WORSE := Color("ff8a75")
const TILE := Vector2(104, 82)
const ACROSS := 3
## How much of the pack or ground shows before it scrolls.
const LIST_HEIGHT := 360.0
const FIGURE := Vector2i(400, 440)
## Where the camera that shows the captain stands, from their feet, facing them; see [method RiggedSquad.portrait].
const FIGURE_EYE := Vector3(0.0, 1.05, 4.2)
const FIGURE_LOOK := Vector3(0.0, 0.9, 0.0)
## Dressing them again takes the body a moment after something is put on, so the figure is copied again after this.
const REDRESS := 0.35
const STAGE := Color("101317")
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

var game: Match
var controller: PlayerController

var _pack: GridContainer
var _pack_heading: Label
var _wagon_box: Control
var _wagon: GridContainer
var _ground: GridContainer
var _ground_heading: Label
var _take_all: Button
var _hint: Label
var _who: Label
var _slots: Dictionary[GearData.Slot, Container] = {}
var _quiver: Container
## Holds the stage, its camera and its lights; stands where the captain stands, so that the shaders that darken
## what lies in the fog of war or the night see them as in sight.
var _set: Node3D
var _stage: Node3D
var _model: Node3D
var _redress_in := 0.0
var _details_title: Label
var _details: RichTextLabel
## What the pointer or focus is on, so that what it does stays shown until it moves on.
var _pointed: Dictionary = {}
## What was shown last, so that the tiles are only made again when something changed.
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
	columns.add_theme_constant_override(&"separation", 26)
	rows.add_child(columns)

	var left := _column(columns)
	var pack := _section(left, "", Place.PACK, LIST_HEIGHT)
	_pack_heading = pack.get_meta(&"heading")
	_pack = pack.get_meta(&"grid")
	_wagon_box = _section(left, "Wagon", Place.WAGON, 180.0)
	_wagon = _wagon_box.get_meta(&"grid")

	columns.add_child(_make_figure())

	var right := _column(columns)
	var ground := _section(right, "", Place.GROUND, LIST_HEIGHT + 140.0)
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
	rows.add_child(_hint)


func open() -> void:
	if visible or controller.menu_open or unit() == null:
		return
	_shown = ""
	_pointed = {}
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


func _process(delta: float) -> void:
	if not visible:
		return
	var who := unit()
	if who == null or who.health.is_dead() or SpoilsSystem._gap(who.global_position, _opened_at) > LEEWAY:
		close()
		return
	_refresh()
	if _redress_in > 0.0:
		_redress_in -= delta
		if _redress_in <= 0.0:
			_pose()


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

	_who.text = who.data.display_name
	_pose()
	_redress_in = REDRESS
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

	_ground_heading.text = "On the ground" if heap else "On the ground: nothing yet"
	_clear(_ground)
	if heap:
		_haul_tiles(_ground, heap.haul, Place.GROUND)
		if heap.arrows > 0:
			_tile(_ground, "%d arrows" % heap.arrows, GOODS_ICONS[SpoilsSystem.ARROWS], {what = SpoilsSystem.ARROWS, from = Place.GROUND})
	if _ground.get_child_count() == 0:
		_empty_tile(_ground, "Drag here to leave it")
	_take_all.disabled = heap == null or not game.spoils.has_use(who, heap)

	var hints := PackedStringArray(["Drag between sides", "Double click: wear it or take it off", "Right click: send across"])
	if wagon:
		hints[2] += " or to the wagon"
	_hint.text = "   ·   ".join(hints)
	_show_details(_pointed)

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
		if amount >= 1.0:
			_tile(grid, "%d %s" % [amount, kind], GOODS_ICONS.get(kind), {what = kind, from = place})
	var counted: Dictionary[String, int] = {}
	var items: Dictionary[String, Dictionary] = {}
	for item: Dictionary in haul.get("weapons", []):
		counted[item.name] = counted.get(item.name, 0) + 1
		items[item.name] = item
	for called in counted:
		var text := called if counted[called] == 1 else "%d × %s" % [counted[called], called]
		var tile := _tile(grid, text, _icon_of(items[called]), {what = called, from = place, item = items[called]})
		var fits := game.digs.suits(unit(), items[called])
		tile.self_modulate = WEARABLE if fits else Color.WHITE
		if not fits:
			tile.add_theme_color_override(&"font_color", NOT_FOR_THEM)


func _icon_of(item: Dictionary) -> Texture2D:
	var slot := CargoSystem.slot_of(item)
	if slot != GearData.Slot.WEAPON:
		return SLOT_ICONS[slot]
	return KIND_ICONS.get(Relics.of(item).kind, SLOT_ICONS[GearData.Slot.WEAPON])


func _tile(holder: Container, text: String, icon: Texture2D, data: Dictionary) -> Button:
	var tile := _tile_look(text, icon)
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


func _empty_tile(holder: Container, text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"Quiet"
	label.custom_minimum_size = TILE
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
	if data.has("item") and game.digs.suits(unit(), data.item):
		return Place.WORN
	return _across(data.from)


## What a right click does: into the wagon if there is one and it isn't there, else across.
func _second_choice(data: Dictionary) -> Place:
	if data.from not in [Place.WAGON, Place.WORN] and data.what != SpoilsSystem.ARROWS and game.spoils.wagon_of(unit()):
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


## The captain on the stage in the middle, as they are dressed now, turned a little towards the light.
func _pose() -> void:
	var who := unit()
	if who == null:
		return
	if _model:
		_model.queue_free()
		_model = null
	var rigs := who.find_children("*", "RiggedSquad", true, false)
	if rigs.is_empty():
		return
	_set.position = who.global_position
	_model = (rigs[0] as RiggedSquad).portrait()
	_model.rotation.y = 0.35
	_stage.add_child(_model)
	var players := _model.find_children("*", "AnimationPlayer", true, false)
	if players:
		var player := players[0] as AnimationPlayer
		player.play(&"Sword_Idle" if player.has_animation(&"Sword_Idle") else &"Idle")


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
	var frame := SubViewportContainer.new()
	frame.stretch = true
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	doll.add_child(frame)
	var figure := SubViewport.new()
	figure.size = FIGURE
	figure.msaa_3d = Viewport.MSAA_4X
	figure.own_world_3d = true
	figure.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	frame.add_child(figure)
	_set = Node3D.new()
	figure.add_child(_set)
	_stage = Node3D.new()
	_set.add_child(_stage)
	var eye := Camera3D.new()
	eye.fov = 27.0
	eye.current = true
	eye.environment = Environment.new()
	eye.environment.background_mode = Environment.BG_COLOR
	eye.environment.background_color = STAGE
	eye.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	eye.environment.ambient_light_color = Color("b8c0cc")
	eye.environment.ambient_light_energy = 0.35
	Settings.dress(eye.environment, true)
	eye.environment.fog_enabled = false
	eye.environment.volumetric_fog_enabled = false
	_set.add_child(eye)
	eye.transform = Transform3D(Basis.looking_at(FIGURE_LOOK - FIGURE_EYE), FIGURE_EYE)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35, 30, 0)
	key.light_energy = 1.3
	key.shadow_enabled = true
	_set.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 200, 0)
	rim.light_energy = 0.6
	rim.light_color = Color("ffd9a8")
	_set.add_child(rim)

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
	details.custom_minimum_size = Vector2(FIGURE.x, 150)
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


func _column(parent: Container) -> VBoxContainer:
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
	var title := Label.new()
	title.text = heading
	title.theme_type_variation = &"Heading"
	title.add_theme_font_size_override(&"font_size", 20)
	title.mouse_filter = Control.MOUSE_FILTER_PASS
	section.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = height
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	section.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = ACROSS
	grid.set_meta(&"place", place)
	grid.add_theme_constant_override(&"h_separation", 6)
	grid.add_theme_constant_override(&"v_separation", 6)
	grid.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.add_child(grid)
	section.set_meta(&"heading", title)
	section.set_meta(&"grid", grid)
	return section


func _clear(container: Container) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()
