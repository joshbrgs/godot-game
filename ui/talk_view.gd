class_name TalkView
extends Control
## A conversation in person, below the middle of the view so that one still sees whom one talks to: who they are, what they
## say, and what one can answer. The master-at-arms in the proving grounds offers bouts the same way; see [Bouts]. 1 to 9, a click, or the D-pad and A choose; Esc or B leaves. See [Folk].

const WIDTH := 720.0
## Ends once one is this much further away than one can talk.
const LEEWAY := 1.5
## Where one looks meanwhile: so high up, a little below their face to leave room for what they say.
const FACE := 0.5

var game: Match
var controller: PlayerController
var _building_id := 0
## Whether it is the master-at-arms inside, rather than whoever keeps the door.
var _is_master := false
## What can be answered now: [words, what happens].
var _answers: Array[Array] = []
var _name := Label.new()
var _regard := Label.new()
var _text := Label.new()
var _choices := VBoxContainer.new()


func _init() -> void:
	name = "TalkView"
	hide()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"Page"
	panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_bottom = -12.0
	add_child(panel)
	var rows := VBoxContainer.new()
	rows.custom_minimum_size.x = WIDTH
	rows.add_theme_constant_override(&"separation", 6)
	panel.add_child(rows)
	var top := HBoxContainer.new()
	rows.add_child(top)
	_name.theme_type_variation = &"Heading"
	_name.add_theme_font_size_override(&"font_size", 22)
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_name)
	_regard.theme_type_variation = &"Quiet"
	top.add_child(_regard)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(WIDTH, 44.0)
	rows.add_child(_text)
	_choices.add_theme_constant_override(&"separation", 2)
	rows.add_child(_choices)


func setup(p_game: Match, p_controller: PlayerController) -> void:
	game = p_game
	controller = p_controller
	controller.captain.talking.connect(open)
	controller.captain.challenging.connect(open_master)


func building() -> Building:
	return game.entities.get_building(_building_id) if _building_id else null


func open(with: Building) -> void:
	_building_id = with.entity_id
	_is_master = false
	_name.text = game.folk.title_of(with)
	show()
	controller.menu_open = true
	controller.captain.turn_to(game.tradesfolk.place_of(with) + Vector3.UP * FACE)
	game.tradesfolk.look_at_point(with, controller.captain.unit().global_position)
	_say(game.folk.greeting(with, controller.captain.unit()))
	_submit(TalkCommand.Act.MEET)
	_ask()


## The master-at-arms, in the room of that building.
func open_master(with: Building) -> void:
	_building_id = with.entity_id
	_is_master = true
	_name.text = "%s, the master-at-arms" % game.folk.name_of(with)
	_regard.text = ""
	show()
	controller.menu_open = true
	controller.captain.turn_to(_place(with) + Vector3.UP * FACE)
	var me := Match.LOCAL_PLAYER
	if game.bouts.wins(me, Bouts.Kind.ONE_THREE):
		_tell("You again. Three of them asked me for the day off.")
	elif game.bouts.wins(me, Bouts.Kind.DUEL):
		_tell("Back for more? The sand's dry and the blades are blunt. Who do you want?")
	else:
		_tell("Blunt blades, no biting, and it's over when one yields. Beat one of mine and we'll see about two.")
	var can: Array[Array] = []
	for kind: int in Bouts.Kind.values():
		var trouble := game.bouts.trouble(me, kind as Bouts.Kind)
		if trouble:
			can.append(["%s. (%s)" % [Bouts.NAMES[kind], trouble], _tell.bind("Not yet. Walk before you run, and stand before you walk.")])
		else:
			can.append(["%s. (%s)" % [Bouts.NAMES[kind], "%d gold, and a good step to your next rank" % Bouts.PURSES[kind] if game.bouts.is_fresh(me, kind as Bouts.Kind) else "won today, for practice"],
				func() -> void:
					var who := controller.captain.unit_id
					close()
					game.commands.submit(BoutCommand.new(me, who, kind as Bouts.Kind))])
	can.append(["How does this work?", _tell.bind("Send me your squads and I make soldiers of them, one squad at a time. You, I can't teach behind a desk. Win in the ring and you'll rise. Each kind counts once a day.")])
	can.append(["Another time.", close])
	_offer(can)


func close() -> void:
	if visible:
		hide()
		if building() and not _is_master:
			game.tradesfolk.look_at_point(building())
		_building_id = 0
		controller.menu_open = false


func says() -> String:
	return _text.text


func answers() -> PackedStringArray:
	return PackedStringArray(_answers.map(func(a: Array) -> String: return a[0]))


func choose(index: int) -> void:
	if index >= 0 and index < _answers.size():
		(_answers[index][1] as Callable).call()


func _submit(act: TalkCommand.Act) -> void:
	game.commands.submit(TalkCommand.new(Match.LOCAL_PLAYER, controller.captain.unit_id, _building_id, act))


func _tell(text: String) -> void:
	_text.text = "“%s”" % text


## Where whoever one talks to stands.
func _place(with: Building) -> Vector3:
	if not _is_master:
		return game.tradesfolk.place_of(with)
	var room := game.interiors.room_of(with.entity_id)
	return room.to_global(Interior.MASTER_AT) if room else Vector3.INF


func _say(text: String) -> void:
	_tell(text)
	var favour := game.folk.favour_of(building())
	_regard.text = "a friend" if game.folk.is_friend(building()) else "holds it against you" if favour < 0.0 else ""


# What one can say -----------------------------------------------------------------------------------------------------

func _ask() -> void:
	var with := building()
	var can: Array[Array] = []
	for quest in game.folk.work(with, Match.LOCAL_PLAYER):
		if quest in game.quests.taken(Match.LOCAL_PLAYER):
			can.append(["About your errand: %s" % game.quests.title_of(quest), _promised.bind(quest.id)])
		else:
			can.append(["You need something? (%s)" % game.quests.title_of(quest), _offered.bind(quest.id)])
	if TradeSystem.GOODS.has(with.data.id):
		can.append(["Show me what you have." if not game.folk.is_friend(with) else "Show me what you have. (%d%% off)" % roundi((1.0 - game.folk.discount(with)) * 100.0), func() -> void:
			close()
			controller.captain.trading.emit(with)])
	if game.wanderer.active and with.owner_id == game.free_folk and with.data.id in [&"tavern", &"market"]:
		var hires := with.data.id == &"tavern"
		var trouble := game.wanderer.hire_trouble() if hires else game.wanderer.wagon_trouble()
		can.append([("Who would go with me? (%s)" if hires else "I need a wagon. (%s)") % (trouble if trouble else "%d gold" % (game.wanderer.hire_price() if hires else WandererSystem.WAGON)),
			func() -> void:
				if trouble:
					_say("Not today. (%s)" % trouble)
					return
				game.commands.submit(WandererCommand.new(Match.LOCAL_PLAYER, controller.captain.unit_id, WandererSystem.HIRING if hires else WandererSystem.BUY_WAGON))
				_say("There's one by the fire who sold the plough and kept the sword. Be good to them." if hires else "Round the back. The left wheel sings a little. You'll miss it when it stops.")
				_later()])
	if with.data.id == &"smithy" and with.owner_id == Match.LOCAL_PLAYER:
		can.append(["I need arms and armour for the squad.", func() -> void:
			close()
			controller.army_requested.emit()])
	can.append(["Any news?", func() -> void:
		_say(game.folk.news(with).text + ("\n(Marked on your map.)" if game.folk.news(with).has("place") else ""))
		_submit(TalkCommand.Act.NEWS)])
	if can.size() < 7 and game.folk.work(with, Match.LOCAL_PLAYER).is_empty():
		can.append(["Is there any work?", func() -> void: _say(game.folk.where_work_is(Match.LOCAL_PLAYER))])
	can.append(["Who are you, anyway?", func() -> void: _say(game.folk.about(with))])
	can.append(["Farewell.", close])
	_offer(can)


func _offered(id: int) -> void:
	var quest := game.quests.find(Match.LOCAL_PLAYER, id)
	if quest == null:
		_ask()
		return
	_say("%s It's worth %d gold to us." % [game.quests.text_of(quest), quest.gold])
	var trouble := game.quests.trouble(Match.LOCAL_PLAYER, quest)
	var can: Array[Array] = []
	if trouble == "":
		can.append(["I'll do it.", func() -> void:
			game.commands.submit(QuestCommand.new(Match.LOCAL_PLAYER, QuestCommand.Act.TAKE, id))
			_say("You will? Good. Good! Come back in one piece." if quest.kind != Quest.Kind.SUPPLY else "You will? Then I'll tell the others.")
			_later()])
	can.append(["Not now." if trouble == "" else "Not now. (%s)" % trouble, func() -> void:
		_say("No. Well. Nobody else said yes either.")
		_ask()])
	_offer(can)


func _promised(id: int) -> void:
	var quest := game.quests.find(Match.LOCAL_PLAYER, id)
	if quest == null:
		_ask()
		return
	_say("And? How does it look? (%s)" % game.quests.progress_of(quest))
	var can: Array[Array] = []
	if quest.kind == Quest.Kind.SUPPLY and game.quests.can_deliver(Match.LOCAL_PLAYER, quest):
		can.append(["Here it is. (%s)" % game.quests.progress_of(quest), func() -> void:
			game.commands.submit(QuestCommand.new(Match.LOCAL_PLAYER, QuestCommand.Act.DELIVER, id))
			_say("All of it? All of it! I'll remember this.")
			_later()])
	can.append(["I'm on it.", _ask])
	can.append(["I can't do it after all.", func() -> void:
		game.commands.submit(QuestCommand.new(Match.LOCAL_PLAYER, QuestCommand.Act.DROP, id))
		_say("I see. I'll put it back up, then.")
		_later()])
	_offer(can)


## Once the command has gone through.
func _later() -> void:
	_offer([])
	for i in 2:
		await get_tree().physics_frame
	if visible and building():
		_ask()


func _offer(can: Array[Array]) -> void:
	_answers = can
	for child in _choices.get_children():
		_choices.remove_child(child)
		child.queue_free()
	for i in can.size():
		var button := Button.new()
		button.text = "%d.  %s" % [i + 1, can[i][0]]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.clip_text = true
		button.custom_minimum_size.y = 28.0
		button.add_theme_font_size_override(&"font_size", 15)
		button.pressed.connect(choose.bind(i))
		_choices.add_child(button)
		if i == 0 and controller.using_gamepad:
			button.grab_focus.call_deferred()


func _process(_delta: float) -> void:
	if not visible:
		return
	var who := controller.captain.unit()
	var with := building()
	if who == null or with == null or ((_place(with) - who.global_position) * Vector3(1, 0, 1)).length() > Tradesfolk.TALK_REACH + LEEWAY:
		close()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var key := event as InputEventKey
	if event.is_action_pressed(&"cancel") or event.is_action_pressed(&"pause"):
		close()
	elif key and key.pressed and not key.echo and key.physical_keycode >= KEY_1 and key.physical_keycode <= KEY_9:
		choose(key.physical_keycode - KEY_1)
	else:
		return
	get_viewport().set_input_as_handled()
