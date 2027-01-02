class_name QuestPanel
extends BookPage
## What is pinned on the notice boards, and what one has taken on. In person one has to stand at a board to take something.

const NOTE_WIDTH := 540.0

var _made_for := []
var _chosen := 0
var _list: VBoxContainer
var _own: VBoxContainer
var _rows_by_id: Dictionary[int, Button] = {}
var _hint: Label
var _name: Label
var _text: Label
var _pay: Label
var _act: Button
var _show: Button
var _drop: Button


func _init() -> void:
	title = "Notices"
	action = &"quests"
	action_in_person = &"quests"


func _ready() -> void:
	super()
	var left := _column(_columns, "On the board", 430.0)
	_hint = _label(left, "", &"Quiet")
	_list = VBoxContainer.new()
	left.add_child(_list)
	_label(left, "Taken on", &"Heading").add_theme_font_size_override(&"font_size", 20)
	_own = VBoxContainer.new()
	left.add_child(_own)

	var right := _column(_columns, "", NOTE_WIDTH)
	_name = right.get_child(0)
	_text = _label(right, "", &"")
	_text.custom_minimum_size.y = 110.0
	_pay = _label(right, "", &"Quiet")
	_act = _button(right, func() -> void: _submit(QuestCommand.Act.TAKE if _is_pinned() else QuestCommand.Act.DELIVER))
	_show = _button(right, func() -> void:
		var quest := _quest()
		close()
		controller.rig.look_at_point(quest.position))
	_show.text = "Show the place"
	_drop = _button(right, func() -> void: _submit(QuestCommand.Act.DROP))
	_drop.text = "Put it back"


func _button(parent: Container, pressed: Callable) -> Button:
	var button := _row(parent, null, "")
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.pressed.connect(pressed)
	return button


func _submit(act: QuestCommand.Act) -> void:
	game.commands.submit(QuestCommand.new(Match.LOCAL_PLAYER, act, _chosen))


func _quest() -> Quest:
	return game.quests.find(Match.LOCAL_PLAYER, _chosen)


func _is_pinned() -> bool:
	return _quest() in game.quests.pinned(Match.LOCAL_PLAYER)


func _opened() -> void:
	_made_for = []


func _refresh() -> void:
	var pinned := game.quests.pinned(Match.LOCAL_PLAYER)
	var taken := game.quests.taken(Match.LOCAL_PLAYER)
	var now := [pinned, taken]
	if now != _made_for:
		_made_for = now
		_rows_by_id.clear()
		if _quest() == null:
			_chosen = (pinned + taken)[0].id if pinned + taken else 0
		_fill(_list, pinned, "Nothing new")
		_fill(_own, taken, "Nothing yet")
		if controller.using_gamepad:
			_grab_first.call_deferred()
	for id in _rows_by_id:
		_rows_by_id[id].self_modulate = CHOSEN if id == _chosen else Color.WHITE
	var in_person := controller.captain.is_active()
	var is_there := not in_person or game.quests.board_near(Match.LOCAL_PLAYER, controller.captain.unit().global_position) != null
	_hint.text = ("Every tavern, village and keep has a board. Build one first" if game.quests.posts(Match.LOCAL_PLAYER).is_empty()
			else "Go to the board at a tavern, village or keep to take one" if not is_there else "")
	_hint.visible = _hint.text != ""
	_show_note(_quest(), in_person, is_there)


func _fill(list: VBoxContainer, quests: Array[Quest], otherwise: String) -> void:
	_clear(list)
	if quests.is_empty():
		_label(list, otherwise, &"Quiet")
	for quest in quests:
		var row := _row(list, null, game.quests.title_of(quest))
		row.pressed.connect(func() -> void: _chosen = quest.id)
		row.focus_entered.connect(func() -> void: _chosen = quest.id)
		_rows_by_id[quest.id] = row


func _show_note(quest: Quest, in_person: bool, is_there: bool) -> void:
	for part: Control in [_name, _text, _pay, _act, _show, _drop]:
		part.visible = quest != null
	if quest == null:
		return
	var pinned := _is_pinned()
	_name.text = game.quests.title_of(quest)
	_text.text = "“%s”\n\n%s" % [game.quests.text_of(quest), quest.giver]
	_pay.text = "%s  ·  pays %d gold" % [game.quests.progress_of(quest), quest.gold]
	_act.visible = pinned or quest.kind == Quest.Kind.SUPPLY
	_act.text = "Take it on" if pinned else "Hand it over"
	var trouble := game.quests.trouble(Match.LOCAL_PLAYER, quest) if pinned else "" if game.quests.can_deliver(Match.LOCAL_PLAYER, quest) else "Not enough in store"
	_act.disabled = trouble != "" or not is_there
	_act.tooltip_text = trouble
	_show.visible = not in_person and not pinned and quest.has_place()
	_drop.visible = not pinned
