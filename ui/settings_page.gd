class_name SettingsPage
extends VBoxContainer
## Shared by the main menu and the pause menu.

signal closed

const OFF_ON: PackedStringArray = ["Off", "On"]
const VOLUMES: PackedStringArray = ["Off", "25%", "50%", "75%", "100%"]

const SIZE := Vector2(760, 570)

var _tabs := PageTabs.new()
## One list for each tab, and what is in it in order.
var _lists: Array[VBoxContainer] = []
var _back := Button.new()


func _ready() -> void:
	custom_minimum_size = SIZE
	add_theme_constant_override(&"separation", 14)
	add_child(_tabs)
	_tabs.fill(["Picture", "Sound", "Play"])
	_tabs.turned.connect(_turn_to)
	_list()
	_add("Window", ["Windowed", "Fullscreen"], &"fullscreen")
	_add("Vertical sync", OFF_ON, &"vsync")
	_add("3D resolution", ["50%", "67%", "80%", "100%"], &"render_scale")
	_add("Smooth edges", Settings.SMOOTHING, &"smooth_edges")
	_add("Shadows", OFF_ON, &"shadows")
	_add("Effects", Settings.EFFECTS, &"effects")
	_add("Ground and walls", ["Painted", "Photographed"], &"photographs")
	_add("Plants and stones", OFF_ON, &"scenery")
	_add("Woods in person", ["Simple", "Light", "Rich"], &"woods")
	_list()
	_add("Volume", VOLUMES, &"volume")
	_add("Music", VOLUMES, &"music")
	_add("Sounds", VOLUMES, &"effects_volume")
	_add("Music plays", ["Now and then", "All the time"], &"constant_music")
	_add("Sounds of orders", OFF_ON, &"chatter")
	_list()
	_add("In person", ["With the squad", "Alone"], &"alone")
	_add("View in person", ["Through the captain's eyes", "Over the shoulder"], &"over_shoulder")
	_add("Blocks without a shield", ["Every side a little", "The side you flick"], &"aimed_guard")
	_add("Shake and rumble", OFF_ON, &"shake")
	_add("Camera speed", ["Slow", "Normal", "Fast", "Very fast"], &"camera_speed")
	_add("Left button, dragged", ["Draws a box", "Moves the map"], &"drag_map")
	_add("Scroll at the screen's edge", OFF_ON, &"edge_scroll")
	_add("Lessons in a new match", OFF_ON, &"lessons")
	_add("Show hit boxes", OFF_ON, &"hit_boxes")
	if not OS.has_feature("web"):
		_add("Play log", OFF_ON, &"play_log")
		var logs := Button.new()
		logs.text = "Open the folder with the play logs"
		logs.custom_minimum_size.y = 36
		logs.pressed.connect(func() -> void:
			DirAccess.make_dir_recursive_absolute(PlayLog.FOLDER)
			OS.shell_open(PlayLog.folder()))
		_lists[-1].add_child(logs)
	_back.text = "Back"
	_back.custom_minimum_size.y = 42
	_back.pressed.connect(closed.emit)
	add_child(_back)
	_turn_to(0)


func open() -> void:
	show()
	(_lists[_tabs.chosen].get_child(0) as Control).grab_focus()


func _turn_to(index: int) -> void:
	for i in _lists.size():
		_lists[i].visible = i == index
	# Left and right change a setting, so up and down have to go round all of them.
	var rows: Array[Control] = []
	rows.assign(_lists[index].get_children())
	rows.append(_back)
	for i in rows.size():
		rows[i].focus_neighbor_bottom = rows[i].get_path_to(rows[(i + 1) % rows.size()])
		rows[i].focus_neighbor_top = rows[i].get_path_to(rows[i - 1])
	if is_visible_in_tree():
		rows[0].grab_focus()


func _list() -> void:
	var list := VBoxContainer.new()
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(list)
	_lists.append(list)


func _add(title: String, choices: PackedStringArray, key: StringName) -> void:
	_lists[-1].add_child(Stepper.create(title, choices, Settings.get(key), func(index: int) -> void: Settings.change(key, index)))
