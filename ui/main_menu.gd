extends Control
## The title screen. Its pages work the same with a mouse, a keyboard and a gamepad.

const REALM := "res://maps/realm.tscn"
const VALLEY := "res://maps/skirmish.tscn"
const SAVES_SHOWN := 7
const DIFFICULTIES: PackedStringArray = ["Easy", "Normal", "Hard"]
const NIGHTS: PackedStringArray = ["Peaceful", "Dangerous", "Deadly"]
const CURSES: PackedStringArray = ["None", "Rare", "Common"]
const LANDS: PackedStringArray = ["Rivers with fords", "Isles, for boats"]
const PEACES: PackedStringArray = ["None", "Short", "Long"]
const BEGINNINGS: PackedStringArray = ["Quick start: three wagons", "Wanderer: alone, in person"]
const SEEDS := 9999

var _settings := MatchSettings.current
## The button that leads to the open page.
var _opener: Button
var _peace: Stepper
var _beginning: Stepper
var _row_height := 0.0
var _heirloom: Stepper
## Ids of what the house can send along.
var _heirlooms: Array[StringName] = []
var _house := HousePage.new()
var _house_button := Button.new()

@onready var _size: Stepper = %Size
@onready var _land: Stepper = %Land
@onready var _opponents: Stepper = %Opponents
@onready var _difficulty: Stepper = %Difficulty
@onready var _faction: Stepper = %Faction
@onready var _nights: Stepper = %Nights
@onready var _curses: Stepper = %Curses
@onready var _seed: Stepper = %Seed


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Audio.play_music(&"menu")
	_row_height = _nights.custom_minimum_size.y
	_size.choices = PackedStringArray(MatchSettings.SIZES.keys())
	_size.stepped.connect(func(i: int) -> void:
		_settings.size = MatchSettings.SIZES.values()[i]
		_refresh())
	_land.choices = LANDS
	_land.stepped.connect(func(i: int) -> void: _settings.isles = i == 1)
	for i in MatchSettings.MAX_OPPONENTS:
		_opponents.choices.append(str(i + 1))
	_opponents.stepped.connect(func(i: int) -> void: _settings.opponents = i + 1)
	_difficulty.choices = DIFFICULTIES
	_difficulty.stepped.connect(func(i: int) -> void: _settings.difficulty = i as AiPlayer.Difficulty)
	_nights.choices = NIGHTS
	_nights.stepped.connect(func(i: int) -> void: _settings.nights = i as NightRaids.Danger)
	_curses.choices = CURSES
	_curses.stepped.connect(func(i: int) -> void: _settings.curses = i as CurseSystem.Spread)
	if not MatchSettings.suggested:
		MatchSettings.suggested = true
		_settings.start = MatchSettings.Start.WANDERER
	_beginning = _add_stepper("You begin as", func(i: int) -> void:
		_settings.start = i as MatchSettings.Start
		_refresh())
	%Setup.move_child(_beginning, 1)
	_beginning.choices = BEGINNINGS
	_peace = _add_stepper("Peace at first", func(i: int) -> void:
		_settings.peace = i as MatchSettings.Peace
		_refresh())
	_heirloom = _add_stepper("From your house", func(i: int) -> void:
		_settings.heirloom = _heirlooms[i]
		_refresh())
	_set_out_in_a_row()
	_add_house()
	for id in MatchSettings.FACTIONS:
		_faction.choices.append(MatchSettings.load_faction(id).display_name)
	_faction.stepped.connect(func(i: int) -> void:
		_settings.faction = MatchSettings.FACTIONS[i]
		_refresh())
	# Any other map will do, so there is no order to them.
	_seed.stepped.connect(func(_i: int) -> void:
		_settings.map_seed = randi_range(1, SEEDS)
		_refresh())
	%Continue.pressed.connect(func() -> void: _load(MatchSave.list()[0].path))
	%New.pressed.connect(func() -> void:
		_open(%Setup, %New)
		%Start.grab_focus())
	%Load.pressed.connect(_show_saves)
	%Settings.pressed.connect(func() -> void:
		_open(%SettingsPage, %Settings)
		%SettingsPage.open())
	%Controls.pressed.connect(func() -> void:
		_open(%ControlsPage, %Controls)
		%ControlsPage.open())
	%SettingsPage.closed.connect(_close)
	%ControlsPage.closed.connect(_close)
	%Back.pressed.connect(_close)
	%Start.pressed.connect(func() -> void:
		MatchSettings.opening = true
		_start(REALM))
	%Valley.pressed.connect(_start.bind(VALLEY))
	%Quit.pressed.connect(func() -> void: get_tree().quit())
	%Quit.visible = not OS.has_feature("web")
	_refresh()
	var saves := MatchSave.list()
	%Continue.visible = not saves.is_empty()
	%Load.visible = not saves.is_empty()
	if saves:
		%Continue.tooltip_text = "%s, %s played" % [saves[0].description, _duration(saves[0].played)]
	(%New if saves.is_empty() else %Continue).grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"cancel") and %Page.visible:
		_close()


func _add_stepper(title: String, on_step: Callable) -> Stepper:
	var stepper := Stepper.create(title, PackedStringArray(), 0, on_step)
	stepper.custom_minimum_size = _curses.custom_minimum_size
	%Setup.add_child(stepper)
	%Setup.move_child(stepper, _seed.get_index())
	return stepper


## So that the page isn't higher than the screen.
func _set_out_in_a_row() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)
	%Setup.add_child(row)
	for button: Button in [%Back, %Valley, %Start]:
		button.reparent(row)
		button.custom_minimum_size.x = 0.0
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	%Valley.text = "Quick match"
	%Valley.tooltip_text = "In a small valley, without most of what the land has to offer"


func _add_house() -> void:
	_house_button.text = "Your house"
	_house_button.custom_minimum_size = %Load.custom_minimum_size
	_house_button.add_theme_font_size_override(&"font_size", 20)
	%Load.add_sibling(_house_button)
	%Setup.get_parent().add_child(_house)
	_house.hide()
	_house.closed.connect(_close)
	_house_button.pressed.connect(func() -> void:
		_open(_house, _house_button)
		_house.open())


func _refresh() -> void:
	_peace.choices = PEACES.duplicate()
	for i in range(1, PEACES.size()):
		var days: int = MatchSettings.PEACE_DAYS[_settings.size] * i
		_peace.choices[i] = "%s: %s" % [PEACES[i], "1 day" if days == 1 else "%d days" % days]
	_peace.select(_settings.peace)
	_beginning.select(_settings.start)
	_beginning.tooltip_text = ("Chop, mine, hunt and do what people ask for, lead a few followers, found a village, and at last a keep. Only from there you see the land from above"
			if _settings.start == MatchSettings.Start.WANDERER else "With a worker, some soldiers and the wagons for a keep, and the land to see from above at once")
	_peace.tooltip_text = "How long nobody makes war on anybody, while the land is settled. A day takes %d minutes" % roundi(DayNight.DAY_LENGTH / 60.0)
	var renown := House.renown()
	_heirlooms.clear()
	_heirloom.choices = PackedStringArray()
	for step in House.STEPS.slice(0, House.step(renown) + 1):
		_heirlooms.append(step[2])
		_heirloom.choices.append(step[3])
	if _settings.heirloom not in _heirlooms:
		_settings.heirloom = &""
	_heirloom.select(_heirlooms.find(_settings.heirloom))
	_heirloom.tooltip_text = House.STEPS[_heirlooms.find(_settings.heirloom)][4]
	_heirloom.visible = _heirlooms.size() > 1
	for stepper in %Setup.get_children():
		if stepper is Stepper: # One more of them still fits on the screen.
			stepper.custom_minimum_size.y = 36.0 if _heirloom.visible else _row_height
	_size.select(MatchSettings.SIZES.values().find(_settings.size))
	_land.select(int(_settings.isles))
	_opponents.select(_settings.opponents - 1)
	_difficulty.select(_settings.difficulty)
	_nights.select(_settings.nights)
	_curses.select(_settings.curses)
	# A people that rests may still be in settings kept from before.
	if _settings.faction not in MatchSettings.FACTIONS:
		_settings.faction = MatchSettings.FACTIONS[0]
	_faction.select(MatchSettings.FACTIONS.find(_settings.faction))
	%FactionText.text = MatchSettings.load_faction(_settings.faction).description
	_seed.choices = PackedStringArray([str(_settings.map_seed)])
	_seed.select(0)


func _open(page: Control, opener: Button) -> void:
	_opener = opener
	for other in %Page.get_child(0).get_children():
		other.visible = other == page
	%Front.hide()
	%Page.show()


func _close() -> void:
	%Page.hide()
	%Front.show()
	_opener.grab_focus()


func _show_saves() -> void:
	_open(%Saves, %Load)
	for child in %Saves.get_children():
		%Saves.remove_child(child)
		child.queue_free()
	var heading := Label.new()
	heading.text = "Load a match"
	heading.theme_type_variation = &"Heading"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	%Saves.add_child(heading)
	for save in MatchSave.list().slice(0, SAVES_SHOWN):
		var saved_at := Time.get_datetime_string_from_unix_time(
				int(save.saved_at) + Time.get_time_zone_from_system().bias * 60, true)
		var button := _add_save_button("%s, %s played\n%s%s" % [save.description, _duration(save.played),
				saved_at.left(-3), " (automatic)" if save.automatic else ""])
		button.pressed.connect(_load.bind(save.path))
	_add_save_button("Back").pressed.connect(_close)
	(%Saves.get_child(1) as Button).grab_focus()


func _add_save_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(760, 50)
	%Saves.add_child(button)
	return button


func _duration(seconds: float) -> String:
	var minutes := int(seconds / 60.0)
	return "%d min" % minutes if minutes < 60 else "%d h %02d min" % [minutes / 60, minutes % 60]


func _load(path: String) -> void:
	MatchSettings.opening = false
	var scene := MatchSave.prepare(path)
	if scene:
		_start(scene)
	else:
		%Loading.text = "That save can't be loaded"
		%Loading.show()


func _start(scene: String) -> void:
	%Loading.text = "Making the map..."
	%Loading.show()
	# Let that show up before the map is made, which takes a few seconds on large ones.
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().change_scene_to_file(scene)
