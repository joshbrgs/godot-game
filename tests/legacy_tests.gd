extends MatchTest
## The peace at first, room that grows with land, news that can be read, ambitions, and the house they are for.

const HOUSE := "user://test_house.json"


func _rest() -> void:
	(_news() as Notices).waiting.clear()


func _news() -> Notices:
	return game.find_child("HUD", true, false)._news


func _seconds(time: float) -> void:
	await _ticks(ceili(time * 30.0))


func test_everybody_settles_in_peace() -> void:
	await _clear()
	game.entities.spawn_unit(game.soldier, 0, Vector3(-30, 0, 0))
	game.entities.spawn_unit(game.soldier, 1, Vector3(30, 0, 0))
	var told := PackedStringArray()
	EventBus.notice.connect(func(who: int, text: String) -> void:
		if who == 0: told.append(text))
	game.diplomacy.begin_peace(1.0)
	_check(not game.diplomacy.are_enemies(0, 1) and game.diplomacy.is_settling(), "nobody is at war")
	_check(game.diplomacy.are_enemies(0, game.neutral), "but with outlaws")
	game.time_played = DayNight.DAY_LENGTH - 5.0
	await _seconds(3.0)
	_check(told.size() == 1 and "ends in" in told[0], "one warning: %s" % str(told))
	game.time_played = DayNight.DAY_LENGTH + 0.1
	await _seconds(3.0)
	_check(game.diplomacy.are_enemies(0, 1) and not game.diplomacy.is_settling(), "then there is war")
	_check(told.size() == 2, "told once: %s" % str(told))
	_check(MatchSettings.new().peace_days() > 0.0, "matches begin with it")


func test_boats_and_walls_are_no_kingdom() -> void:
	await _clear()
	game._place_finished(&"wall", 1, Vector3(10, 0, 0))
	_check(not game.diplomacy.is_alive(1), "a wall alone")
	game.entities.spawn_unit(game.soldier, 1, Vector3(20, 0, 0))
	_check(game.diplomacy.is_alive(1), "with soldiers")


func test_land_makes_room() -> void:
	await _clear()
	game._place_finished(&"keep", 0, Vector3(-30, 0, 0))
	var army := game.economy.limit_of(0)
	var workers := game.economy.worker_limit(0)
	game._place_finished(&"keep", 0, Vector3(30, 0, 0))
	_check(game.economy.limit_of(0) > army and game.economy.worker_limit(0) == workers + EconomySystem.WORKERS_PER_KEEP, "a second keep: %d, %d" % [game.economy.limit_of(0), game.economy.worker_limit(0)])


func test_raids_come_before_sieges() -> void:
	await end_match()
	map = SKIRMISH
	await start_match()
	map = SANDBOX
	var ai := game.ai_players()[0]
	ai.time = ai.attack_time() * 1.5
	_check(not ai.may_besiege(), "no keep yet")
	ai.time = ai.attack_time() * (ai.patience + 0.1)
	_check(ai.may_besiege(), "later")


func test_news_wait_their_turn() -> void:
	await _clear()
	await _seconds(0.2)
	var news := _news()
	_rest()
	for i in 6:
		EventBus.tell(0, "Something happened, number %d" % i)
	await _seconds(1.5)
	_check(news.shown().size() in [1, 2], "not all at once: %s" % str(news.shown()))
	await _seconds(2.0)
	_check(news.shown().size() == Notices.MOST and news.waiting.size() == 3, "three at most: %s" % str(news.shown()))
	_check("number 0" in news.shown()[0], "the first is still there after 3.5 s")
	await _seconds(15.0)
	_check(news.waiting.is_empty(), "and all were shown in the end")
	_check(Notices.reading_time("The dragon is coming for your village and nobody there can stop it") > 6.0, "long ones stay for longer")


func test_news_are_not_repeated() -> void:
	await _clear()
	var news := _news()
	await _seconds(0.2)
	_rest()
	for i in 4:
		EventBus.tell(0, "Your keep is under attack", EventBus.Weight.GRAVE)
	for i in 4:
		EventBus.tell(0, "Somebody was promoted, %d" % i, EventBus.Weight.SMALL, &"rank")
	EventBus.tell(1, "Not for you")
	_check(news.waiting.size() == 2, "one of each: %d" % news.waiting.size())
	EventBus.notice.emit(0, "Not enough gold")
	_check(news.waiting.size() == 2 and (game.find_child("Notice", true, false) as Label).text == "Not enough gold", "answers come at once, elsewhere")


func test_grave_news_go_first() -> void:
	await _clear()
	var news := _news()
	await _seconds(0.2)
	_rest()
	news._fighting = 5.0
	EventBus.tell(0, "A mill was finished")
	EventBus.tell(0, "The peace is over", EventBus.Weight.GRAVE)
	await _seconds(2.5)
	_check(news.shown() == PackedStringArray(["The peace is over"]), "nothing else during a fight: %s" % str(news.shown()))
	await _seconds(4.0)
	_check("A mill was finished" in news.shown(), "the rest after it")


func test_no_news_under_a_page() -> void:
	await _clear()
	var news := _news()
	await _seconds(0.2)
	_rest()
	controller.page_requested.emit(&"army")
	EventBus.tell(0, "A mill was finished")
	await _seconds(3.0)
	_check(news.shown().is_empty() and news.waiting.size() == 1, "waits while a page is open")
	controller.page_requested.emit(&"army")
	await _seconds(1.5)
	_check(news.shown().size() == 1, "and comes when it is closed")


func test_ambitions_are_reached_once() -> void:
	await _clear()
	game.time_played = 10.0
	game.economy.account(0).gold = 2100.0
	await _seconds(3.0)
	_check(game.legacy.reached(&"gold") == 1 and game.legacy.points() == LegacySystem.WORTH[0], "the first step: %d" % game.legacy.points())
	game.economy.account(0).gold = 0.0
	await _seconds(3.0)
	_check(game.legacy.reached(&"gold") == 1 and game.legacy.goal(&"gold") == 6000, "stays, and the next is further")
	_check(game.legacy.chronicle.any(func(e: LegacySystem.Entry) -> bool: return e.text.begins_with("Treasury")), "and it is in the chronicle")
	game.legacy.count(1, &"quests")
	_check(game.legacy.progress(&"quests") == 0, "others have their own")
	for id in LegacySystem.AMBITIONS:
		_check(game.legacy.progress(id) >= 0 and not "%" in game.legacy.describe(id), "%s can be told" % id)


func test_a_legacy_is_saved() -> void:
	await _clear()
	game.legacy.count(0, &"keeps")
	EventBus.tell(0, "Something to remember")
	EventBus.tell(0, "Something to forget", EventBus.Weight.SMALL)
	var state: Dictionary = bytes_to_var(var_to_bytes(game.legacy.save_state()))
	var other := LegacySystem.new()
	other.load_state(state)
	_check(other.progress(&"keeps") == 1 and other.chronicle[-1].text == "Something to remember", "both are kept")
	other.load_state({})
	other.free()


func test_a_house_remembers() -> void:
	await _clear()
	var before := House.path
	House.path = HOUSE
	if FileAccess.file_exists(HOUSE):
		DirAccess.remove_absolute(HOUSE)
	_check(House.renown() == 0 and not House.has_heirloom(&"map", 0), "nobody at first")
	House.enter({id = "a", points = 60})
	House.enter({id = "b", points = 30})
	House.enter({id = "a", points = 20})
	_check(House.renown() == 90 and House.realms().size() == 2, "each realm once, at its best: %d" % House.renown())
	_check(House.has_heirloom(&"map", 90) and not House.has_heirloom(&"veterans", 90), "that is worth a map")
	for i in House.MOST_KEPT + 5:
		House.enter({id = "c%d" % i, points = 1})
	_check(House.realms().size() == House.MOST_KEPT and House.renown() == 90 + House.MOST_KEPT + 5, "nothing earned is lost: %d" % House.renown())
	var file := FileAccess.open(HOUSE, FileAccess.WRITE)
	file.store_string("{ this is not what was written here at all")
	file.close()
	House.enter({id = "d", points = 5})
	_check(House.renown() == 5 and FileAccess.file_exists(HOUSE + ".unreadable"), "what can't be read is put aside")
	DirAccess.remove_absolute(HOUSE)
	DirAccess.remove_absolute(HOUSE + ".unreadable")
	House.path = before


func test_heirlooms_help() -> void:
	await _clear()
	var squad := game.entities.spawn_unit(game.soldier, 0, Vector3.ZERO)
	game.entities.spawn_unit(game.caravan, 0, Vector3(6, 0, 0))
	var gold := game.economy.account(0).gold
	game.legacy.bring(&"chest")
	_check(is_equal_approx(game.economy.account(0).gold, gold + 200.0), "a chest")
	game.legacy.bring(&"veterans")
	_check(squad.squad.rank >= 2, "old soldiers: %d" % squad.squad.rank)
	game.legacy.bring(&"wagon")
	await _ticks(2)
	_check(game.entities.units_of(0).filter(func(u: Unit) -> bool: return u.data.is_caravan).size() == 2, "a wagon")
	game.legacy.bring(&"blade")
	await _ticks(2)
	_check(squad.relic.size() > 0 or squad.gear.size() > 0, "a blade")
	game.legacy.bring(&"")


func test_whoever_wins_can_stay() -> void:
	await _clear()
	EventBus.match_ended.emit(0)
	await _ticks(2)
	var result: Control = game.find_child("Result", true, false)
	_check(result.visible and controller.menu_open, "the end")
	game.find_child("HUD", true, false)._stay.pressed.emit()
	await _ticks(2)
	_check(not result.visible and not controller.menu_open and not game.autosave._ended, "and on it goes")


func test_markets_sell_by_the_load() -> void:
	await _clear()
	var account := game.economy.account(0)
	account.gold = 1000.0
	account.wood = 0.0
	game.commands.submit(WholesaleCommand.new(0, Account.Kind.WOOD))
	await _ticks(2)
	_check(account.wood == 0.0, "not without a market")
	var market := game._place_finished(&"market", 0, Vector3.ZERO)
	var first := game.trade.wholesale_price(0, Account.Kind.WOOD)
	controller.selection.replace([market.selectable] as Array[Selectable])
	await _ticks(2)
	var offer: Array = controller.building_options().filter(func(o: Resource) -> bool: return o is Wholesale)
	_check(offer.size() == 3, "three kinds")
	controller.choose(offer[0])
	await _ticks(2)
	_check(account.wood >= Wholesale.LOT and account.gold < 1000.0 - first + 5.0, "a load for gold")
	_check(game.trade.wholesale_price(0, Account.Kind.WOOD) > first and game.trade.wholesale_price(1, Account.Kind.WOOD) == first, "the next is dearer, for them alone")
	game.time_played += TradeSystem.FORGOTTEN * 2.0
	_check(game.trade.wholesale_price(0, Account.Kind.WOOD) == first, "but not for long")


func test_an_ai_gives_up_what_never_happens() -> void:
	await end_match()
	map = SKIRMISH
	await start_match()
	map = SANDBOX
	var economy := game.ai_players()[0].economy
	var option := AiEconomy.Option.new(0.9, Cost.new(), func() -> void: pass)
	for i in AiEconomy.TRIES:
		_check(not economy._given_up.has(option.key()), "tries %d times" % i)
		economy._notice_failure(option)
	_check(economy._given_up.has(option.key()), "then it does something else")
