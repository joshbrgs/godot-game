extends MatchTest
## Prisoners, trophies and sacked villages.


func _unit(id: StringName, owner_id: int, at: Vector3) -> Unit:
	return game.entities.spawn_unit(game.get_unit_data(id), owner_id, at)


func _rich(player_id: int, gold := 1000.0) -> Account:
	var account := game.economy.account(player_id)
	account.gold = gold
	return account


func _held(kind: StringName, captor := 0, owner_id := 1, count := 1) -> Captives:
	return game.prison._add(captor, owner_id, kind, count, 0)


func _do(player_id: int, captives: Captives, act: CaptivesCommand.Act) -> void:
	game.commands.submit(CaptivesCommand.new(player_id, captives.id, act))
	await _ticks(2)


func test_some_of_the_fallen_are_prisoners() -> void:
	await _clear()
	game._place_finished(&"keep", 0, Vector3(-60, 0, -60))
	var ours := _unit(&"soldier", 0, Vector3.ZERO)
	var theirs := _unit(&"archer", 1, Vector3(6, 0, 0))
	var wolves := _unit(&"wolf", game.neutral, Vector3(-6, 0, 0))
	var many := theirs.data.soldiers
	ours.process_mode = Node.PROCESS_MODE_DISABLED
	game.prison.alive = 1.0
	var reports: Array[Dictionary] = []
	game.battles.decided.connect(func(_who: int, report: Dictionary) -> void: reports.append(report))
	theirs.health.take_damage(INF, ours.entity_id)
	wolves.health.take_damage(INF, ours.entity_id)
	await _until(func() -> bool: return not reports.is_empty(), 30.0)
	var held := game.prison.of(0)
	_check(held.size() == 1 and held[0].kind == &"archer" and held[0].count == many and held[0].owner_id == 1, "all archers live, and no wolves: %s" % str(held.map(func(c: Captives) -> String: return game.prison.title_of(c))))
	_check(reports.any(func(r: Dictionary) -> bool: return r.captives.size() == 1), "the report says so")
	_check(game.spoils.bodies().all(func(b: Spoils) -> bool: return b.who.id == &"wolf"), "they don't lie there any more")
	_check(game.prison.lost_by(1) == held and game.prison.food_upkeep(0) > 0.0, "and they eat")


func test_dungeons_have_room_for_so_many() -> void:
	await _clear()
	_check(game.prison.capacity(0) == 0, "none without a keep")
	var keep := game._place_finished(&"keep", 0, Vector3(-60, 0, -60))
	_check(game.prison.capacity(0) == PrisonSystem.CELLS, "some in a small one")
	var held := _held(&"soldier", 0, 1, 4)
	await _ticks(PrisonSystem.INTERVAL + 2)
	_check(held in game.prison.held, "they stay")
	game.entities.remove(keep.entity_id)
	await _ticks(PrisonSystem.INTERVAL + 2)
	_check(game.prison.held.is_empty(), "until the keep is gone")


func test_a_ransom_is_asked_and_paid() -> void:
	await _clear()
	game._place_finished(&"keep", 0, Vector3(-60, 0, -60))
	game._place_finished(&"keep", 1, Vector3(60, 0, 60))
	var held := _held(&"soldier", 0, 1, 4)
	var price := game.prison.ransom_for(held)
	_rich(0, 0.0)
	_rich(1)
	await _do(1, held, CaptivesCommand.Act.PAY)
	_check(held in game.prison.held, "nobody has asked yet")
	await _do(1, held, CaptivesCommand.Act.RANSOM)
	_check(not game.prison.is_asked(held), "and it isn't for them to ask")
	await _do(0, held, CaptivesCommand.Act.RANSOM)
	_check(game.prison.is_asked(held), "now somebody has")
	await _do(1, held, CaptivesCommand.Act.REFUSE)
	_check(held in game.prison.held and game.prison.ransom_trouble(held) != "", "refused, and not to be asked again so soon")
	held.ask_again = -INF
	await _do(0, held, CaptivesCommand.Act.RANSOM)
	await _do(1, held, CaptivesCommand.Act.PAY)
	_check(game.prison.held.is_empty() and game.economy.account(0).gold >= price and game.economy.account(1).gold < 1000.0 - price + 20.0, "paid")
	var back := game.entities.units_of(1)
	_check(back.size() == 1 and back[0].squad.alive == 4 and back[0].health.fraction() > 0.0, "four of them are home")


func test_prisoners_can_be_won_over() -> void:
	await _clear()
	game._place_finished(&"keep", 0, Vector3(-60, 0, -60))
	_add_homes()
	var held := _held(&"soldier", 0, 1, 3)
	_rich(0)
	await _do(0, held, CaptivesCommand.Act.SWAY)
	_check(held in game.prison.held, "not before they have thought about it")
	held.since = -PrisonSystem.THINKS
	_check(game.prison.sway_trouble(held) == "", "nothing in the way: %s" % game.prison.sway_trouble(held))
	await _do(0, held, CaptivesCommand.Act.SWAY)
	var own := game.entities.units_of(0)
	_check(game.prison.held.is_empty() and own.size() == 1 and own[0].squad.alive == 3, "three more soldiers")
	_check(game.economy.account(0).gold < 1000.0, "for a price")


func test_mercy_and_cruelty_are_remembered() -> void:
	await _clear()
	game._place_finished(&"keep", 0, Vector3(-60, 0, -60))
	game._place_finished(&"keep", 1, Vector3(60, 0, 60))
	await _do(0, _held(&"soldier", 0, 1, 6), CaptivesCommand.Act.EXECUTE)
	_check(game.renown.of(0) > 0.0 and game.diplomacy.grudge(1, 0) > 0.0, "feared and hated")
	_check(game.entities.units_of(1).is_empty(), "nobody comes home")
	var before := game.renown.of(0)
	var grudge := game.diplomacy.grudge(1, 0)
	await _do(0, _held(&"soldier", 0, 1, 6), CaptivesCommand.Act.FREE)
	_check(game.renown.of(0) < before and game.diplomacy.grudge(1, 0) < grudge, "less so for mercy")
	_check(game.entities.units_of(1).size() == 1 and game.prison.held.is_empty(), "they are home")


func test_a_lord_can_be_a_prisoner() -> void:
	await _clear()
	game._place_finished(&"keep", 0, Vector3(-60, 0, -60))
	_add_homes()
	var keep := game._place_finished(&"keep", 1, Vector3(40, 0, 0))
	keep.garrison.appoint(2, game.soldier, "Old Wat")
	keep.garrison.lord.nature = CourtSystem.Nature.PROUD
	game.prison.lord_lives = 1.0
	game.trophies.win(1, &"troll")
	game.lords._fall(keep, 0)
	await _ticks(2)
	var held := game.prison.of(0)
	_check(held.size() == 1 and held[0].is_lord() and game.prison.title_of(held[0]) == "Old Wat", "he is ours")
	_check(game.prison.count_of(0) == 0, "lords don't share cells")
	_check(game.trophies.of_player(0).any(func(t: TrophySystem.Trophy) -> bool: return t.kind == TrophySystem.BANNER and t.of == 1), "and so is their banner")
	_check(game.trophies.of_player(0).size() == 2 and game.trophies.of_player(1).is_empty(), "and what hung in the hall")
	held[0].since = -PrisonSystem.LORD_THINKS
	_rich(0)
	await _do(0, held[0], CaptivesCommand.Act.SWAY)
	var own := game.entities.units_of(0)
	_check(own.size() == 1 and own[0].squad.rank == 2 and own[0].squad.names[0] == "Old Wat", "he serves us now, rank and all: %s" % game.prison.held.size())


func test_honourable_lords_serve_nobody_else() -> void:
	await _clear()
	game._place_finished(&"keep", 0, Vector3(-60, 0, -60))
	game._place_finished(&"keep", 1, Vector3(60, 0, 60))
	var held := game.prison.hold_lord({name = "Ada", rank = 1, type = &"soldier", nature = CourtSystem.Nature.HONOURABLE}, 1, 0)
	held.since = -PrisonSystem.LORD_THINKS * 2.0
	_rich(0)
	_check(game.prison.sway_trouble(held) != "", "not while their ruler lives")
	_check(game.prison.ransom_for(held) > PrisonSystem.LORDS_RANSOM, "but is worth a lot")


func test_heads_of_monsters_hang_in_the_hall() -> void:
	await _clear()
	var keep := game._place_finished(&"keep", 0, Vector3(-60, 0, -60))
	keep.garrison.appoint(2, game.soldier)
	var ours := _unit(&"soldier", 0, Vector3.ZERO)
	for i in 2:
		_unit(&"troll", game.neutral, Vector3(5, 0, 0)).health.take_damage(INF, ours.entity_id)
	_unit(&"wolf", game.neutral, Vector3(5, 0, 5)).health.take_damage(INF, ours.entity_id)
	await _ticks(2)
	var won := game.trophies.of_player(0)
	_check(won.size() == 1 and won[0].count == 2, "two trolls make one kind")
	_check(game.trophies.pride(0) == TrophySystem.PRIDE, "and the lords are proud")
	for kind: StringName in TrophySystem.NAMES:
		game.trophies.win(0, kind)
		_check(ResourceLoader.exists("res://art/models/props/trophy_%s.res" % kind), "%s has a model" % kind)
	game.trophies.win(0, TrophySystem.BANNER, 1)
	_check(game.trophies.pride(0) == TrophySystem.MOST, "up to a point")
	_check(game.trophies.of_player(0)[0].kind == &"dragon" and game.trophies.of_player(0)[1].kind == TrophySystem.BANNER, "the finest first")
	var room := Interior.new()
	game.interiors.add_child(room)
	room.setup(game, keep, 0)
	_check(room._trophies.size() == game.trophies.of_player(0).size(), "all of them hang there")
	var places := {}
	for child in room.get_children():
		if child is MeshInstance3D and child.position in Interior.TROPHY_WALLS:
			_check(not places.has(child.position), "nothing else in the same place")
			places[child.position] = true
	room.queue_free()


func _village(owner_id := 1) -> Building:
	var hall := game._place_finished(&"village", owner_id, Vector3(20, 0, 0))
	hall.residents = 4.0
	game._place_finished(&"house", owner_id, Vector3(20, 0, 14)).residents = 3.0
	return hall


func test_a_village_can_be_sacked() -> void:
	await _clear()
	game._place_finished(&"keep", 0, Vector3(-60, 0, -60))
	var hall := _village()
	var ours := _unit(&"soldier", 0, hall.door(3.0))
	ours.stance = Unit.Stance.HOLD
	ours.process_mode = Node.PROCESS_MODE_DISABLED
	var guard := _unit(&"soldier", 1, hall.door(8.0))
	guard.process_mode = Node.PROCESS_MODE_DISABLED
	await _ticks(12)
	_check(game.plunder.trouble(0, hall) != "", "not while it is defended")
	game.entities.remove(guard.entity_id)
	await _ticks(12)
	_check(game.plunder.target_near(0, ours.global_position) == hall, "now it is not: %s" % game.plunder.trouble(0, hall))
	_rich(0, 0.0)
	_rich(1)
	var sacked: Array[Dictionary] = []
	game.plunder.sacked.connect(func(_hall: Building, _who: int, haul: Dictionary) -> void: sacked.append(haul))
	game.commands.submit(SackCommand.new(0, hall.entity_id))
	await _until(func() -> bool: return not sacked.is_empty(), PlunderSystem.TAKES + 4.0)
	_check(sacked.size() == 1 and sacked[0].gold > 100.0 and sacked[0].food > 30.0, "there was something to take: %s" % str(sacked))
	_check(game.economy.account(0).gold >= sacked[0].gold and game.economy.account(1).gold < 950.0, "it is ours, and not theirs")
	_check(hall.villagers() == 0 and hall.health.fraction() <= PlunderSystem.LEFT + 0.01 and hall.owner_id == 1, "nobody lives there, but it stands")
	_check(game.renown.of(0) > 0.0 and game.diplomacy.grudge(1, 0) >= 0.9, "and nobody forgets")
	_check(game.plunder.is_bare(hall.entity_id) and game.plunder.target_near(0, ours.global_position) == null, "there is nothing left")


func test_defenders_put_an_end_to_it() -> void:
	await _clear()
	game._place_finished(&"keep", 0, Vector3(-60, 0, -60))
	var hall := _village()
	var ours := _unit(&"soldier", 0, hall.door(3.0))
	ours.process_mode = Node.PROCESS_MODE_DISABLED
	await _ticks(12)
	game.commands.submit(SackCommand.new(0, hall.entity_id))
	await _ticks(60)
	_check(game.plunder.progress(hall) > 0.0, "they are at it")
	_unit(&"soldier", 1, hall.door(8.0)).process_mode = Node.PROCESS_MODE_DISABLED
	await _until(func() -> bool: return not game.plunder.is_at_it(hall), 10.0)
	_check(not game.plunder.is_at_it(hall) and hall.villagers() > 0, "until somebody comes")


func test_computers_deal_with_prisoners() -> void:
	await _clear_for_ai()
	game._place_finished(&"keep", 0, Vector3(-60, 0, -60))
	game._place_finished(&"keep", 1, Vector3(60, 0, 60))
	var ai := AiPlayer.new()
	ai.player_id = 1
	game.add_child(ai)
	var ours := _held(&"soldier", 1, 0, 6)
	var theirs := _held(&"soldier", 0, 1, 6)
	_rich(1, 3000.0)
	game.prison.ransom(theirs)
	await _until(func() -> bool: return theirs not in game.prison.held, 30.0)
	_check(theirs not in game.prison.held, "it pays for its own")
	await _until(func() -> bool: return game.prison.is_asked(ours), 30.0)
	_check(game.prison.is_asked(ours), "and asks for a ransom")


func test_computers_sack_when_they_have_a_reason() -> void:
	await _clear_for_ai()
	game._place_finished(&"keep", 0, Vector3(-60, 0, -60))
	game._place_finished(&"keep", 1, Vector3(60, 0, 60))
	var hall := _village(0)
	var ai := AiPlayer.new()
	ai.player_id = 1
	game.add_child(ai)
	ai.set_physics_process(false)
	var raiders := _unit(&"soldier", 1, hall.door(3.0))
	_rich(1, 2000.0)
	await _ticks(12)
	var force: Array[Unit] = [raiders]
	_check(not ai.army._sack(force, raiders.global_position), "not for nothing")
	game.diplomacy.wrong(0, 1, 1.0)
	_check(ai.army._sack(force, raiders.global_position), "but to pay something back")
	await _ticks(20)
	_check(game.plunder.sacker_of(hall) == 1 and ai.army._sack(force, raiders.global_position), "and they stay until it is done")
	await _until(func() -> bool: return game.plunder.is_bare(hall.entity_id), PlunderSystem.TAKES + 4.0)
	_check(game.plunder.is_bare(hall.entity_id) and not ai.army._sack(force, raiders.global_position), "once")


func test_all_of_it_is_saved() -> void:
	await _clear()
	game._place_finished(&"keep", 0, Vector3(-60, 0, -60))
	var hall := _village()
	_held(&"soldier", 0, 1, 5)
	game.prison.hold_lord({name = "Ada", rank = 1, type = &"soldier"}, 1, 0)
	game.trophies.win(0, &"dragon")
	game.diplomacy.wrong(0, 1, 1.0)
	game.plunder._last[hall.entity_id] = game.time_played
	var id := hall.entity_id
	var state: Dictionary = bytes_to_var(var_to_bytes(game.save_state()))
	await end_match()
	MatchSave.pending = state
	await start_match()
	_check(game.prison.of(0).size() == 2 and game.prison.of(0)[1].lord.name == "Ada" and game.prison.of(0)[0].count == 5, "prisoners")
	_check(game.trophies.of_player(0).size() == 1, "trophies")
	_check(game.diplomacy.grudge(1, 0) > 0.9 and game.plunder.is_bare(id), "and memories")
