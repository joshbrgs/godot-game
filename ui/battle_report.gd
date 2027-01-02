class_name BattleReport
extends PanelContainer
## After a battle: who won, who fell, who was taken prisoner, and what the field had to give. Goes by itself after a while. See [BattleSystem].

const SHOWN := 16.0
const FADES := 1.0
const WON := Color("ffd27a")
const LOST := Color("ff8a75")
const WIDTH := 284.0
## Names of arms and armour that are listed; of the others only how many there are.
const MOST_NAMES := 4

var _left := 0.0
var _title := Label.new()
var _ours := Label.new()
var _theirs := Label.new()
var _loot := Label.new()


func _init() -> void:
	theme_type_variation = &"Page"
	hide()


func setup(game: Match) -> void:
	game.battles.decided.connect(_on_decided)
	custom_minimum_size.x = WIDTH
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	position.y = 48.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rows := VBoxContainer.new()
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rows)
	_title.theme_type_variation = &"Title"
	_title.add_theme_font_size_override(&"font_size", 34)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_title)
	for line: Label in [_ours, _theirs, _loot]:
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size.x = WIDTH - 40.0
		line.add_theme_font_size_override(&"font_size", 14)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rows.add_child(line)
	_loot.add_theme_color_override(&"font_color", WON)


func _on_decided(player_id: int, report: Dictionary) -> void:
	if player_id != Match.LOCAL_PLAYER:
		return
	if report.fallen < BattleSystem.WORTH_TELLING:
		if CargoSystem.describe(report.loot):
			EventBus.tell(player_id, "From the fallen: %s" % loot_of(report.loot), EventBus.Weight.SMALL, &"fallen")
		return
	_title.text = "Victory" if report.won else "Nobody holds the field" if report.undecided else "The field is lost"
	_title.add_theme_color_override(&"font_color", WON if report.won else LOST)
	_ours.text = "You lost %s" % count(report.ours)
	_theirs.text = "They lost %s" % count(report.theirs)
	_loot.text = "From the fallen: %s" % loot_of(report.loot) if CargoSystem.describe(report.loot) else ""
	if report.get("captives", []):
		_loot.text += "%sPrisoners: %s" % ["\n" if CargoSystem.describe(report.loot) else "", ", ".join(report.captives)]
	_loot.visible = not CargoSystem.describe(report.loot).is_empty() or not report.get("captives", []).is_empty()
	_left = SHOWN
	modulate.a = 1.0
	reset_size()
	show()
	Audio.play(&"coins" if _loot.visible else &"click")


## For example "3 Archers, 1 Knight".
static func count(losses: Dictionary) -> String:
	var parts := PackedStringArray()
	for kind: String in losses:
		parts.append("%d × %s" % [losses[kind], kind])
	return ", ".join(parts) if parts else "nobody"


static func loot_of(haul: Dictionary) -> String:
	var gear: Array = haul.get("weapons", [])
	if gear.size() <= MOST_NAMES:
		return CargoSystem.describe(haul)
	var less := haul.duplicate()
	less.weapons = gear.slice(0, MOST_NAMES)
	return "%s and %d more" % [CargoSystem.describe(less), gear.size() - MOST_NAMES]


func _process(delta: float) -> void:
	if not visible:
		return
	_left -= delta
	modulate.a = clampf(_left / FADES, 0.0, 1.0)
	if _left <= 0.0:
		hide()
