class_name ArmyPanel
extends Control
## Everyone who fights for the player and what they carry, the armoury, the loaded wagons on the road, and the dead that
## wait for one.
## Pick a squad on the left, then something on the right to hand it over, or to have it made.

const TILE := 62.0
const ACROSS := 5
const ICONS: Dictionary[AttackData.Kind, Texture2D] = {
	AttackData.Kind.BLADE: preload("res://art/icons/symbols/sword.svg"), AttackData.Kind.ARROW: preload("res://art/icons/symbols/bow.svg"),
}
const SLOT_ICONS: Dictionary[GearData.Slot, Texture2D] = {
	GearData.Slot.ARMOR: preload("res://art/icons/symbols/armor.svg"), GearData.Slot.SHIELD: preload("res://art/icons/symbols/shield.svg"),
}
const CREST := preload("res://art/icons/symbols/captain.svg")
const FALLEN := preload("res://art/icons/symbols/fallen.svg")
const CARAVAN := preload("res://art/icons/units/caravan.png")
const CHOSEN := Color("ffd97a")

var game: Match
var controller: PlayerController

var _chosen_id := 0
var _tiles: Dictionary[int, PictureTile] = {}
## What the lists were made for, so that they are only made again when something changes.
var _made_for := []
var _squads: GridContainer
var _empty: Label
var _portrait: TextureRect
var _name: Label
var _facts: Label
var _slots: Dictionary[GearData.Slot, Button] = {}
var _go: Button
var _armoury: VBoxContainer
var _smithy: VBoxContainer
var _wagons: VBoxContainer
var _hint: Label


func setup(p_game: Match, p_controller: PlayerController) -> void:
	game = p_game
	controller = p_controller
	controller.army_requested.connect(toggle)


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
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override(&"separation", 34)
	page.add_child(columns)

	var left := _column(columns, "Army", ACROSS * (TILE + 8.0) + 14.0)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.custom_minimum_size.y = 390.0
	left.add_child(scroll)
	_squads = GridContainer.new()
	_squads.columns = ACROSS
	_squads.add_theme_constant_override(&"h_separation", 8)
	_squads.add_theme_constant_override(&"v_separation", 8)
	scroll.add_child(_squads)
	_empty = _label(left, "Nobody yet", &"Quiet")

	var middle := _column(columns, "Equipped", 250.0)
	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(150, 150)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	middle.add_child(_portrait)
	_name = _label(middle, "", &"Name")
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_facts = _label(middle, "", &"Quiet")
	_facts.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for slot: GearData.Slot in [GearData.Slot.WEAPON, GearData.Slot.ARMOR, GearData.Slot.SHIELD]:
		_slots[slot] = _row(middle, SLOT_ICONS.get(slot), "")
		_slots[slot].pressed.connect(func() -> void:
			game.commands.submit(EquipCommand.new(Match.LOCAL_PLAYER, _chosen_id, "", slot)))
	_go = _row(middle, null, "Go there")
	_go.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_go.pressed.connect(func() -> void: _look_at(game.entities.get_unit(_chosen_id)))

	var right := _column(columns, "Armoury", 330.0)
	var shelves := ScrollContainer.new()
	shelves.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	shelves.follow_focus = true
	shelves.custom_minimum_size.y = 350.0
	right.add_child(shelves)
	var lists := VBoxContainer.new()
	lists.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shelves.add_child(lists)
	_armoury = VBoxContainer.new()
	lists.add_child(_armoury)
	_label(lists, "Smithy", &"Heading").add_theme_font_size_override(&"font_size", 20)
	_smithy = VBoxContainer.new()
	lists.add_child(_smithy)
	_label(right, "On the road", &"Heading").add_theme_font_size_override(&"font_size", 20)
	_wagons = VBoxContainer.new()
	right.add_child(_wagons)
	_hint = _label(right, "", &"Quiet")


func toggle() -> void:
	if visible:
		hide()
		controller.menu_open = false
	elif not controller.menu_open:
		show()
		controller.menu_open = true
		_made_for = []
		var selected := controller.selection.unit_ids()
		_chosen_id = controller.captain.unit_id if controller.captain.unit() else selected[0] if selected.size() == 1 else _chosen_id
		_refresh()
		if controller.using_gamepad and _tiles.has(_chosen_id):
			_tiles[_chosen_id].grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	var with_trigger := event is InputEventJoypadButton and Input.is_action_pressed(&"queue") and event.is_action_pressed(&"skills")
	if (event.is_action_pressed(&"army") or with_trigger or (visible and (event.is_action_pressed(&"cancel")
			or event.is_action_pressed(&"skills") or event.is_action_pressed(&"pause")))):
		toggle()
		get_viewport().set_input_as_handled()


## A click beside the page closes it.
func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button and button.pressed:
		toggle()
		accept_event()


func _process(_delta: float) -> void:
	if visible:
		_refresh()


## Those who can be handed something, one's own squad first, then the most seasoned.
func squads() -> Array[Unit]:
	var found := game.entities.units_of(Match.LOCAL_PLAYER).filter(func(u: Unit) -> bool:
		return u.data.attack != null and u.data.lifetime <= 0.0)
	found.sort_custom(func(a: Unit, b: Unit) -> bool:
		if (a == controller.captain.own()) != (b == controller.captain.own()):
			return a == controller.captain.own()
		if a.squad.rank != b.squad.rank:
			return a.squad.rank > b.squad.rank
		return a.entity_id < b.entity_id)
	return found


func _refresh() -> void:
	var army := squads()
	var store := game.cargo.armoury(Match.LOCAL_PLAYER)
	var wagons := game.cargo.laden(Match.LOCAL_PLAYER)
	if not army.any(func(u: Unit) -> bool: return u.entity_id == _chosen_id):
		_chosen_id = army[0].entity_id if army else 0
	var chosen := game.entities.get_unit(_chosen_id)
	var wares := game.cargo.wares(Match.LOCAL_PLAYER)
	var dead := game.burials.lying.filter(func(f: Fallen) -> bool: return f.owner_id == Match.LOCAL_PLAYER)
	var now := [army.map(func(u: Unit) -> int: return u.entity_id), store.map(func(w: Dictionary) -> String: return w.name),
			wagons.map(func(u: Unit) -> int: return u.entity_id), wares, dead]
	if now != _made_for:
		if _made_for.is_empty() or now[0] != _made_for[0]:
			_list_squads(army)
		if _made_for.is_empty() or wares != _made_for[3]:
			_list_wares(wares)
		_made_for = now
		_list_armoury(store)
		_list_wagons(wagons, dead)
	for unit in army:
		var tile := _tiles[unit.entity_id]
		tile.update(unit.squad.alive, unit.health.fraction())
		tile.mark(CREST if unit == controller.captain.own() else ICONS.get(unit.relic.kind) if unit.relic else null)
		tile.self_modulate = CHOSEN if unit.entity_id == _chosen_id else Color.WHITE
	_empty.visible = army.is_empty()
	_show_chosen(chosen)


func _show_chosen(unit: Unit) -> void:
	for part: Control in [_portrait, _name, _facts, _go] + _slots.values():
		part.visible = unit != null
	if unit == null:
		_hint.text = ""
		return
	_portrait.texture = unit.data.icon
	_name.text = unit.data.display_name
	var facts := PackedStringArray([unit.squad.rank_name()])
	if unit.squad.size > 1:
		facts.append("%d of %d" % [unit.squad.alive, unit.squad.size])
	facts.append("%d damage" % roundi(unit.data.attack.damage * unit.attacker.damage_multiplier))
	if unit.squad.skill(unit.data.attack.kind) > 0:
		facts.append("%s %d" % [Squad.CRAFTS[unit.data.attack.kind], unit.squad.skill(unit.data.attack.kind)])
	if unit.horses != Unit.Horses.NONE:
		facts.append("horses")
	_facts.text = "  ·  ".join(facts)
	var home := game.cargo.is_at_armoury(unit)
	_slots[GearData.Slot.WEAPON].icon = ICONS.get(unit.data.attack.kind)
	for slot in _slots:
		var piece := unit.worn(slot)
		var is_filled := piece != null or (slot == GearData.Slot.WEAPON and not unit.relic.is_empty())
		_slots[slot].disabled = not (is_filled and home)
		_slots[slot].tooltip_text = "Put it back into the armoury" if is_filled else ""
		if piece:
			_slots[slot].text = piece.display_name
			_slots[slot].tooltip_text = "%s\n%s" % [piece.describe(), _slots[slot].tooltip_text]
	if unit.worn(GearData.Slot.ARMOR) == null:
		_slots[GearData.Slot.ARMOR].text = "Their own armour" if unit.data.averts else "No armour"
	if unit.worn(GearData.Slot.SHIELD) == null:
		_slots[GearData.Slot.SHIELD].text = "Their own shields" if unit.data.has_shield else "No shields"
	_slots[GearData.Slot.WEAPON].text = unit.relic.name if unit.relic else String(unit.data.weapon).capitalize()
	var can_use := false
	for row: Button in (_armoury.get_children() + _smithy.get_children()).filter(func(c: Node) -> bool: return c is Button):
		var item: Dictionary = row.get_meta(&"item")
		var fits := game.digs.suits(unit, item)
		row.disabled = not (fits and home)
		if row.has_meta(&"cost"):
			var is_worn: bool = unit.gear.get(CargoSystem.slot_of(item), &"") == item.gear
			row.disabled = row.disabled or is_worn or not game.economy.account(Match.LOCAL_PLAYER).can_afford(row.get_meta(&"cost"))
		can_use = can_use or fits
	_hint.text = "" if home or not can_use else "They have to be near a keep to change what they carry"


func _list_squads(army: Array[Unit]) -> void:
	var had_focus := _tiles.values().any(func(t: PictureTile) -> bool: return t.has_focus())
	_clear(_squads)
	_tiles.clear()
	for unit in army:
		var tile := PictureTile.create(unit.data.icon, TILE)
		tile.focus_mode = Control.FOCUS_ALL
		tile.tooltip_text = unit.data.display_name
		tile.pressed.connect(_choose.bind(unit.entity_id))
		tile.focus_entered.connect(_choose.bind(unit.entity_id))
		_squads.add_child(tile)
		_tiles[unit.entity_id] = tile
	if had_focus and _tiles.has(_chosen_id):
		_tiles[_chosen_id].grab_focus()


func _choose(id: int) -> void:
	_chosen_id = id


func _list_armoury(store: Array) -> void:
	_clear(_armoury)
	var counts: Dictionary[String, int] = {}
	for item: Dictionary in store:
		counts[item.name] = counts.get(item.name, 0) + 1
	for item: Dictionary in store:
		if not counts.has(item.name):
			continue # Listed with the others of its kind.
		var gear := CargoSystem.get_gear(item.gear) if item.has("gear") else null
		var row := _row(_armoury, SLOT_ICONS[gear.slot] if gear else ICONS.get(item.kind),
				"%d × %s" % [counts[item.name], item.name] if counts[item.name] > 1 else item.name)
		counts.erase(item.name)
		row.set_meta(&"item", item)
		row.tooltip_text = ("%s\n%s" % [gear.description, gear.describe()] if gear
				else "+%d%% damage, and half as much again against whatever the sun burns" % roundi(DigSystem.WEAPON_BONUS * 100))
		row.pressed.connect(func() -> void:
			game.commands.submit(EquipCommand.new(Match.LOCAL_PLAYER, _chosen_id, item.name)))
	if store.is_empty():
		_label(_armoury, "Empty", &"Quiet")


func _list_wares(wares: Array[GearData]) -> void:
	_clear(_smithy)
	for gear in wares:
		var row := _row(_smithy, SLOT_ICONS[gear.slot], "%s   %s" % [gear.display_name, gear.cost.describe()])
		row.add_theme_font_size_override(&"font_size", 14)
		row.set_meta(&"item", gear.item())
		row.set_meta(&"cost", gear.cost)
		row.tooltip_text = "%s\n%s\n%s" % [gear.description, gear.describe(), "For the whole squad"]
		row.pressed.connect(func() -> void:
			game.commands.submit(BuyGearCommand.new(Match.LOCAL_PLAYER, gear.id, _chosen_id)))
	if wares.is_empty():
		_label(_smithy, "Only in a keep", &"Quiet")


func _list_wagons(wagons: Array[Unit], dead: Array[Fallen]) -> void:
	_clear(_wagons)
	for wagon in wagons:
		var row := _row(_wagons, CARAVAN, CargoSystem.describe(wagon.haul))
		row.tooltip_text = "Go there"
		row.pressed.connect(func() -> void:
			if is_instance_valid(wagon):
				_look_at(wagon))
	for fallen: Fallen in dead.slice(0, 2):
		var row := _row(_wagons, FALLEN, fallen.title())
		row.tooltip_text = "Still lies where they fell. Send a wagon there"
		row.pressed.connect(func() -> void:
			toggle()
			controller.rig.look_at_point(fallen.position))
	if wagons.is_empty() and dead.is_empty():
		_label(_wagons, "No loaded wagons", &"Quiet")


func _look_at(unit: Unit) -> void:
	if unit == null:
		return
	toggle()
	if not controller.captain.is_active():
		controller.rig.look_at_point(unit.global_position)
		controller.selection.replace([unit.selectable])


func _column(parent: Container, title: String, width: float) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = width
	column.add_theme_constant_override(&"separation", 10)
	parent.add_child(column)
	_label(column, title, &"Heading").add_theme_font_size_override(&"font_size", 20)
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
