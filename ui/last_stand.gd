class_name LastStand
extends Control
## A few words in the dark after the last keep has fallen, before one is alone in the woods. Can be skipped.

const LINE_TIME := 3.6
const FADE := 2.5
const LINES: PackedStringArray = [
	"Your last keep has fallen.",
	"The others ran, or they didn't.\nYou crawled out through a drain.",
	"Everybody hunts you now.\nA fire is the only place where wounds heal, and smoke can be seen from afar.",
	"But you still have a few old friends. Or you think so.",
]

var _controller: PlayerController
var _dark := ColorRect.new()
var _words := Label.new()
var _hint := Label.new()
var _skipped := false
var _lines: PackedStringArray


func setup(controller: PlayerController, lines: PackedStringArray = LINES) -> void:
	_lines = lines
	_controller = controller
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dark.color = Color.BLACK
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dark)
	_dark.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_words.add_theme_font_size_override(&"font_size", 28)
	add_child(_words)
	_words.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_hint.modulate = Color(1, 1, 1, 0.5)
	add_child(_hint)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT, PRESET_MODE_MINSIZE, 22)
	_play()


## Nobody is left frozen if the match ends in the middle of it.
func _exit_tree() -> void:
	if _words.visible:
		get_tree().paused = false


func _process(_delta: float) -> void:
	_hint.text = "A: skip" if _controller.using_gamepad else "Space: skip"
	if Input.is_action_just_pressed(&"ui_accept"):
		_skipped = true


func _play() -> void:
	_controller.menu_open = true # Nothing else listens until one can see.
	get_tree().paused = true
	for line in _lines:
		var time := 0.0
		_words.text = line
		while time < LINE_TIME and not _skipped:
			_words.modulate.a = smoothstep(0.0, 0.7, time) * (1.0 - smoothstep(LINE_TIME - 0.7, LINE_TIME, time))
			await get_tree().process_frame
			time += get_process_delta_time()
	_words.hide()
	_hint.hide()
	get_tree().paused = false
	_controller.menu_open = false
	_controller.apply_mouse_mode()
	await create_tween().tween_property(_dark, ^"modulate:a", 0.0, FADE).finished
	queue_free()
