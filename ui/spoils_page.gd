class_name SpoilsPage
extends BookPage
## Prisoners, those that one holds and those of one's own whom others hold, and the trophies that hang in the hall.
## See [PrisonSystem] and [TrophySystem].

var _chosen := 0
var _made_for := []
var _room: Label
var _held: VBoxContainer
var _lost_heading: Label
var _lost: VBoxContainer
var _rows_by_id: Dictionary[int, Button] = {}
var _name: Label
var _text: Label
var _acts: Dictionary[CaptivesCommand.Act, Button] = {}
var _trophies: Label
var _pride: Label


func _init() -> void:
	title = "Spoils"


func _ready() -> void:
	super()
	var left := _column(_columns, "Your prisoners", 370.0)
	_room = _label(left, "", &"Quiet")
	_held = _list(left, 210.0)
	_lost_heading = _label(left, "Held by others", &"Heading")
	_lost_heading.add_theme_font_size_override(&"font_size", 20)
	_lost = _list(left, 110.0)

	var middle := _column(_columns, "", 350.0)
	_name = middle.get_child(0)
	_text = _label(middle, "", &"Quiet")
	_text.custom_minimum_size.y = 92.0
	for act: CaptivesCommand.Act in [CaptivesCommand.Act.RANSOM, CaptivesCommand.Act.SWAY, CaptivesCommand.Act.FREE, CaptivesCommand.Act.EXECUTE, CaptivesCommand.Act.PAY, CaptivesCommand.Act.REFUSE]:
		var button := _row(middle, null, "")
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.pressed.connect(func() -> void: game.commands.submit(CaptivesCommand.new(Match.LOCAL_PLAYER, _chosen, act)))
		_acts[act] = button
	_acts[CaptivesCommand.Act.FREE].text = "Let them go"
	_acts[CaptivesCommand.Act.FREE].tooltip_text = "They go home. Your name for mercy grows, honourable lords like it, and their ruler will remember"
	_acts[CaptivesCommand.Act.EXECUTE].text = "Have them killed"
	_acts[CaptivesCommand.Act.EXECUTE].tooltip_text = "You will be feared for it. Honourable lords take it badly, cruel peoples think well of it, and their ruler won't forget"
	_acts[CaptivesCommand.Act.REFUSE].text = "Refuse"

	var right := _column(_columns, "Trophies in your hall", 300.0)
	_trophies = _label(right, "", &"")
	_pride = _label(right, "", &"Quiet")


func _list(parent: Container, high: float) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.custom_minimum_size.y = high
	parent.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	return rows


func _opened() -> void:
	_made_for = []


func _refresh() -> void:
	var me := Match.LOCAL_PLAYER
	var held := game.prison.of(me)
	var lost := game.prison.lost_by(me)
	var ids := (held + lost).map(func(c: Captives) -> int: return c.id)
	if ids != _made_for:
		_made_for = ids
		if _chosen not in ids:
			_chosen = ids[0] if ids else 0
			for captives in lost:
				if game.prison.is_asked(captives):
					_chosen = captives.id
		_rows_by_id.clear()
		_fill(_held, held)
		_fill(_lost, lost)
	_room.text = "Room for %d, %d taken. They eat with your people" % [game.prison.capacity(me), game.prison.count_of(me)] if held \
			else "Nobody yet. Some of those who fall in a battle that you win are only wounded, and are brought to your keep"
	_lost_heading.visible = not lost.is_empty()
	for id in _rows_by_id:
		_rows_by_id[id].self_modulate = CHOSEN if id == _chosen else Color.WHITE
	_show(game.prison.find(_chosen))
	var won := game.trophies.of_player(me)
	_trophies.text = "\n".join(won.map(func(t: TrophySystem.Trophy) -> String: return DiplomacySystem.at_start(game.trophies.describe(t)))) if won \
			else "The walls are bare"
	_pride.text = "Your lords are prouder to serve you: %+d to where their mood settles. Whoever takes a keep of yours takes its share of them" % game.trophies.pride(me) if won \
			else "Kill great monsters, and take the keeps of other kingdoms. What is left of them hangs in your great hall, and makes your lords proud"


func _fill(list: VBoxContainer, some: Array[Captives]) -> void:
	_clear(list)
	for captives in some:
		var type := game.get_unit_data(captives.kind)
		var other := captives.owner_id if captives.captor == Match.LOCAL_PLAYER else captives.captor
		var row := _row(list, type.icon if type else null, "%s, %s" % [game.prison.title_of(captives), "of no lord" if other == game.neutral
				else ("of %s" if captives.captor == Match.LOCAL_PLAYER else "held by %s") % game.diplomacy.name_of(other)])
		row.pressed.connect(func() -> void: _chosen = captives.id)
		row.focus_entered.connect(func() -> void: _chosen = captives.id)
		_rows_by_id[captives.id] = row


func _show(captives: Captives) -> void:
	var prison := game.prison
	var is_mine := captives != null and captives.captor == Match.LOCAL_PLAYER
	var is_asked := captives != null and prison.is_asked(captives)
	for act in _acts:
		_acts[act].visible = captives != null and (is_asked and not is_mine if act in [CaptivesCommand.Act.PAY, CaptivesCommand.Act.REFUSE] else is_mine)
	_name.text = prison.title_of(captives) if captives else ""
	_text.text = ""
	if captives == null:
		return
	var lines := PackedStringArray()
	if captives.is_lord():
		lines.append("A lord, %s. %s" % [Squad.RANKS[captives.rank], CourtSystem.NATURES[captives.lord.get("nature", 0)]])
	lines.append("Taken %s ago" % DiplomacySystem.describe_days((game.time_played - captives.since) / DayNight.DAY_LENGTH))
	if not is_mine:
		lines.append("They want %d gold for %s" % [prison.ransom_for(captives), "him" if captives.is_lord() else "them"] if is_asked else "Nobody has asked for anything yet")
		_acts[CaptivesCommand.Act.PAY].text = "Pay %d gold" % prison.ransom_for(captives)
		_acts[CaptivesCommand.Act.PAY].disabled = game.economy.account(Match.LOCAL_PLAYER).gold < prison.ransom_for(captives)
	else:
		var ransom := prison.ransom_trouble(captives)
		var sway := prison.sway_trouble(captives)
		for each: Array in [[CaptivesCommand.Act.RANSOM, ransom, "Ask for a ransom   %d gold" % prison.ransom_for(captives), "Their ruler pays, or doesn't. Then they go home"],
				[CaptivesCommand.Act.SWAY, sway, "Win them over   %d gold" % prison.price_to_sway(captives), "They fight for you from now on"]]:
			_acts[each[0]].disabled = each[1] != ""
			_acts[each[0]].text = each[2]
			_acts[each[0]].tooltip_text = each[1] if each[1] else each[3]
		for why: String in [ransom, sway]:
			if why:
				lines.append(why)
	_text.text = "\n".join(lines)
