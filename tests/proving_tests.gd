extends MatchTest
## The proving grounds: squads that are trained there, one at a time, and bouts in the ring.


func test_squads_are_trained_one_at_a_time() -> void:
	await _clear()
	var grounds := _build(0)
	var gold := game.economy.account(0).gold
	game.economy.account(0).add(Account.Kind.GOLD, 500.0)
	var first := game.entities.spawn_unit(game.soldier, 0, Vector3(-2, 0, 9))
	var second := game.entities.spawn_unit(game.archer, 0, Vector3(2, 0, 9))
	game.commands.submit(GarrisonCommand.new(0, PackedInt32Array([first.entity_id, second.entity_id]), grounds.entity_id))
	await _until(func() -> bool: return grounds.garrison.size() == 2, 12.0)
	_check(grounds.garrison.size() == 2, "both go in")
	await _ticks(Training.INTERVAL * 3)
	var pupil := game.training.pupil(grounds)
	_check(pupil != null and game.economy.account(0).gold < gold + 500.0, "one is taught, for gold")
	_check(game.training.progress(grounds) > 0.0 and game.training.progress(grounds) < 0.1, "slowly (%.3f)" % game.training.progress(grounds))
	_check(game.training.describe(grounds).contains("Corporal"), "the panel tells: %s" % game.training.describe(grounds))
	var id: int = pupil.state.id
	var other := grounds.garrison.member_ids()[1] if grounds.garrison.member_ids()[0] == id else grounds.garrison.member_ids()[0]
	var saved := bytes_to_var(var_to_bytes(game.training.save_state())) as Dictionary
	game.training._schools.clear()
	game.training.load_state(saved)
	_check(game.training.pupil(grounds) != null and game.training.pupil(grounds).state.id == id, "saved")
	_finish_lesson(grounds)
	await _ticks(Training.INTERVAL + 1)
	_check(_rank(grounds, id) == 1 and _rank(grounds, other) == 0, "one of them is a corporal, the other has to wait")
	await _ticks(Training.INTERVAL)
	_check(game.training.pupil(grounds) != null and game.training.pupil(grounds).state.id == id, "until the first is done")
	_finish_lesson(grounds)
	await _ticks(Training.INTERVAL * 2 + 2)
	var out := game.entities.get_unit(id)
	_check(out != null and out.squad.rank == Training.highest(grounds), "who can't learn more here comes out")
	_check(game.training.pupil(grounds) != null and game.training.pupil(grounds).state.id == other, "and the next one's turn has come")


func test_nobody_is_taught_without_gold() -> void:
	await _clear()
	var grounds := _build(0)
	game.economy.account(0).gold = 0.0
	var unit := game.entities.spawn_unit(game.soldier, 0, Vector3(0, 0, 9))
	grounds.garrison.admit(unit)
	await _ticks(Training.INTERVAL * 2)
	_check(game.training.pupil(grounds) == null and grounds.garrison.size() == 1, "they wait")
	game.entities.remove(grounds.entity_id)
	await _ticks(Training.INTERVAL + 1)
	_check(game.training._schools.is_empty(), "and nothing is left of a school that is gone")


func test_a_duel_in_the_ring() -> void:
	await _clear()
	var grounds := _build(0)
	var captain := await _go_in(grounds)
	var room := game.interiors.room_at(captain.global_position)
	_check(room != null and room.kind == Interior.RING, "there is a ring inside")
	_check(room.at_hand(captain)[1] == InteriorSystem.LEAVE, "the master stands further in")
	captain.global_position = room.to_global(Interior.MASTER_AT + Vector3(-1.2, 0, 0))
	await _ticks(2)
	_check(room.at_hand(captain)[1] == InteriorSystem.BOUT, "one can talk to the master-at-arms")
	captain.health.restore(captain.health.maximum * 0.5)
	game.commands.submit(BoutCommand.new(0, captain.entity_id, Bouts.Kind.PAIRS))
	await _ticks(2)
	_check(game.bouts.bout_at(grounds.entity_id) == null, "two against two only after one against one")
	var account := game.economy.account(0)
	var gold := account.gold
	var learned := captain.squad.experience
	game.commands.submit(BoutCommand.new(0, captain.entity_id, Bouts.Kind.DUEL))
	await _ticks(2)
	var bout := game.bouts.bout_at(grounds.entity_id)
	_check(bout != null and bout.foes.size() == 1 and bout.friends.is_empty(), "one against one")
	_check(is_equal_approx(captain.health.fraction(), 1.0) and captain.health.sealed, "fresh, and nobody can hit yet")
	await _until(func() -> bool: return bout.phase == Bouts.Phase.FIGHT, 5.0)
	await _until(func() -> bool: return captain.health.fraction() < 1.0, 12.0)
	_check(captain.health.fraction() < 1.0 and not captain.health.is_dead(), "the other one comes for them")
	var foe := game.entities.get_unit(bout.foes[0])
	foe.health.take_damage(1000.0, captain.entity_id)
	await _ticks(3)
	_check(bout.phase == Bouts.Phase.OVER and bout.won, "won, and nobody died")
	_check(account.gold >= gold + Bouts.PURSES[0] and captain.squad.experience > learned, "it pays and teaches")
	await _until(func() -> bool: return game.bouts.bout_at(grounds.entity_id) == null, 6.0)
	_check(room.units() == [captain], "everybody else is gone")
	_check(is_equal_approx(captain.health.fraction(), 0.5) and not captain.health.stands and not captain.health.sealed, "and the captain is as before")
	_check(game.bouts.trouble(0, Bouts.Kind.PAIRS) == "" and game.bouts.trouble(0, Bouts.Kind.THREES) != "", "the next kind is open")
	_check(not game.bouts.is_fresh(0, Bouts.Kind.DUEL) and game.bouts.is_fresh(0, Bouts.Kind.PAIRS), "once a day in full")


func test_losing_costs_nothing() -> void:
	await _clear()
	var grounds := _build(0)
	var captain := await _go_in(grounds)
	game.bouts._wins[0] = PackedInt32Array([1, 1, 1, 1, 0])
	game.commands.submit(BoutCommand.new(0, captain.entity_id, Bouts.Kind.ONE_THREE))
	await _ticks(2)
	var bout := game.bouts.bout_at(grounds.entity_id)
	_check(bout != null and bout.foes.size() == 3, "alone against three")
	var id := captain.entity_id
	await _until(func() -> bool: return bout.phase == Bouts.Phase.OVER, 60.0)
	_check(bout.phase == Bouts.Phase.OVER and not bout.won, "who just stands there loses")
	_check(game.entities.get_unit(id) == captain and captain.squad.alive == 1, "but lives")
	await _until(func() -> bool: return game.bouts.bout_at(grounds.entity_id) == null, 6.0)
	_check(is_equal_approx(captain.health.fraction(), 1.0), "unhurt")


func test_three_against_three_goes_on_and_on() -> void:
	await _clear()
	var grounds := _build(0)
	var captain := await _go_in(grounds)
	game.bouts._wins[0] = PackedInt32Array([1, 1, 0, 0, 0])
	game.commands.submit(BoutCommand.new(0, captain.entity_id, Bouts.Kind.THREES))
	await _ticks(2)
	var bout := game.bouts.bout_at(grounds.entity_id)
	_check(bout.friends.size() == 2 and bout.foes.size() == 3, "three against three")
	await _until(func() -> bool: return bout.phase == Bouts.Phase.FIGHT, 5.0)
	var saved := bytes_to_var(var_to_bytes(game.bouts.save_state())) as Dictionary
	game.bouts._bouts.clear()
	game.bouts.load_state(saved)
	bout = game.bouts.bout_at(grounds.entity_id)
	_check(bout != null and bout.foes.size() == 3, "saved")
	captain.health.protection = 1.0 # Only to see what the others do.
	await _until(func() -> bool: return bout.friends.size() + bout.foes.size() < 5, 40.0)
	_check(bout.friends.size() + bout.foes.size() < 5, "they fight each other until somebody yields")
	var ids := bout.friends + bout.foes
	captain.health.protection = 0.0
	game.commands.submit(EnterCommand.new(0, captain.entity_id, 0))
	await _ticks(3)
	_check(game.bouts.bout_at(grounds.entity_id) == null and ids.all(func(i: int) -> bool: return game.entities.get_unit(i) == null), "who walks out gives up, and nobody follows them outside")
	_check(captain.global_position.distance_to(game.interiors.door_of(grounds)) < 3.0 and not captain.health.stands, "at the door, and mortal")


func test_the_master_at_arms_offers_bouts() -> void:
	await _clear()
	var grounds := _build(0)
	var captain := await _go_in(grounds)
	var room := game.interiors.room_at(captain.global_position)
	captain.global_position = room.to_global(Interior.MASTER_AT + Vector3(-1.5, 0, 0))
	await _ticks(3)
	var hand := (game.get_node(^"PlayerController") as PlayerController).captain.at_hand()
	_check(not hand.is_empty() and hand[0] == "talk to the master-at-arms", "the prompt")
	if hand.is_empty():
		return
	(hand[1] as Callable).call()
	var talk := game.find_child("TalkView", true, false) as TalkView
	_check(talk != null and talk.visible and talk.answers().size() == Bouts.Kind.size() + 2, "each kind, a question and a way out")
	talk.choose(1)
	_check(talk.visible and talk.says().contains("Walk before"), "what is still locked says so")
	talk.choose(0)
	await _ticks(3)
	_check(not talk.visible and game.bouts.bout_at(grounds.entity_id) != null, "and off one goes")


func _finish_lesson(grounds: Building) -> void:
	game.training._schools[grounds.entity_id].learned = 1000.0


func _rank(grounds: Building, id: int) -> int:
	var member := grounds.garrison.member(id)
	return Squad.rank_for(member.data, member.state.experience) if member else -1


func _build(owner_id: int) -> Building:
	game._place_finished(&"proving_grounds", owner_id, Vector3.ZERO)
	return _newest_building()


## A captain alone in the ring of those grounds.
func _go_in(grounds: Building) -> Unit:
	await _navmesh_settled()
	var unit := game.entities.spawn_unit(game.soldier, 0, game.interiors.door_of(grounds))
	await _ticks(1)
	(game.get_node(^"PlayerController") as PlayerController).captain.take_over(unit)
	await _ticks(6)
	game.commands.submit(EnterCommand.new(0, unit.entity_id, grounds.entity_id))
	await _until(func() -> bool: return game.interiors.room_at(unit.global_position) != null, 3.0)
	await _ticks(3)
	return unit
