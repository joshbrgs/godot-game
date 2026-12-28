class_name EconomySystem
extends Node
## Resources, income and population of every player.

## Income multiplier for a building on a matching [ResourceSite].
const SITE_BONUS := 3.0
## Buildings of the same kind off a site share the land within this distance, so
## packing them together earns nothing extra.
const CROWD_RADIUS := 16.0
## How far the placement preview is pulled towards a site.
const SNAP_RADIUS := 4.0
## How close to a vein or tree an order has to be to mean it.
const MINE_CLICK_RADIUS := 4.0
const TREE_CLICK_RADIUS := 2.5
## Gold per second everyone gets, so that nobody can spend themselves into a dead end.
const BASIC_INCOME := 1.0

## Workers a player can have, including those in training. Keep upgrades raise it.
const WORKER_LIMIT := 8

## Most units a player can have, however many homes.
@export var population_limit := 60
@export var starting_gold := 400
@export var starting_wood := 200
@export var starting_essence := 50

var _game: Match
var _accounts: Array[Account] = []
var _sites: Array[ResourceSite] = []


func setup(game: Match, player_count: int) -> void:
	_game = game
	for i in player_count:
		var new_account := Account.new()
		new_account.gold = starting_gold
		new_account.wood = starting_wood
		new_account.essence = starting_essence
		new_account.gold_income = BASIC_INCOME
		_accounts.append(new_account)
	for child in get_children():
		var site := child as ResourceSite
		if site:
			site.setup(game.terrain)
			_sites.append(site)


func account(player_id: int) -> Account:
	return _accounts[player_id]


func sites() -> Array[ResourceSite]:
	return _sites


## Spends [param cost], or tells the player why not and returns false.
func try_spend(player_id: int, cost: Cost) -> bool:
	if _accounts[player_id].spend(cost):
		return true
	EventBus.notice.emit(player_id, _accounts[player_id].describe_shortage(cost))
	return false


## Income per second a building has, or would have, at [param area].
func income_at(data: BuildingData, area: Rect2, owner_id: int, own_id := 0) -> float:
	if data.income <= 0.0:
		return 0.0
	if site_in(data, area):
		return data.income * SITE_BONUS
	var sharing := 1
	for building in _game.entities.all_buildings():
		if (building.data == data and building.owner_id == owner_id and building.entity_id != own_id
				and building.is_complete() and site_in(data, building.footprint) == null
				and building.footprint.get_center().distance_to(area.get_center()) < CROWD_RADIUS):
			sharing += 1
	return data.income / sharing


## The site a building would work, if its footprint covers one of the right kind.
func site_in(data: BuildingData, area: Rect2) -> ResourceSite:
	for site in _sites:
		if site.kind == data.income_kind and area.has_point(Vector2(site.position.x, site.position.z)):
			return site
	return null


## Moves [param point] onto a nearby matching site, to make those easy to hit.
func snap(data: BuildingData, point: Vector3, player_id: int) -> Vector3:
	if data.income > 0.0:
		for site in _sites:
			var offset := (site.position - point) * Vector3(1, 0, 1)
			if (site.kind == data.income_kind and offset.length() < SNAP_RADIUS
					and _game.fog.is_explored(player_id, site.position)):
				return point + offset
	return point


## Call when a building is finished or gone.
func refresh_income() -> void:
	for each in _accounts:
		each.gold_income = BASIC_INCOME
		each.essence_income = 0.0
	for building in _game.entities.all_buildings():
		if building.is_complete():
			var income := income_at(building.data, building.footprint, building.owner_id, building.entity_id)
			income *= building.income_multiplier()
			if building.data.income_kind == ResourceSite.Kind.GOLD:
				_accounts[building.owner_id].gold_income += income
			else:
				_accounts[building.owner_id].essence_income += income


## Living units plus those in training.
func population(player_id: int) -> int:
	var total := 0
	for unit in _game.entities.all_units():
		if unit.owner_id == player_id:
			total += unit.data.population
	for building in _game.entities.all_buildings():
		if building.owner_id == player_id:
			total += building.producer.queued_population()
	return total


func population_cap(player_id: int) -> int:
	var total := 0
	for building in _game.entities.all_buildings():
		if building.owner_id == player_id and building.is_complete():
			total += building.housing()
	return mini(total, population_limit)


func worker_limit(player_id: int) -> int:
	var extra := 0
	for building in _game.entities.all_buildings():
		if building.owner_id == player_id:
			var slots := 0
			for tier in building.upgrader.reached():
				slots += tier.worker_slots
			extra = maxi(extra, slots) # Several keeps don't add up.
	return WORKER_LIMIT + extra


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
	for unit in _game.entities.all_units():
		total += int(unit.owner_id == player_id and unit.data.can_build())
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


## What workers sent to [param point] would gather: a [enum ResourceSite.Kind], or null.
func gatherable_at(player_id: int, point: Vector3) -> Variant:
	for site in _sites:
		if (site.is_open_to_miners(player_id, _game) and _game.fog.is_explored(player_id, site.position)
				and ((site.position - point) * Vector3(1, 0, 1)).length() < MINE_CLICK_RADIUS):
			return site.kind
	if _game.forest.nearest(player_id, point, TREE_CLICK_RADIUS) != null:
		return ResourceSite.Kind.WOOD
	return null


## Income follows from the buildings, so only what is in store matters.
func save_state() -> Array:
	return _accounts.map(func(each: Account) -> Vector3: return Vector3(each.gold, each.wood, each.essence))


func load_state(stores: Array) -> void:
	for i in stores.size():
		_accounts[i].gold = stores[i].x
		_accounts[i].wood = stores[i].y
		_accounts[i].essence = stores[i].z


func _physics_process(delta: float) -> void:
	for each in _accounts:
		each.gold += each.gold_income * delta
		each.essence += each.essence_income * delta
