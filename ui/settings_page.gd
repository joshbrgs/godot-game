class_name SettingsPage
extends VBoxContainer
## Shared by the main menu and the pause menu.

signal closed

const OFF_ON: PackedStringArray = ["Off", "On"]

var _first: Stepper


func _ready() -> void:
	var heading := Label.new()
	heading.text = "Settings"
	heading.theme_type_variation = &"Heading"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(heading)
	_first = _add("Window", ["Windowed", "Fullscreen"], &"fullscreen")
	_add("Vertical sync", OFF_ON, &"vsync")
	_add("3D resolution", ["50%", "67%", "80%", "100%"], &"render_scale")
	_add("Smooth edges", OFF_ON, &"smooth_edges")
	_add("Shadows", OFF_ON, &"shadows")
	_add("Glow", OFF_ON, &"effects")
	_add("Grass and stones", OFF_ON, &"scenery")
	_add("Camera speed", ["Slow", "Normal", "Fast", "Very fast"], &"camera_speed")
	_add("Scroll at the screen's edge", OFF_ON, &"edge_scroll")
	var back := Button.new()
	back.text = "Back"
	back.custom_minimum_size.y = 42
	back.pressed.connect(closed.emit)
	add_child(back)


func open() -> void:
	show()
	_first.grab_focus()


func _add(title: String, choices: PackedStringArray, key: StringName) -> Stepper:
	var stepper := Stepper.create(title, choices, Settings.get(key), func(index: int) -> void: Settings.change(key, index))
	stepper.custom_minimum_size.x = 520
	add_child(stepper)
	return stepper
