class_name HeroSystem
extends Node
## One hero for each player who has a faction: what they learn, wear, and do for those around them.

signal grew(hero: Hero)

const INTERVAL := 15
## How far from the hero others fight better, and how far away the hero still learns from what they do.
const AURA_RADIUS := 13.0
const LEARN_RADIUS := 18.0
## Share of the experience of others nearby.
const SHARED := 0.5
## How close to a shop the hero has to be, from its walls.
const SHOP_RADIUS := 9.0
## What a shop pays for old things, as a share of the price.
const RESALE := 0.4
## Things on offer at once in a market and a tavern, and days until they change.
const MARKET_GOODS := 3
const TAVERN_GOODS := 1
const RESTOCK_DAYS: Dictionary[HeroItem.Shop, int] = {HeroItem.Shop.MARKET: 1, HeroItem.Shop.TAVERN: 2}
const SHOPS: Dictionary[StringName, HeroItem.Shop] = {
	&"keep": HeroItem.Shop.KEEP, &"market": HeroItem.Shop.MARKET,
	&"tavern": HeroItem.Shop.TAVERN, &"wayside_tavern": HeroItem.Shop.TAVERN,
}
## What is found instead when there is nothing better to wear.
const FOUND_GOLD := 150.0

@export var items: Array[HeroItem] = []

var _game: Match
## By player; null for those who have none.
var _heroes: Array[Hero] = []
## By player, what their units near the hero gain. Replaced when it changes.
var _auras: Array[Array] = []


func setup(game: Match, player_count: int) -> void:
	_game = game
	for player_id in player_count:
		var faction := game.faction_of(player_id)
		_heroes.append(null)
		_auras.append([])
		if faction and faction.hero:
			var hero := Hero.new()
			hero.player_id = player_id
			hero.data = faction.hero
			hero.name = _new_name(faction)
			_heroes[player_id] = hero
			_auras[player_id] = hero.aura()
	game.entities.unit_added.connect(_on_unit_added)
	game.entities.unit_lost.connect(_on_unit_lost)


## Null for those who have none.
func of(player_id: int) -> Hero:
	return _heroes[player_id]


## The hero on the map, or null.
func unit_of(player_id: int) -> Unit:
	var hero := of(player_id)
	return _game.entities.get_unit(hero.unit_id) if hero else null


func is_aboard(player_id: int) -> bool:
	return _game.entities.units_of(player_id).any(func(u: Unit) -> bool:
		return u.passengers.any(func(state: Dictionary) -> bool: return state.id == of(player_id).unit_id))


func is_on_the_way(player_id: int) -> bool:
	return _game.entities.all_buildings().any(func(b: Building) -> bool:
		return b.owner_id == player_id and b.producer.queue().any(func(u: UnitData) -> bool: return u.hero != null))


## Who can be called to that building, or null. The first time takes a Citadel or a captured tavern; a hero who
## fell comes back to any keep.
func on_offer(building: Building) -> UnitData:
	var hero := of(building.owner_id)
	if hero == null or unit_of(building.owner_id) != null or is_aboard(building.owner_id) or is_on_the_way(building.owner_id):
		return null
	var from := building.data.heroes_from
	var open := from > 0 and (building.upgrader.tier >= from or (hero.called and building.data.is_base))
	return hero.data if open else null


## What training a unit costs that player.
func price_of(unit: UnitData, player_id: int) -> Cost:
	return of(player_id).price() if unit.hero else unit.cost


## For whoever did it, and for a hero nearby.
func reward(unit: Unit, amount: float) -> void:
	if unit.data.hero:
		_teach(of(unit.owner_id), amount)
		return
	unit.squad.learn(amount)
	var hero := unit_of(unit.owner_id) if unit.owner_id != _game.neutral else null
	if hero and hero.global_position.distance_to(unit.global_position) < LEARN_RADIUS:
		_teach(of(unit.owner_id), amount * SHARED)


func _teach(hero: Hero, amount: float) -> void:
	if hero.learn(amount):
		_refresh(hero)
		EventBus.notice.emit(hero.player_id, "%s reached level %d" % [hero.name, hero.level])
		grew.emit(hero)


func learn(hero: Hero, skill: HeroSkill) -> void:
	hero.skills.append(skill)
	_refresh(hero)


func item(id: StringName) -> HeroItem:
	for each in items:
		if each.id == id:
			return each
	return null


## What a building has for the hero of its owner today.
func stock(building: Building) -> Array[HeroItem]:
	var hero := of(building.owner_id)
	var found: Array[HeroItem] = []
	if hero == null or not SHOPS.has(building.data.id) or not building.is_complete() or not building.is_ruled():
		return found
	var shop := SHOPS[building.data.id]
	for each in items:
		if each.shop == shop and each.tier <= building.upgrader.tier and each.suits(hero.kind()):
			found.append(each)
	if shop == HeroItem.Shop.KEEP or found.is_empty():
		return found
	# Different in every place, and the same whenever one looks.
	var count := mini(MARKET_GOODS if shop == HeroItem.Shop.MARKET else TAVERN_GOODS, found.size())
	var start := _game.day_night.day() / RESTOCK_DAYS[shop] + building.cells.position.x + building.cells.position.y
	var today: Array[HeroItem] = []
	for i in count:
		today.append(found[posmod(start + i, found.size())])
	return today


## Where the hero could buy something right now, or null.
func shop_near(player_id: int) -> Building:
	var unit := unit_of(player_id)
	if unit == null:
		return null
	var best: Building = null
	for building in _game.entities.all_buildings():
		if (building.owner_id == player_id and SHOPS.has(building.data.id) and is_at(unit, building)
				and (best == null or building.distance_to(unit.global_position) < best.distance_to(unit.global_position))
				and not stock(building).is_empty()):
			best = building
	return best


func is_at(unit: Unit, building: Building) -> bool:
	return building.distance_to(unit.global_position) <= SHOP_RADIUS


## Puts it on. Returns what was worn before, or null.
func equip(hero: Hero, new: HeroItem) -> HeroItem:
	var old: HeroItem = hero.items.get(new.slot)
	hero.items[new.slot] = new
	_refresh(hero)
	return old


## Among the spoils of a camp or of another hero, if the player's hero is there to look.
func find_treasure(player_id: int, at: Vector3) -> void:
	var unit := unit_of(player_id) if player_id != _game.neutral else null
	if unit == null or unit.global_position.distance_to(at) > LEARN_RADIUS + CaptureSystem.RADIUS:
		return
	var hero := of(player_id)
	var better := items.filter(func(i: HeroItem) -> bool:
		return i.suits(hero.kind()) and (not hero.items.has(i.slot) or i.cost.total() > hero.items[i.slot].cost.total()))
	if better.is_empty():
		_game.economy.account(player_id).add(Account.Kind.GOLD, FOUND_GOLD)
		EventBus.notice.emit(player_id, "%s found %d gold" % [hero.name, FOUND_GOLD])
		return
	better.sort_custom(func(a: HeroItem, b: HeroItem) -> bool: return a.cost.total() < b.cost.total())
	# Something modest more often than not.
	var found: HeroItem = better[mini(randi() % better.size(), randi() % better.size())]
	equip(hero, found)
	EventBus.notice.emit(player_id, "%s found: %s" % [hero.name, found.display_name])


func save_state() -> Array:
	return _heroes.map(func(hero: Hero) -> Dictionary: return hero.save_state() if hero else {})


## Call before there are any units.
func load_state(states: Array) -> void:
	for player_id in states.size():
		var hero := of(player_id)
		var state: Dictionary = states[player_id]
		if hero == null or state.is_empty():
			continue
		hero.name = state.name
		hero.experience = state.experience
		hero.level = state.level
		hero.called = state.called
		hero.skills.assign(state.skills.map(hero.kind().skill))
		for id: StringName in state.items:
			hero.items[item(id).slot] = item(id)
		_auras[player_id] = hero.aura()


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0:
		return
	for hero in _heroes:
		if hero:
			_lead(hero)


## Tells units who came near or went away.
func _lead(hero: Hero) -> void:
	var leader := unit_of(hero.player_id)
	for unit in _game.entities.units_of(hero.player_id):
		var near := leader != null and unit != leader and unit.global_position.distance_to(leader.global_position) < AURA_RADIUS
		var aura: Array = _auras[hero.player_id] if near else []
		if not is_same(unit.aura, aura) and (near or not unit.aura.is_empty()):
			unit.aura = aura
			unit.refresh_stats()


func _refresh(hero: Hero) -> void:
	_auras[hero.player_id] = hero.aura()
	var unit := unit_of(hero.player_id)
	if unit:
		unit.refresh_stats()


func _new_name(faction: Faction) -> String:
	var name_wanted := Names.random(faction)
	while _heroes.any(func(h: Hero) -> bool: return h != null and h.name == name_wanted):
		name_wanted = Names.random(faction)
	return name_wanted


func _on_unit_added(unit: Unit) -> void:
	if unit.data.hero and of(unit.owner_id):
		of(unit.owner_id).unit_id = unit.entity_id
		of(unit.owner_id).called = true


func _on_unit_lost(unit: Unit) -> void:
	if unit.data.hero == null or of(unit.owner_id) == null:
		return
	for player_id in _game.player_count:
		var text := "%s has fallen. Any keep can call them back" if player_id == unit.owner_id else "%s has fallen"
		if player_id == unit.owner_id or _game.fog.can_see(player_id, unit.global_position):
			EventBus.notice.emit(player_id, text % of(unit.owner_id).name)
	var killer := _game.entities.get_unit(unit.last_attacker)
	if killer and killer.owner_id != unit.owner_id:
		find_treasure(killer.owner_id, unit.global_position)
