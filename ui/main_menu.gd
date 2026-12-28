extends Control
## Sets up the next match. Every option is a button that steps through its values, so it
## works the same with a mouse, a keyboard and a gamepad.

const REALM := "res://maps/realm.tscn"
const VALLEY := "res://maps/skirmish.tscn"
const SAVES_SHOWN := 9
const DIFFICULTIES: PackedStringArray = ["Easy", "Normal", "Hard"]

var _settings := MatchSettings.current

@onready var _size: Button = %Size
@onready var _opponents: Button = %Opponents
@onready var _difficulty: Button = %Difficulty
@onready var _seed: Button = %Seed


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_size.pressed.connect(func() -> void:
		var sizes := MatchSettings.SIZES.values()
		_settings.size = sizes[(sizes.find(_settings.size) + 1) % sizes.size()])
	_opponents.pressed.connect(func() -> void:
		_settings.opponents = _settings.opponents % MatchSettings.MAX_OPPONENTS + 1)
	_difficulty.pressed.connect(func() -> void:
		_settings.difficulty = ((_settings.difficulty + 1) % DIFFICULTIES.size()) as AiPlayer.Difficulty)
	_seed.pressed.connect(func() -> void: _settings.map_seed = randi_range(1, 9999))
	for button: Button in [_size, _opponents, _difficulty, _seed]:
		button.pressed.connect(_refresh)
	%Continue.pressed.connect(func() -> void: _load(MatchSave.list()[0].path))
	%Load.pressed.connect(_show_saves)
	%Start.pressed.connect(_start.bind(REALM))
	%Valley.pressed.connect(_start.bind(VALLEY))
	%Quit.pressed.connect(func() -> void: get_tree().quit())
	_refresh()
	var saves := MatchSave.list()
	%Continue.visible = not saves.is_empty()
	%Load.visible = not saves.is_empty()
	(%Start if saves.is_empty() else %Continue).grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"cancel") and %Saves.visible:
		_hide_saves()


func _refresh() -> void:
	_size.text = "Map: %s" % MatchSettings.SIZES.find_key(_settings.size)
	_opponents.text = "Opponents: %d" % _settings.opponents
	_difficulty.text = "Difficulty: %s" % DIFFICULTIES[_settings.difficulty]
	_seed.text = "Map number %d (press for another)" % _settings.map_seed


func _show_saves() -> void:
	for child in %Saves.get_children():
		child.queue_free()
	for save in MatchSave.list().slice(0, SAVES_SHOWN):
		var saved_at := Time.get_datetime_string_from_unix_time(
				int(save.saved_at) + Time.get_time_zone_from_system().bias * 60, true)
		var button := _add_save_button("%s, %s played\n%s%s" % [save.description, _duration(save.played),
				saved_at.left(-3), " (automatic)" if save.automatic else ""])
		button.pressed.connect(_load.bind(save.path))
	_add_save_button("Back").pressed.connect(_hide_saves)
	%Rows.hide()
	%Saves.show()
	(%Saves.get_children().filter(func(b: Node) -> bool: return not b.is_queued_for_deletion())[0] as Button).grab_focus()


func _hide_saves() -> void:
	%Saves.hide()
	%Rows.show()
	%Load.grab_focus()


func _add_save_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(380, 44)
	%Saves.add_child(button)
	return button


func _duration(seconds: float) -> String:
	var minutes := int(seconds / 60.0)
	return "%d min" % minutes if minutes < 60 else "%d h %02d min" % [minutes / 60, minutes % 60]


func _load(path: String) -> void:
	var scene := MatchSave.prepare(path)
	if scene:
		_start(scene)
	else:
		%Loading.text = "That save can't be loaded"
		%Loading.show()


func _start(scene: String) -> void:
	%Loading.show()
	# Let that show up before the map is made, which takes a few seconds on large ones.
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().change_scene_to_file(scene)
