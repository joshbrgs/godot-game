class_name SkillTreePanel
extends Control
## Shows all technologies, one column per tree, and starts research.

const TITLES: Dictionary[Technology.Branch, String] = {
	Technology.Branch.ARMY: "Army",
	Technology.Branch.ECONOMY: "Economy",
	Technology.Branch.BUILDINGS: "Buildings",
}
const BUTTON_SIZE := Vector2(186, 112)
const DONE_COLOR := Color(0.6, 1.0, 0.6)
const ACTIVE_COLOR := Color(1.0, 0.9, 0.55)
const LOCKED_COLOR := Color(0.55, 0.55, 0.6)

var game: Match
var controller: PlayerController

var _buttons: Dictionary[Technology, Button] = {}

@onready var _columns: HBoxContainer = %Columns
@onready var _lines: Control = %Lines


func setup(p_game: Match, p_controller: PlayerController) -> void:
	game = p_game
	controller = p_controller
	for tree in TITLES:
		_add_tree(tree)
	_lines.draw.connect(_draw_lines)
	hide()


func toggle() -> void:
	if controller.menu_open and not visible:
		return
	visible = not visible
	controller.menu_open = visible
	if visible and controller.using_gamepad:
		_buttons.values()[0].grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"skills") or (visible and event.is_action_pressed(&"cancel")):
		toggle()
		get_viewport().set_input_as_handled()


## A click beside the panel closes it.
func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button and button.pressed:
		toggle()
		accept_event()


func _process(_delta: float) -> void:
	if not visible:
		return
	for technology in _buttons:
		_refresh(_buttons[technology], technology)
	_lines.queue_redraw()


func _add_tree(tree: Technology.Branch) -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 26)
	_columns.add_child(column)
	var title := Label.new()
	title.text = TITLES[tree]
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override(&"font_size", 24)
	column.add_child(title)
	var rows: Array[HBoxContainer] = []
	for technology in game.research.technologies:
		if technology.branch != tree:
			continue
		while rows.size() <= game.research.depth(technology):
			var row := HBoxContainer.new()
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row.add_theme_constant_override(&"separation", 10)
			column.add_child(row)
			rows.append(row)
		var button := Button.new()
		button.custom_minimum_size = BUTTON_SIZE
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.add_theme_font_size_override(&"font_size", 14)
		button.pressed.connect(func() -> void:
			game.commands.submit(ResearchCommand.new(Match.LOCAL_PLAYER, technology.id)))
		rows[game.research.depth(technology)].add_child(button)
		_buttons[technology] = button


func _refresh(button: Button, technology: Technology) -> void:
	var research := game.research
	var note := technology.cost.describe()
	var color := Color.WHITE
	match research.status(Match.LOCAL_PLAYER, technology):
		ResearchSystem.Status.DONE:
			note = "Researched"
			color = DONE_COLOR
		ResearchSystem.Status.ACTIVE:
			note = "Researching: %d%%" % (research.progress(Match.LOCAL_PLAYER, technology.branch) * 100)
			color = ACTIVE_COLOR
		ResearchSystem.Status.LOCKED:
			note = "Needs %s" % research.missing(Match.LOCAL_PLAYER, technology)
			color = LOCKED_COLOR
		ResearchSystem.Status.BUSY:
			color = LOCKED_COLOR.lerp(Color.WHITE, 0.5)
	button.text = "%s\n%s\n%s" % [technology.display_name, technology.description, note]
	button.modulate = color


func _draw_lines() -> void:
	for technology in _buttons:
		for id in technology.requires:
			var from := _buttons[game.research.get_technology(id)].get_global_rect()
			var to := _buttons[technology].get_global_rect()
			_lines.draw_line(
					Vector2(from.get_center().x, from.end.y) - _lines.global_position,
					Vector2(to.get_center().x, to.position.y) - _lines.global_position,
					Color(0.8, 0.8, 0.7, 0.7), 2.0)
