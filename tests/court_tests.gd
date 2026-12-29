extends MatchTest
## Lords and their moods, feasts, and truces that end.


func start_match() -> void:
	game = map.instantiate()
	game.rebel_seats = 2
	add_child(game)
	controller = game.get_node("PlayerController")
	await _navmesh_settled()


func test_a_truce_stops_the_fighting() -> void:
	await _clear()
	var one := _unit(&"soldier", 0, Vector3(0, 0, 0))
	var two := _unit(&"soldier", 1, Vector3(4, 0, 0))
	game.fog.update_all()
	await _ticks(DiplomacySystem.INTERVAL + 2)
	_check(game.diplomacy.has_met(0, 1), "they have met")
	game.economy.account(0).gold = 500.0
	var before := game.economy.account(1).gold
	game.commands.submit(ProposeTruceCommand.new(0, 1, 1, 100))
	await _ticks(2)
	_check(game.diplomacy.are_enemies(0, 1) and game.diplomacy.offer_between(0, 1) != null, "only an offer so far")
	game.commands.submit(AnswerTruceCommand.new(1, 0, true))
	await _ticks(2)
	_check(not game.diplomacy.are_enemies(0, 1) and game.diplomacy.are_enemies(0, game.neutral), "a truce, but not with the wild")
	_check(game.economy.account(1).gold >= before + 100.0 and game.economy.account(0).gold <= 401.0, "and it was paid for")
	for unit: Unit in [one, two]:
		unit.health.heal(999.0)
	var arrows := one.health.current + two.health.current
	game.commands.submit(AttackCommand.new(0, PackedInt32Array([one.entity_id]), two.entity_id))
	await _ticks(90)
	_check(is_equal_approx(one.health.current + two.health.current, arrows), "nobody is hurt")
	game.commands.submit(BreakTruceCommand.new(0, 1))
	await _until(func() -> bool: return two.health.current < two.health.maximum, 10.0)
	_check(game.diplomacy.are_enemies(0, 1) and two.health.current < two.health.maximum, "until it is broken")
	_check(game.diplomacy.truces_broken_by(0) == 1, "which is remembered")
	_check(game.diplomacy.trouble(1, 0, 0) != "", "and no new one right away")


func test_a_truce_ends_and_is_no_victory() -> void:
	await _clear()
	for player_id in 2:
		game._place_finished(&"keep", player_id, Vector3(-30 + 60 * player_id, 0, 0))
	game.diplomacy._met[Vector2i(0, 1)] = true
	var winners := []
	var note := func(winner: int) -> void: winners.append(winner)
	EventBus.match_ended.connect(note)
	game.diplomacy.propose(1, 0, 1, 0)
	game.diplomacy.answer(0, 1, true)
	await _ticks(40)
	_check(not game.diplomacy.are_enemies(0, 1) and winners.is_empty(), "peace alone wins nothing")
	game.time_played += DayNight.DAY_LENGTH + 1.0
	await _ticks(40)
	_check(game.diplomacy.are_enemies(0, 1), "it runs out")
	_check(game.diplomacy.trouble(0, 1, 0) != "", "and can't go on for ever")
	game.time_played += DiplomacySystem.RESPITE
	_check(game.diplomacy.trouble(0, 1, 0) == "", "only after some more war")
	for building in game.entities.all_buildings():
		if building.owner_id == 1:
			game.entities.remove(building.entity_id)
	await _ticks(20)
	_check(winners == [0], "the last one standing wins")
	EventBus.match_ended.disconnect(note)


func test_a_feast_wins_the_lords_round() -> void:
	await _clear()
	var host := _seat(0, Vector3(-40, 0, 0))
	var guest := _seat(0, Vector3(40, 0, 0))
	await _ticks(DiplomacySystem.INTERVAL + 2)
	for keep: Building in [host, guest]:
		keep.garrison.lord.mood = 40.0
		keep.garrison.lord.nature = CourtSystem.Nature.PROUD
	guest.garrison.lord.rank = 3
	guest.refresh_stats()
	var strong := guest.health.maximum
	var account := game.economy.account(0)
	account.food = 50.0
	game.commands.submit(HoldFeastCommand.new(0, host.entity_id))
	await _ticks(2)
	_check(game.court.feasts.is_empty(), "not with empty stores")
	account.food = 500.0
	account.gold = 500.0
	game.commands.submit(HoldFeastCommand.new(0, host.entity_id))
	await _ticks(2)
	_check(game.court.is_feasting(0) and account.food < 420.0, "a feast costs a lot")
	_check(guest.health.maximum < strong, "the guest's own keep is weaker meanwhile")
	var soldier := _unit(&"soldier", 0, Vector3(-40, 0, 12))
	game.time_played += CourtSystem.FEAST_TIME + 1.0
	await _ticks(CourtSystem.INTERVAL + 2)
	_check(not game.court.is_feasting(0) and game.court.mood_of(guest) > 58.0 and game.court.mood_of(host) > 58.0, "both are happier")
	_check(is_equal_approx(guest.health.maximum, strong), "he is back home")
	_check(soldier.mood == Unit.Mood.HEARTENED, "and so are the soldiers there")
	var before := game.court.mood_of(host)
	game.commands.submit(HoldFeastCommand.new(0, host.entity_id))
	await _ticks(2)
	game.time_played += CourtSystem.FEAST_TIME + 1.0
	await _ticks(CourtSystem.INTERVAL + 2)
	_check(game.court.mood_of(host) - before < 12.0, "the next one so soon is nothing special")


func test_enemies_break_up_a_feast() -> void:
	await _clear()
	var host := _seat(0, Vector3(-40, 0, 0))
	game.economy.account(0).food = 500.0
	game.economy.account(0).gold = 500.0
	game.court.hold_feast(host)
	_check(game.court.is_feasting(0), "they sit down")
	var mood := game.court.mood_of(host)
	_unit(&"soldier", 1, Vector3(-40, 0, 12))
	await _ticks(CourtSystem.INTERVAL + 2)
	_check(not game.court.is_feasting(0) and game.court.mood_of(host) <= mood + 0.5, "and run for their swords")


func test_moods_matter() -> void:
	await _clear()
	var keep := _seat(0, Vector3(-40, 0, 0))
	keep.garrison.lord.rank = 2
	keep.garrison.lord.nature = CourtSystem.Nature.HONOURABLE
	var points := func() -> int: return keep.garrison.points(Garrison.Talent.DEFENCE)
	keep.garrison.lord.mood = 60.0
	var usual: int = points.call()
	game.court.please(keep, 30.0, "Joy")
	_check(points.call() == usual + 1, "content lords do more")
	game.court.please(keep, -80.0, "Grief")
	_check(points.call() == 0, "bitter ones nothing")
	keep.garrison.lord.mood = 50.0
	game.court.stir(0, -8.0, "You broke your word", CourtSystem.Nature.HONOURABLE)
	_check(is_equal_approx(game.court.mood_of(keep), 34.0), "the honourable mind twice as much")
	_check(game.court.talk(keep).begins_with(keep.garrison.lord.name) and game.court.mood_of(keep) > 34.0, "asking helps a little")
	var after := game.court.mood_of(keep)
	game.court.talk(keep)
	_check(is_equal_approx(game.court.mood_of(keep), after), "but only once a day")


func test_a_fed_up_lord_changes_sides() -> void:
	await _clear()
	var home := _seat(0, Vector3(-60, 0, 0))
	var far := _seat(0, Vector3(0, 0, 0))
	_seat(1, Vector3(60, 0, 0))
	await _ticks(CourtSystem.INTERVAL + 2)
	far.garrison.lord.mood = 5.0
	far.garrison.lord.nature = CourtSystem.Nature.JOVIAL
	far.garrison.lord.best = 0.0
	var called := "Somebody Else" # Names are random, and two lords may share one.
	far.garrison.lord.name = called
	await _ticks(CourtSystem.INTERVAL + 2)
	_check(far.garrison.lord.has("fed_up"), "he thinks about it")
	far.garrison.lord.fed_up = CourtSystem.PATIENCE
	await _ticks(CourtSystem.INTERVAL * 2 + 2)
	var gone := game.court.seats(1).filter(func(b: Building) -> bool: return b.garrison.lord.name == called)
	_check(gone.size() == 1 and game.court.seats(0).size() == 1, "and takes his keep along (%s; theirs %s, ours %s)" % [called, game.court.seats(1).map(func(b: Building) -> String: return b.garrison.lord.name), game.court.seats(0).map(func(b: Building) -> String: return b.garrison.lord.name)])
	home.garrison.lord.mood = 0.0
	home.garrison.lord.fed_up = CourtSystem.PATIENCE
	await _ticks(CourtSystem.INTERVAL * 2 + 2)
	_check(home.owner_id == 0, "the last one stays")


func test_an_honoured_lord_starts_a_kingdom() -> void:
	await _clear_for_ai()
	_seat(0, Vector3(-60, 0, 0))
	var far := _seat(0, Vector3(20, 0, 0))
	_seat(1, Vector3(20, 0, 60))
	game._place_finished(&"house", 0, Vector3(20, 0, 16))
	var guard := _unit(&"soldier", 0, Vector3(20, 0, 10))
	far.garrison.admit(guard)
	await _ticks(CourtSystem.INTERVAL + 2)
	var gold := game.economy.account(0).gold
	far.garrison.lord.mood = 5.0
	far.garrison.lord.rank = 3
	far.garrison.lord.fed_up = CourtSystem.PATIENCE
	var called: String = far.garrison.lord.name
	await _ticks(CourtSystem.INTERVAL * 2 + 2)
	var seat := game.founder_count()
	_check(game.court.seats(seat).size() == 1 and game.court.seats(seat)[0].garrison.lord.name == called, "he keeps his keep")
	_check(game.court.seats(0).size() == 1 and game.court.seats(1).size() == 1, "and nobody else gets it")
	_check(called in game.diplomacy.name_of(seat) and game.diplomacy.has_met(0, seat), "under his own name")
	_check(game.diplomacy.are_enemies(0, seat), "at war with his old master")
	var own := game.entities.units_of(seat)
	_check(own.filter(func(u: Unit) -> bool: return u.data.attack != null).size() == 3 and own.any(func(u: Unit) -> bool: return u.data.can_build()), "his garrison and some others follow him (%d)" % own.size())
	_check(game.entities.all_buildings().any(func(b: Building) -> bool: return b.data.id == &"house" and b.owner_id == seat), "so do the villagers")
	_check(game.economy.account(0).gold < gold and game.economy.account(seat).gold >= CourtSystem.DOWRY, "with their share of the gold")
	_check(game.ai_players().any(func(a: AiPlayer) -> bool: return a.player_id == seat), "and he makes his own plans")
	_check(game.neutral != seat and game.get_player_color(seat) != Match.NEUTRAL_COLOR, "in his own colours")
	await _ticks(120)
	game.victory.set_physics_process(true)
	var winners := []
	var note := func(winner: int) -> void: winners.append(winner)
	EventBus.match_ended.connect(note)
	for player_id: int in [1, seat]:
		await _ticks(20)
		_check(winners.is_empty(), "nobody has won while %d stands" % player_id)
		for unit in game.entities.units_of(player_id):
			game.entities.remove(unit.entity_id)
		for building in game.entities.all_buildings():
			if building.owner_id == player_id:
				game.entities.remove(building.entity_id)
	await _ticks(20)
	_check(winners == [0], "only the last kingdom standing")
	EventBus.match_ended.disconnect(note)


func test_court_and_truces_are_saved() -> void:
	await _clear()
	var host := _seat(0, Vector3(-40, 0, 0))
	_seat(1, Vector3(40, 0, 0))
	host.garrison.lord.mood = 71.0
	game.diplomacy._met[Vector2i(0, 1)] = true
	game.diplomacy.propose(0, 1, 2, 0)
	game.diplomacy.answer(1, 0, true)
	game.economy.account(0).food = 500.0
	game.economy.account(0).gold = 500.0
	game.court.hold_feast(host)
	var state := [game.diplomacy.save_state().duplicate(true), game.court.save_state().duplicate(true)]
	var again := DiplomacySystem.new()
	again.setup(game)
	again.load_state(state[0])
	_check(not again.are_enemies(0, 1) and again.truce_left(0, 1) > DayNight.DAY_LENGTH * 1.9, "the truce")
	var court := CourtSystem.new()
	court.setup(game)
	court.load_state(state[1])
	_check(court.is_feasting(0) and court.feasts[host.entity_id].guests.size() == 1, "and the feast")
	_check(host.save_state().garrison.lord.mood == 71.0, "moods go with the lord")
	again.free()
	court.free()


func test_the_ai_weighs_an_offer() -> void:
	await _clear_for_ai()
	_seat(0, Vector3(-60, 0, -60))
	_seat(1, Vector3(60, 0, 60))
	for i in 3:
		_unit(&"soldier", 1, Vector3(50 + i * 3, 0, 44))
	var ai := AiPlayer.new()
	ai.player_id = 1
	game.add_child(ai)
	await _ticks(3)
	game.diplomacy._met[Vector2i(0, 1)] = true
	_check(ai.diplomat.appeal(0, 1, 0) < 0.0, "the strong see no need")
	_check(ai.diplomat.appeal(0, 1, 900) > 0.0, "gold talks")
	_check(ai.diplomat.appeal(0, 2, 0) < ai.diplomat.appeal(0, 1, 0), "a long one is harder to get")
	var fair := ai.diplomat.appeal(0, 1, 400)
	game.diplomacy._broken[0] = 2
	_check(ai.diplomat.appeal(0, 1, 400) < fair - 1.0, "nobody trusts oath breakers")
	game.diplomacy._broken.clear()
	game.economy.account(0).gold = 1000.0
	game.commands.submit(ProposeTruceCommand.new(0, 1, 1, 900))
	await _until(func() -> bool: return not game.diplomacy.are_enemies(0, 1), 12.0)
	_check(not game.diplomacy.are_enemies(0, 1), "it takes the gold")
	await _ticks(20)
	_check(not ai.army._is_at_war(), "and stays at home")
	ai.diplomat._feared[0] = 5000.0
	ai.diplomat._next_ask = 0.0
	game.diplomacy._truces.clear()
	await _until(func() -> bool: return game.diplomacy.offer_between(1, 0) != null, 6.0)
	_check(game.diplomacy.offer_between(1, 0) != null, "the weak ask for one themselves")


## A keep that somebody rules.
func _seat(player_id: int, at: Vector3) -> Building:
	var keep := game._place_finished(&"keep", player_id, at)
	if keep.garrison.lord.is_empty():
		keep.garrison.appoint(0)
	return keep


func _unit(type_id: StringName, player_id: int, at: Vector3) -> Unit:
	return game.entities.spawn_unit(game.get_unit_data(type_id), player_id, at)
