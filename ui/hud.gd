extends CanvasLayer

const NOTICE_TIME := 2.5
const HELP_MOUSE := "Click/drag: select   Right-click: move/attack   F: attack-move   Shift: add/queue   B: build   R: rotate   X: stop   Del: demolish   Tab: army   WASD, Q/E, wheel: camera"
const HELP_GAMEPAD := "A: select (hold to paint)   X: move/attack   RT: attack-move   LT: add/queue   Y: build   D-pad: cycle/rotate/stop   LB: army   RB: on screen   B: cancel"

@export var game: Match
@export var controller: PlayerController

var _notice_left := 0.0

@onready var _help: Label = %Help
@onready var _info: Label = %Info
@onready var _notice: Label = %Notice
@onready var _build_bar: HBoxContainer = %BuildBar


func _ready() -> void:
	%PointerOverlay.controller = controller
	EventBus.selection_changed.connect(_on_selection_changed)
	EventBus.notice.connect(_on_notice)
	for data in game.buildings:
		var button := Button.new()
		button.text = data.display_name
		button.custom_minimum_size = Vector2(120, 48)
		# Gamepad buttons drive the world, never GUI focus.
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(controller.begin_placement.bind(data))
		_build_bar.add_child(button)
	_build_bar.hide()


func _process(delta: float) -> void:
	_help.text = HELP_GAMEPAD if controller.using_gamepad else HELP_MOUSE
	_info.text = _describe_selection()
	_notice_left -= delta
	if _notice_left <= 0.0:
		_notice.text = ""
	if controller.ghost.is_active() and controller.ghost.result != PlacementSystem.Result.OK:
		_notice.text = PlacementSystem.describe(controller.ghost.result)


func _describe_selection() -> String:
	if controller.ghost.is_active():
		return "Placing: %s" % controller.ghost.data.display_name
	var counts: Dictionary[String, int] = {}
	for item in controller.selection.items():
		var building := item.entity as Building
		var label: String
		if building:
			label = building.data.display_name
			if not building.is_complete():
				label += " (%d%%)" % (building.progress() * 100)
		else:
			label = (item.entity as Unit).data.display_name
		counts[label] = counts.get(label, 0) + 1
	var parts := PackedStringArray()
	for label in counts:
		parts.append("%d × %s" % [counts[label], label] if counts[label] > 1 else label)
	var only := controller.selection.items()
	if only.size() == 1:
		var health := game.entities.get_health(only[0].entity_id)
		if health:
			parts.append("%d / %d" % [ceili(health.current), health.maximum])
	return "   ".join(parts)


func _on_selection_changed(_selected: Array[Selectable]) -> void:
	_build_bar.visible = not controller.selection.unit_ids(true).is_empty()


func _on_notice(player_id: int, text: String) -> void:
	if player_id == Match.LOCAL_PLAYER:
		_notice.text = text
		_notice_left = NOTICE_TIME
