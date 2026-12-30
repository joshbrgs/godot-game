extends MatchTest
## The last one out: alone, hunted, and the way back.

const NOT_OVER := -99

var _winner := NOT_OVER


func start_match() -> void:
	await super()
	_winner = NOT_OVER
	if not EventBus.match_ended.is_connected(_on_match_ended):
		EventBus.match_ended.connect(_on_match_ended)
	await _clear()
	game.outlaw.enabled = true
	await _navmesh_settled()


func _on_match_ended(winner: int) -> void:
	_winner = winner


func _finished(id: StringName, cell: Vector2i, owner_id: int) -> Building:
	var data := game.get_building_data(id)
	var building := game.entities.spawn_building(data, owner_id, cell, 0)
	if data.is_base:
		building.garrison.appoint(0)
	building.add_work(data.build_time)
	return building


## Both have a keep, and then player 0 loses theirs.
func _lose() -> Unit:
	_finished(&"keep", Vector2i(-26, -26), 1)
	var keep := _finished(&"keep", Vector2i(16, 16), 0)
	_finished(&"house", Vector2i(12, 16), 0)
	game._spawn_row(game.soldier, 0, Vector3(20, 0, 20), 3)
	game._spawn_row(game.worker, 0, Vector3(20, 0, 24), 2)
	await _ticks(25)
	game.entities.change_owner(keep, 1)
	await _ticks(25)
	game.outlaw._next_hunt = INF # Only when a test wants them.
	game.outlaw.friends.clear()
	game.wildlife._next = INF
	for animal in game.wildlife.animals():
		game.entities.remove(animal.entity_id)
	await _ticks(10)
	return game.outlaw.unit()


## In the open, or right beside a tree.
func _put(unit: Unit, at: Vector3) -> void:
	unit.global_position = Vector3(at.x, game.terrain.height_at(at.x, at.z), at.z)
	await _ticks(4)


func _act(what: StringName) -> void:
	game.commands.submit(OutlawCommand.new(0, game.outlaw.unit_id, what))
	await _ticks(2)


func _friend(help: OldFriend.Help, is_true: bool, at: Vector3) -> OldFriend:
	var friend := OldFriend.new()
	friend.name = "Runa the Quiet"
	friend.calling = "a smith you once spared"
	friend.help = help
	friend.is_true = is_true
	friend.at = at
	friend.amount = 40
	friend.state = OldFriend.State.KNOWN
	game.outlaw.friends.append(friend)
	return friend


func test_one_gets_away() -> void:
	var who := await _lose()
	_check(game.outlaw.active and _winner == NOT_OVER, "losing the last keep isn't the end")
	if who == null:
		_check(false, "somebody is left")
		return
	_check(game.entities.units_of(0) == [who] and who.squad.alive == 1, "one soldier")
	_check(not game.entities.all_buildings().any(func(b: Building) -> bool: return b.owner_id == 0), "nothing else")
	_check(game.entities.all_buildings().any(func(b: Building) -> bool: return b.owner_id == 1 and b.data.id == &"house"), "whoever took the keep has the rest")
	_check(controller.captain.unit() == who, "one is that soldier")
	_check(who.health.maximum > who.data.max_health * 0.6, "tougher than one of six (%d)" % who.health.maximum)
	controller.captain.let_go()
	_check(controller.captain.unit() == who, "there is no view from above")
	await _ticks(60)
	_check(game.outlaw.active and controller.captain.unit() == who and who.led() != null, "and it stays that way")
	who.health.take_damage(INF, 0)
	await _ticks(25)
	_check(_winner == 1, "the end comes with one's death (%d)" % _winner)
	_check(game.outlaw.days_lasted > 0.0 and not controller.captain.is_active(), "how long it took is known")


func test_without_an_enemy_keep_there_is_nobody_to_flee_from() -> void:
	game.outlaw.begin()
	_check(not game.outlaw.active, "nothing happens")


func test_wood_and_fire() -> void:
	var who := await _lose()
	var account := game.economy.account(0)
	var cell: Vector2i = game.forest._wood.keys()[0]
	await _put(who, game.forest.position_of(cell) + Vector3(0, 0, 1.6))
	who.rotation.y = 0.0
	controller.captain.yaw = 0.0
	await _ticks(3)
	_check(controller.captain.is_chopping(), "a tree is at hand (%s)" % [controller.captain.at_hand()])
	controller.captain._be_an_outlaw(OutlawSystem.CHOP)
	_check(controller.captain.tool() == HandTools.AXE, "with an axe, not a sword")
	await _ticks(30)
	_check(not controller.captain._shield.visible, "and no shield")
	for i in 8:
		await _act(OutlawSystem.CHOP)
		await _act(OutlawSystem.CHOP)
		await _ticks(24)
	_check(is_equal_approx(account.wood, 27.0), "each swing gives a little (%s)" % account.wood)
	who.health.restore(who.health.maximum * 0.3)
	who.last_hurt = -INF
	await _ticks(60)
	_check(is_equal_approx(who.health.fraction(), 0.3), "nothing heals by itself")
	await _put(who, Vector3(0, 0, 6))
	await _act(OutlawSystem.CAMP)
	var fire := game.outlaw.fire_near(who.global_position)
	_check(fire != null and is_equal_approx(account.wood, 7.0), "a camp, by day, for wood")
	if fire == null:
		return
	await _until(fire.is_complete, 8.0)
	_check(fire.is_complete(), "it takes a moment")
	var food := account.food
	await _ticks(150)
	_check(who.health.fraction() > 0.33, "wounds heal there (%.2f)" % who.health.fraction())
	_check(account.food < food, "for food")
	account.food = 0.0
	var before := who.health.fraction()
	await _ticks(60)
	_check(is_equal_approx(who.health.fraction(), before), "but not without any")
	_check(game.outlaw.at_hand(who, 0.0)[1] == OutlawSystem.DOUSE, "and it can be put out")
	await _act(OutlawSystem.DOUSE)
	_check(game.outlaw.fire_near(who.global_position) == null, "gone")


func test_deer_run_and_feed() -> void:
	var who := await _lose()
	await _put(who, Vector3(0, 0, 0))
	var deer := game.wildlife.add(Wildlife.DEER, Vector3(0, 0, -10))
	await _ticks(25)
	_check(not deer.is_idle() and deer.global_position.z < -10.2, "it runs")
	deer.health.take_damage(INF, who.entity_id)
	await _ticks(2)
	var heap: Spoils = game.spoils.heaps[0] if game.spoils.heaps else null
	_check(heap != null and heap.haul.food == 25.0, "there is meat on it")
	if heap == null:
		return
	var food := game.economy.account(0).food
	await _put(who, heap.position)
	game.commands.submit(LootCommand.new(0, who.entity_id))
	await _ticks(25)
	_check(game.economy.account(0).food > food + 15.0 and who.haul.is_empty(), "which goes into the pack (%s)" % game.economy.account(0).food)


func test_smoke_and_sight_bring_hunters() -> void:
	var who := await _lose()
	game.outlaw.trail = Vector3.INF
	await _put(who, Vector3(0, 0, 6))
	_check(game.outlaw.alert() == OutlawSystem.Alert.LOST, "nobody knows")
	var open := game.outlaw.smoke_from(Vector3(0, 0, 6))
	var tree := game.forest.position_of(game.forest._wood.keys()[0])
	_check(game.outlaw.smoke_from(tree) <= open, "woods hide smoke")
	var enemy := game.entities.spawn_unit(game.soldier, 1, Vector3(0, 0, -8))
	enemy.stance = Unit.Stance.HOLD
	await _ticks(25)
	_check(game.outlaw.alert() == OutlawSystem.Alert.HUNTED, "until somebody sees one")
	game.entities.remove(enemy.entity_id)
	var pack := game.outlaw.send_hunters(who.global_position, 120.0, Vector2(20, 45))
	_check(not pack.is_empty(), "they come")
	if pack.is_empty():
		return
	var far := pack[0].global_position.distance_to(who.global_position)
	await _until(func() -> bool: return who.health.fraction() < 0.69 or game.outlaw.unit() == null, 40.0)
	_check(game.outlaw.unit() == null or who.health.fraction() < 0.7, "and find one (from %d m)" % far)


func test_hunters_pass_by_keeps() -> void:
	var who := await _lose()
	await _put(who, Vector3(0, 0, 6))
	var hunter := game.entities.spawn_unit(game.get_unit_data(&"sellsword"), game.neutral, Vector3(32.2, 0.3, 30.8))
	hunter.stance = Unit.Stance.AGGRESSIVE
	game.outlaw._hunters[hunter.entity_id] = true
	hunter.issue_order(UnitOrder.attack_move(Vector3(0, 0, 6)))
	await _until(func() -> bool: return who.health.fraction() < 0.69 or game.outlaw.unit() == null, 25.0)
	_check(game.outlaw.unit() == null or who.health.fraction() < 0.7, "from right beside one of theirs")


func test_the_other_players_join_the_hunt() -> void:
	var who := await _lose()
	await _put(who, Vector3(0, 0, 6))
	var ai := AiPlayer.new()
	ai.player_id = 1
	game.add_child(ai)
	game._spawn_row(game.soldier, 1, Vector3(-46, 0, -38), 5)
	who.global_position = Vector3(30, 0, -30)
	for i in 130:
		game.outlaw._give_away(Vector3(30, 0, -30))
		await _ticks(5)
	_check(ai.army._hunters.size() == AiArmy.HUNTERS, "some are sent (%d)" % ai.army._hunters.size())
	var closest := INF
	for id: int in ai.army._hunters:
		if game.entities.get_unit(id):
			closest = minf(closest, game.entities.get_unit(id).global_position.distance_to(Vector3(30, 0, -30)))
	_check(closest < 60.0, "towards where one was seen (%d m)" % closest)
	for i in 400:
		game.outlaw.trail = Vector3.INF
		await _ticks(1)
		if ai.army._hunters.is_empty():
			break
	_check(ai.army._hunters.is_empty(), "and called back without a trail")


func test_a_true_friend_brings_a_wagon() -> void:
	var who := await _lose()
	var friend := _friend(OldFriend.Help.WAGON, true, Vector3(0, 0, 6))
	await _put(who, Vector3(0, 0, 7))
	var account := game.economy.account(0)
	account.gold = 30.0
	await _act(OutlawSystem.TALK)
	_check(friend.state == OldFriend.State.ASKED and game.outlaw.said != "", "they ask for something")
	await _act(OutlawSystem.TALK)
	_check(friend.state == OldFriend.State.ASKED, "and get it first")
	account.gold = 50.0
	await _act(OutlawSystem.TALK)
	_check(friend.state == OldFriend.State.WAITING and absf(account.gold - 10.0) < 1.0, "paid (%s)" % account.gold)
	await _act(OutlawSystem.TALK)
	_check(game.outlaw.own_wagon() == null, "it takes a while")
	friend.ready_at = 0.0
	await _ticks(30)
	_check(game.outlaw.hunters().is_empty(), "nobody else comes")
	await _act(OutlawSystem.TALK)
	var wagon := game.outlaw.own_wagon()
	_check(wagon != null, "and there it is")
	if wagon == null:
		return
	await _put(who, Vector3(0, 0, -8))
	await _until(func() -> bool: return wagon.global_position.distance_to(who.global_position) < 7.0, 12.0)
	_check(wagon.global_position.distance_to(who.global_position) < 7.0, "it follows")


func test_a_false_friend_brings_others() -> void:
	var who := await _lose()
	var friend := _friend(OldFriend.Help.WAGON, false, Vector3(0, 0, 6))
	var next := _friend(OldFriend.Help.MEN, true, Vector3(30, 0, 6))
	next.state = OldFriend.State.UNHEARD
	await _put(who, Vector3(0, 0, 7))
	game.economy.account(0).gold = 50.0
	await _act(OutlawSystem.TALK)
	await _act(OutlawSystem.TALK)
	_check(friend.state == OldFriend.State.WAITING, "they smile and take the gold")
	friend.ready_at = 0.0
	await _ticks(25)
	_check(friend.state == OldFriend.State.DONE and not game.outlaw.hunters().is_empty(), "and sell one")
	_check(game.outlaw.own_wagon() == null, "there never was a wagon")
	_check(next.state == OldFriend.State.KNOWN, "but one hears of somebody else")


func test_sleeping_beside_the_wrong_one() -> void:
	var who := await _lose()
	var friend := _friend(OldFriend.Help.TIP, false, Vector3(0, 0, 6))
	friend.state = OldFriend.State.ASKED
	await _put(who, Vector3(0, 0, 7))
	game.time_played += DayNight.DAY_LENGTH * fposmod(23.0 - game.day_night.hour(), 24.0) / 24.0
	game.day_night.sync()
	game.economy.account(0).wood = 30.0
	await _act(OutlawSystem.CAMP)
	await _until(func() -> bool: return game.outlaw.fire_near(who.global_position) != null and game.outlaw.fire_near(who.global_position).is_complete(), 8.0)
	who.health.restore(who.health.maximum)
	await _ticks(20)
	await _act(OutlawSystem.SLEEP)
	_check(game.rest.sleeping, "one sleeps (%s)" % game.rest.trouble())
	await _until(func() -> bool: return not game.rest.sleeping, 60.0)
	_check(who.health.fraction() < 0.8 and who.health.current > 0.0, "and wakes up hurt (%.2f)" % who.health.fraction())
	_check(friend.state == OldFriend.State.DONE, "by whom is no question any more")


func test_a_wagon_can_be_stolen() -> void:
	var who := await _lose()
	game.entities.spawn_unit(game.caravan, 1, Vector3(0, 0, 0))
	var guard := game.entities.spawn_unit(game.soldier, 1, Vector3(0, 0, -7))
	guard.stance = Unit.Stance.HOLD
	await _put(who, Vector3(0, 0, 3))
	_check(game.outlaw._wagon_to_take(who) == null, "not while somebody watches it")
	game.entities.remove(guard.entity_id)
	await _ticks(5)
	_check(game.outlaw.at_hand(who, 0.0) == ["take the wagon", OutlawSystem.WAGON], "but alone it can be taken")
	await _act(OutlawSystem.WAGON)
	_check(game.outlaw.own_wagon() != null and game.outlaw.own_wagon().owner_id == 0, "and changes hands")


func test_the_way_back() -> void:
	var who := await _lose()
	game.outlaw._give_wagon(Vector3(0, 0, 10))
	game.outlaw.comrades = 1
	game.economy.account(0).wood = 50.0
	await _put(who, Vector3(26, 0, 26))
	await _act(OutlawSystem.FOUND)
	_check(game.outlaw.site() == null, "not beside a keep of theirs")
	var best := Vector3.ZERO
	for x in range(-50, 51, 5):
		for z in range(-50, 51, 5):
			if game.outlaw.too_close_by(Vector3(x, 0, z)) <= 0.0 and game.placement.check(game.get_building_data(&"keep"), Vector2i(x / 2 - 2, z / 2 - 4), 0, 0) == PlacementSystem.Result.OK:
				best = Vector3(x, 0, z)
	await _put(who, best)
	who.rotation.y = 0.0
	controller.captain.yaw = 0.0
	await _ticks(3)
	await _act(OutlawSystem.FOUND)
	var keep := game.outlaw.site()
	_check(keep != null and game.outlaw.own_wagon() == null, "far enough away the wagon becomes a keep (%s)" % best)
	if keep == null:
		return
	await _ticks(60)
	_check(keep.progress() > 0.0 and keep.progress() < 0.1, "slowly (%.2f)" % keep.progress())
	var there := who.global_position
	await _put(who, there + (Vector3.ZERO - there).normalized() * 40.0)
	await _ticks(12)
	var before := keep.progress()
	await _ticks(30)
	_check(is_equal_approx(keep.progress(), before), "and not without one")
	await _put(who, there)
	keep.add_work(keep.data.build_time * 0.95)
	await _until(func() -> bool: return not game.outlaw.active, 14.0)
	_check(not game.outlaw.active and keep.is_complete() and keep.is_ruled(), "then it stands, and has a lord")
	await _ticks(20)
	_check(_winner == NOT_OVER, "the war goes on")
	var captain := controller.captain.unit()
	_check(captain != null and game.parties.comrades_of(captain) != null and game.parties.comrades_of(captain).squad.alive == game.soldier.soldiers - 1, "old comrades gather")
	_check(game.entities.units_of(0).size() == 5, "and others come (%d)" % game.entities.units_of(0).size())
	controller.captain.let_go()
	_check(not controller.captain.is_active(), "one can look from above again")


func test_everything_is_saved() -> void:
	var who := await _lose()
	_friend(OldFriend.Help.MEN, true, Vector3(8, 0, 6))
	game.outlaw._give_wagon(Vector3(0, 0, 10))
	game.outlaw._give_away(Vector3(3, 0, 3))
	game.wildlife.add(Wildlife.BOAR, Vector3(-30, 0, 20))
	var health := who.health.fraction()
	var state: Dictionary = bytes_to_var(var_to_bytes(game.save_state()))
	await end_match()
	MatchSave.pending = state
	game = map.instantiate()
	add_child(game)
	controller = game.get_node("PlayerController")
	game._load_pending()
	await _navmesh_settled()
	await _ticks(20)
	_check(game.outlaw.active and game.outlaw.unit() != null, "still on the run")
	_check(controller.captain.unit() == game.outlaw.unit(), "in person")
	_check(absf(game.outlaw.unit().health.fraction() - health) < 0.05, "with the same wounds (%.2f, %.2f)" % [game.outlaw.unit().health.fraction(), health])
	_check(game.outlaw.friends.size() == 1 and game.outlaw.friends[0].name == "Runa the Quiet", "friends")
	_check(game.outlaw.own_wagon() != null and game.wildlife.animals().any(func(u: Unit) -> bool: return u.data == Wildlife.BOAR), "wagon and boar")
	_check(game.outlaw.trail != Vector3.INF, "and the trail")
