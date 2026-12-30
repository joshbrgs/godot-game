class_name UpgradePanel
extends BookPage
## The upgrade tree of one building: a row for each tier, starting with the tier itself.
## The one that is pointed at is explained below. Tabs lead to the player's other kinds of buildings.

const BUTTON_SIZE := Vector2(152, 64)
const DONE_COLOR := Color(0.6, 1.0, 0.6)
const ACTIVE_COLOR := Color(1.0, 0.9, 0.55)
const LOCKED_COLOR := Color(0.55, 0.55, 0.6)
const BUSY_COLOR := Color(0.78, 0.78, 0.8)

var _building_id := 0
var _buttons: Dictionary[Technology, Button] = {}
## Row by row; the first belongs to the building as it was built.
var _tier_buttons: Array[Button] = []
var _tabs_shown: Array[StringName] = []

var _kind_tabs := HBoxContainer.new()
var _tiers := VBoxContainer.new()
var _lines := Control.new()
var _explained: Label


func _init() -> void:
	title = "Upgrades"
	action = &"skills"
	is_in_person = false


func _ready() -> void:
	super()
	_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lines.draw.connect(_draw_lines)
	_page.add_child(_lines)
	_page.move_child(_lines, 0)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override(&"separation", 18)
	_columns.add_child(column)
	_kind_tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	_kind_tabs.add_theme_constant_override(&"separation", 8)
	column.add_child(_kind_tabs)
	_tiers.add_theme_constant_override(&"separation", 24)
	_tiers.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_tiers.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_tiers)
	_explained = _label(column, "", &"Quiet")
	_explained.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_explained.custom_minimum_size.y = 46.0


## On the selected building, or else on a keep, or whatever there is.
func _opened() -> void:
	var selected := controller.selected_buildings().filter(_has_tree)
	var building: Building = selected[0] if selected else _find(&"keep")
	if building == null and _own_buildings():
		building = _own_buildings()[0]
	_building_id = 0
	if building:
		_show_building(building)
	else:
		_clear(_kind_tabs)
		_clear(_tiers)
		_buttons.clear()
		_tier_buttons.clear()


func _refresh() -> void:
	var building := game.entities.get_building(_building_id)
	if building == null or building.owner_id != Match.LOCAL_PLAYER:
		if _building_id: # Lost it.
			_opened()
		_lines.queue_redraw()
		_explained.text = "" if _building_id else "Nothing to upgrade yet: finish a keep first"
		return
	if _kinds() != _tabs_shown:
		_rebuild_tabs(building)
	for technology in _buttons:
		_refresh_step(_buttons[technology], building, technology)
	for i in _tier_buttons.size():
		_refresh_tier(_tier_buttons[i], building, i + 1)
	_lines.queue_redraw()
	_explain(building)


func _explain(building: Building) -> void:
	_explained.text = ""
	var faction := game.faction_of(Match.LOCAL_PLAYER)
	for technology in _buttons:
		if _buttons[technology].is_hovered() or _buttons[technology].has_focus():
			var more := game.research.craft(Match.LOCAL_PLAYER, technology)
			_explained.text = "%s  (%s)" % [faction.wording(technology.description) if faction else technology.description,
					"for all you own" if technology.shared else "for this building"]
			if more > 0.0:
				_explained.text += "  Your smiths get %d%% more out of it" % roundi(more * 100)
	for i in range(1, _tier_buttons.size()):
		if _tier_buttons[i].is_hovered() or _tier_buttons[i].has_focus():
			_explained.text = Describe.tier(building.data.upgrades[i - 1], faction)


func _show_building(building: Building) -> void:
	_building_id = building.entity_id
	_rebuild_tabs(building)
	_clear(_tiers)
	_buttons.clear()
	_tier_buttons.clear()
	var tree := game.research.tree(building.data.id, Match.LOCAL_PLAYER)
	for tier in range(1, building.data.upgrades.size() + 2):
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 10)
		_tiers.add_child(row)
		var tier_button := _add_button(row)
		tier_button.pressed.connect(func() -> void:
			game.commands.submit(UpgradeCommand.new(Match.LOCAL_PLAYER, _building_id)))
		_tier_buttons.append(tier_button)
		row.add_child(VSeparator.new())
		for technology in tree:
			if technology.tier == tier:
				var button := _add_button(row)
				button.pressed.connect(func() -> void:
					game.commands.submit(ResearchCommand.new(Match.LOCAL_PLAYER, _building_id, technology.id)))
				_buttons[technology] = button
	if controller.using_gamepad:
		(_buttons.values()[0] if _buttons else _tier_buttons[-1]).grab_focus()


func _rebuild_tabs(building: Building) -> void:
	_clear(_kind_tabs)
	_tabs_shown = _kinds()
	for id in _tabs_shown:
		var tab := Button.new()
		tab.text = game.get_building_data(id).display_name
		tab.toggle_mode = true
		tab.button_pressed = id == building.data.id
		tab.add_theme_font_size_override(&"font_size", 15)
		tab.pressed.connect(func() -> void:
			var other: Building = building if id == building.data.id else _find(id)
			if other:
				_show_building(other))
		_kind_tabs.add_child(tab)


## Kinds of buildings with an upgrade tree that the player has.
func _kinds() -> Array[StringName]:
	var kinds: Array[StringName] = []
	for building in _own_buildings():
		if building.data.id not in kinds:
			kinds.append(building.data.id)
	return kinds


func _own_buildings() -> Array[Building]:
	return game.entities.all_buildings().filter(func(b: Building) -> bool:
		return b.owner_id == Match.LOCAL_PLAYER and b.is_complete() and _has_tree(b))


func _has_tree(building: Building) -> bool:
	return not building.data.upgrades.is_empty() or not game.research.tree(building.data.id, Match.LOCAL_PLAYER).is_empty()


func _find(id: StringName) -> Building:
	for building in _own_buildings():
		if building.data.id == id:
			return building
	return null


func _add_button(row: HBoxContainer) -> Button:
	var button := Button.new()
	button.custom_minimum_size = BUTTON_SIZE
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.add_theme_font_size_override(&"font_size", 14)
	row.add_child(button)
	return button


func _refresh_step(button: Button, building: Building, technology: Technology) -> void:
	var research := game.research
	var note := technology.cost.describe()
	var color := Color.WHITE
	match research.status(building, technology):
		ResearchSystem.Status.DONE:
			note = "Done"
			color = DONE_COLOR
		ResearchSystem.Status.ACTIVE:
			note = "In progress: %d%%" % (building.upgrader.progress() * 100)
			color = ACTIVE_COLOR
		ResearchSystem.Status.LOCKED:
			note = "Needs %s" % research.missing(building, technology)
			color = LOCKED_COLOR
		ResearchSystem.Status.BUSY:
			color = BUSY_COLOR
	button.text = "%s
%s" % [technology.display_name, note]
	button.modulate = color


func _refresh_tier(button: Button, building: Building, tier: int) -> void:
	var upgrader := building.upgrader
	var step: BuildingTier = building.data.upgrades[tier - 2] if tier > 1 else null
	var note := "Built"
	var color := DONE_COLOR
	if tier > upgrader.tier:
		note = step.cost.describe()
		color = Color.WHITE
		if tier == upgrader.tier + 1 and upgrader.is_upgrading():
			note = "In progress: %d%%" % (upgrader.progress() * 100)
			color = ACTIVE_COLOR
		elif tier > upgrader.tier + 1:
			color = LOCKED_COLOR
		elif game.economy.base_tier(Match.LOCAL_PLAYER) < step.base_tier:
			note = "Needs %s" % game.economy.base_tier_name(step.base_tier)
			color = LOCKED_COLOR
		elif upgrader.is_working():
			color = BUSY_COLOR
	button.text = "%s\n%s" % [step.display_name if step else building.data.display_name, note]
	button.modulate = color


func _draw_lines() -> void:
	for technology in _buttons:
		for id in technology.requires:
			var from := _buttons[game.research.get_technology(id)].get_global_rect()
			var to := _buttons[technology].get_global_rect()
			# Within a row, from side to side; otherwise from bottom to top.
			var same_row := is_equal_approx(from.position.y, to.position.y)
			var start := Vector2(from.end.x, from.get_center().y) if same_row else Vector2(from.get_center().x, from.end.y)
			var end := Vector2(to.position.x, to.get_center().y) if same_row else Vector2(to.get_center().x, to.position.y)
			_lines.draw_line(start - _lines.global_position, end - _lines.global_position,
					Color(0.8, 0.8, 0.7, 0.7), 2.0)
