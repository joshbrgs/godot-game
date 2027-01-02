extends MatchTest
## What there is to gain from battles, and from keeps that fall.


func test_the_fallen_leave_something() -> void:
	await _clear()
	var archers := _unit(&"archer", 1, Vector3(0, 0, 0))
	var others := _unit(&"soldier", 1, Vector3(3, 0, 0))
	var wolf := _unit(&"wolf", game.neutral, Vector3(40, 0, 40))
	var many := archers.data.soldiers + others.data.soldiers + wolf.data.soldiers
	for unit: Unit in [archers, others, wolf]:
		unit.health.take_damage(INF, 0)
	await _ticks(2)
	var dead := game.spoils.bodies()
	_check(dead.size() == many and game.spoils.heaps.size() == dead.size(), "everybody lies there, %d" % dead.size())
	var gold := 0.0
	for body in dead:
		gold += body.haul.get("gold", 0.0)
		_check(body.is_empty() == (body.who.id == &"wolf"), "each has something, but wolves: %s" % body.describe())
		_check(body.arrows == (SpoilsSystem.ARROWS_EACH if body.who.id == &"archer" else 0), "and archers have arrows")
	_check(gold > 10.0, "all in all %.0f gold" % gold)
	for body in dead:
		body.since = game.time_played - SpoilsSystem.LASTS - 1.0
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
	_check(game.spoils.heaps.any(func(h: Spoils) -> bool: return h.haul.get("gold", 0.0) > 60.0), "it lies there with their own")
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
	_check(game.entities.units_of(0)[0].relic.get("name", "") == "Old Mercy", "until somebody picks them up")


func test_whoever_holds_the_field_gets_it() -> void:
	await _clear()
	game.prison.alive = 0.0 # Nobody is only wounded.
	game._place_finished(&"keep", 0, Vector3(-60, 0, -60))
	var ours := _unit(&"soldier", 0, Vector3.ZERO)
	var theirs := _unit(&"archer", 1, Vector3(6, 0, 0))
	var late := _unit(&"archer", 1, Vector3(20, 0, 0))
	var each := theirs.data.soldiers
	for unit: Unit in [ours, theirs, late]:
		unit.process_mode = Node.PROCESS_MODE_DISABLED
	var said: Array[Dictionary] = []
	game.battles.decided.connect(func(who: int, report: Dictionary) -> void:
		if who == 0:
			said.append(report))
	var before := game.economy.account(0).gold
	theirs.health.take_damage(INF, ours.entity_id)
	await _ticks(2)
	_check(game.battles.battles.size() == 1, "there is a battle")
	var battle := game.battles.battles[0]
	battle.last -= BattleSystem.CALM
	await _ticks(BattleSystem.INTERVAL * 2)
	_check(said.is_empty() and game.economy.account(0).gold < before + 3.0, "not while others of theirs stand there")
	late.health.take_damage(INF, ours.entity_id)
	await _ticks(2)
	battle.last -= BattleSystem.CALM
	await _ticks(BattleSystem.INTERVAL * 2)
	_check(said.size() == 1 and said[0].won and said[0].theirs.Archer == each * 2, "then it is won: %s" % [said])
	_check(said[0].loot.gold > 6.0 and absf(game.economy.account(0).gold - before - said[0].loot.gold) < 3.0, "and the gold is theirs")
	_check(game.spoils.bodies().size() == each * 2 and game.spoils.known_to(0).is_empty(), "the dead still lie there, with nothing on them")


func test_a_captain_searches_them_first() -> void:
	await _clear()
	game._place_finished(&"keep", 0, Vector3(-60, 0, -60))
	var ours := _unit(&"soldier", 0, Vector3.ZERO)
	controller.captain.take_over(ours)
	var theirs := _unit(&"archer", 1, Vector3(3, 0, 0))
	theirs.process_mode = Node.PROCESS_MODE_DISABLED
	theirs.health.take_damage(INF, ours.entity_id)
	await _ticks(2)
	_check(game.spoils.ground_of(ours) != null, "they can be searched at once")
	game.battles.battles[0].last -= BattleSystem.CALM
	await _ticks(BattleSystem.INTERVAL * 3)
	_check(not game.spoils.known_to(0).is_empty() and game.battles.battles.size() == 1, "nobody takes it from under their hands")
	var hand := controller.captain.at_hand()
	_check(hand.size() == 2 and "the fallen Archer" in hand[0], "and one is asked: %s" % [hand])
	game.commands.submit(LootCommand.new(0, ours.entity_id))
	await _ticks(3)
	_check(ours.haul.get("gold", 0.0) > 0.0, "what they take is in their pack")
	controller.captain.let_go()
	await _ticks(BattleSystem.INTERVAL * 3)
	_check(game.battles.battles.is_empty() and game.spoils.known_to(0).is_empty(), "the others gather the rest")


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
	_check(hand.size() == 2 and "search 30 gold, 8 arrows" in hand[0], "one is asked: %s" % [hand])
	var searched := [false]
	controller.captain.searching.connect(func() -> void: searched[0] = true, CONNECT_ONE_SHOT)
	(hand[1] as Callable).call()
	_check(searched[0], "and goes through it by hand")
	game.commands.submit(LootCommand.new(0, squad.entity_id))
	await _ticks(3)
	_check(squad.haul.get("gold", 0.0) == 30.0 and squad.arrows == 8 and game.spoils.heaps.is_empty(), "arrows for the quiver, too")


func test_captains_choose_what_to_carry() -> void:
	await _clear()
	var squad := _unit(&"soldier", 0, Vector3.ZERO)
	controller.captain.take_over(squad)
	await _ticks(3)
	var most := SpoilsSystem.most(squad)
	squad.set_haul({wood = most})
	game.spoils.drop(Vector3(1, 0, 0), {gold = 50.0, weapons = [CargoSystem.get_gear(&"mail").item(), CargoSystem.get_gear(&"plate").item()]})
	_check(controller.captain.at_hand().size() == 2, "a full pack can still be searched")
	var view: LootView = get_tree().root.find_children("*", "Control", true, false).filter(func(c: Control) -> bool: return c is LootView).front()
	(controller.captain.at_hand()[1] as Callable).call()
	await _ticks(1)
	var rows: Array = view.find_children("*", "Button", true, false).map(func(b: Button) -> String: return b.text)
	_check(view.visible and controller.menu_open, "a page to go through it")
	_check("50 gold" in rows and "%d wood" % most in rows and CargoSystem.get_gear(&"mail").display_name in rows, "both sides: %s" % [rows])
	view.close()
	_check(not controller.menu_open, "and closed again")
	var Place := SpoilsSystem.Place
	game.commands.submit(ShiftLootCommand.new(0, squad.entity_id, "gold", Place.GROUND, Place.PACK))
	await _ticks(2)
	_check(squad.haul.get("gold", 0.0) == 0.0, "not while the pack is full")
	game.commands.submit(ShiftLootCommand.new(0, squad.entity_id, "wood", Place.PACK, Place.GROUND))
	game.commands.submit(ShiftLootCommand.new(0, squad.entity_id, "gold", Place.GROUND, Place.PACK))
	await _ticks(2)
	_check(squad.haul.get("gold", 0.0) == 50.0 and not squad.haul.has("wood"), "room is made on purpose: %s" % [squad.haul])
	var heap := game.spoils.ground_of(squad)
	_check(heap and heap.haul.get("wood", 0.0) == most and not heap.haul.has("gold"), "and the rest lies there")
	game.commands.submit(ShiftLootCommand.new(0, squad.entity_id, CargoSystem.get_gear(&"mail").display_name, Place.GROUND, Place.WORN))
	await _ticks(2)
	_check(squad.worn(GearData.Slot.ARMOR).id == &"mail", "put on")
	var plate := CargoSystem.get_gear(&"plate")
	game.commands.submit(ShiftLootCommand.new(0, squad.entity_id, plate.display_name, Place.GROUND, Place.WORN))
	await _ticks(2)
	_check(squad.worn(GearData.Slot.ARMOR).id == &"plate", "something better")
	_check(heap.haul.weapons.size() == 1 and heap.haul.weapons[0].gear == &"mail", "and the old one is left in its place")
	game.commands.submit(ShiftLootCommand.new(0, squad.entity_id, plate.display_name, Place.WORN, Place.PACK))
	await _ticks(2)
	_check(squad.worn(GearData.Slot.ARMOR) == null and squad.haul.weapons.size() == 1, "taken off and packed")
	var wagon := _unit(&"caravan", 0, Vector3(-4, 0, 0))
	wagon.stance = Unit.Stance.HOLD
	game.commands.submit(ShiftLootCommand.new(0, squad.entity_id, "gold", Place.PACK, Place.WAGON))
	await _ticks(2)
	_check(wagon.haul.get("gold", 0.0) == 50.0 and not squad.haul.has("gold"), "into a wagon nearby")


func test_the_loot_page_compares() -> void:
	var mail := CargoSystem.get_gear(&"mail")
	var plate := CargoSystem.get_gear(&"plate")
	var lines := ItemCompare.lines(plate.item(), mail.item())
	var by_label := {}
	for line in lines:
		by_label[line.label] = line
	_check(is_equal_approx(by_label["Averts blades"].change, 12.0) and by_label["Averts blades"].value == "32%", "better against blades: %s" % [lines])
	_check(is_equal_approx(by_label["Speed"].change, -8.0), "but slower")

	await _clear()
	var squad := _unit(&"soldier", 0, Vector3.ZERO)
	controller.captain.take_over(squad)
	await _ticks(3)
	squad.wear(GearData.Slot.ARMOR, mail)
	game.spoils.drop(Vector3(1, 0, 0), {gold = 20.0, weapons = [plate.item()]})
	var view: LootView = get_tree().root.find_children("*", "Control", true, false).filter(func(c: Control) -> bool: return c is LootView).front()
	view.open()
	await _ticks(1)
	var Place := SpoilsSystem.Place
	var lying := {what = plate.display_name, from = Place.GROUND, item = plate.item()}
	_check(view._first_choice(lying) == Place.WORN, "a double click puts on what fits")
	_check(view._first_choice({what = "gold", from = Place.GROUND}) == Place.PACK, "and picks up goods")
	_check(view._first_choice({what = mail.display_name, from = Place.WORN, item = mail.item()}) == Place.PACK, "and takes off what is worn")
	view._point(lying)
	var said := view._details.get_parsed_text()
	_check("(+12)" in said and "(-8)" in said and mail.display_name in said, "pointing at it sets it beside what they wear: %s" % said)
	var worn_tiles: Array = view._slots[GearData.Slot.ARMOR].get_children().filter(func(c: Node) -> bool: return c is Button)
	_check(worn_tiles.size() == 1 and (worn_tiles[0] as Button).text == mail.display_name, "what they wear sits in its slot")
	view.close()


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
