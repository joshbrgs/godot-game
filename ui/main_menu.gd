extends Control
## The title screen. Its pages work the same with a mouse, a keyboard and a gamepad.

const REALM := "res://maps/realm.tscn"
const VALLEY := "res://maps/skirmish.tscn"
const SAVES_SHOWN := 7
const DIFFICULTIES: PackedStringArray = ["Easy", "Normal", "Hard"]
const NIGHTS: PackedStringArray = ["Peaceful", "Dangerous", "Deadly"]
const CURSES: PackedStringArray = ["None", "Rare", "Common"]
const LANDS: PackedStringArray = ["Rivers with fords", "Isles, for boats"]
const SEEDS := 9999

var _settings := MatchSettings.current
## The button that leads to the open page.
var _opener: Button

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
	_size.choices = PackedStringArray(MatchSettings.SIZES.keys())
	_size.stepped.connect(func(i: int) -> void: _settings.size = MatchSettings.SIZES.values()[i])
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


func _refresh() -> void:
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
