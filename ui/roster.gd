class_name Roster
extends VBoxContainer
## The soldiers of one squad by name and rank, in the bottom left corner: one's own in first person, or the only
## one selected.

const GAP := 12.0
const YOU := Color("ffe3a0")

var game: Match
var controller: PlayerController

var _lines: Array[Label] = []
var _shown := ""


func setup(p_game: Match, p_controller: PlayerController) -> void:
	game = p_game
	controller = p_controller


func _process(_delta: float) -> void:
	var unit := _whose() if game else null
	visible = unit != null
	if not visible:
		return
	# Above the map, if that is there.
	offset_bottom = -GAP - (0.0 if controller.captain.is_active() else 216.0)
	unit.squad.introduce(game.faction_of(unit.owner_id))
	var now := "%d %d %d %.0f %s" % [unit.entity_id, unit.squad.alive, unit.squad.rank, unit.squad.experience, controller.captain.is_active()]
	if now == _shown:
		return
	_shown = now
	while _lines.size() < unit.squad.size:
		var line := Label.new()
		line.add_theme_font_size_override(&"font_size", 15)
		line.add_theme_constant_override(&"outline_size", 6)
		line.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.8))
		line.add_theme_constant_override(&"line_spacing", 0)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(line)
		_lines.append(line)
	for i in _lines.size():
		_lines[i].visible = i < unit.squad.alive
		if _lines[i].visible:
			var you := i == 0 and controller.captain.is_active()
			_lines[i].text = "%s %s%s" % [Squad.RANKS[unit.squad.rank_of(i)], unit.squad.names[i], "  (you)" if you else ""]
			_lines[i].modulate = YOU if i == 0 else Color.WHITE
	reset_size.call_deferred()


## Null if there is nobody to show.
func _whose() -> Unit:
	if controller.captain.is_active():
		return controller.captain.unit()
	var ids := controller.selection.unit_ids()
	var unit := game.entities.get_unit(ids[0]) if ids.size() == 1 else null
	return unit if unit and unit.data.can_sneak() and unit.data.attack else null
