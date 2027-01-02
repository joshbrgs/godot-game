class_name EconomySystem
extends Node
## Resources, income, upkeep and population of every player.
##
## Gold is what villagers spend at markets and taverns. Mines dig up ore, mills grow wheat, and
## hunting lodges bring in meat: how much depends on where they stand. Wood has to be chopped.
## Villagers and taverns use up food and firewood.

signal paid(player_id: int)

## A mine or mill only yields something while workers are there: each brings in this much of what it says.
const PER_HAND := 0.7

## Mines, mills and the like draw on the land around them. Right next to each other, two of a kind
## share it all and bring in no more than one. The further apart, the less they share, until
## at the second distance each has its own.
const CROWDED := 6.0
const UNCROWDED := 26.0
## How far from a deposit's middle some of its ore can still be reached.
const ORE_REACH := 18.0
## Share of the best yield that a mine gets where there is no deposit at all.
const POOR_ORE := 0.12
## Half the side of the square around a mill that its fields can take up, in cells.
const FIELD_CELLS := 6
## How far hunters go, and how many trees shelter as much game as they can catch.
const HUNTING_RADIUS := 16.0
const HUNTING_TREES := 45.0
## Villagers shop and drink no further than this from home.
const SHOPPING_RADIUS := 32.0
## How close to a tree or workplace an order has to be to mean it.
const TREE_CLICK_RADIUS := 2.5
const WORK_CLICK_RADIUS := 4.0
## Chopping near a lumber yard goes faster by this much.
const LUMBER_YARD_BONUS := 1.5
const LUMBER_YARD_RADIUS := 22.0
## Gold per second everyone gets, so that nobody can spend themselves into a dead end.
const BASIC_INCOME := 0.3

## Workers a player can have, including those in training. Keep upgrades raise it, and so does each further keep.
const WORKER_LIMIT := 14
const WORKERS_PER_KEEP := 3
## So much larger an army may be for each keep after the first, as a share of [member population_limit], and for how many of them.
const ARMY_PER_KEEP := 0.15
const MOST_KEEPS := 4

## Most units a player can have, however many homes.
@export var population_limit := 60
## So many squads on each section of rampart don't count as part of the army.
const POSTS := 1
@export var starting_gold := 120
@export var starting_wood := 100
@export var starting_ore := 25
@export var starting_food := 100
## Where there is ore in the ground: x and z are the middle, y is how much, up to 1. Nobody sees it;
## the yield shown when placing a mine gives it away.
@export var deposits := PackedVector3Array()

var _game: Match
var _accounts: Array[Account] = []
## By square of side [constant ORE_REACH].
var _deposits_by_square: Dictionary[Vector2i, PackedVector3Array] = {}
## Unit ids by place around each mine or mill; 0 is free.
var _helpers: Dictionary[int, Array] = {}
## Those of them who have arrived.
var _present: Dictionary[int, bool] = {}


func setup(game: Match, player_count: int) -> void:
	_game = game
	for i in player_count:
		var new_account := Account.new()
		var faction := game.faction_of(i)
		new_account.gold = starting_gold + (faction.treasury if faction else 0)
		new_account.wood = starting_wood
		new_account.ore = starting_ore
		new_account.food = starting_food
		new_account.gold_income = BASIC_INCOME
		_accounts.append(new_account)
	for deposit in deposits:
		var square := _square_of(Vector2(deposit.x, deposit.z))
		var there: PackedVector3Array = _deposits_by_square.get(square, PackedVector3Array())
		there.append(deposit)
		_deposits_by_square[square] = there


func account(player_id: int) -> Account:
	return _accounts[player_id]


## Spends [param cost], or tells the player why not and returns false.
func try_spend(player_id: int, cost: Cost) -> bool:
	if _accounts[player_id].spend(cost):
		paid.emit(player_id)
		return true
	EventBus.notice.emit(player_id, _accounts[player_id].describe_shortage(cost).replace(
			"a mill or a hunting lodge", "a hunting lodge, or win a battle" if _game.appetite.eats_meat(player_id) else "a mill or a hunting lodge"))
	return false


## How good a place is for what the building does there, from 0 to 1.
func richness_at(data: BuildingData, area: Rect2) -> float:
	match data.source:
		BuildingData.Source.ORE: return ore_at(area.get_center())
		BuildingData.Source.FIELDS: return _fields_at(area)
		BuildingData.Source.WOODS:
			return minf(_game.forest.count_near(area.get_center(), HUNTING_RADIUS) / HUNTING_TREES, 1.0)
	return 1.0


## Share of the best ore there is below, falling off around each deposit.
func ore_at(point: Vector2) -> float:
	var best := 0.0
	var square := _square_of(point)
	for y in range(-1, 2):
		for x in range(-1, 2):
			for deposit: Vector3 in _deposits_by_square.get(square + Vector2i(x, y), PackedVector3Array()):
				var near := 1.0 - point.distance_to(Vector2(deposit.x, deposit.z)) / ORE_REACH
				best = maxf(best, deposit.y * smoothstep(0.0, 0.85, near))
	return lerpf(POOR_ORE, 1.0, best)


## Whether a deposit's middle is that close.
func is_near_deposit(point: Vector2, radius: float) -> bool:
	var square := _square_of(point)
	for y in range(-1, 2):
		for x in range(-1, 2):
			for deposit: Vector3 in _deposits_by_square.get(square + Vector2i(x, y), PackedVector3Array()):
				if point.distance_to(Vector2(deposit.x, deposit.z)) < radius:
					return true
	return false


## What a building earns per second there: its own yield, and what the villagers living
## around spend. For one that isn't there yet ([param own_id] is 0), what it would add: its yield
## less what those next to it would lose.
func income_at(data: BuildingData, area: Rect2, owner_id: int, own_id := 0) -> float:
	var total := 0.0
	if data.income > 0.0:
		var others := _rivals(_game.entities.all_buildings(), data, owner_id)
		total = data.income * richness_at(data, area) / _crowding(others, area, own_id)
		for other in others:
			var overlap := _overlap(other.footprint, area) if own_id == 0 else 0.0
			if overlap > 0.0:
				var before := _crowding(others, other.footprint, other.entity_id)
				total -= data.income * other.richness * (1.0 / before - 1.0 / (before + overlap))
		total = maxf(total, 0.0)
		if data.takes_helpers: # With everybody there, for one that isn't built yet.
			total *= PER_HAND * (hands_at(own_id) if own_id else float(GatherSpot.MAX_HELPERS))
	if data.spending > 0.0:
		for home in _game.entities.all_buildings():
			if (home.owner_id == owner_id and home.villagers() > 0
					and home.footprint.get_center().distance_to(area.get_center()) < SHOPPING_RADIUS):
				total += home.villagers() * data.spending
	return total


## Call when a building is finished or gone, or people moved.
func refresh_income() -> void:
	for player_id in _accounts.size():
		var each := _accounts[player_id]
		# Nobody pays anything to an outlaw, or to somebody who just walks by.
		var is_alone := player_id == Match.LOCAL_PLAYER and (_game.outlaw.active or (_game.wanderer.active and _game.wanderer.stage < WandererSystem.Stage.FOUNDER))
		each.gold_income = 0.0 if is_alone else BASIC_INCOME
		each.ore_income = 0.0
		each.food_income = 0.0
		each.food_upkeep = _game.prison.food_upkeep(player_id)
		each.wood_upkeep = 0.0
	var homes: Array[Building] = []
	var shops: Array[Building] = []
	var earning: Array[Building] = []
	for building in _game.entities.all_buildings():
		if not building.is_complete():
			continue
		var owner := _accounts[building.owner_id]
		if building.villagers() > 0:
			homes.append(building)
			owner.food_upkeep += building.villagers() * SettlementSystem.FOOD
			owner.wood_upkeep += building.villagers() * SettlementSystem.FIREWOOD
		if building.data.food_upkeep > 0.0 and not owner.is_short:
			owner.food_upkeep += building.data.food_upkeep
			owner.wood_upkeep += building.data.wood_upkeep
		if is_open(building):
			if building.data.spending > 0.0:
				shops.append(building)
			if building.data.income > 0.0 and not _is_useless(building):
				earning.append(building)
	for building in earning:
		var worked := PER_HAND * hands_at(building.entity_id) if building.data.takes_helpers else 1.0
		if worked > 0.0:
			_earn(building, worked * building.data.income * building.richness / _crowding(
					_rivals(earning, building.data, building.owner_id), building.footprint, building.entity_id))
	for home in homes:
		_accounts[home.owner_id].gold_income += tax_of(home)
		# One of each kind: a market to shop at, and a tavern to drink in.
		var nearest: Dictionary[StringName, Building] = {}
		for shop in shops:
			var distance := shop.footprint.get_center().distance_to(home.footprint.get_center())
			if shop.owner_id == home.owner_id and distance < SHOPPING_RADIUS:
				var best: Building = nearest.get(shop.data.id)
				if best == null or distance < best.footprint.get_center().distance_to(home.footprint.get_center()):
					nearest[shop.data.id] = shop
		for shop: Building in nearest.values():
			_earn(shop, home.villagers() * shop.data.spending)


## What those who live there pay per second, to those who raise a tax.
func tax_of(home: Building) -> float:
	var faction := _game.faction_of(home.owner_id)
	return home.villagers() * faction.tax if faction else 0.0


## A mill for those who don't touch bread.
func _is_useless(building: Building) -> bool:
	return building.data.source == BuildingData.Source.FIELDS and _game.appetite.eats_meat(building.owner_id)


## Taverns without supplies are closed.
func is_open(building: Building) -> bool:
	return building.is_complete() and not (building.data.food_upkeep > 0.0 and _accounts[building.owner_id].is_short)


func _earn(building: Building, amount: float) -> void:
	var owner := _accounts[building.owner_id]
	amount *= building.income_multiplier()
	match building.data.income_kind:
		Account.Kind.GOLD: owner.gold_income += amount
		Account.Kind.ORE:
			owner.ore_income += amount
			var faction := _game.faction_of(building.owner_id)
			owner.gold_income += amount * faction.veins if faction else 0.0
		Account.Kind.FOOD: owner.food_income += amount


## How many others of its kind a building there would have to share with.
func neighbours_at(data: BuildingData, area: Rect2, owner_id: int) -> int:
	return _rivals(_game.entities.all_buildings(), data, owner_id).filter(func(b: Building) -> bool:
		return _overlap(b.footprint, area) > 0.0).size()


## The finished ones among [param buildings] that could be after the same things.
static func _rivals(buildings: Array[Building], data: BuildingData, owner_id: int) -> Array[Building]:
	return buildings.filter(func(b: Building) -> bool:
		return b.data == data and b.owner_id == owner_id and b.is_complete())


## Among how many a building there shares what there is: 1 when it is alone.
static func _crowding(others: Array[Building], area: Rect2, own_id: int) -> float:
	var total := 1.0
	for other in others:
		if other.entity_id != own_id:
			total += _overlap(other.footprint, area)
	return total


static func _overlap(a: Rect2, b: Rect2) -> float:
	return clampf(inverse_lerp(UNCROWDED, CROWDED, a.get_center().distance_to(b.get_center())), 0.0, 1.0)


## Share of the ground around that could be ploughed. Looks at every other cell.
func _fields_at(area: Rect2) -> float:
	var middle := Vector2i((area.get_center() / PlacementSystem.CELL).floor())
	var good := 0
	var all := 0
	for y in range(-FIELD_CELLS, FIELD_CELLS + 1, 2):
		for x in range(-FIELD_CELLS, FIELD_CELLS + 1, 2):
			all += 1
			good += int(_game.placement.is_open_field(middle + Vector2i(x, y)))
	# A few bad spots don't matter.
	return minf(good / (all * 0.85), 1.0)


static func _square_of(point: Vector2) -> Vector2i:
	return Vector2i((point / ORE_REACH).floor())


## Where fishing boats bring their catch, or null.
func nearest_boathouse(player_id: int, from: Vector3) -> Building:
	var best: Building = null
	for building in _game.entities.all_buildings():
		if (building.owner_id == player_id and building.data.is_shore and building.is_complete()
				and (best == null or building.distance_to(from) < best.distance_to(from))):
			best = building
	return best


## Living units, also those aboard boats, plus those in training. Whoever is posted somewhere doesn't count, see
## [method posted]: buildings and walls have a limit of their own.
func population(player_id: int) -> int:
	var total := 0
	for unit in _game.entities.units_of(player_id):
		total += unit.population() + unit.population_aboard()
	for building in _game.entities.all_buildings():
		if building.owner_id == player_id:
			total += building.producer.queued_population()
	return total - _on_walls(player_id) - _game.watch.population(player_id)


## Who is on guard in buildings and on ramparts, and on the night watch.
func posted(player_id: int) -> int:
	var total := _on_walls(player_id) + _game.watch.population(player_id)
	for building in _game.entities.all_buildings():
		if building.owner_id == player_id:
			total += building.garrison.population()
	return total


## Squads that stand on their own rampart, as many as each section has room for.
func _on_walls(player_id: int) -> int:
	var total := 0
	var taken: Dictionary[int, int] = {}
	for unit in _game.entities.units_of(player_id):
		if unit.data.attack == null or unit.data.is_machine() or unit.mover.is_moving() or _game.watch.has(unit):
			continue
		var section := _game.combat.rampart_below(unit.global_position)
		if section and section.owner_id == player_id and taken.get(section.entity_id, 0) < POSTS:
			taken[section.entity_id] = taken.get(section.entity_id, 0) + 1
			total += unit.population()
	return total


func population_cap(player_id: int) -> int:
	var total := 0
	for building in _game.entities.all_buildings():
		if building.owner_id == player_id and building.is_complete():
			total += building.housing()
	return mini(total, limit_of(player_id))


## Most units that a player can have, however many homes they build.
func limit_of(player_id: int) -> int:
	var faction := _game.faction_of(player_id)
	return roundi(population_limit * (1.0 + (faction.brood / 2.0 if faction else 0.0) + ARMY_PER_KEEP * _further_keeps(player_id)))


## Land is what makes a realm larger.
func _further_keeps(player_id: int) -> int:
	var count := 0
	for building in _game.entities.all_buildings():
		if building.data.is_base and building.owner_id == player_id and building.is_complete():
			count += 1
	return clampi(count - 1, 0, MOST_KEEPS)


func worker_limit(player_id: int) -> int:
	var extra := 0
	for building in _game.entities.all_buildings():
		if building.owner_id == player_id:
			var slots := 0
			for tier in building.upgrader.reached():
				slots += tier.worker_slots
			extra = maxi(extra, slots) # The upgrades of several keeps don't add up.
	return WORKER_LIMIT + extra + WORKERS_PER_KEEP * _further_keeps(player_id)


## Tier of the player's best finished keep; 0 without one.
func base_tier(player_id: int) -> int:
	var best := 0
	for building in _game.entities.all_buildings():
		if building.owner_id == player_id and building.data.is_base and building.is_complete():
			best = maxi(best, building.upgrader.tier)
	return best


## What a keep of that tier is called.
func base_tier_name(tier: int) -> String:
	for data in _game.buildings:
		if data.is_base:
			return data.display_name if tier <= 1 else data.upgrades[tier - 2].display_name
	return ""


## Living workers plus those in training.
func worker_count(player_id: int) -> int:
	var total := 0
	for unit in _game.entities.units_of(player_id):
		total += int(unit.data.can_build())
		for state in unit.passengers:
			total += int(_game.get_unit_data(state.type).can_build())
	for building in _game.entities.all_buildings():
		if building.owner_id == player_id:
			for unit in building.producer.queue():
				total += int(unit.can_build())
	return total


## Where workers bring what they gathered. Null if the player has nowhere.
func nearest_drop_off(player_id: int, point: Vector3) -> Building:
	var best: Building = null
	for building in _game.entities.all_buildings():
		if building.owner_id == player_id and building.is_complete() and building.data.is_drop_off:
			if best == null or building.distance_to(point) < best.distance_to(point):
				best = building
	return best


## How much faster than usual trees there are chopped.
func chopping_pace(player_id: int, point: Vector3) -> float:
	for building in _game.entities.all_buildings():
		if (building.data.speeds_chopping and building.owner_id == player_id and building.is_complete()
				and building.distance_to(point) < LUMBER_YARD_RADIUS):
			return 1.0 + LUMBER_YARD_BONUS
	return 1.0


## Whether the player's workers can help there: at a mine, or in a mill's fields.
func is_workplace(building: Building, kind: Account.Kind, player_id: int) -> bool:
	return (building != null and building.owner_id == player_id and building.is_complete()
			and building.data.takes_helpers and building.data.income_kind == kind and not _is_useless(building))


## The nearest one, with a free place if it is [param for_unit]. Null if there is none.
func workplace_near(point: Vector3, kind: Account.Kind, player_id: int, radius: float, for_unit := 0) -> Building:
	var best: Building = null
	for building in _game.entities.all_buildings():
		if (is_workplace(building, kind, player_id) and building.distance_to(point) < radius
				and (best == null or building.distance_to(point) < best.distance_to(point))
				and (for_unit == 0 or _free_place(building.entity_id, for_unit) >= 0)):
			best = building
	return best


## Takes a place and returns its number. Get the building from [method workplace_near].
func join_work(building_id: int, unit_id: int) -> int:
	var place := _free_place(building_id, unit_id)
	_helpers[building_id][place] = unit_id
	return place


func leave_work(building_id: int, unit_id: int) -> void:
	var places: Array = _helpers.get(building_id, [])
	if unit_id in places:
		places[places.find(unit_id)] = 0
	if _present.erase(unit_id):
		refresh_income()


## Once it stands there and begins.
func start_work(unit_id: int) -> void:
	if not _present.has(unit_id):
		_present[unit_id] = true
		refresh_income()


## Workers who are at it there, those who know their trade better counting for more.
func hands_at(building_id: int) -> float:
	var total := 0.0
	for id: int in _helpers.get(building_id, []):
		var unit := _game.entities.get_unit(id) if _present.has(id) else null
		if unit and not unit.health.is_dead():
			total += unit.gather_speed(_game.entities.get_building(building_id).data.income_kind) / unit.data.gather_rate
	return total


## Workers who are there or on their way.
func crew_of(building: Building) -> int:
	if building.data.speeds_chopping:
		return _game.entities.units_of(building.owner_id).filter(func(u: Unit) -> bool:
			return u.order != null and u.order.state == &"Gather" and u.order.kind == Account.Kind.WOOD and building.distance_to(u.order.position) < LUMBER_YARD_RADIUS).size()
	return _helpers.get(building.entity_id, []).filter(func(id: int) -> bool: return _game.entities.get_unit(id) != null).size()


## The closest mine or mill where somebody is missing, of any kind or just one, or null.
func short_of_hands(player_id: int, point: Vector3, radius: float, kind := -1) -> Building:
	var best: Building = null
	for building in _game.entities.all_buildings():
		if (building.owner_id == player_id and building.data.takes_helpers and building.is_complete() and not _is_useless(building) and (kind < 0 or building.data.income_kind == kind)
				and crew_of(building) < GatherSpot.MAX_HELPERS and building.distance_to(point) < radius
				and (best == null or building.distance_to(point) < best.distance_to(point))):
			best = building
	return best


func _free_place(building_id: int, unit_id: int) -> int:
	var places: Array = _helpers.get_or_add(building_id, [0, 0, 0])
	if unit_id in places:
		return places.find(unit_id)
	for i in GatherSpot.MAX_HELPERS:
		if places[i] == 0 or _game.entities.get_unit(places[i]) == null:
			return i
	return -1


## What workers sent to [param point] would gather: an [enum Account.Kind], or null.
func gatherable_at(player_id: int, point: Vector3) -> Variant:
	for kind: Account.Kind in [Account.Kind.ORE, Account.Kind.FOOD]:
		if workplace_near(point, kind, player_id, WORK_CLICK_RADIUS):
			return kind
	var yard := _game.entities.get_building(_game.placement.building_id_at(point))
	if yard and yard.data.speeds_chopping and yard.owner_id == player_id and yard.is_complete():
		return Account.Kind.WOOD
	if _game.forest.nearest(player_id, point, TREE_CLICK_RADIUS) != null:
		return Account.Kind.WOOD
	return null


## Income follows from the buildings, so only what is in store matters.
func save_state() -> Array:
	return _accounts.map(func(each: Account) -> Array: return [each.gold, each.wood, each.ore, each.food, each.is_short])


func load_state(stores: Array) -> void:
	for i in stores.size():
		_accounts[i].gold = stores[i][0]
		_accounts[i].wood = stores[i][1]
		_accounts[i].ore = stores[i][2]
		_accounts[i].food = stores[i][3]
		_accounts[i].is_short = stores[i][4]


func _physics_process(delta: float) -> void:
	FreeHands.tick(_game)
	var changed := false
	for i in _accounts.size():
		if _accounts[i].advance(delta):
			changed = true
			if _accounts[i].is_short:
				EventBus.tell(i, "Villagers are leaving: they need %s" % (
						"food" if _accounts[i].food < Account.RELIEF else "firewood"), EventBus.Weight.NEWS, &"leaving")
	if changed:
		refresh_income()
