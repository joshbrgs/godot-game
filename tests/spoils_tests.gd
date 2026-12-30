extends MatchTest
## What there is to gain from battles, and from keeps that fall.


func test_the_fallen_leave_something() -> void:
	await _clear()
	var archers := _unit(&"archer", 1, Vector3(0, 0, 0))
	var others := _unit(&"soldier", 1, Vector3(3, 0, 0))
	var wolf := _unit(&"wolf", game.neutral, Vector3(40, 0, 40))
	for unit: Unit in [archers, others, wolf]:
		unit.health.take_damage(INF, 0)
	await _ticks(2)
	_check(game.spoils.heaps.size() == 1, "one heap for one fight, and nothing from a wolf")
	var heap := game.spoils.heaps[0]
	_check(heap.haul.gold > 10.0 and heap.arrows > 0, "gold and arrows: %s" % heap.describe())
	heap.since = game.time_played - SpoilsSystem.LASTS - 1.0
	await _ticks(SpoilsSystem.INTERVAL + 2)
	_check(game.spoils.heaps.is_empty(), "not for ever")


func test_squads_bring_it_home() -> void:
	await _clear()
	var keep := game._place_finished(&"keep", 0, Vector3(-24, 0, -24))
	await _navmesh_settled()
	game.spoils.drop(Vector3(20, 0, 20), {gold = 500.0, weapons = [CargoSystem.get_gear(&"mail").item()]})
	var squad := _unit(&"soldier", 0, Vector3(23, 0, 20))
	var foe := _unit(&"soldier", 1, Vector3(26, 0, 30))
	foe.process_mode = Node.PROCESS_MODE_DISABLED
	squad.stance = Unit.Stance.HOLD
	await _ticks(SpoilsSystem.INTERVAL * 2)
	_check(squad.haul.is_empty(), "not while the enemy is there")
	game.entities.remove(foe.entity_id)
	await _ticks(SpoilsSystem.INTERVAL * 2)
	_check(squad.haul.get("gold", 0.0) == SpoilsSystem.BURDEN * squad.squad.alive, "as much as they can carry")
	_check(squad.gear.get(GearData.Slot.ARMOR) == &"mail", "and they put the mail on")
	_check(game.spoils.heaps.size() == 1 and game.spoils.heaps[0].haul.gold == 500.0 - squad.haul.gold, "the rest stays")
	var wagon := _unit(&"caravan", 0, Vector3(16, 0, 20))
	await _ticks(SpoilsSystem.INTERVAL * 2)
	_check(game.spoils.heaps.is_empty() and wagon.haul.gold > 300.0 and wagon.order != null, "a wagon takes everything, and leaves for home")
	var before := game.economy.account(0).gold
	game.commands.submit(MoveCommand.new(0, PackedInt32Array([squad.entity_id]), keep.approach_point(Vector3.ZERO, 2.0)))
	await _until(func() -> bool: return squad.haul.is_empty() and wagon.haul.is_empty(), 90.0)
	_check(game.economy.account(0).gold >= before + 500.0, "all of it gets home")


func test_it_can_be_lost_again() -> void:
	await _clear()
	var squad := _unit(&"soldier", 0, Vector3.ZERO)
	squad.set_haul({gold = 60.0})
	var foe := _unit(&"soldier", 1, Vector3(30, 0, 30))
	squad.health.take_damage(INF, foe.entity_id)
	await _ticks(2)
	_check(game.spoils.heaps.size() == 1 and game.spoils.heaps[0].haul.gold > 60.0, "it lies there with their own")
	_check(game.cargo.laden(1).is_empty(), "nobody drives off with it")


func test_named_weapons_lie_there() -> void:
	await _clear()
	var bearer := _unit(&"soldier", 1, Vector3.ZERO)
	bearer.relic = {name = "Old Mercy", kind = AttackData.Kind.BLADE}
	bearer.health.take_damage(INF, 0)
	await _ticks(2)
	_check("Old Mercy" in game.spoils.names(), "and are not lost")
	_unit(&"soldier", 0, Vector3(3, 0, 0))
	await _ticks(SpoilsSystem.INTERVAL * 2)
	_check(game.spoils.heaps.is_empty() and game.entities.units_of(0)[0].relic.get("name", "") == "Old Mercy", "until somebody picks them up")


func test_captains_pick_it_up_themselves() -> void:
	await _clear()
	var squad := _unit(&"archer", 0, Vector3.ZERO)
	controller.captain.take_over(squad)
	await _ticks(3)
	squad.arrows = 0
	game.spoils.drop(Vector3(2, 0, 0), {gold = 30.0}, 8)
	await _ticks(SpoilsSystem.INTERVAL * 2)
	_check(squad.haul.is_empty(), "not by itself")
	var hand := controller.captain.at_hand()
	_check(hand.size() == 2 and "30 gold, 8 arrows" in hand[0], "one is asked: %s" % [hand])
	(hand[1] as Callable).call()
	await _ticks(3)
	_check(squad.haul.get("gold", 0.0) == 30.0 and squad.arrows == 8 and game.spoils.heaps.is_empty(), "arrows for the quiver, too")


func test_buildings_leave_rubble() -> void:
	await _clear()
	var house := game._place_finished(&"house", 1, Vector3(0, 0, 0))
	house.residents = 3.0
	house.health.take_damage(INF, 0)
	await _ticks(2)
	_check(game.spoils.heaps.size() == 1 and game.spoils.heaps[0].haul.wood > 0.0 and game.spoils.heaps[0].haul.gold >= SpoilsSystem.VILLAGER * 3, "a little of everything")


func test_a_keep_gives_much_more() -> void:
	var keep := await _taken_keep()
	_check(game.economy.account(0).gold >= 600.0 and game.economy.account(0).ore >= 60.0, "a share of the stores")
	_check(game.economy.account(1).gold <= 401.0, "that the loser no longer has")
	_check(game.cargo.armoury(0).size() == 2 and game.cargo.armoury(1).is_empty(), "and the armoury")
	_check(game.spoils.has_chest(keep), "and there is a chest")
	var squad := _unit(&"soldier", 0, Vector3(0, 0, 12))
	controller.captain.take_over(squad)
	await _ticks(3)
	game.commands.submit(EnterCommand.new(0, squad.entity_id, keep.entity_id))
	await _until(func() -> bool: return game.interiors.room_at(squad.global_position) != null, 20.0)
	var room := game.interiors.room_at(squad.global_position)
	_check(room != null, "in the hall")
	if room == null:
		return
	squad.global_position = room.to_global(Interior.CHEST_AT + Vector3(0, 0, 0.9))
	await _ticks(2)
	_check(room.at_hand(squad).size() == 2 and room.at_hand(squad)[1] == SpoilsSystem.CHEST, "to be opened in person")
	var before := game.economy.account(0).gold
	game.commands.submit(VisitCommand.new(0, squad.entity_id, SpoilsSystem.CHEST))
	await _ticks(3)
	_check(game.economy.account(0).gold > before + 100.0 and game.spoils.was_opened(keep), "once")


func test_sacking_a_keep() -> void:
	var keep := await _taken_keep()
	var state := bytes_to_var(var_to_bytes(game.spoils.save_state())) as Dictionary
	game.spoils.load_state({chests = state.chests})
	_check(game.spoils.can_sack(keep), "still after a save")
	var gold := game.economy.account(0).gold
	var price := keep.data.cost.total()
	var id := keep.entity_id
	game.commands.submit(DemolishCommand.new(0, id))
	await _ticks(3)
	_check(game.entities.get_building(id) == null, "it is gone")
	_check(game.economy.account(0).gold < gold + 20.0, "nothing is theirs yet")
	var total := 0.0
	for heap in game.spoils.heaps:
		total += SpoilsSystem.weight(heap.haul)
	_check(total > price, "but there is more than it cost in front of it")


func test_the_computer_gathers_it() -> void:
	await _clear_for_ai()
	game._place_finished(&"keep", 1, Vector3(0, 0, -30))
	await _navmesh_settled()
	_unit(&"caravan", 1, Vector3(8, 0, -16))
	game.spoils.drop(Vector3(10, 0, 20), {gold = 200.0})
	game.spoils.heaps[0].known[1] = true
	var ai := AiPlayer.new()
	ai.player_id = 1
	game.add_child(ai)
	await _until(func() -> bool: return game.spoils.heaps.is_empty(), 90.0)
	_check(game.spoils.heaps.is_empty(), "with a wagon")


## Player 1 loses its only keep, with 1000 gold, 100 ore and two things in the armoury, to player 0.
func _taken_keep() -> Building:
	await _clear()
	game.victory.set_physics_process(false)
	var keep := game._place_finished(&"keep", 1, Vector3(0, 0, 0))
	await _navmesh_settled()
	game.economy.account(0).gold = 0.0
	game.economy.account(0).ore = 0.0
	game.economy.account(1).gold = 1000.0
	game.economy.account(1).ore = 100.0
	game.cargo.armoury(1).append_array([CargoSystem.get_gear(&"padded").item(), CargoSystem.get_gear(&"mail").item()])
	var attacker := _unit(&"soldier", 0, Vector3(0, 0, 14))
	attacker.process_mode = Node.PROCESS_MODE_DISABLED
	await _ticks(4)
	keep.health.take_damage(100000.0, attacker.entity_id)
	await _ticks(2)
	game.lords.lord_of(keep).health.take_damage(INF, attacker.entity_id)
	await _ticks(3)
	game.entities.remove(attacker.entity_id)
	return game.entities.all_buildings().filter(func(b: Building) -> bool: return b.data.is_base)[0]


func _unit(id: StringName, owner_id: int, at: Vector3) -> Unit:
	return game.entities.spawn_unit(game.get_unit_data(id), owner_id, at)
