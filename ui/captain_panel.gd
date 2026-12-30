class_name CaptainPanel
extends BookPage
## Who one is in person: level, stats and the tree of skills. What one holds is on the page [EquipmentPanel].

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


func _init() -> void:
	title = "Captain"
	title_in_person = "Skills"
	action = &"captain"
	action_in_person = &"captain"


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
	_text.text = _explains


func _explain(button: Button, heading: String, text: String) -> void:
	var show_it := func() -> void: _explains = "%s: %s" % [heading, text]
	button.mouse_entered.connect(show_it)
	button.focus_entered.connect(show_it)


func _grab_first() -> void:
	(_pluses[0] if not _pluses[0].disabled else _skills[0]).grab_focus()


static func _points(count: int) -> String:
	return "%d point%s to spend" % [count, "" if count == 1 else "s"] if count else "Comes with the next level"
