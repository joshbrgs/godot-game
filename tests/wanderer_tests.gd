extends MatchTest
## From nobody to a ruler: see [WandererSystem].


func start_match() -> void:
	settled = false
	var settings := MatchSettings.new()
	settings.size = 256
	settings.map_seed = 5
	settings.start = MatchSettings.Start.WANDERER
	MatchSettings.current = settings
	map = load("res://maps/realm.tscn")
	game = map.instantiate()
	add_child(game)
	controller = game.get_node("PlayerController")
	await _navmesh_settled()
	while game.wanderer.unit() == null:
		await get_tree().physics_frame
	for ai in game.ai_players():
		ai.queue_free()
	controller.captain.take_over(game.wanderer.unit())
	await _ticks(6)


func end_match() -> void:
	await super()
	MatchSettings.current = MatchSettings.new()


func _me() -> Unit:
	return game.wanderer.unit()


func _go(at: Vector3) -> void:
	_me().global_position = game.navigation.closest_point(at)
	_me().reset_physics_interpolation()
	await _ticks(14)


func _do(what: StringName) -> void:
	game.commands.submit(WandererCommand.new(0, game.wanderer.unit_id, what))
	await _ticks(4)


func _beside(building: Building) -> void:
	await _go(game.tradesfolk.place_of(building))


func test_one_begins_alone_beside_a_hamlet() -> void:
	var who := _me()
	_check(game.entities.units_of(0).size() == 1 and who.squad.alive == 1, "alone")
	_check(game.wanderer.hamlet().size() >= 6, "a hamlet: %d buildings" % game.wanderer.hamlet().size())
	for kind: StringName in [&"village", &"tavern", &"market"]:
		_check(game.wanderer.place(kind) != null, "with a %s" % kind)
	_check(not game.diplomacy.are_enemies(0, 1) and not game.diplomacy.are_enemies(0, game.free_folk), "nobody minds one")
	_check(game.diplomacy.are_enemies(0, game.neutral), "but outlaws and wolves do")
	controller.captain.let_go()
	await _ticks(4)
	_check(controller.captain.is_active(), "there is no view from above")
	await _ticks(60)
	for quest in game.quests.pinned(0):
		print("    notice: %s %s %d for %d gold" % [Quest.Kind.find_key(quest.kind), quest.what, quest.needed, quest.gold])
	_check(game.quests.pinned(0).size() > 0, "there is something on the board")
	_check(game.quests.pinned(0).all(func(q: Quest) -> bool: return q.kind in [Quest.Kind.HUNT, Quest.Kind.SUPPLY]), "nothing for an army")
	game.fog.update_all()
	await _ticks(300)
	_check(game.wanderer.active and _me() != null, "and it goes on")


func test_goods_go_to_the_pack_and_sell() -> void:
	var who := _me()
	game.wanderer.gather(who, "wood", 20.0)
	_check(who.haul.get("wood", 0.0) == 20.0 and game.economy.account(0).wood == 0.0, "on one's back")
	var ore := game.economy.deposits[0]
	await _go(Vector3(ore.x, 0, ore.z))
	_check(game.wanderer.has_vein(who) and game.outlaw.at_leisure(who)[0] in ["dig for ore", "chop wood"], "ore in the ground")
	game.commands.submit(OutlawCommand.new(0, who.entity_id, OutlawSystem.DIG))
	await _ticks(4)
	_check(who.haul.get("ore", 0.0) > 0.0, "and some of it in the pack")
	var market := game.wanderer.place(&"market")
	await _beside(market)
	var before := game.economy.account(0).gold
	game.commands.submit(TradeCommand.new(0, who.entity_id, market.entity_id, "wood", false))
	await _ticks(4)
	_check(game.economy.account(0).gold > before, "sold")
	_check(game.wanderer.stock(Account.Kind.WOOD) == 10.0, "ten at a time")
	var cost := Cost.new()
	cost.wood = 8
	_check(game.wanderer.pay(cost) and who.haul.wood == 2.0 and not game.wanderer.pay(cost), "paid out of the pack")


func test_notices_bring_prey_and_a_name() -> void:
	await _ticks(60)
	var hunt := Quest.new()
	hunt.id = 900
	hunt.kind = Quest.Kind.HUNT
	hunt.what = &"wolf"
	hunt.needed = 3
	hunt.gold = 50
	hunt.board = game.wanderer.place(&"tavern").entity_id
	game.quests._pin(0, hunt)
	game.quests.take(0, 900)
	await _ticks(40)
	_check(game.wanderer._prey.has(900), "they know where")
	var wolves := game.entities.all_units().filter(func(u: Unit) -> bool: return u.data.id == &"wolf" and u.global_position.distance_to(game.wanderer._prey[900]) < 20.0)
	_check(wolves.size() == 1 and wolves[0].squad.alive == 3, "three wolves")
	_check(game.wanderer.marks().any(func(m: Array) -> bool: return m[2] == "Hunt"), "on the compass")
	game.quests._on_harmed(_me(), wolves[0].health, 3)
	await _ticks(20)
	_check(game.wanderer.fame >= WandererSystem.FOR_QUEST and game.economy.account(0).gold >= 50.0, "a name and some gold")


func test_the_way_to_a_keep() -> void:
	var w := game.wanderer
	await _beside(w.place(&"tavern"))
	w.fame = 30.0
	game.economy.account(0).gold = 1000.0
	for i in 3:
		await _do(WandererSystem.HIRING)
	_check(w.followers() == 3 and w.stage == WandererSystem.Stage.CAPTAIN, "three follow: %d" % w.followers())
	_check(game.entities.units_of(0).size() == 2, "as one squad")
	await _beside(w.place(&"market"))
	await _do(WandererSystem.BUY_WAGON)
	_check(w.wagons().size() == 1, "a wagon")
	await _do(WandererSystem.BUY_WAGON)
	_check(w.wagons().size() == 1, "one is enough for now")
	await _settle(WandererSystem.VILLAGE)
	_check(w.stage == WandererSystem.Stage.FOUNDER and w.village() != null and w.wagons().is_empty(), "a village")
	_check(game.entities.units_of(0).filter(func(u: Unit) -> bool: return u.data.can_build()).size() == 3, "with people to work")
	await _ticks(400)
	_check(game.entities.all_buildings().any(func(b: Building) -> bool: return b.owner_id == 0 and b.data.id == &"house"), "who build by themselves")
	for i in 3:
		game.entities.spawn_unit(game.caravan, 0, game.navigation.closest_point(w.valley))
	await _settle(WandererSystem.KEEP)
	_check(w.stage == WandererSystem.Stage.LORD and game.placement.keeps_of(0).size() == 1, "a keep")
	controller.captain.let_go()
	await _ticks(4)
	_check(not controller.captain.is_active(), "and the view from its towers")
	_check(not game.diplomacy.are_enemies(0, 1) and game.diplomacy.truce_left(0, 1) < INF, "they wait for a while")
	game.diplomacy._met[Vector2i(0, 1)] = true
	_check("upstart" in game.diplomacy.trouble(0, 1, 0), "nobody deals with upstarts")
	w.earn(200.0)
	await _ticks(4)
	_check(w.stage == WandererSystem.Stage.RULER and not "upstart" in game.diplomacy.trouble(0, 1, 0), "until they have a name")
	_check(w.hamlet().is_empty(), "and the free folk swear to them")


## Founds it in the valley, or beside it.
func _settle(what: StringName) -> void:
	var w := game.wanderer
	for step in 60:
		await _go(w.valley + Vector3.BACK.rotated(Vector3.UP, step * 2.4) * (sqrt(step) * 5.0 + (30.0 if what == WandererSystem.VILLAGE else 0.0)))
		for wagon in w.wagons():
			wagon.global_position = _me().global_position + Vector3(3, 0, 3)
		w.gather(_me(), "wood", 45.0)
		game.economy.account(0).wood += 45.0
		await _do(what)
		if w.site():
			break
	_check(w.site() != null, "it can be founded")
	await _until(func() -> bool: return w.site() == null, 120.0)


func test_the_last_one_bears_their_own_wounds() -> void:
	_me().health.take_damage(5.0, 0)
	await _ticks(2)
	_check(absf(_me().squad.wounds[0] - _me().health.current) < 0.01, "%s and %s" % [_me().squad.wounds[0], _me().health.current])


func test_struck_down_one_comes_to_at_the_inn() -> void:
	await _ticks(90)
	game.economy.account(0).gold = 100.0
	var before := _me().squad.names[0]
	_me().health.take_damage(INF, 0)
	await _ticks(60)
	_check(_me() != null and _me().squad.names[0] == before, "the same one")
	_check(game.economy.account(0).gold == 50.0, "with half the gold")
	_check(_me().global_position.distance_to(game.wanderer.place(&"tavern").global_position) < 14.0, "at the inn")
	_check(controller.captain.unit() == _me(), "and goes on")


func test_wanderers_are_saved() -> void:
	game.wanderer.fame = 7.0
	game.wanderer.gather(_me(), "wood", 6.0)
	await _ticks(70)
	var state: Dictionary = bytes_to_var(var_to_bytes(game.save_state()))
	_check(state.free_folk == game.free_folk and state.wanderer.fame == 7.0, "who they are and who the others are")
	MatchSave.pending = state
	game.queue_free()
	await get_tree().process_frame
	game = map.instantiate()
	add_child(game)
	MatchSave.pending = {}
	controller = game.get_node("PlayerController")
	await _navmesh_settled()
	_check(_me() != null and _me().haul.get("wood", 0.0) == 6.0 and game.wanderer.hamlet().size() > 3, "there again")
	_check(controller.captain.unit() == _me(), "in person")
	_check(not game.diplomacy.are_enemies(0, game.free_folk) and not game.diplomacy.are_enemies(0, 1), "and nobody minds")
