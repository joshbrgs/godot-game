class_name ArmyPanel
extends BookPage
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
const CURSE := preload("res://art/icons/symbols/curse.svg")
const HEAL := preload("res://art/icons/symbols/heal.svg")
const SPOILS := preload("res://art/icons/symbols/spoils.svg")
const CREST := preload("res://art/icons/symbols/captain.svg")
const FALLEN := preload("res://art/icons/symbols/fallen.svg")
const CARAVAN := preload("res://art/icons/units/ox_wagon.png")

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
## What to do about a curse.
var _curse: Label
var _embrace: Button
var _cure: Button
var _armoury: VBoxContainer
var _smithy: VBoxContainer
var _at_counter_before := true
var _wagons: VBoxContainer
var _hint: Label


func _init() -> void:
	title = "Army"
	action = &"army"


func setup(p_game: Match, p_controller: PlayerController) -> void:
	super(p_game, p_controller)
	controller.army_requested.connect(toggle)


func _ready() -> void:
	super()
	var left := _column(_columns, "Army", ACROSS * (TILE + 8.0) + 14.0)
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

	var middle := _column(_columns, "Equipped", 250.0)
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
	_curse = _label(middle, "", &"Quiet")
	_curse.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_curse.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_curse.custom_minimum_size.x = 250.0
	_embrace = _row(middle, CURSE, "Embrace the curse")
	_embrace.pressed.connect(_decide.bind(Curse.Choice.EMBRACE))
	_cure = _row(middle, HEAL, "Seek a cure")
	_cure.pressed.connect(_decide.bind(Curse.Choice.CURE))
	_go = _row(middle, null, "Go there")
	_go.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_go.pressed.connect(func() -> void: _look_at(game.entities.get_unit(_chosen_id)))

	var right := _column(_columns, "Armoury", 330.0)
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


func _opened() -> void:
	_made_for = []
	var selected := controller.selection.unit_ids()
	_chosen_id = controller.captain.unit_id if controller.captain.unit() else selected[0] if selected.size() == 1 else _chosen_id


func _grab_first() -> void:
	if _tiles.has(_chosen_id):
		_tiles[_chosen_id].grab_focus()
	else:
		super()


## With the trigger, the button that opens the upgrades opens this.
func _unhandled_input(event: InputEvent) -> void:
	if not visible and event is InputEventJoypadButton and Input.is_action_pressed(&"queue") and event.is_action_pressed(&"skills"):
		toggle()
		get_viewport().set_input_as_handled()
	else:
		super(event)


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
	var pack := game.characters.of(Match.LOCAL_PLAYER).pack.size()
	if not army.any(func(u: Unit) -> bool: return u.entity_id == _chosen_id):
		_chosen_id = army[0].entity_id if army else 0
	var chosen := game.entities.get_unit(_chosen_id)
	var at_counter := _at_counter()
	var wares := game.cargo.wares(Match.LOCAL_PLAYER) if at_counter else [] as Array[GearData]
	var dead := game.burials.lying.filter(func(f: Fallen) -> bool: return f.owner_id == Match.LOCAL_PLAYER)
	var now := [army.map(func(u: Unit) -> int: return u.entity_id), store.map(func(w: Dictionary) -> String: return w.name),
			wagons.map(func(u: Unit) -> int: return u.entity_id), wares, dead,
			game.spoils.known_to(Match.LOCAL_PLAYER).map(func(h: Spoils) -> String: return h.describe()), pack, game.cargo.smithing(Match.LOCAL_PLAYER)]
	if now != _made_for:
		if _made_for.is_empty() or now[0] != _made_for[0]:
			_list_squads(army)
		if _made_for.is_empty() or wares != _made_for[3] or pack != _made_for[6] or now[7] != _made_for[7] or at_counter != _at_counter_before:
			_at_counter_before = at_counter
			_list_wares(wares)
		_made_for = now
		_list_armoury(store)
		_list_wagons(wagons, dead)
	for unit in army:
		var tile := _tiles[unit.entity_id]
		tile.update(unit.squad.alive, unit.health.fraction())
		tile.mark(CREST if unit == controller.captain.own() else CURSE if unit.curse else ICONS.get(unit.relic.kind) if unit.relic else null)
		tile.self_modulate = CHOSEN if unit.entity_id == _chosen_id else Color.WHITE
	_empty.visible = army.is_empty()
	_show_chosen(chosen)


func _show_chosen(unit: Unit) -> void:
	for part: Control in [_curse, _embrace, _cure]:
		part.visible = unit != null and unit.curse != null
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
	if unit.mounts > 0 or unit.data.is_cavalry():
		facts.append("%d mounts" % unit.mounts if unit.mounts != 1 else "1 mount")
	_facts.text = "  ·  ".join(facts)
	if unit.curse:
		_curse.text = unit.curse.describe() + (". " + unit.complaint() if unit.complaint() else "")
		_embrace.disabled = unit.curse.is_embraced()
		_embrace.text = "Embraced" if _embrace.disabled else "Embrace the curse"
		_cure.disabled = unit.curse.choice == Curse.Choice.CURE
		_cure.text = "Free, near a mender or shrine" if not unit.curse.is_turned() else "At a shrine: %d gold" % game.curses.price(unit)
	var home := game.cargo.is_at_armoury(unit)
	_slots[GearData.Slot.WEAPON].icon = ICONS.get(unit.data.attack.kind)
	for slot in _slots:
		var piece := unit.worn(slot)
		var is_filled := piece != null or (slot == GearData.Slot.WEAPON and not unit.relic.is_empty())
		_slots[slot].disabled = not (is_filled and home)
		_slots[slot].tooltip_text = "Put it back into the armoury" if is_filled else ""
		if slot == GearData.Slot.WEAPON and unit.relic.has("arm"):
			_slots[slot].tooltip_text = "%s\n%s" % [Arms.describe_item(unit.relic), _slots[slot].tooltip_text]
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
		if row.has_meta(&"price"):
			row.disabled = not game.economy.account(Match.LOCAL_PLAYER).can_afford(row.get_meta(&"price"))
			continue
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


func _decide(choice: Curse.Choice) -> void:
	game.commands.submit(CurseCommand.new(Match.LOCAL_PLAYER, PackedInt32Array([_chosen_id]), choice))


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
		if item.has("arm"):
			row.tooltip_text = "%s\n%s. A captain holds it in both hands" % [Arms.describe_item(item), row.tooltip_text]
		row.pressed.connect(func() -> void:
			game.commands.submit(EquipCommand.new(Match.LOCAL_PLAYER, _chosen_id, item.name)))
	if store.is_empty():
		_label(_armoury, "Empty", &"Quiet")


func _list_wares(wares: Array[GearData]) -> void:
	_clear(_smithy)
	for gear in wares:
		var row := _row(_smithy, SLOT_ICONS[gear.slot], "%s   %s" % [gear.display_name, game.cargo.price(Match.LOCAL_PLAYER, gear).describe()])
		row.add_theme_font_size_override(&"font_size", 14)
		row.set_meta(&"item", gear.item())
		row.set_meta(&"cost", game.cargo.price(Match.LOCAL_PLAYER, gear))
		row.tooltip_text = "%s\n%s\n%s" % [gear.description, gear.describe(), "For the whole squad"]
		row.pressed.connect(func() -> void:
			game.commands.submit(BuyGearCommand.new(Match.LOCAL_PLAYER, gear.id, _chosen_id)))
	var arms := Arms.for_sale().filter(func(a: ArmData) -> bool:
		return a.tier <= game.cargo.smithing(Match.LOCAL_PLAYER) and a.id not in game.characters.of(Match.LOCAL_PLAYER).pack) if _at_counter() else []
	if arms:
		_label(_smithy, "For your own hands", &"Quiet")
	for arm: ArmData in arms:
		var price := game.cargo.price_of(Match.LOCAL_PLAYER, arm.cost)
		var row := _row(_smithy, ICONS[AttackData.Kind.BLADE], "%s   %s" % [arm.display_name, price.describe()])
		row.add_theme_font_size_override(&"font_size", 14)
		row.set_meta(&"price", price)
		row.tooltip_text = "%s\n%s\nOnly for you. Take it in hand on the captain's page" % [arm.description, arm.describe()]
		row.pressed.connect(func() -> void: game.commands.submit(BuyArmCommand.new(Match.LOCAL_PLAYER, arm.id)))
	if wares.is_empty() and arms.is_empty():
		_label(_smithy, "Build a smithy" if _at_counter() else "Talk to the smith at one of your smithies", &"Quiet")


## Whether gear can be ordered from here: from above the map anywhere, but led in person only from the smith.
func _at_counter() -> bool:
	var captain := controller.captain
	if captain.led() == null or captain.unit() == null:
		return true
	return game.tradesfolk.keeper_near(Match.LOCAL_PLAYER, captain.unit().global_position, &"smithy") != null


func _list_wagons(wagons: Array[Unit], dead: Array[Fallen]) -> void:
	_clear(_wagons)
	for wagon in wagons:
		var row := _row(_wagons, CARAVAN if wagon.data.is_caravan else wagon.data.icon, CargoSystem.describe(wagon.haul))
		row.tooltip_text = "Go there"
		row.pressed.connect(func() -> void:
			if is_instance_valid(wagon):
				_look_at(wagon))
	var heaps := game.spoils.known_to(Match.LOCAL_PLAYER).filter(func(h: Spoils) -> bool: return not CargoSystem.describe(h.haul).is_empty())
	heaps.sort_custom(func(a: Spoils, b: Spoils) -> bool: return SpoilsSystem.weight(a.haul) > SpoilsSystem.weight(b.haul))
	for heap: Spoils in heaps.slice(0, 2):
		var row := _row(_wagons, SPOILS, heap.describe())
		row.tooltip_text = "Lies on the ground. Send a squad or a wagon there"
		row.pressed.connect(func() -> void:
			toggle()
			controller.rig.look_at_point(heap.position))
	for fallen: Fallen in dead.slice(0, 2):
		var row := _row(_wagons, FALLEN, fallen.title())
		row.tooltip_text = "Still lies where they fell. Send a wagon there"
		row.pressed.connect(func() -> void:
			toggle()
			controller.rig.look_at_point(fallen.position))
	if wagons.is_empty() and dead.is_empty() and heaps.is_empty():
		_label(_wagons, "No loaded wagons", &"Quiet")


func _look_at(unit: Unit) -> void:
	if unit == null:
		return
	toggle()
	if not controller.captain.is_active():
		controller.rig.look_at_point(unit.global_position)
		controller.selection.replace([unit.selectable])
