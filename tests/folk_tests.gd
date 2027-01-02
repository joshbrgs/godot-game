extends MatchTest
## People with a name and something to say, who remember what one did for them.

var view: TalkView


func start_match() -> void:
	await super()
	await _clear()
	view = game.find_children("TalkView", "", true, false).front()


func _lead_beside(building: Building) -> Unit:
	var unit := game.entities.spawn_unit(game.get_unit_data(&"soldier"), 0, game.tradesfolk.place_of(building))
	await _ticks(4)
	controller.captain.take_over(unit)
	await _ticks(6)
	return controller.captain.unit()


func _pin(at: Building, kind: Quest.Kind, what: StringName, needed := 10) -> Quest:
	var quest := Quest.new()
	quest.id = 900
	quest.kind = kind
	quest.what = what
	quest.needed = needed
	quest.gold = 50
	quest.board = at.entity_id
	game.quests._pin(0, quest)
	for id: int in [0]: # Nothing else, whatever was up there by chance.
		game.quests._next[id] = INF
		game.quests._pinned[id] = [quest]
	return quest


func _answer(start: String) -> void:
	for i in view.answers().size():
		if view.answers()[i].begins_with(start):
			view.choose(i)
			await _ticks(6)
			return
	_check(false, "can't say %s: %s" % [start, view.answers()])


func test_everybody_has_a_name_and_something_to_say() -> void:
	for id: StringName in Tradesfolk.KEEPERS:
		_check(Folk.FIRST_MEETING.has(id) and Folk.HELLOS.has(id) and Folk.ABOUT.has(id), "%s has" % id)
	var tavern := game._place_finished(&"tavern", 0, Vector3(0, 0, -10))
	var mill := game._place_finished(&"mill", 0, Vector3(16, 0, -10))
	_check(game.folk.name_of(tavern) == game.folk.name_of(tavern) and game.folk.name_of(tavern) != game.folk.name_of(mill), "always the same one")
	_check(game.folk.news(mill).text != "", "and hears things")


func test_talking_work_and_what_they_remember() -> void:
	var tavern := game._place_finished(&"tavern", 0, Vector3(0, 0, -10))
	await _navmesh_settled()
	var quest := _pin(tavern, Quest.Kind.SUPPLY, &"food")
	var who := await _lead_beside(tavern)
	var hand := controller.captain.at_hand()
	_check(hand[0] == "talk to the innkeeper", "a stranger still: %s" % hand[0])
	(hand[1] as Callable).call()
	await _ticks(3)
	_check(view.visible and controller.menu_open and game.folk.first_name(game.folk.name_of(tavern)) in view.says(), "they say who they are: %s" % view.says())
	_check(game.folk.has_met(tavern), "and have met")
	await _answer("Any news?")
	await _answer("You need something?")
	_check("50 gold" in view.says(), "what they want: %s" % view.says())
	await _answer("I'll do it")
	_check(quest in game.quests.taken(0), "taken on")
	game.economy.account(0).food = 200.0
	await _answer("About your errand")
	await _answer("Here it is")
	_check(quest not in game.quests.taken(0) and game.folk.is_friend(tavern), "they remember that")
	_check(game.trade.price(tavern, "food", {}, 100, true) < 100, "and sell for less")
	await _answer("Farewell")
	_check(not view.visible and not controller.menu_open, "over")
	_check(game.folk.title_of(tavern) in controller.captain.at_hand()[0], "known by name now")
	_check("forgotten" in game.folk.greeting(tavern, who), "a warm welcome")
	var other := Folk.new()
	other._game = game
	other.load_state(game.folk.save_state())
	_check(other.is_friend(tavern), "also after a save")
	other.free()


func test_going_back_on_it_is_held_against_one() -> void:
	var village := game._place_finished(&"village", 0, Vector3(0, 0, -10))
	await _navmesh_settled()
	_pin(village, Quest.Kind.HUNT, &"wolf")
	game.commands.submit(QuestCommand.new(0, QuestCommand.Act.TAKE, 900))
	await _ticks(2)
	await _lead_beside(village)
	controller.captain.talking.emit(village)
	await _ticks(3)
	await _answer("About your errand")
	await _answer("I can't do it")
	_check(game.folk.favour_of(village) < 0.0 and "said you'd help" in game.folk.greeting(village, controller.captain.unit()), "not forgotten either")
	game.entities.remove(village.entity_id)
	await _ticks(4)
	_check(not view.visible and not controller.menu_open, "nobody left to talk to")
