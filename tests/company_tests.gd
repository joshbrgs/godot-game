extends MatchTest
## Trading face to face, food for those who march with a captain, and soldiers who have had enough.


func start_match() -> void:
	await super()
	await _clear()


func test_a_captain_buys_food_and_sells_arms() -> void:
	var market := game._place_finished(&"market", 0, Vector3(0, 0, -10))
	await _navmesh_settled()
	var captain := await _lead_beside(market)
	_check(game.trade.seller_near(captain) == market, "the merchant is there")
	var hand := controller.captain.at_hand()
	_check(not hand.is_empty() and hand[0] == "talk to the merchant", "and one can talk: %s" % [hand])
	var account := game.economy.account(0)
	account.gold = 100.0
	_trade(captain, market, "food", true)
	await _ticks(2)
	_check(captain.haul.get("food", 0.0) == TradeSystem.LOT and is_equal_approx(floorf(account.gold), 91.0), "ten for nine gold: %s, %.1f" % [captain.haul, account.gold])
	account.gold = 3.0
	_trade(captain, market, "food", true)
	await _ticks(2)
	_check(captain.haul.food == TradeSystem.LOT, "not without gold")
	captain.set_haul({weapons = [CargoSystem.get_gear(&"mail").item()]})
	var before := account.gold
	_trade(captain, market, CargoSystem.get_gear(&"mail").display_name, false)
	await _ticks(2)
	_check(not captain.haul.has("weapons") and account.gold > before + 5.0, "loot is worth something")
	var left: float = game.trade.stock_of(market).goods.food
	_check(left == 50.0, "they have only so much, %.0f" % left)
	var other := TradeSystem.new()
	other.load_state(game.trade.save_state())
	_check(other._stock[market.entity_id].goods.food == 50.0, "and a save remembers")
	other.free()


func test_each_keeper_sells_what_they_have() -> void:
	var mill := game._place_finished(&"mill", 0, Vector3(0, 0, -12))
	await _navmesh_settled()
	_check(Tradesfolk.keeper_name(mill) == "farmer" and game.trade.deals_in(mill, "food") and not game.trade.deals_in(mill, "ore"), "grain, and nothing else")
	_check(game.trade.price(mill, "food", {}, 10, true) < 9, "cheaper than at the market")
	_check(game.trade.price(mill, "food", {}, 10, false) < game.trade.price(mill, "food", {}, 10, true), "and they pay less than they ask")
	var captain := await _lead_beside(mill)
	game.entities.change_owner(mill, 1)
	await _ticks(2)
	var theirs: Building = game.entities.all_buildings().filter(func(b: Building) -> bool: return b.data.id == &"mill")[0]
	_check(theirs.owner_id == 1 and game.trade.seller_near(captain) == null, "not with an enemy")


func test_the_page_shows_what_they_have() -> void:
	var market := game._place_finished(&"market", 0, Vector3(0, 0, -10))
	await _navmesh_settled()
	var captain := await _lead_beside(market)
	captain.set_haul({wood = 20.0})
	var view: LootView = get_tree().root.find_children("*", "Control", true, false).filter(func(c: Control) -> bool: return c is LootView).front()
	controller.captain.trading.emit(game.trade.seller_near(controller.captain.unit()))
	await _ticks(2)
	var rows: Array = view.find_children("*", "Button", true, false).map(func(b: Button) -> String: return b.text)
	_check(view.visible and view.seller() == market and "60 food" in rows and "20 wood" in rows, "theirs and ours: %s" % [rows])
	view._send({what = "wood", from = SpoilsSystem.Place.PACK}, SpoilsSystem.Place.GROUND)
	await _ticks(2)
	_check(captain.haul.wood == 10.0, "sent across, it is sold")
	view.close()
	_check(view.seller() == null, "and done")


func test_a_party_eats_what_it_carries() -> void:
	game._place_finished(&"keep", 0, Vector3(-60, 0, -60)) # Far from home.
	var captain := _unit(&"soldier", Vector3(20, 0, 20))
	var mate := _unit(&"soldier", Vector3(24, 0, 20))
	await _ticks(2)
	controller.captain.take_over(captain)
	await _ticks(5)
	captain = controller.captain.unit()
	mate.issue_order(UnitOrder.follow(captain.entity_id))
	var party := game.company.party_of(0)
	_check(party.size() == 2 and party[0] == captain, "whoever follows belongs to it, %d" % party.size())
	captain.set_haul({food = 5.0})
	game.company._eat(0, party, 0.25)
	_check(captain.haul.get("food", 0.0) < 5.0 and not game.company.is_hungry(0), "they eat from the pack: %s" % [captain.haul])
	mate.spirits = 0.5
	game.company._feel(mate, 0.5, true)
	_check(mate.spirits > 0.5, "and like it")
	captain.set_haul({})
	game.company._eat(0, party, 0.25)
	_check(game.company.is_hungry(0), "until there is nothing left")
	var id := mate.entity_id
	mate.spirits = 0.3
	game.company._feel(mate, 0.3, true)
	_check(mate.spirits < CompanySystem.MEANS_IT and "hungry" in game.company.why(mate), "then they mean to go")
	game.company._feel(mate, 1.0, true)
	await _ticks(2)
	_check(game.entities.get_unit(id) == null and game.entities.get_unit(captain.entity_id) != null, "and go, but never the captain")


func test_winning_lifts_them_and_the_dead_weigh() -> void:
	var one := _unit(&"soldier", Vector3(0, 0, 0))
	var two := _unit(&"soldier", Vector3(5, 0, 0))
	await _ticks(12) # Until the grid knows them.
	game.battles.decided.emit(0, {won = true, undecided = false, position = Vector3.ZERO, ours = {}, theirs = {}, loot = {}, fallen = 0})
	_check(one.spirits > CompanySystem.CONTENT, "a victory")
	var was := one.spirits
	two.health.take_damage(1e6, 1)
	await _ticks(2)
	_check(one.spirits < was, "and a loss")
	_check(is_equal_approx(one.save_state().spirits, one.spirits), "which are saved")


func _lead_beside(building: Building) -> Unit:
	var unit := _unit(&"soldier", game.tradesfolk.place_of(building))
	await _ticks(2)
	controller.captain.take_over(unit)
	await _ticks(6)
	return controller.captain.unit()


func _trade(unit: Unit, building: Building, what: String, buying: bool) -> void:
	game.commands.submit(TradeCommand.new(0, unit.entity_id, building.entity_id, what, buying))


func _unit(id: StringName, at: Vector3) -> Unit:
	return game.entities.spawn_unit(game.get_unit_data(id), 0, game.navigation.closest_point(at))
