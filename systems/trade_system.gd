class_name TradeSystem
extends Node
## Buying and selling face to face: merchants have a little of everything, innkeepers meals, farmers grain and fishermen fish, both
## cheaper, and smiths arms and ore. Each has only so much, and gets new stock every morning. They pay half of what they ask. Somebody
## led in person trades for the whole realm's gold, and carries what they buy. See [TradeCommand] and [LootView].

## By building: goods as [most, price of one].
const GOODS: Dictionary[StringName, Dictionary] = {
	&"market": {"food": [60, 0.9], "wood": [80, 0.8], "ore": [40, 1.6]},
	&"tavern": {"food": [50, 1.0]},
	&"wayside_tavern": {"food": [50, 1.0]},
	&"mill": {"food": [120, 0.5]},
	&"boathouse": {"food": [80, 0.6]},
	&"smithy": {"ore": [30, 1.4]},
}
## Who deals in arms and armour, and what they always have some of.
const ARMS: Dictionary[StringName, Array] = {
	&"market": [&"padded", &"round_shield"], &"smithy": [&"mail", &"kite_shield", &"plate"],
}
const PAYS := 0.5
## Goods change hands by so many.
const LOT := 10
## For a weapon with a name, or armour that nobody makes any more.
const TREASURE := 160
## What wood, ore and food in the price of something are worth in gold.
const WORTH: Dictionary[String, float] = {"wood": 0.8, "ore": 1.5, "food": 0.8}
## What a whole load costs at one's own market from above, for each bit of it; how much dearer each of the last loads makes the next;
## and how many seconds it takes until one of those is forgotten. See [Wholesale].
const WHOLESALE: Dictionary[Account.Kind, float] = {Account.Kind.WOOD: 1.6, Account.Kind.ORE: 2.8, Account.Kind.FOOD: 1.6}
const DEARER := 0.2
const FORGOTTEN := 25.0


var _game: Match
## By building id: {day, goods, items}.
var _stock: Dictionary[int, Dictionary] = {}
## When the market has forgotten all that somebody bought, by player and kind.
var _busy_until: Dictionary[Vector2i, float] = {}


func setup(game: Match) -> void:
	_game = game


func _exit_tree() -> void:
	Wholesale.forget_all()


## What that player's markets can have brought in, and for how much right now.
func wholesale(player_id: int) -> Array[Wholesale]:
	var found: Array[Wholesale] = []
	for kind in WHOLESALE:
		found.append(Wholesale.of(kind, wholesale_price(player_id, kind)))
	return found


func wholesale_price(player_id: int, kind: Account.Kind) -> int:
	var recent := ceilf(maxf(_busy_until.get(Vector2i(player_id, kind), 0.0) - _game.time_played, 0.0) / FORGOTTEN)
	return roundi(WHOLESALE[kind] * Wholesale.LOT * (1.0 + DEARER * recent))


func has_market(player_id: int) -> bool:
	return _game.entities.all_buildings().any(func(b: Building) -> bool:
		return b.data.id == &"market" and b.owner_id == player_id and b.is_complete())


func buy_wholesale(player_id: int, kind: Account.Kind) -> void:
	if not WHOLESALE.has(kind):
		return
	if not has_market(player_id):
		EventBus.notice.emit(player_id, "That takes a market")
		return
	if not _game.economy.try_spend(player_id, Wholesale.of(kind, wholesale_price(player_id, kind)).cost):
		return
	_game.economy.account(player_id).add(kind, Wholesale.LOT)
	var key := Vector2i(player_id, kind)
	_busy_until[key] = maxf(_busy_until.get(key, 0.0), _game.time_played) + FORGOTTEN
	if player_id == Match.LOCAL_PLAYER:
		Audio.play(&"coins")


## The building of whoever one could trade with right there, or null: one's own people, and those one isn't at war with.
func seller_near(unit: Unit) -> Building:
	var nearest: Building = null
	var closest := Tradesfolk.TALK_REACH
	for building in _game.placement.buildings_around(unit.global_position, Tradesfolk.TALK_REACH + 12.0):
		if not GOODS.has(building.data.id) or not _game.tradesfolk.is_open(building) or building.owner_id == _game.neutral \
				or _game.diplomacy.are_enemies(building.owner_id, unit.owner_id):
			continue
		var gap := ((_game.tradesfolk.place_of(building) - unit.global_position) * Vector3(1, 0, 1)).length()
		if gap < closest:
			nearest = building
			closest = gap
	return nearest


## What they have today: {goods = {"food": 60}, items = [..]}. Change it only through [method trade].
func stock_of(building: Building) -> Dictionary:
	var today := _game.day_night.day()
	var stock: Dictionary = _stock.get(building.entity_id, {})
	if stock.is_empty() or stock.day != today:
		stock = {day = today, goods = {}, items = []}
		for kind: String in GOODS.get(building.data.id, {}):
			stock.goods[kind] = float(GOODS[building.data.id][kind][0])
		for id: StringName in ARMS.get(building.data.id, []):
			stock.items.append(CargoSystem.get_gear(id).item())
		_stock[building.entity_id] = stock
	return stock


func deals_in(building: Building, what: String) -> bool:
	return GOODS.get(building.data.id, {}).has(what) if what in SpoilsSystem.KINDS else ARMS.has(building.data.id)


## In gold, for [param amount] of some goods, or for a thing.
func price(building: Building, what: String, item: Dictionary, amount: int, buying: bool) -> int:
	var whole := float(GOODS[building.data.id][what][1]) * amount if what in SpoilsSystem.KINDS else worth(item)
	return maxi(ceili(whole * _game.folk.discount(building)), 1) if buying else floori(whole * PAYS)


static func worth(item: Dictionary) -> float:
	var gear := CargoSystem.get_gear(item.gear) if item.has("gear") else null
	if gear == null or gear.cost == null:
		return TREASURE
	return gear.cost.gold + gear.cost.wood * WORTH["wood"] + gear.cost.ore * WORTH["ore"] + gear.cost.food * WORTH["food"]


## How much of some goods would change hands now.
func lot(unit: Unit, building: Building, kind: String, buying: bool) -> int:
	var there: float = stock_of(building).goods.get(kind, 0.0) if buying else unit.haul.get(kind, 0.0)
	return floori(minf(minf(there, LOT), _game.spoils.room_in_pack(unit) if buying else INF))


## Returns why not, or an empty string once it is done.
func trade(unit: Unit, building: Building, what: String, buying: bool) -> String:
	if building == null or seller_near(unit) != building:
		return "Nobody to trade with here"
	if not deals_in(building, what):
		return "The %s has no use for that" % Tradesfolk.keeper_name(building)
	var stock := stock_of(building)
	var account := _game.economy.account(unit.owner_id)
	var haul := unit.haul.duplicate(true)
	if what in SpoilsSystem.KINDS:
		var amount := lot(unit, building, what, buying)
		if amount < 1:
			return "Your pack is full" if buying and stock.goods.get(what, 0.0) >= 1.0 else "There is none left"
		var gold := price(building, what, {}, amount, buying)
		if buying and account.gold < gold:
			return "That costs %d gold" % gold
		stock.goods[what] += -amount if buying else amount
		haul[what] = haul.get(what, 0.0) + (amount if buying else -amount)
		if haul[what] < 1.0:
			haul.erase(what)
		account.gold += -gold if buying else gold
	else:
		var from: Array = stock.items if buying else haul.get("weapons", [])
		var found := from.find_custom(func(each: Dictionary) -> bool: return each.name == what)
		if found < 0:
			return "There is none left"
		var item: Dictionary = from[found]
		var gold := price(building, what, item, 1, buying)
		if buying and account.gold < gold:
			return "That costs %d gold" % gold
		from.remove_at(found)
		if buying:
			haul.weapons = haul.get("weapons", []) + [item]
		else:
			stock.items.append(item)
			if haul.weapons.is_empty():
				haul.erase("weapons")
		account.gold += -gold if buying else gold
	unit.set_haul(haul)
	if unit.owner_id == Match.LOCAL_PLAYER:
		Audio.play_at(&"coins", unit.global_position)
	return ""


func save_state() -> Dictionary:
	return {stock = _stock, busy = _busy_until}


func load_state(state: Dictionary) -> void:
	_stock.assign(state.get("stock", state)) # Older saves have nothing but that.
	_busy_until.assign(state.get("busy", {}))
