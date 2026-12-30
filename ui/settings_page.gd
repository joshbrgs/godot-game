class_name SettingsPage
extends VBoxContainer
## Shared by the main menu and the pause menu.

signal closed

const OFF_ON: PackedStringArray = ["Off", "On"]
const VOLUMES: PackedStringArray = ["Off", "25%", "50%", "75%", "100%"]

var _first: Stepper
var _side: VBoxContainer
var _rows: Array[Control] = []


func _ready() -> void:
	var heading := Label.new()
	heading.text = "Settings"
	heading.theme_type_variation = &"Heading"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(heading)
	var sides := HBoxContainer.new()
	sides.add_theme_constant_override("separation", 24)
	add_child(sides)
	_side = VBoxContainer.new()
	sides.add_child(_side)
	_first = _add("Window", ["Windowed", "Fullscreen"], &"fullscreen")
	_add("Vertical sync", OFF_ON, &"vsync")
	_add("3D resolution", ["50%", "67%", "80%", "100%"], &"render_scale")
	_add("Smooth edges", Settings.SMOOTHING, &"smooth_edges")
	_add("Shadows", OFF_ON, &"shadows")
	_add("Effects", Settings.EFFECTS, &"effects")
	_add("Textures", OFF_ON, &"textures")
	_add("Shake and rumble", OFF_ON, &"shake")
	_side = VBoxContainer.new()
	sides.add_child(_side)
	_add("Plants and stones", OFF_ON, &"scenery")
	_add("In person", ["With the squad", "Alone"], &"alone")
	_add("Blocks without a shield", ["Every side a little", "The side you flick"], &"aimed_guard")
	_add("Show hit boxes", OFF_ON, &"hit_boxes")
	_add("Woods in person", ["Simple", "Light", "Rich"], &"woods")
	_add("Volume", VOLUMES, &"volume")
	_add("Music", VOLUMES, &"music")
	_add("Sounds", VOLUMES, &"effects_volume")
	_add("Music plays", ["Now and then", "All the time"], &"constant_music")
	_add("Sounds of orders", OFF_ON, &"chatter")
	_add("Camera speed", ["Slow", "Normal", "Fast", "Very fast"], &"camera_speed")
	_add("Left button, dragged", ["Draws a box", "Moves the map"], &"drag_map")
	_add("Scroll at the screen's edge", OFF_ON, &"edge_scroll")
	_add("Lessons in a new match", OFF_ON, &"lessons")
	if not OS.has_feature("web"):
		_add("Play log", OFF_ON, &"play_log")
		var logs := Button.new()
		logs.text = "Open the folder with the play logs"
		logs.custom_minimum_size.y = 36
		logs.pressed.connect(func() -> void:
			DirAccess.make_dir_recursive_absolute(PlayLog.FOLDER)
			OS.shell_open(PlayLog.folder()))
		add_child(logs)
		_rows.append(logs)
	var back := Button.new()
	back.text = "Back"
	back.custom_minimum_size.y = 42
	back.pressed.connect(closed.emit)
	add_child(back)
	_rows.append(back)
	# Left and right change a setting, so up and down have to go through both columns.
	for i in _rows.size():
		_rows[i].focus_neighbor_bottom = _rows[i].get_path_to(_rows[(i + 1) % _rows.size()])
		_rows[i].focus_neighbor_top = _rows[i].get_path_to(_rows[i - 1])


func open() -> void:
	show()
	_first.grab_focus()


func _add(title: String, choices: PackedStringArray, key: StringName) -> Stepper:
	var stepper := Stepper.create(title, choices, Settings.get(key), func(index: int) -> void: Settings.change(key, index))
	stepper.custom_minimum_size.x = 480
	_side.add_child(stepper)
	_rows.append(stepper)
	return stepper
