extends Control
## Sets up the next match. Every option is a button that steps through its values, so it
## works the same with a mouse, a keyboard and a gamepad.

const REALM := "res://maps/realm.tscn"
const VALLEY := "res://maps/skirmish.tscn"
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
	%Start.pressed.connect(_start.bind(REALM))
	%Valley.pressed.connect(_start.bind(VALLEY))
	%Quit.pressed.connect(func() -> void: get_tree().quit())
	_refresh()
	%Start.grab_focus()


func _refresh() -> void:
	_size.text = "Map: %s" % MatchSettings.SIZES.find_key(_settings.size)
	_opponents.text = "Opponents: %d" % _settings.opponents
	_difficulty.text = "Difficulty: %s" % DIFFICULTIES[_settings.difficulty]
	_seed.text = "Map number %d (press for another)" % _settings.map_seed


func _start(scene: String) -> void:
	%Loading.show()
	# Let that show up before the map is made, which takes a few seconds on large ones.
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().change_scene_to_file(scene)
