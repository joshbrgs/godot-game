class_name LoadingScreen
extends Control
## Covers everything while the player goes through a door and what is behind it is made ready. The match waits meanwhile.

const FADE := 0.22
## So that one can read what it says.
const LEAST := 0.9
## Seconds to give up after, once everything is loaded.
const PATIENCE := 2.0
const TIPS: Dictionary[StringName, Array] = {
	Interior.HALL: ["Lords remember who sat with them.", "A lord makes his last stand before the high seat.", "Call a feast here, and drink to every guest."],
	Interior.LIBRARY: ["The keeper of the books knows where the ruins are.", "An hour with the oldest book makes a captain wiser.", "Spells are not in here. Those who wrote them down took them underground."],
	Interior.INN: ["A round lifts every squad near the tavern.", "Strangers know what lies buried, and where.", "There are beds upstairs, once it is dark."],
	&"lost_mine": ["Nobody dug here for a hundred years. Something else did.", "Go around the eggs, or on tiptoe.", "Clear a chamber, and there is time for a fire."],
	&"temple": ["The dead don't mind the dark.", "Daylight never comes down here. They know.", "What sleeps here only wakes if it hears you."],
	&"dread": ["Silver holds them. Fire tells you where they are.", "No mirror hangs in the whole house.", "You were expected."],
	&"": ["Fresh air."],
}

var _controller: PlayerController
var _title := Label.new()
var _tip := Label.new()
var _bar := ProgressBar.new()


func setup(controller: PlayerController) -> void:
	_controller = controller
	controller.captain.passing_through.connect(_cover)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dark := ColorRect.new()
	dark.color = Color("0b0a0c")
	dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dark)
	var lines := VBoxContainer.new()
	lines.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	lines.grow_horizontal = Control.GROW_DIRECTION_BOTH
	lines.grow_vertical = Control.GROW_DIRECTION_BOTH
	lines.add_theme_constant_override(&"separation", 14)
	add_child(lines)
	_title.theme_type_variation = &"Heading"
	_title.add_theme_font_size_override(&"font_size", 40)
	_bar.custom_minimum_size = Vector2(320, 4)
	_bar.show_percentage = false
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_tip.modulate = Color(1, 1, 1, 0.65)
	for line: Control in [_title, _bar, _tip]:
		if line is Label:
			(line as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lines.add_child(line)
	hide()


func _input(_event: InputEvent) -> void:
	if visible:
		get_viewport().set_input_as_handled()


## Loads what that kind of room needs, then calls [param go] and waits until [param is_there].
func _cover(title: String, kind: StringName, go: Callable, is_there: Callable) -> void:
	_title.text = title
	_tip.text = TIPS[kind].pick_random()
	_bar.value = 0.0
	modulate.a = 0.0
	show()
	get_tree().paused = true
	Audio.play(&"door", -4.0)
	await create_tween().tween_property(self, ^"modulate:a", 1.0, FADE).finished
	var needed: Array[String] = []
	var pieces: Array = [kind, &"feast"] if kind == Interior.HALL else [kind] if kind else []
	if kind in Delve.ROOMS:
		pieces = ["floor_a", "floor_b", "wall_a", "wall_b", "post", "pillar"].map(func(piece: String) -> String: return "%s_%s" % [kind, piece])
	for each: StringName in pieces:
		needed.append("res://art/models/interiors/%s.res" % each)
		ResourceLoader.load_threaded_request(needed[-1])
	var loaded: Array[Resource] = [] # Keeps them until the room has them.
	var time := 0.0
	while time < LEAST or loaded.size() < needed.size():
		await get_tree().process_frame
		time += get_process_delta_time()
		if loaded.size() < needed.size() and ResourceLoader.load_threaded_get_status(needed[loaded.size()]) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			loaded.append(ResourceLoader.load_threaded_get(needed[loaded.size()]))
		_bar.value = 80.0 * minf(time / LEAST, float(loaded.size() + 1) / (needed.size() + 1))
	get_tree().paused = false
	go.call()
	time = 0.0
	while time < PATIENCE and not is_there.call():
		await get_tree().process_frame
		time += get_process_delta_time()
	_bar.value = 100.0
	for i in 3: # Whatever is drawn for the first time takes longer.
		await get_tree().process_frame
	_controller.captain.passed_through()
	await create_tween().tween_property(self, ^"modulate:a", 0.0, FADE * 1.5).finished
	hide()
