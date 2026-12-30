class_name CaptainPanel
extends BookPage
## Who one is in person: level, stats and the tree of skills.

const DONE_COLOR := Color(0.6, 1.0, 0.6)
const LOCKED_COLOR := Color(0.55, 0.55, 0.6)

var _portrait: TextureRect
var _name: Label
var _facts: Label
var _bar: ProgressBar
var _bar_text: Label
var _stat_heading: Label
var _values: Array[Label] = []
var _pluses: Array[Button] = []
var _skill_heading: Label
var _skills: Array[Button] = []
var _text: Label
## What the text at the bottom is about.
var _explains := ""
## What is in each hand: two for each set.
var _hands: Array[Button] = []
var _menu := PopupMenu.new()
## What each line of it stands for, and for which set and hand it is.
var _menu_ids: Array[StringName] = []
var _menu_hand := [0, false]


func _init() -> void:
	title = "Captain"
	action = &"captain"


func _ready() -> void:
	super()
	var left := _column(_columns, "You", 230.0)
	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(130, 130)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	left.add_child(_portrait)
	_name = _label(left, "", &"Name")
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_facts = _label(left, "", &"Quiet")
	_facts.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = 12.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = CaptainView.EXPERIENCE.darkened(0.15)
	_bar.add_theme_stylebox_override(&"fill", fill)
	left.add_child(_bar)
	_bar_text = _label(left, "", &"Quiet")
	_bar_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var middle := _column(_columns, "Stats", 250.0)
	_stat_heading = _label(middle, "", &"Quiet")
	for stat in CharacterSystem.STAT_NAMES.size():
		var line := HBoxContainer.new()
		middle.add_child(line)
		var called := Label.new()
		called.text = CharacterSystem.STAT_NAMES[stat]
		called.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(called)
		var value := Label.new()
		value.theme_type_variation = &"Name"
		value.custom_minimum_size.x = 34.0
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.add_child(value)
		_values.append(value)
		var plus := Button.new()
		plus.text = "+"
		plus.custom_minimum_size = Vector2(44, 40)
		plus.pressed.connect(func() -> void: game.commands.submit(SpendPointCommand.new(Match.LOCAL_PLAYER, false, stat)))
		_explain(plus, CharacterSystem.STAT_NAMES[stat], CharacterSystem.STAT_TEXTS[stat])
		line.add_child(plus)
		_pluses.append(plus)

	_label(middle, "Hands", &"Heading").add_theme_font_size_override(&"font_size", 20)
	for which in 2:
		_label(middle, "First set" if which == 0 else "Second set (Q, D-pad right)", &"Quiet")
		var pair := HBoxContainer.new()
		middle.add_child(pair)
		for is_left: bool in [true, false]: # As one sees them.
			var hand := Button.new()
			hand.custom_minimum_size = Vector2(121, 40)
			hand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hand.clip_text = true
			hand.add_theme_font_size_override(&"font_size", 15)
			hand.pressed.connect(_choose_for.bind(which, is_left, hand))
			var show_it := func() -> void: _explains = _describe_hand(which, is_left)
			hand.mouse_entered.connect(show_it)
			hand.focus_entered.connect(show_it)
			pair.add_child(hand)
			_hands.append(hand)

	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.05, 0.05, 0.075, 0.98)
	back.border_color = Color(1, 1, 1, 0.18)
	back.set_border_width_all(1)
	back.set_corner_radius_all(6)
	back.set_content_margin_all(8)
	_menu.add_theme_stylebox_override(&"panel", back)
	_menu.add_theme_font_size_override(&"font_size", 15)
	_menu.add_theme_constant_override(&"v_separation", 7)
	add_child(_menu)
	_menu.window_input.connect(func(event: InputEvent) -> void:
		if event is InputEventJoypadButton and event.is_pressed() and event.button_index == JOY_BUTTON_B:
			_menu.hide())
	_menu.index_pressed.connect(_take)
	_menu.id_focused.connect(func(id: int) -> void:
		if id < _menu_ids.size() and _menu_ids[id]:
			_explains = _describe(_menu_ids[id]))

	var right := _column(_columns, "Skills", 510.0)
	_skill_heading = _label(right, "", &"Quiet")
	var tree := HBoxContainer.new()
	tree.add_theme_constant_override(&"separation", 12)
	right.add_child(tree)
	for branch in CharacterSystem.BRANCHES.size():
		var stem := VBoxContainer.new()
		stem.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tree.add_child(stem)
		var heading := _label(stem, CharacterSystem.BRANCHES[branch], &"Name")
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		for step in CharacterSystem.BRANCH_LENGTH:
			if step > 0:
				var twig := ColorRect.new()
				twig.color = Color(1, 1, 1, 0.25)
				twig.custom_minimum_size = Vector2(3, 10)
				twig.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
				twig.mouse_filter = Control.MOUSE_FILTER_IGNORE
				stem.add_child(twig)
			var skill := branch * CharacterSystem.BRANCH_LENGTH + step
			var button := _row(stem, null, CharacterSystem.SKILL_NAMES[skill])
			button.alignment = HORIZONTAL_ALIGNMENT_CENTER
			button.pressed.connect(func() -> void: game.commands.submit(SpendPointCommand.new(Match.LOCAL_PLAYER, true, skill)))
			_explain(button, CharacterSystem.SKILL_NAMES[skill], CharacterSystem.SKILL_TEXTS[skill])
			_skills.append(button)
	_text = _label(right, "", &"")
	_text.custom_minimum_size.y = 48.0


func _refresh() -> void:
	var character := game.characters.of(Match.LOCAL_PLAYER)
	var own := controller.captain.own()
	_portrait.texture = own.data.icon if own else preload("res://art/icons/symbols/captain.svg")
	if own:
		own.squad.introduce(game.faction_of(own.owner_id))
	_name.text = "%s %s" % [own.squad.rank_name(), own.squad.names[0]] if own else "Nobody yet"
	_facts.text = own.data.display_name if own else "Lead a squad in person: select it, then Enter"
	_bar.max_value = character.needed()
	_bar.value = character.experience
	_bar_text.text = "Level %d   %d / %d" % [character.level, int(character.experience), int(character.needed())]
	_stat_heading.text = _points(character.stat_points)
	_skill_heading.text = _points(character.skill_points)
	for stat in _values.size():
		_values[stat].text = str(character.stats[stat])
		_pluses[stat].disabled = character.stat_points == 0 or character.stats[stat] >= CharacterSystem.MOST
	for skill in _skills.size():
		var known := game.characters.has(Match.LOCAL_PLAYER, skill as CharacterSystem.Skill)
		# Not disabled, so that a gamepad can still get there and read what it does.
		_skills[skill].self_modulate = (DONE_COLOR if known else CHOSEN if game.characters.can_learn(Match.LOCAL_PLAYER, skill as CharacterSystem.Skill)
				else Color.WHITE if game.characters.is_open(Match.LOCAL_PLAYER, skill as CharacterSystem.Skill) else LOCKED_COLOR)
	for i in _hands.size():
		_hands[i].text = Arms.title(_in_hand(i / 2, i % 2 == 0))
		_hands[i].disabled = i % 2 == 0 and _takes_both(i / 2)
	_text.text = _explains


## What that hand holds in the end, whoever one is.
func _in_hand(which: int, left: bool) -> StringName:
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
	return LedState.brought(own.data, which == 1)


func _takes_both(which: int) -> bool:
	var arm := Arms.find(_in_hand(which, false))
	return arm != null and arm.hands == ArmData.Hands.BOTH


## Lists everything that can go there: weapons first, and then spells.
func _choose_for(which: int, left: bool, button: Button) -> void:
	_menu.clear()
	_menu_ids.clear()
	_menu_hand = [which, left]
	var held := game.characters.held(Match.LOCAL_PLAYER, which, left)
	var own_choice := Arms.SHIELD if left else _own_of(which)
	_offer(Arms.OWN, "%s (your own)" % Arms.title(own_choice), held)
	if left:
		_offer(Arms.NOTHING, "Empty", held)
	for id in game.characters.of(Match.LOCAL_PLAYER).pack:
		if not left or Arms.fits_left(id):
			_offer(id, Arms.title(id), held)
	_menu.add_separator("Spells")
	_menu_ids.append(&"")
	for id in Arms.spells_of(game, Match.LOCAL_PLAYER, controller.captain.own()):
		_offer(id, "%s   %d" % [Arms.title(id), roundi(Arms.find(id).spell.effort)], held)
	_menu.reset_size()
	_menu.position = Vector2i(button.get_screen_position() + Vector2(0, button.size.y + 2))
	_menu.popup()
	_menu.position.y = mini(_menu.position.y, int(get_viewport_rect().size.y) - _menu.size.y - 8)
	_menu.set_focused_item(maxi(_menu_ids.find(held), 0))


func _offer(id: StringName, text: String, held: StringName) -> void:
	_menu.add_radio_check_item(text)
	_menu.set_item_checked(_menu_ids.size(), id == held)
	_menu_ids.append(id)


func _take(index: int) -> void:
	var id := _menu_ids[index]
	game.commands.submit(HoldCommand.new(Match.LOCAL_PLAYER, _menu_hand[0], _menu_hand[1], id))
	_explains = _describe(id if id else (Arms.SHIELD if _menu_hand[1] else _own_of(_menu_hand[0])))


func _own_of(which: int) -> StringName:
	var own := controller.captain.own()
	return LedState.brought(own.data, which == 1) if own else &"sword"


func _describe_hand(which: int, left: bool) -> String:
	if left and _takes_both(which):
		return "%s takes both hands" % Arms.title(_in_hand(which, false))
	return _describe(_in_hand(which, left))


static func _describe(id: StringName) -> String:
	var arm := Arms.find(id)
	if arm:
		return "%s: %s %s" % [arm.display_name, arm.description, arm.describe() if arm.attack or arm.spell else ""]
	return "Shield: the right mouse button or left trigger raises it" if id == Arms.SHIELD else "Empty: press for something else. With a weapon here you strike with both hands, but can't block"


func _explain(button: Button, heading: String, text: String) -> void:
	var show_it := func() -> void: _explains = "%s: %s" % [heading, text]
	button.mouse_entered.connect(show_it)
	button.focus_entered.connect(show_it)


func _grab_first() -> void:
	(_pluses[0] if not _pluses[0].disabled else _skills[0]).grab_focus()


static func _points(count: int) -> String:
	return "%d point%s to spend" % [count, "" if count == 1 else "s"] if count else "Comes with the next level"
