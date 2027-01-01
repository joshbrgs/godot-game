extends MatchTest
## Notice boards, what is asked for on them, and what comes of it.


func _board(id := &"tavern", at := Vector3(0, 0, 24)) -> Building:
	return game._place_finished(id, 0, at)


func _pin(kind: Quest.Kind, what: StringName, needed := 1, gold := 100) -> Quest:
	var quest := Quest.new()
	quest.id = 900 + kind
	quest.kind = kind
	quest.what = what
	quest.needed = needed
	quest.gold = gold
	quest.board = game.quests.boards(0)[0].entity_id
	game.quests._pin(0, quest)
	return quest


func _take(quest: Quest) -> void:
	game.commands.submit(QuestCommand.new(0, QuestCommand.Act.TAKE, quest.id))
	await _ticks(2)


func test_boards_fill_up() -> void:
	_check(game.quests.pinned(0).is_empty(), "nothing to read without a board")
	_board()
	await _ticks(QuestSystem.INTERVAL * 3)
	_check(game.quests.pinned(0).size() == QuestSystem.PER_BOARD, "the first board has notices at once")
	for quest in game.quests.pinned(0):
		_check(quest.gold > 0 and quest.needed > 0 and game.quests.title_of(quest) != "" and game.quests.text_of(quest) != "", "each asks for something and pays")
	_check(game.town_dressing.count(&"notice_board") >= 1, "the board stands there")
	game.entities.remove(game.quests.boards(0)[0].entity_id)
	await _ticks(QuestSystem.INTERVAL * 2)
	_check(game.quests.pinned(0).is_empty(), "without the board they are gone")


func test_a_hunt_is_paid_for() -> void:
	_board()
	await _ticks(2)
	var quest := _pin(Quest.Kind.HUNT, &"wolf", 2)
	await _take(quest)
	_check(quest in game.quests.taken(0) and not quest in game.quests.pinned(0), "taken off the board")
	var gold := game.economy.account(0).gold
	var hunter := game.entities.spawn_unit(game.get_unit_data(&"soldier"), 0, Vector3(20, 0, -20))
	var wolves := game.entities.spawn_unit(game.night_raids.creatures.filter(func(u: UnitData) -> bool: return u.id == &"wolf")[0], game.neutral, Vector3(22, 0, -20))
	var health := wolves.health
	game.quests._on_harmed(null, health, 1)
	_check(quest.done == 0, "only what they did themselves counts")
	game.quests._on_harmed(hunter, health, 1)
	_check(quest.done == 1 and quest in game.quests.taken(0), "halfway")
	game.quests._on_harmed(hunter, health, 3)
	_check(game.quests.taken(0).is_empty() and game.economy.account(0).gold >= gold + 100.0, "paid")
	_check(game.renown.of(0) < 0.0, "and spoken well of")


func test_goods_are_handed_over() -> void:
	_board()
	await _ticks(2)
	var quest := _pin(Quest.Kind.SUPPLY, &"wood", 50)
	await _take(quest)
	var account := game.economy.account(0)
	account.wood = 20.0
	game.commands.submit(QuestCommand.new(0, QuestCommand.Act.DELIVER, quest.id))
	await _ticks(2)
	_check(quest in game.quests.taken(0), "not with empty hands")
	account.wood = 80.0
	var gold := account.gold
	game.commands.submit(QuestCommand.new(0, QuestCommand.Act.DELIVER, quest.id))
	await _ticks(2)
	_check(game.quests.taken(0).is_empty() and account.wood < 35.0 and account.gold >= gold + 100.0, "wood for gold")


func test_a_place_to_free() -> void:
	_board()
	var mine: Building = game._place_finished(&"old_mine", game.neutral, Vector3(-30, 0, 30))
	await _ticks(2)
	var quest := _pin(Quest.Kind.FREE, &"old_mine")
	quest.target = mine.entity_id
	quest.position = mine.global_position
	await _take(quest)
	_check(game.fog.is_explored(0, mine.global_position), "the notice shows where")
	game.commands.submit(QuestCommand.new(0, QuestCommand.Act.DROP, quest.id))
	await _ticks(2)
	_check(quest in game.quests.pinned(0), "one can put it back")
	await _take(quest)
	var gold := game.economy.account(0).gold
	game.entities.change_owner(mine, 0)
	await _ticks(QuestSystem.INTERVAL + 1)
	_check(game.quests.taken(0).is_empty() and game.economy.account(0).gold >= gold + 100.0, "paid once it is theirs (%d left, %.1f gold)" % [game.quests.taken(0).size(), game.economy.account(0).gold - gold])


func test_no_more_than_one_can_carry() -> void:
	_board()
	await _ticks(2)
	for i in QuestSystem.MOST_TAKEN + 1:
		var quest := _pin(Quest.Kind.HUNT, &"wolf", 5)
		quest.id = 950 + i
		await _take(quest)
	_check(game.quests.taken(0).size() == QuestSystem.MOST_TAKEN, "three at most")


func test_notices_are_saved() -> void:
	_board()
	await _ticks(2)
	var quest := _pin(Quest.Kind.HUNT, &"wolf", 7)
	await _take(quest)
	quest.done = 3
	var state := game.quests.save_state()
	var other := QuestSystem.new()
	other.load_state(bytes_to_var(var_to_bytes(state)))
	_check(other.taken(0).size() == 1 and other.taken(0)[0].done == 3 and other.taken(0)[0].what == &"wolf", "kept with how far they got")
	_check(other.pinned(0).size() == game.quests.pinned(0).size(), "and those on the board")
	other.load_state({})
	other.free()


func test_the_page_of_notices() -> void:
	_board()
	await _ticks(2)
	var quest := _pin(Quest.Kind.HUNT, &"wolf", 7)
	var page := game.find_child("QuestPanel", true, false) as QuestPanel
	page.open()
	page._chosen = quest.id
	page._refresh()
	_check(page._act.visible and not page._act.disabled, "it can be taken from above")
	page._act.pressed.emit()
	await _ticks(2)
	page._refresh()
	_check(quest in game.quests.taken(0) and not page._act.visible and page._drop.visible, "and is then one's own")
	page.close()
