class_name JobsPanel
extends PanelContainer
## Above the build bar: how many workers have each job, with buttons to put a free one on it or take one off it, and
## how many are free to build what is planned. See [Jobs].

const FREE := Color("ffd27a")

var _game: Match
var _counts: Array[Label] = []
var _free := Label.new()
var _plans := Label.new()


func _ready() -> void:
	set_process(false)


func setup(game: Match, _controller: PlayerController) -> void:
	_game = game
	mouse_filter = Control.MOUSE_FILTER_STOP
	var rows := VBoxContainer.new()
	add_child(rows)
	var heading := HBoxContainer.new()
	rows.add_child(heading)
	_free.add_theme_font_size_override(&"font_size", 13)
	_free.tooltip_text = "Workers without a job put up what is planned, the first planned first"
	_free.mouse_filter = Control.MOUSE_FILTER_PASS
	heading.add_child(_free)
	_plans.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_plans.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_plans.add_theme_font_size_override(&"font_size", 13)
	heading.add_child(_plans)
	var grid := GridContainer.new()
	grid.columns = 8
	rows.add_child(grid)
	for job in Jobs.NAMES.size():
		var name_label := Label.new()
		name_label.text = Jobs.NAMES[job]
		name_label.tooltip_text = Jobs.TIPS[job]
		name_label.mouse_filter = Control.MOUSE_FILTER_PASS
		name_label.add_theme_font_size_override(&"font_size", 13)
		grid.add_child(name_label)
		var count := Label.new()
		count.custom_minimum_size.x = 22
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count.add_theme_font_size_override(&"font_size", 13)
		grid.add_child(count)
		_counts.append(count)
		var less := _button("−", "Take a worker off: they are free to build")
		less.pressed.connect(_change.bind(job, false))
		grid.add_child(less)
		var more := _button("+", "Put a free worker on it")
		more.pressed.connect(_change.bind(job, true))
		grid.add_child(more)
	set_process(true)


func _process(_delta: float) -> void:
	if Engine.get_process_frames() % 10 != 0:
		return
	for job in _counts.size():
		_counts[job].text = "%d" % Jobs.count(_game, Match.LOCAL_PLAYER, job as Jobs.Job)
	var free := Jobs.free_workers(_game, Match.LOCAL_PLAYER).size()
	_free.text = "Free %d" % free
	_free.self_modulate = FREE if free > 0 else Color.WHITE
	var plans := FreeHands.plans(_game, Match.LOCAL_PLAYER).size()
	_plans.text = "%d planned" % plans if plans else ""


func _change(job: int, adds: bool) -> void:
	_game.commands.submit(JobCommand.new(Match.LOCAL_PLAYER, job as Jobs.Job, adds))
	Audio.play(&"order")


func _button(text: String, tip: String) -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tip
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override(&"font_size", 13)
	return button
