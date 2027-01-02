class_name CourtPanel
extends BookPage
## The lords and what they think, feasts for them, and truces with the other kingdoms.

const GOLD_STEP := 50
const MOST_GOLD := 1000

var _lord_id := 0
var _rival := -1
var _days := 1
var _gold := 0
var _made_for := []
var _lords: VBoxContainer
var _lord_rows: Dictionary[int, Button] = {}
var _bars: Dictionary[int, ProgressBar] = {}
var _name: Label
var _lord_text: Label
var _feast: Button
var _rivals: VBoxContainer
var _rival_rows: Dictionary[int, Button] = {}
var _rival_text: Label
var _terms: VBoxContainer
var _days_text: Label
var _gold_text: Label
var _offer: Button
var _accept: Button
var _refuse: Button
var _break: Button


func _init() -> void:
	title = "Court"
	action = &"court"
	action_in_person = &"court"


func _ready() -> void:
	super()
	var left := _column(_columns, "Your lords", 430.0)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.custom_minimum_size.y = 270.0
	left.add_child(scroll)
	_lords = VBoxContainer.new()
	_lords.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_lords)
	_name = _label(left, "", &"Quiet")
	_name.mouse_filter = Control.MOUSE_FILTER_STOP
	_name.tooltip_text = "Effigies, broken truces, sacked keeps and villages, burnt homes and dead prisoners make you feared. Burials, truces and freed prisoners make you merciful.\nOrcs and Goblins respect the one, everybody else the other. Vampires leave the feared alone"
	_lord_text = _label(left, "", &"Quiet")
	_lord_text.custom_minimum_size.y = 74.0
	_feast = _row(left, null, "")
	_feast.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feast.pressed.connect(func() -> void: game.commands.submit(HoldFeastCommand.new(Match.LOCAL_PLAYER, _lord_id)))

	var right := _column(_columns, "Other kingdoms", 400.0)
	_rivals = VBoxContainer.new()
	right.add_child(_rivals)
	_rival_text = _label(right, "", &"Quiet")
	_terms = VBoxContainer.new()
	right.add_child(_terms)
	_days_text = _stepper(func(step: int) -> void: _days = clampi(_days + step, 1, DiplomacySystem.LONGEST))
	_gold_text = _stepper(func(step: int) -> void: _gold = clampi(_gold + step * GOLD_STEP, -MOST_GOLD, MOST_GOLD))
	_offer = _wide(_terms, "Offer a truce", func() -> void:
		game.commands.submit(ProposeTruceCommand.new(Match.LOCAL_PLAYER, _rival, _days, _gold)))
	_accept = _wide(right, "Accept", func() -> void:
		game.commands.submit(AnswerTruceCommand.new(Match.LOCAL_PLAYER, _rival, true)))
	_refuse = _wide(right, "Refuse", func() -> void:
		game.commands.submit(AnswerTruceCommand.new(Match.LOCAL_PLAYER, _rival, false)))
	_break = _wide(right, "Break the truce", func() -> void:
		game.commands.submit(BreakTruceCommand.new(Match.LOCAL_PLAYER, _rival)))
	_break.tooltip_text = "Everybody will remember, your own lords included"


func _opened() -> void:
	_made_for = []


func _refresh() -> void:
	var seats := game.court.seats(Match.LOCAL_PLAYER)
	var rivals := game.diplomacy.known_rivals(Match.LOCAL_PLAYER)
	var now := [seats.map(func(b: Building) -> int: return b.entity_id), rivals]
	if now != _made_for:
		_made_for = now
		if not seats.any(func(b: Building) -> bool: return b.entity_id == _lord_id):
			_lord_id = seats[0].entity_id if seats else 0
		if not rivals.has(_rival):
			_rival = rivals[0] if rivals else -1
		for offer in game.diplomacy.offers:
			if offer.to == Match.LOCAL_PLAYER:
				_rival = offer.from
		_list_lords(seats)
		_list_rivals(rivals)
	for keep in seats:
		_bars[keep.entity_id].value = game.court.mood_of(keep)
		_bars[keep.entity_id].modulate = PictureTile.HURT.lerp(PictureTile.HEALTHY, smoothstep(0.2, 0.7, game.court.mood_of(keep) / 100.0))
		_lord_rows[keep.entity_id].self_modulate = CHOSEN if keep.entity_id == _lord_id else Color.WHITE
	_name.text = "Your name: %s  (%+d)" % [game.renown.describe(Match.LOCAL_PLAYER), roundi(game.renown.of(Match.LOCAL_PLAYER))]
	_show_lord(game.entities.get_building(_lord_id))
	_show_rival()


func _show_lord(keep: Building) -> void:
	_feast.visible = keep != null
	if keep == null or keep.garrison.lord.is_empty():
		_lord_text.text = "Nobody rules a keep yet"
		return
	var lord := keep.garrison.lord
	var mood := game.court.mood_of(keep)
	var lines := PackedStringArray(["%s  ·  %s" % [CourtSystem.describe_mood(mood), game.court.describe_nature(keep)]])
	for reason: Array in lord.get("reasons", []):
		lines.append("%s%s" % ["+ " if reason[1] > 0.0 else "– " if reason[1] < 0.0 else "", reason[0]])
	if mood <= CourtSystem.FED_UP and game.court.seats(Match.LOCAL_PLAYER).size() > 1:
		lines.append("Would start a kingdom of his own" if CourtSystem.stands_alone(lord) else "Would go over to a neighbour")
	_lord_text.text = "\n".join(lines)
	var trouble := game.court.feast_trouble(keep)
	_feast.text = "Hold a feast here   %s" % game.court.feast_price(keep).describe()
	_feast.disabled = trouble != ""
	_feast.tooltip_text = trouble if trouble else "Wins the lords round. They leave their own keeps for it, and those are weaker until it is over"


func _show_rival() -> void:
	var is_known := _rival >= 0
	var me := Match.LOCAL_PLAYER
	var offer := game.diplomacy.offer_between(_rival, me) if is_known else null
	var at_war := is_known and game.diplomacy.are_enemies(me, _rival)
	for rival in _rival_rows:
		_rival_rows[rival].self_modulate = CHOSEN if rival == _rival else Color.WHITE
		_rival_rows[rival].text = "%s   %s" % [DiplomacySystem.at_start(game.diplomacy.name_of(rival)),
				"at war" if game.diplomacy.are_enemies(me, rival) else "truce, %s left" % _left(rival)]
	_terms.visible = at_war and offer == null
	_accept.visible = offer != null
	_refuse.visible = offer != null
	_break.visible = is_known and not at_war
	if not is_known:
		_rival_text.text = "Nobody has been met yet"
	elif offer:
		_rival_text.text = "They ask for %s of peace%s" % [DiplomacySystem.describe_days(offer.days),
				"" if offer.gold == 0 else ", and bring %d gold" % offer.gold if offer.gold > 0 else ", and want %d gold for it" % -offer.gold]
	else:
		var broken := game.diplomacy.truces_broken_by(_rival)
		_rival_text.text = "Broke their word %d time%s" % [broken, "" if broken == 1 else "s"] if broken else "Never broke their word"
		_rival_text.text += "\n%s. %s" % [game.renown.describe(_rival) if absf(game.renown.of(_rival)) >= RenownSystem.KNOWN else "No name yet",
				"They respect whoever is feared" if game.renown.is_cruel(_rival) else "They trust whoever is merciful"]
	_days_text.text = DiplomacySystem.describe_days(_days)
	_gold_text.text = "No gold" if _gold == 0 else "You pay %d gold" % _gold if _gold > 0 else "They pay %d gold" % -_gold
	var trouble := game.diplomacy.trouble(me, _rival, _gold) if is_known else ""
	_offer.disabled = trouble != ""
	_offer.text = trouble if trouble else "Offer a truce"
	_offer.tooltip_text = "In the end only one kingdom is left standing. This only buys time"


func _left(rival: int) -> String:
	return DiplomacySystem.describe_days(game.diplomacy.truce_left(Match.LOCAL_PLAYER, rival) / DayNight.DAY_LENGTH)


func _list_lords(seats: Array[Building]) -> void:
	_clear(_lords)
	_lord_rows.clear()
	_bars.clear()
	for keep in seats:
		var lord := keep.garrison.lord
		var type := game.get_unit_data(lord.type)
		var row := _row(_lords, type.icon if type else null, "%s, %s" % [lord.name, keep.title()])
		row.custom_minimum_size.y = 52.0
		row.pressed.connect(_choose_lord.bind(keep.entity_id))
		row.focus_entered.connect(_choose_lord.bind(keep.entity_id))
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		bar.offset_top = -9.0
		bar.offset_bottom = -4.0
		bar.offset_left = 6.0
		bar.offset_right = -6.0
		row.add_child(bar)
		_lord_rows[keep.entity_id] = row
		_bars[keep.entity_id] = bar


func _choose_lord(id: int) -> void:
	_lord_id = id


func _list_rivals(rivals: Array[int]) -> void:
	_clear(_rivals)
	_rival_rows.clear()
	for rival in rivals:
		var row := _row(_rivals, null, "")
		row.add_theme_color_override(&"font_color", game.get_player_color(rival).lightened(0.45))
		row.pressed.connect(func() -> void: _rival = rival)
		row.focus_entered.connect(func() -> void: _rival = rival)
		_rival_rows[rival] = row


## Something between a minus and a plus.
func _stepper(change: Callable) -> Label:
	var line := HBoxContainer.new()
	_terms.add_child(line)
	var text := Label.new()
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for step: int in [-1, 1]:
		var button := Button.new()
		button.text = "–" if step < 0 else "+"
		button.custom_minimum_size = Vector2(44, 36)
		button.pressed.connect(func() -> void: change.call(step))
		line.add_child(button)
	line.add_child(text)
	line.move_child(text, 1)
	return text


func _wide(parent: Container, text: String, pressed: Callable) -> Button:
	var row := _row(parent, null, text)
	row.alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.pressed.connect(pressed)
	return row
