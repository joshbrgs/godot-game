class_name LegacyPage
extends BookPage
## What the player wants to be remembered for, and the chronicle of what happened so far. See [LegacySystem].

const DONE := Color("ffd97a")
const GRAVE := Color("ffb199")
const OPEN := Color(1, 1, 1, 0.18)

var _bars: Dictionary[StringName, ProgressBar] = {}
var _texts: Dictionary[StringName, Label] = {}
var _pips: Dictionary[StringName, Array] = {}
var _house: Label
var _entries: VBoxContainer
var _made_for := -1


func _init() -> void:
	title = "Legacy"


func _ready() -> void:
	super()
	var left := _column(_columns, "Ambitions", 560.0)
	left.add_theme_constant_override(&"separation", 5)
	for id in LegacySystem.AMBITIONS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 10)
		left.add_child(row)
		var heading := Label.new()
		heading.text = LegacySystem.AMBITIONS[id][0]
		heading.custom_minimum_size.x = 150.0
		row.add_child(heading)
		var lines := VBoxContainer.new()
		lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lines.add_theme_constant_override(&"separation", 1)
		row.add_child(lines)
		_texts[id] = _label(lines, "", &"Quiet")
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size.y = 5.0
		lines.add_child(bar)
		_bars[id] = bar
		_pips[id] = []
		for i in 3:
			var pip := ColorRect.new()
			pip.custom_minimum_size = Vector2(11, 11)
			pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			pip.tooltip_text = "%s: %d renown" % [LegacySystem.AMBITIONS[id][1] % LegacySystem.AMBITIONS[id][2][i], LegacySystem.WORTH[i]]
			row.add_child(pip)
			_pips[id].append(pip)
	_house = _label(left, "", &"Quiet")

	var right := _column(_columns, "Chronicle", 490.0)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.focus_mode = Control.FOCUS_ALL # So that a gamepad can scroll it.
	right.add_child(scroll)
	_entries = VBoxContainer.new()
	_entries.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_entries.add_theme_constant_override(&"separation", 7)
	scroll.add_child(_entries)


func setup(p_game: Match, p_controller: PlayerController) -> void:
	super(p_game, p_controller)
	game.legacy.changed.connect(func() -> void: _made_for = -1)


func _refresh() -> void:
	var legacy := game.legacy
	for id in _bars:
		var done := legacy.reached(id)
		var now := legacy.progress(id)
		_bars[id].max_value = legacy.goal(id)
		_bars[id].value = now if done < 3 else legacy.goal(id)
		_texts[id].text = legacy.describe(id) + ("" if done == 3 else "  (%d so far)" % now)
		for i in 3:
			(_pips[id][i] as ColorRect).color = DONE if i < done else OPEN
	_house.text = "This realm has earned your house %d renown. It stays with the house, and helps whoever sets out next" % legacy.points()
	if _made_for < 0:
		_made_for = 0
		_write_down()


func _write_down() -> void:
	_clear(_entries)
	if game.legacy.chronicle.is_empty():
		_label(_entries, "Nothing to tell yet", &"Quiet")
	for i in range(game.legacy.chronicle.size() - 1, -1, -1): # The latest first.
		var entry := game.legacy.chronicle[i]
		var lines := VBoxContainer.new()
		lines.add_theme_constant_override(&"separation", 0)
		_entries.add_child(lines)
		_label(lines, LegacySystem.when(entry.time), &"Quiet").add_theme_font_size_override(&"font_size", 12)
		var text := _label(lines, entry.text, &"")
		text.add_theme_font_size_override(&"font_size", 15)
		if entry.is_grave:
			text.add_theme_color_override(&"font_color", GRAVE)
