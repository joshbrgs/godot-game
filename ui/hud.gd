extends CanvasLayer

const NOTICE_TIME := 2.5
const HELP_MOUSE := "Click/drag: select   Right-click: move/attack/gather   F: attack-move   Shift: add/queue   B: build/train/upgrade   [ ]: choose   R: rotate   X: stop/cancel   Del: demolish   T: upgrades   Tab: army   H: home   Esc: menu   WASD, Q/E, wheel: camera"
const HELP_GAMEPAD := "A: select (hold to paint)   X: move/attack/gather   RT: attack-move   LT: add/queue   Y: build/train/upgrade   D-pad: choose/rotate/stop   LB: army   RB: on screen   Right stick: upgrades   Left stick: home   Start: menu   B: cancel"

@export var game: Match
@export var controller: PlayerController

var _notice_left := 0.0
## What the bar offers now, one per button: [BuildingData], [UnitData], [BuildingTier] or [Technology].
var _options: Array[Resource] = []

@onready var _help: Label = %Help
@onready var _info: Label = %Info
@onready var _notice: Label = %Notice
@onready var _build_bar: HBoxContainer = %BuildBar
@onready var _result: Label = %Result
@onready var _gold: Label = %Gold
@onready var _wood: Label = %Wood
@onready var _workers: Label = %Workers
@onready var _essence: Label = %Essence
@onready var _population: Label = %Population


func _ready() -> void:
	%PointerOverlay.controller = controller
	%PauseMenu.controller = controller
	controller.menu_requested.connect(%PauseMenu.open)
	EventBus.selection_changed.connect(_on_selection_changed)
	EventBus.notice.connect(_on_notice)
	EventBus.match_ended.connect(_on_match_ended)
	%UpgradesButton.pressed.connect(%UpgradePanel.toggle)
	# The match is this node's parent, so its own nodes are ready only after this one.
	game.ready.connect(%UpgradePanel.setup.bind(game, controller))
	game.ready.connect(%Minimap.setup.bind(game, controller))
	_rebuild_bar()


func _process(delta: float) -> void:
	_help.text = HELP_GAMEPAD if controller.using_gamepad else HELP_MOUSE
	_info.text = _describe_selection()
	_update_resources()
	_update_workers()
	_update_bar()
	_notice_left -= delta
	if _notice_left <= 0.0:
		_notice.text = ""
	if controller.ghost.is_active() and controller.ghost.result != PlacementSystem.Result.OK:
		_notice.text = PlacementSystem.describe(controller.ghost.result)


func _describe_selection() -> String:
	if controller.ghost.is_active():
		return _describe_placement()
	var counts: Dictionary[String, int] = {}
	for item in controller.selection.items():
		var building := item.entity as Building
		var label: String
		if building:
			label = building.title() if building.is_in_view() else building.data.display_name
			if building.is_in_view() and not building.is_complete():
				label += " (%d%%)" % (building.progress() * 100)
		else:
			label = (item.entity as Unit).data.display_name
			var squad := (item.entity as Unit).squad
			if squad.rank > 0:
				label += " (%s)" % squad.rank_name()
		counts[label] = counts.get(label, 0) + 1
	var parts := PackedStringArray()
	for label in counts:
		parts.append("%d × %s" % [counts[label], label] if counts[label] > 1 else label)
	var only := controller.selection.items()
	if only.size() == 1:
		var building := only[0].entity as Building
		var health := game.entities.get_health(only[0].entity_id)
		if building and building.data.capturable and building.owner_id != Match.LOCAL_PLAYER:
			parts.append("Beat its guards, then stay next to it to take it")
		elif health and (building == null or building.is_in_view()):
			parts.append("%d / %d" % [ceili(health.current - 0.01), ceili(health.maximum - 0.01)])
			var unit := only[0].entity as Unit
			if unit and unit.data.scales_walls and unit.owner_id == Match.LOCAL_PLAYER:
				parts.append("Send it to an enemy wall, and others can climb over")
			if unit and unit.squad.size > 1:
				parts.append("%d of %d soldiers" % [unit.squad.alive, unit.squad.size])
		if building and building.owner_id == Match.LOCAL_PLAYER and building.producer.queue():
			parts.append("Training %s %d%% (%d queued)" % [building.producer.queue()[0].display_name,
					building.producer.progress() * 100, building.producer.queue().size()])
		if building and building.owner_id == Match.LOCAL_PLAYER and building.upgrader.is_working():
			parts.append("Working on %s: %d%%" % [
					building.upgrader.project.display_name, building.upgrader.progress() * 100])
	return "   ".join(parts)


func _on_selection_changed(_selected: Array[Selectable]) -> void:
	_rebuild_bar()


## Workers offer buildings; otherwise, selected buildings offer units and upgrades.
func _wanted_options() -> Array[Resource]:
	var wanted: Array[Resource] = []
	if not controller.selection.unit_ids(true).is_empty():
		wanted.assign(game.buildings)
	else:
		wanted.assign(controller.building_options())
	return wanted


func _rebuild_bar() -> void:
	_options = _wanted_options()
	for old in _build_bar.get_children():
		_build_bar.remove_child(old)
		old.queue_free()
	for option in _options:
		var button := Button.new()
		var action := "Upgrade: " if option is BuildingTier else "Add: " if option is Technology else ""
		button.text = "%s%s\n%s" % [action, option.display_name, option.cost.describe().replace(", ", "\n") if option.cost else "free"]
		button.custom_minimum_size = Vector2(120, 84)
		button.add_theme_font_size_override(&"font_size", 15)
		# Gamepad buttons drive the world, never GUI focus.
		button.focus_mode = Control.FOCUS_NONE
		if option is BuildingData:
			button.pressed.connect(controller.begin_placement.bind(option))
		else:
			button.pressed.connect(controller.choose.bind(option))
		_build_bar.add_child(button)


func _update_bar() -> void:
	if _options != _wanted_options(): # E.g. a selected barracks was just finished.
		_rebuild_bar()
	var account := game.economy.account(Match.LOCAL_PLAYER)
	var highlighted: Resource = controller.ghost.data if controller.ghost.is_active() else controller.highlighted_option()
	for i in _options.size():
		var button: Button = _build_bar.get_child(i)
		button.disabled = not account.can_afford(_options[i].cost)
		button.modulate = Color(1.0, 0.9, 0.55) if _options[i] == highlighted else Color.WHITE


func _update_resources() -> void:
	var account := game.economy.account(Match.LOCAL_PLAYER)
	_gold.text = "Gold %d (+%.1f/s)" % [account.gold, account.gold_income]
	_wood.text = "Wood %d" % account.wood
	_essence.text = "Essence %d (+%.1f/s)" % [account.essence, account.essence_income]
	_population.text = "Population %d / %d" % [
		game.economy.population(Match.LOCAL_PLAYER), game.economy.population_cap(Match.LOCAL_PLAYER)]


func _update_workers() -> void:
	var idle := 0
	for unit in game.entities.all_units():
		idle += int(unit.owner_id == Match.LOCAL_PLAYER and unit.data.can_build() and unit.is_idle())
	_workers.text = "Workers %d / %d" % [
		game.economy.worker_count(Match.LOCAL_PLAYER), game.economy.worker_limit(Match.LOCAL_PLAYER)]
	if idle > 0:
		_workers.text += " (%d idle)" % idle


func _describe_placement() -> String:
	var data := controller.ghost.data
	var text := "Placing: %s" % data.display_name
	if data.is_wall:
		var sections := controller.ghost.good_sections(game, Match.LOCAL_PLAYER)
		return text + ("   %d sections, %d wood" % [sections, sections * data.cost.wood]
				if controller.ghost.is_drawing() else "   Hold and drag to draw a wall")
	if data.income > 0.0:
		var area := game.placement.cells_to_world(controller.ghost.cells)
		var site := game.economy.site_in(data, area)
		text += "   +%.1f %s/s on %s" % [
			game.economy.income_at(data, area, Match.LOCAL_PLAYER),
			"gold" if data.income_kind == ResourceSite.Kind.GOLD else "essence",
			ResourceSite.NAMES[site.kind] if site else "open ground"]
	return text


func _on_match_ended(winner: int) -> void:
	_result.show()
	var button := "Start" if controller.using_gamepad else "Esc"
	match winner:
		Match.LOCAL_PLAYER: _result.text = "Victory"
		VictorySystem.DRAW: _result.text = "Draw"
		_: _result.text = "Defeat"
	_result.text += "\nPress %s for the menu" % button


func _on_notice(player_id: int, text: String) -> void:
	if player_id == Match.LOCAL_PLAYER:
		_notice.text = text
		_notice_left = NOTICE_TIME
