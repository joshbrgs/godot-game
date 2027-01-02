class_name Opening
extends Control
## How a new match on a large map begins: a few words in the dark, and then one is somebody on the road beside the
## wagons, until they come to where a keep could stand. Can be skipped at any time.

const LINE_TIME := 3.4
const FADE_IN := 3.0
const TITLE_AT := 3.5
const TITLE_TIME := 5.0
## The road is never longer than this, in seconds.
const LONGEST := 24.0
const BARS := 70.0
## By faction. What happened before.
const STORIES: Dictionary[StringName, String] = {
	&"empire": "The legions marched home, and home was gone.",
	&"vikingr": "The sea took the longships. The winter took the hall.",
	&"elves": "The glades burned for nine days.",
	&"dwarves": "The deep gates are shut behind us, and the key is lost.",
	&"orcs": "The clans broke at the last moot. Ours walked away.",
	&"goblins": "The tunnels flooded. Somebody dug too far.",
}

signal over

var _game: Realm
var _controller: PlayerController
var _dark := ColorRect.new()
var _words := Label.new()
var _title := VBoxContainer.new()
var _hint := Label.new()
var _bars: Array[ColorRect] = []
var _skipped := false
## While there are only words, and the controller waits.
var _telling := true


func setup(game: Realm, controller: PlayerController) -> void:
	_game = game
	_controller = controller
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for preset: LayoutPreset in [PRESET_TOP_WIDE, PRESET_BOTTOM_WIDE]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		add_child(bar)
		bar.set_anchors_and_offsets_preset(preset)
		bar.custom_minimum_size.y = BARS
		bar.grow_vertical = Control.GROW_DIRECTION_END if preset == PRESET_TOP_WIDE else Control.GROW_DIRECTION_BEGIN
		_bars.append(bar)
	add_child(_title)
	for line: Array in [["Skarnhold", 76, Color.WHITE], ["Somewhere in these hills is room for a keep", 22, Color(1, 1, 1, 0.8)]]:
		var label := Label.new()
		label.text = line[0]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if _title.get_child_count() == 0:
			label.theme_type_variation = &"Heading"
		label.add_theme_font_size_override(&"font_size", line[1])
		label.modulate = line[2]
		label.add_theme_constant_override(&"outline_size", 10)
		label.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.55))
		_title.add_child(label)
	_title.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_title.grow_vertical = Control.GROW_DIRECTION_BOTH
	_title.set_anchors_and_offsets_preset(PRESET_CENTER)
	_title.modulate.a = 0.0
	_dark.color = Color.BLACK
	add_child(_dark)
	_dark.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_words.add_theme_font_size_override(&"font_size", 28)
	_words.modulate.a = 0.0
	add_child(_words)
	_words.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.modulate = Color(1, 1, 1, 0.5)
	add_child(_hint)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT, PRESET_MODE_MINSIZE, 22)
	_play()


## Nobody is left frozen if the match ends in the middle of it.
func _exit_tree() -> void:
	if _telling:
		get_tree().paused = false


func _process(_delta: float) -> void:
	_hint.text = "A: skip" if _controller.using_gamepad else "Space: skip"
	if Input.is_action_just_pressed(&"ui_accept") and (_telling or not _controller.menu_open): # Not in the pause menu.
		_skipped = true


func _play() -> void:
	_controller.menu_open = true # Nothing else listens until one can see.
	var captain := _controller.captain
	if _game.free_folk >= 0:
		await _wake_up_alone(captain)
		return
	var wagon := await _game.come_by_road()
	var own := _game.entities.units_of(Match.LOCAL_PLAYER).filter(func(u: Unit) -> bool: return u.data.can_be_led())
	if wagon and own:
		captain.guide = wagon
		captain.take_over(own[0])
		await get_tree().create_timer(0.3).timeout
		get_tree().paused = true
		var faction := _game.faction_of(Match.LOCAL_PLAYER)
		for line: String in [STORIES.get(faction.id if faction else &"", "The old hall is gone."), "What is left of us fits on three wagons."]:
			await _say(line)
		get_tree().paused = false
	_telling = false
	_controller.menu_open = false
	if wagon and own:
		_game.set_out()
		_game.commands.submit(CallCommand.new(Match.LOCAL_PLAYER, captain.unit_id, CallCommand.Call.FOLLOW)) # The others come along.
		await _walk(wagon)
	captain.guide = null
	_leave()


func _leave() -> void:
	_dark.hide()
	_hint.hide()
	_words.hide()
	over.emit()
	var tween := create_tween().set_parallel()
	tween.tween_property(_title, ^"modulate:a", 0.0, 0.4)
	for bar in _bars:
		tween.tween_property(bar, ^"modulate:a", 0.0, 0.8)
	await tween.finished
	queue_free()


## The long way: nobody else, no wagons, and no hurry.
func _wake_up_alone(captain: Captain) -> void:
	while _game.wanderer.unit() == null:
		await get_tree().process_frame
	captain.take_over(_game.wanderer.unit())
	(_title.get_child(1) as Label).text = "Everybody begins as nobody"
	await get_tree().create_timer(0.3).timeout
	get_tree().paused = true
	var faction := _game.faction_of(Match.LOCAL_PLAYER)
	for line: String in [STORIES.get(faction.id if faction else &"", "The old hall is gone."), "You have a sword, a few coins and two good hands.\nThere is smoke beyond the trees. Somebody lives there."]:
		await _say(line)
	get_tree().paused = false
	_telling = false
	_controller.menu_open = false
	var time := 0.0
	while time < TITLE_AT + TITLE_TIME and not _skipped:
		_dark.modulate.a = 1.0 - smoothstep(0.0, FADE_IN, time)
		_title.modulate.a = smoothstep(TITLE_AT, TITLE_AT + 1.2, time) * (1.0 - smoothstep(TITLE_AT + TITLE_TIME - 1.2, TITLE_AT + TITLE_TIME, time))
		await get_tree().process_frame
		if not get_tree().paused:
			time += get_process_delta_time()
	_leave()


func _say(line: String) -> void:
	_words.text = line
	var time := 0.0
	while time < LINE_TIME and not _skipped:
		_words.modulate.a = smoothstep(0.0, 0.7, time) * (1.0 - smoothstep(LINE_TIME - 0.7, LINE_TIME, time))
		await get_tree().process_frame
		time += get_process_delta_time()
	_words.modulate.a = 0.0


## Until the wagon is there.
func _walk(wagon: Unit) -> void:
	var time := 0.0
	while time < LONGEST and not _skipped and is_instance_valid(wagon) and _controller.captain.unit():
		_dark.modulate.a = 1.0 - smoothstep(0.0, FADE_IN, time)
		_title.modulate.a = smoothstep(TITLE_AT, TITLE_AT + 1.2, time) * (1.0 - smoothstep(TITLE_AT + TITLE_TIME - 1.2, TITLE_AT + TITLE_TIME, time))
		if time > 2.0 and wagon.is_idle():
			return
		await get_tree().process_frame
		if not get_tree().paused:
			time += get_process_delta_time()
