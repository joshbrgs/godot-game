class_name EquipmentPanel
extends BookPage
## What one holds and wears in person. Pick a hand on the left, then what goes there on the right.

const SET_NAMES: PackedStringArray = ["First set", "Second set"]
const LIST_HEIGHT := 400.0

## Which set and hand is being filled.
var _which := 0
var _left := false
var _hands: Array[Button] = []
var _worn: Dictionary[GearData.Slot, Button] = {}
var _heading: Label
var _choices: VBoxContainer
var _text: Label
var _figure := CaptainFigure.new()
## How they were dressed when it was last posed.
var _dressed := ""
var _name: Label
## What the list was made for, so that it is only made again when something changes.
var _made_for := []


func _init() -> void:
	title = "Equipment"
	action_in_person = &"skills"
	is_above = false


func _ready() -> void:
	super()
	var you := _column(_columns, "You", 230.0)
	_figure.custom_minimum_size = Vector2(230, 270)
	you.add_child(_figure)
	_name = _label(you, "", &"Name")
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for slot: GearData.Slot in [GearData.Slot.WEAPON, GearData.Slot.ARMOR, GearData.Slot.SHIELD]:
		var row := _row(you, ArmyPanel.SLOT_ICONS.get(slot, ArmyPanel.ICONS[AttackData.Kind.BLADE]), "")
		row.pressed.connect(func() -> void: # Where it can be taken off, or something else put on.
			for page in _turns:
				if page is LootView:
					_turn_to(page))
		_worn[slot] = row

	var middle := _column(_columns, "Hands", 330.0)
	for which in 2:
		_label(middle, SET_NAMES[which], &"Quiet")
		var pair := HBoxContainer.new()
		middle.add_child(pair)
		for is_left: bool in [true, false]: # As one sees them.
			var hand := Button.new()
			hand.custom_minimum_size = Vector2(160, 62)
			hand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hand.toggle_mode = true
			hand.clip_text = true
			hand.pressed.connect(_pick.bind(which, is_left))
			pair.add_child(hand)
			_hands.append(hand)
	_label(middle, "Q or D-pad right changes sets", &"Quiet")
	_text = _label(middle, "", &"")
	_text.custom_minimum_size.y = 120.0

	var right := _column(_columns, "", 460.0)
	_heading = right.get_child(0)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.custom_minimum_size.y = LIST_HEIGHT
	right.add_child(scroll)
	_choices = VBoxContainer.new()
	_choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_choices)


func _opened() -> void:
	_made_for = []
	_dressed = "-"
	_text.text = _describe(in_hand(_which, _left))


func _refresh() -> void:
	var own := controller.captain.own()
	var dressed := "%s %s %s" % [own.entity_id, own.relic, own.gear] if own else ""
	for which in 2:
		dressed += str(game.characters.held(Match.LOCAL_PLAYER, which, true), game.characters.held(Match.LOCAL_PLAYER, which, false))
	if dressed != _dressed:
		_dressed = dressed
		_figure.pose(own)
	if own:
		own.squad.introduce(game.faction_of(own.owner_id))
	_name.text = "%s %s" % [own.squad.rank_name(), own.squad.names[0]] if own else "Nobody yet"
	for slot in _worn:
		var item := {}
		if own:
			for each in game.spoils.worn_by(own):
				if CargoSystem.slot_of(each) == slot:
					item = each
		_worn[slot].text = item.name if item else "Nothing with a name" if slot == GearData.Slot.WEAPON else "Their own"
		_worn[slot].tooltip_text = CargoSystem.describe_item(item) if item else "Found things are put on in the inventory"
		_worn[slot].self_modulate = CHOSEN if item else Color.WHITE
	for i in _hands.size():
		var which := i / 2
		var left := i % 2 == 0
		_hands[i].text = "%s\n%s" % ["Left" if left else "Right", Arms.title(in_hand(which, left))]
		_hands[i].disabled = left and _takes_both(which)
		_hands[i].set_pressed_no_signal(which == _which and left == _left)
	if _left and _takes_both(_which):
		_left = false
	var self_made := game.characters.of(Match.LOCAL_PLAYER)
	var made_for := [_which, _left, self_made.pack.duplicate(), game.characters.held(Match.LOCAL_PLAYER, _which, _left),
			Arms.spells_of(game, Match.LOCAL_PLAYER, own), in_hand(_which, _left)]
	if made_for != _made_for:
		_made_for = made_for
		_list_choices(own)


## What that hand holds in the end, whoever one is.
func in_hand(which: int, left: bool) -> StringName:
	var chosen := game.characters.held(Match.LOCAL_PLAYER, which, left)
	var own := controller.captain.own()
	if left:
		if _takes_both(which):
			return Arms.NOTHING
		return (Arms.SHIELD if own and own.has_shield() else Arms.NOTHING) if chosen in [Arms.OWN, Arms.SHIELD] else chosen
	if Arms.is_spell(chosen) and chosen not in Arms.spells_of(game, Match.LOCAL_PLAYER, own):
		chosen = Arms.OWN
	if chosen or own == null:
		return chosen if chosen else &"sword" if which == 0 else &"bow"
	return LedState.brought(own, which == 1)


func _takes_both(which: int) -> bool:
	var arm := Arms.find(in_hand(which, false))
	return arm != null and arm.hands == ArmData.Hands.BOTH


func _pick(which: int, left: bool) -> void:
	_which = which
	_left = left
	_text.text = _describe(in_hand(which, left))
	_refresh()


## Everything that can go there: weapons first, and then spells.
func _list_choices(own: Unit) -> void:
	_heading.text = "%s, %s hand" % [SET_NAMES[_which], "left" if _left else "right"]
	var had_focus := _choices.is_ancestor_of(get_viewport().gui_get_focus_owner()) if get_viewport().gui_get_focus_owner() else false
	_clear(_choices)
	var held := game.characters.held(Match.LOCAL_PLAYER, _which, _left)
	var own_choice := Arms.SHIELD if _left else LedState.brought(own, _which == 1) if own else &"sword"
	_offer(Arms.OWN, "%s (your own)" % Arms.title(own_choice), held, own_choice)
	if _left:
		_offer(Arms.NOTHING, "Empty", held, Arms.NOTHING)
	for id in game.characters.of(Match.LOCAL_PLAYER).pack:
		if not _left or Arms.fits_left(id):
			_offer(id, Arms.title(id), held, id)
	var spells := Arms.spells_of(game, Match.LOCAL_PLAYER, own)
	if spells:
		_label(_choices, "Spells", &"Heading").add_theme_font_size_override(&"font_size", 20)
	for id in spells:
		_offer(id, "%s   %d magicka" % [Arms.title(id), roundi(Arms.find(id).spell.effort)], held, id)
	if had_focus:
		for row in _choices.get_children():
			if row is Button and row.button_pressed:
				row.grab_focus()


func _offer(id: StringName, text: String, held: StringName, about: StringName) -> void:
	var row := _row(_choices, null, text)
	row.toggle_mode = true
	row.set_pressed_no_signal(id == held)
	row.pressed.connect(func() -> void:
		row.set_pressed_no_signal(true)
		game.commands.submit(HoldCommand.new(Match.LOCAL_PLAYER, _which, _left, id)))
	var show_it := func() -> void: _text.text = _describe(about)
	row.mouse_entered.connect(show_it)
	row.focus_entered.connect(show_it)


func _describe(id: StringName) -> String:
	if _left and _takes_both(_which):
		return "%s takes both hands" % Arms.title(in_hand(_which, false))
	var arm := Arms.find(id)
	if arm:
		return "%s: %s %s" % [arm.display_name, arm.description, arm.describe() if arm.attack or arm.spell else ""]
	return ("Shield: the right mouse button or left trigger raises it" if id == Arms.SHIELD
			else "Empty. With a weapon here you strike with both hands, but can't block")


func _grab_first() -> void:
	_hands[_which * 2 + (0 if _left else 1)].grab_focus()
