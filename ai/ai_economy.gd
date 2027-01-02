class_name AiEconomy
extends RefCounted
## Decides what to buy. Every think, each possible purchase gets a score; the best one
## is bought, or saved up for. Things drop out of the list once there are enough of them,
## so lower scores get their turn whenever money is left over.

## No treasure hunts before this many seconds.
const FIRST_DIG := 600.0
const MAX_SITES_UNDER_CONSTRUCTION := 2
const TRAINING_QUEUE := 2
## Give up on a building that takes longer than this.
const PROJECT_TIMEOUT := 100.0
## Stay away from a place for this long after a building was lost there.
const AVOID_TIME := 90.0
const AVOID_RADIUS := 10.0
## How far from home to look for trees.
const GATHER_RADIUS := 45.0
## Trees further than this from a keep or lumber yard call for a new lumber yard.
const LONG_WALK := 14.0
const FIGHTERS_PER_HEALER := 12
const FIGHTERS_PER_WITCH := 9
## How much more those who live by their cavalry like to train it than it is worth.
const KNIGHTS := 1.5
## Hired swords and the like can fill gaps, but an army should be more than that.
const HIRED_SHARE := 0.25
## Repair what has less than this share of its health, one building at a time.
const WORTH_REPAIRING := 0.75
## No more mines while there is this much.
const PLENTY_OF_ORE := 600.0
## Share of the workers who chop wood, if there is enough to eat.
const CHOPPERS := 0.4
## When gold lies around and something else is scarcer than that, merchants fetch it; for no more than that share of the gold.
const SCARCE: Dictionary[Account.Kind, float] = {Account.Kind.WOOD: 250.0, Account.Kind.ORE: 120.0, Account.Kind.FOOD: 120.0}
const FOR_MERCHANTS := 0.3
## When it begins to think of walls all around, and what it wants to have by then.
const WALLED_AFTER := 600.0
const WALL_WOOD := 120.0
const WALL_GOLD := 500.0
## A purchase that didn't cost anything so many times in a row isn't happening, and is left alone for so many seconds.
const TRIES := 4
const LEFT_ALONE := 90.0
## Room in the army that is kept for three wagons, as long as there is land to settle.
const WAGON_ROOM := 6
## While everybody is at peace it needs so much less of an army, and land comes before walls.
const AT_PEACE := 0.5
## And while gold lies idle for want of wood: below the one, and above the other.
const MORE_CHOPPERS := 0.65
const LITTLE_WOOD := 180.0
const IDLE_GOLD := 250.0
## With so much to eat in store, nobody else needs to work the fields.
const PLENTY_OF_FOOD := 800.0


class Option:
	var score: float
	var cost: Cost
	var buy: Callable
	## For buildings and roads: returns a cell or cells, or null if there is nowhere to put it.
	var place := Callable()
	var cell: Variant = null

	func _init(p_score: float, p_cost: Cost, p_buy: Callable) -> void:
		score = p_score
		cost = p_cost
		buy = p_buy

	## The same for the same wish, so that it can be recognised.
	func key() -> String:
		return "%.3f %s %s" % [score, cost.describe(), place.get_method() if place.is_valid() else buy.get_method()]

	## Only searched when the option's turn comes, because it is slow.
	func can_place() -> bool:
		if not place.is_valid():
			return true
		cell = place.call()
		return cell != null


class Project:
	var position: Vector3
	var deadline: float


## Army strength to keep up with before upgrades and skills come first.
const ARMY_PER_MINUTE := 200.0
const MAX_WANTED_ARMY := 1600.0

var _ai: AiPlayer
var _placer: AiPlacer
var walls: AiWalls
var _roads: AiRoads
## The best purchase that we can't afford yet.
var _saving_for: Cost
## The last purchase, how often it was tried without paying anything, and until when those are left alone that never happen.
var _last_try := ""
var _last_spent := -1
var _tries := 0
var _given_up: Dictionary[String, float] = {}
var _projects: Dictionary[int, Project] = {}
## Where buildings were lost, and until when to keep away.
var _avoid: Dictionary[Vector3, float] = {}


func _init(ai: AiPlayer) -> void:
	_ai = ai
	_placer = AiPlacer.new(ai)
	walls = AiWalls.new(ai)
	_roads = AiRoads.new(ai, _placer)


func save_state() -> Dictionary:
	var projects := {}
	for id in _projects:
		projects[id] = [_projects[id].position, _projects[id].deadline]
	return {projects = projects, avoid = _avoid, walls = walls.save_state()}


func load_state(state: Dictionary) -> void:
	for id: int in state.projects:
		var project := Project.new()
		project.position = state.projects[id][0]
		project.deadline = state.projects[id][1]
		_projects[id] = project
	_avoid.assign(state.avoid)
	walls.load_state(state.get("walls", {}))


func think() -> void:
	if _ai.home() == null:
		return
	_review_projects()
	_buy_goods()
	_order_walls()
	_staff_building_sites()
	_staff_lines()
	_repair_something()
	_assign_gatherers()
	var options := _options()
	options.sort_custom(func(a: Option, b: Option) -> bool: return a.score > b.score)
	_saving_for = null
	for option in options:
		if not _affords_beside_savings(option.cost):
			continue
		if _given_up.get(option.key(), 0.0) > _ai.time or not option.can_place():
			continue
		if not _ai.account().can_afford(option.cost):
			_saving_for = option.cost
			continue
		_notice_failure(option)
		if option.place.is_valid():
			option.buy.call(option.cell)
		else:
			option.buy.call()
		return


## Something may keep a purchase from happening that it can't see, such as a way that is blocked. Trying for ever would keep it from
## everything that matters less.
func _notice_failure(option: Option) -> void:
	var key := option.key()
	_tries = _tries + 1 if key == _last_try and _ai.account().spent == _last_spent else 1
	_last_try = key
	_last_spent = _ai.account().spent
	if _tries >= TRIES:
		_tries = 0
		_given_up[key] = _ai.time + LEFT_ALONE


## All the way around, one place at a time: at home once the rampart stands, then around villages and other keeps, then stone, and a
## second ring for whoever can't spend what they have.
func _order_walls() -> void:
	var town := _ai.game.town_walls
	var account := _ai.account()
	if _ai.time < WALLED_AFTER or not walls.is_wanted() or account.wood < WALL_WOOD \
			or town.rings.any(func(r: TownWalls.Ring) -> bool: return r.owner_id == _ai.player_id and not r.paused and not town.is_done(r)):
		return
	for centre in _ai.buildings():
		if not TownWalls.can_have(centre):
			continue
		if centre == _ai.home() and town.rings_of(centre).is_empty() and (walls.next_ramparts() or walls.next_stretch() or walls.unfinished()):
			continue
		for plan in town.plans(centre):
			var wanted := false
			match plan.id:
				&"ring", &"resume": wanted = true
				&"stone": wanted = account.gold > WALL_GOLD
				&"fortify": wanted = account.gold > WALL_GOLD * 2.0 and _ai.game.economy.base_tier(_ai.player_id) > 1
				&"outer": wanted = account.gold > WALL_GOLD * 2.0 and centre.data.is_base
			if wanted:
				_ai.submit(WallPlanCommand.new(_ai.player_id, centre.entity_id, plan.id))
				return


## One load at a time.
func _buy_goods() -> void:
	var account := _ai.account()
	if account.gold < IDLE_GOLD or not _ai.game.trade.has_market(_ai.player_id):
		return
	for kind in SCARCE:
		if account.amount(kind) < SCARCE[kind] and _ai.game.trade.wholesale_price(_ai.player_id, kind) < account.gold * FOR_MERCHANTS:
			_ai.submit(WholesaleCommand.new(_ai.player_id, kind))
			_last_spent += 1 # That isn't what it was after.
			return


## Whether buying this leaves enough for what we are saving up for. Gold may still be
## spent while waiting for wood, for example.
func _affords_beside_savings(cost: Cost) -> bool:
	if _saving_for == null:
		return true
	var account := _ai.account()
	return ((cost.gold == 0 or account.gold >= cost.gold + _saving_for.gold)
			and (cost.wood == 0 or account.wood >= cost.wood + _saving_for.wood)
			and (cost.ore == 0 or account.ore >= cost.ore + _saving_for.ore)
			and (cost.food == 0 or account.food >= cost.food + _saving_for.food))


func _options() -> Array[Option]:
	var options: Array[Option] = []
	_add_units(options)
	if not _ai.army.under_attack:
		_add_upgrades(options)
		_add_research(options)
		if walls.is_wanted() and not (_ai.game.diplomacy.is_settling() and _count(&"village") == 0 and _count(&"keep") < 2):
			_add_walls(options)
		if _roads.is_wanted():
			_add_road(options)
		if _ai.undertaker.needs_wagon():
			_add_wagon(options, 0.72)
	if _free_worker(Vector3.ZERO) and _projects.size() < MAX_SITES_UNDER_CONSTRUCTION:
		_add_buildings(options)
	# Without a mine or mill, saving for something that needs more would block everything.
	var account := _ai.account()
	return options.filter(func(o: Option) -> bool:
		return ((o.cost.ore <= account.ore or account.ore_income > 0.0)
				and (o.cost.food <= account.food or account.food_income > account.food_upkeep)))


func _add_units(options: Array[Option]) -> void:
	var economy := _ai.game.economy
	var room := economy.population_cap(_ai.player_id) - economy.population(_ai.player_id)
	var for_soldiers := room - (WAGON_ROOM if _wants_land() and not _ai.army.under_attack else 0)
	for building in _ai.buildings():
		if not building.is_complete() or building.trainable().is_empty():
			continue
		if building.data.is_base:
			var worker := _ai.game.worker
			var workers := economy.worker_count(_ai.player_id)
			if workers < economy.worker_limit(_ai.player_id) and building.producer.queue().is_empty() and room >= worker.population:
				# One worker comes before anything, then a first market (0.9), then the rest.
				var score := 0.95 if workers == 0 else 0.85 if workers < 5 + 2 * _open_places() else 0.62
				options.append(Option.new(score, worker.cost, _train.bind(building, worker)))
		elif building.data.is_shore:
			var boat := _ai.navy.wanted(building)
			if boat and building.producer.queue().is_empty() and not building.upgrader.is_upgrading() and room >= boat.population:
				options.append(Option.new(0.67 if boat.fish_rate > 0.0 or boat.carries > 0 else 0.6, boat.cost, _train.bind(building, boat)))
		elif building.producer.queue().size() < TRAINING_QUEUE and not building.upgrader.is_upgrading():
			var unit := _best_unit(building.trainable().filter(func(u: UnitData) -> bool: return not u.is_caravan))
			if unit and for_soldiers >= unit.population:
				var score := 0.55
				if _ai.army.under_attack:
					score = 1.0
				elif AiPlayer.strength(_ai.units()) < maxf(_ai.intel.strength(), _wanted_strength()):
					score = 0.7
				if building.data.id not in [&"barracks", &"archery_range", &"shrine"] and _share(unit) > HIRED_SHARE:
					score -= 0.25
				options.append(Option.new(score, unit.cost, _train.bind(building, unit)))


## How much of the army is of that kind, from 0 to 1.
func _share(kind: UnitData) -> float:
	var army := _ai.units().filter(func(u: Unit) -> bool: return u.data.attack != null)
	return army.filter(func(u: Unit) -> bool: return u.data == kind).size() / maxf(army.size(), 4.0)


func _add_upgrades(options: Array[Option]) -> void:
	var base_tier := _ai.game.economy.base_tier(_ai.player_id)
	var markets := _count(&"market")
	var offered: Dictionary[BuildingData, bool] = {}
	for building in _ai.buildings():
		var tier := building.upgrader.next()
		if (tier == null or not building.is_complete() or building.upgrader.is_working()
				or base_tier < tier.base_tier or offered.has(building.data)
				or (building.data.is_rampart() and not walls.may_upgrade(building))):
			continue
		offered[building.data] = true # One of each kind at a time.
		var second := building.upgrader.tier == 1
		var score := 0.0
		match building.data.id:
			&"keep": score = 0.6 if second else 0.52
			&"barracks": score = 0.66
			&"siege_works": score = 0.55 if second else 0.5
			&"market": score = 0.54
			&"archery_range": score = 0.55 if second else 0.5
			&"smithy": score = (0.52 if second else 0.47) + (0.1 if _are_smiths() else 0.0)
			&"shrine": score = 0.45
			&"mine": score = 0.62 if _has_powder() else 0.55
			&"mill": score = 0.53
			&"tavern": score = 0.56
			&"boathouse": score = 0.5
			&"watchtower": score = 0.3
			&"wall": score = 0.33
			&"rampart": score = 0.4
		if markets >= 2:
			options.append(Option.new(score, tier.cost, _upgrade.bind(building)))


## The economy pays back over time, so it comes first; work on single buildings matters least.
func _add_research(options: Array[Option]) -> void:
	if _count(&"market") < 2:
		return
	var research := _ai.game.research
	var offered: Dictionary[Technology, bool] = {}
	for building in _ai.buildings():
		if not building.is_complete() or building.upgrader.is_working():
			continue
		for technology in research.tree(building.data.id, _ai.player_id):
			if technology.is_fitting or offered.has(technology) or research.status(building, technology) != ResearchSystem.Status.AVAILABLE:
				continue
			offered[technology] = true # In one place at a time.
			options.append(Option.new(_research_score(technology), technology.cost, _research.bind(building, technology)))


func _has_powder() -> bool:
	return _ai.game.powder.knows(_ai.player_id)


## Healers who can do more than heal.
func _has_witches() -> bool:
	var faction := _ai.game.faction_of(_ai.player_id)
	return faction != null and faction.units.has(&"mender") and not faction.units[&"mender"].knows.is_empty()


func _are_horsemen() -> bool:
	var faction := _ai.game.faction_of(_ai.player_id)
	return faction != null and faction.horse_trade > 0.0


func _are_smiths() -> bool:
	var faction := _ai.game.faction_of(_ai.player_id)
	return faction != null and faction.smithcraft > 0.0


func _research_score(technology: Technology) -> float:
	var score := 0.38
	if technology.effects.any(func(e: TechEffect) -> bool: return e.stat == TechEffect.Stat.INCOME):
		score = 0.61
	elif technology.shared:
		score = {&"keep": 0.64, &"barracks": 0.58, &"smithy": 0.58, &"archery_range": 0.56, &"shrine": 0.5}.get(technology.building, 0.42)
	if technology.building == &"smithy" and _are_smiths():
		score += 0.05
	if technology.building == &"stable" and _are_horsemen():
		score += 0.16
	if technology.building == &"shrine" and technology.ability and _has_witches():
		score += 0.1
	if technology.trains:
		# Spears are urgent once somebody comes on horseback.
		score = 0.7 if _ai.intel.remembered_units().any(func(u: AiIntel.UnitSighting) -> bool: return u.data.armor == AttackData.Armor.CAVALRY) else 0.6
	return score - 0.02 * (technology.tier - 1)


func _add_walls(options: Array[Option]) -> void:
	var fitting := walls.next_fitting()
	if fitting:
		var wall: Building = fitting[0]
		var technology: Technology = fitting[1]
		# A section meant as a gate is in the way until it is one.
		options.append(Option.new(0.7 if technology.is_gate else 0.58 if wall.data.is_rampart() else 0.45, technology.cost, _research.bind(wall, technology)))
	var stairs := walls.next_stairs()
	if stairs and _free_worker(Vector3.ZERO):
		var kind := _ai.game.get_building_data(&"stairs")
		options.append(Option.new(0.65, kind.cost, _build.bind(kind, stairs[0], stairs[1])))
	if walls.unfinished():
		return
	var rampart := _ai.game.get_building_data(&"rampart")
	var sections := walls.next_ramparts()
	if sections:
		options.append(Option.new(0.61, _line_cost(rampart, sections.size()), _build_line.bind(rampart, sections)))
	var data := _ai.game.get_building_data(&"wall")
	var stretch := walls.next_stretch()
	if stretch:
		options.append(Option.new(0.59, _line_cost(data, stretch.size()), _build_line.bind(data, stretch)))


## Cheap next to what else it could buy, so it needn't wait until nothing else is wanted.
func _add_road(options: Array[Option]) -> void:
	var data := _ai.game.get_building_data(&"road")
	var option := Option.new(0.6, _line_cost(data, AiRoads.MAX_STRETCH), Callable())
	option.place = func() -> Variant:
		var stretch := _roads.next_stretch()
		return stretch if stretch else null
	option.buy = func(stretch: Array[Vector2i]) -> void: _build_line(data, stretch)
	options.append(option)


func _line_cost(data: BuildingData, count: int) -> Cost:
	var cost := Cost.new()
	cost.gold = data.cost.gold * count
	cost.wood = data.cost.wood * count
	cost.ore = data.cost.ore * count
	return cost


func _build_line(data: BuildingData, stretch: Array[Vector2i]) -> void:
	var at := (Vector2(stretch[0]) + Vector2.ONE / 2.0) * PlacementSystem.CELL
	var worker := _free_worker(Vector3(at.x, 0, at.y))
	if worker:
		_ai.submit(BuildWallCommand.new(_ai.player_id, PackedInt32Array([worker.entity_id]), data.id, stretch[0], stretch[-1]))


## One worker for all of a wall or road, if the one who was at it is gone.
func _staff_lines() -> void:
	var sites := walls.unfinished() + _roads.unfinished()
	if sites.is_empty() or sites.any(_has_builder):
		return
	var worker := _free_worker(sites[0].global_position)
	if worker:
		for i in sites.size():
			_ai.submit(AssistBuildCommand.new(
					_ai.player_id, PackedInt32Array([worker.entity_id]), sites[i].entity_id, i > 0))


## Army to have before spending on upgrades and skills.
func _wanted_strength() -> float:
	return minf(ARMY_PER_MINUTE * _ai.time / 60.0, MAX_WANTED_ARMY) * (AT_PEACE if _ai.game.diplomacy.is_settling() else 1.0)


## Whether there are keeps or villages that it could still found.
func _wants_land() -> bool:
	return _count(&"market") >= 2 and _count(&"barracks") >= 1 and (_count(&"keep") < _most_keeps() or _count(&"village") < _most_villages())


func _most_keeps() -> int:
	return 2 + _ai.game.terrain.size / 256


func _most_villages() -> int:
	return 1 + _ai.game.terrain.size / 512


func _add_buildings(options: Array[Option]) -> void:
	var markets := _count(&"market")
	var barracks := _count(&"barracks")
	var shrines := _count(&"shrine")
	var economy := _ai.game.economy
	var account := _ai.account()

	var keeps := _count(&"keep")
	var towns := keeps + _count(&"village")
	if markets < 1 + towns:
		_add_building(options, [0.9, 0.75, 0.6][mini(markets, 2)], &"market", _place_in_town)
	var mines := _count(&"mine")
	if mines < 1 + towns and not _ai.game.economy.short_of_hands(_ai.player_id, Vector3.ZERO, INF, Account.Kind.ORE) and account.ore < PLENTY_OF_ORE:
		_add_building(options, [0.82, 0.68, 0.56][mini(mines, 2)], &"mine", _place_mine)
	# Food for those who live here, and some left over for training.
	var spare := account.food_income - account.food_upkeep
	var mills := _count(&"mill")
	if _ai.game.economy.short_of_hands(_ai.player_id, Vector3.ZERO, INF, Account.Kind.FOOD):
		pass # Those that stand need hands, not neighbours.
	elif _ai.game.appetite.eats_meat(_ai.player_id):
		var lodges := _count(&"lodge")
		if lodges == 0 or spare < 1.5 or (account.food < 150.0 and spare < 4.0):
			_add_building(options, 0.84 if lodges == 0 or spare < 0.0 else 0.7, &"lodge", _place_near_trees)
	elif mills == 0 or spare < 1.5 or (account.food < 150.0 and spare < 4.0):
		_add_building(options, 0.84 if mills == 0 or spare < 0.0 else 0.69, &"mill", _place_in_town)
		if mills > 0:
			_add_building(options, 0.66, &"lodge", _place_near_trees)
	var people := _ai.game.settlements.villagers(_ai.player_id)
	if spare > 0.4 and people >= 4 + 12 * _count(&"tavern"):
		_add_building(options, 0.72, &"tavern", _place_in_town)
	var harbour := _ai.navy.need_for_boathouse()
	if harbour > 0.0 and markets >= 1 and barracks >= 1:
		_add_building(options, harbour, &"boathouse", _place_at_water)
	if barracks == 0:
		_add_building(options, 0.8, &"barracks", _place_in_base)
	elif barracks < 2 + keeps and account.gold_income >= 6.0 * barracks:
		_add_building(options, 0.5, &"barracks", _place_in_base)
	if barracks >= 1 and _count(&"archery_range") < 1:
		_add_building(options, 0.77, &"archery_range", _place_in_base)
	if barracks >= 1 and markets >= 1 and _count(&"tavern") + markets >= 2 and _count(&"smithy") < 1:
		_add_building(options, 0.7 if _are_smiths() else 0.58, &"smithy", _place_in_base)
	if _count(&"stable") < 1 and barracks >= 1 and markets >= 2:
		_add_building(options, 0.71 if _are_horsemen() else 0.57, &"stable", _place_in_base)
	# Engines to break walls with, once a Stronghold allows them.
	var works := _ai.game.get_building_data(&"siege_works")
	if works and _count(&"siege_works") < 1 and barracks >= 1 and markets >= 2 and economy.base_tier(_ai.player_id) >= works.base_tier:
		_add_building(options, 0.68 if _has_powder() else 0.56, &"siege_works", _place_in_base)
	var trees: Variant = _nearest_trees()
	if trees != null and _walk_from(trees) > LONG_WALK:
		_add_building(options, 0.86, &"lumber_yard", _place_near_trees)
	elif trees != null and economy.chopping_pace(_ai.player_id, trees) <= 1.0:
		_add_building(options, 0.79, &"lumber_yard", _place_near_trees)
	if shrines < 1 + keeps and markets >= 1:
		_add_building(options, (0.69 if _has_witches() else 0.57) if shrines == 0 else 0.35, &"shrine", _place_in_base)
	if _count(&"proving_grounds") < 1 and barracks >= 1 and markets >= 3:
		_add_building(options, 0.44, &"proving_grounds", _place_in_base)
	if _count(&"cemetery") < 1 and _ai.game.burials.waiting(_ai.player_id):
		_add_building(options, 0.73, &"cemetery", _place_in_base)
	if _count(&"watchtower") < mini(markets - 1, 2 + 2 * keeps):
		_add_building(options, 0.48, &"watchtower", _place_outpost)

	# Homes that are still filling count as full.
	var limit := economy.limit_of(_ai.player_id)
	var cap := economy.population_cap(_ai.player_id) + _empty_rooms()
	if cap < limit and cap - economy.population(_ai.player_id) < 8:
		_add_building(options, 0.74, &"house", _place_in_town)
	elif cap < limit:
		_add_building(options, 0.46, &"house", _place_in_town)
	if markets >= 2 and barracks >= 1 and _ai.time > FIRST_DIG and _ai.digger.camp() == null:
		var site: Variant = _ai.digger.find_place(_ai.game.get_building_data(&"dig_camp"), _is_avoided)
		if site != null:
			_add_settlement(options, 0.62 if _ai.digger.is_due() else 0.45, &"dig_camp", func(_data: BuildingData) -> Variant: return site)
			if _ai.digger.is_due():
				return
	if _count(&"village") < _most_villages() and markets >= 2 and barracks >= 1:
		_add_settlement(options, 0.71 if _ai.game.diplomacy.is_settling() else 0.6, &"village", _place_expansion)
	if keeps < 2:
		_add_settlement(options, 0.3, &"keep", _place_in_base)
	# More land means more income, which matters more once home is built up.
	if markets >= 2 and barracks >= 1 and keeps < _most_keeps():
		_add_settlement(options, 0.705 if _ai.game.diplomacy.is_settling() else 0.6 if markets >= 3 else 0.55, &"keep", _place_expansion)


## [param place] takes the building's data and returns a cell, or null if there is none.
func _add_building(options: Array[Option], score: float, id: StringName, place: Callable) -> void:
	var data := _ai.game.get_building_data(id)
	if _ai.game.feats.missing(data, _ai.player_id):
		return
	var option := Option.new(score, data.cost, Callable())
	option.place = place.bind(data)
	option.buy = func(cell: Vector2i) -> void: _build(data, cell)
	options.append(option)


## Founds it as soon as there are enough caravans, and trains those until then. One at a time: a site that still waits for
## some comes first.
func _add_settlement(options: Array[Option], score: float, id: StringName, place: Callable) -> void:
	var data := _ai.game.get_building_data(id)
	var option := Option.new(score, Cost.new(), Callable())
	option.place = place.bind(data)
	var missing := 0
	for site in _ai.buildings():
		missing += maxi(_ai.settler.missing_at(site), 0) if site.awaits > 0 else 0
	var free := _ai.game.placement.free_caravans(_ai.player_id, data).size()
	if missing > 0 and free >= missing:
		return
	if missing == 0 and free >= data.caravans:
		option.buy = func(cell: Vector2i) -> void: _ai.settler.found(data, cell)
	else:
		_add_wagon(options, score, option.place)
		return
	options.append(option)


## [param place] says whether there is still something that it is for.
func _add_wagon(options: Array[Option], score: float, place := Callable()) -> void:
	var caravan := _ai.game.caravan
	var economy := _ai.game.economy
	var schools := _ai.buildings().filter(func(b: Building) -> bool:
		return b.is_complete() and b.trainable().has(caravan) and b.producer.queue().is_empty() and not b.upgrader.is_upgrading())
	if schools.is_empty() or economy.population_cap(_ai.player_id) - economy.population(_ai.player_id) < caravan.population:
		return
	var option := Option.new(score, caravan.cost, Callable())
	if place.is_valid():
		option.place = place
		option.buy = func(_cell: Vector2i) -> void: _train(schools[0], caravan)
	else:
		option.buy = func() -> void: _train(schools[0], caravan)
	options.append(option)


func _build(data: BuildingData, cell: Vector2i, turns := 0) -> void:
	var area := _ai.game.placement.cells_to_world(Rect2i(cell, data.rotated_size(turns)))
	var worker := _free_worker(Vector3(area.get_center().x, 0, area.get_center().y))
	if worker == null:
		return
	_ai.submit(BuildCommand.new(_ai.player_id, PackedInt32Array([worker.entity_id]), data.id, cell, turns))


func _train(building: Building, unit: UnitData) -> void:
	_ai.submit(TrainCommand.new(_ai.player_id, building.entity_id, unit.id))


func _upgrade(building: Building) -> void:
	_ai.submit(UpgradeCommand.new(_ai.player_id, building.entity_id))


func _research(building: Building, technology: Technology) -> void:
	_ai.submit(ResearchCommand.new(_ai.player_id, building.entity_id, technology.id))


func _place_mine(data: BuildingData) -> Variant:
	return _placer.find_mine_cell(data, _is_avoided)


func _place_in_base(data: BuildingData) -> Variant:
	var home := _ai.home()
	var cell: Variant = _placer.find_cell_near(data, home.global_position, _is_avoided)
	if cell == null: # Homes and shops have taken the best places: further out, and then where trees have to go.
		cell = _placer.find_cell_near(data, home.global_position, _is_avoided, home.build_radius())
	if cell == null:
		cell = _placer.find_cell_near(data, home.global_position, _is_avoided, home.build_radius(), true)
	return cell


func _place_at_water(data: BuildingData) -> Variant:
	return _ai.navy.find_place(data, _is_avoided)


## Somewhere for an army to sleep.
func find_camp(data: BuildingData, center: Vector3) -> Variant:
	return _placer.find_open_cell(data, center, AiArmy.CAMP_SITE)


func find_open_cell(data: BuildingData, center: Vector3, radius: float) -> Variant:
	return _placer.find_open_cell(data, center, radius)


func is_dangerous(point: Vector3) -> bool:
	return _placer.is_dangerous(point)


func _empty_rooms() -> int:
	var total := 0
	for building in _ai.buildings():
		if building.data.villagers > 0:
			total += building.data.villagers - building.villagers()
	return maxi(total, 0)


## Around the keep or village with the fewest of them that has room.
func _place_in_town(data: BuildingData) -> Variant:
	var centers := _ai.game.placement.centers_of(_ai.player_id, true)
	var counts: Dictionary[Building, int] = {}
	for center in centers:
		counts[center] = _ai.buildings().filter(func(b: Building) -> bool:
			return b.data == data and AiPlayer.flat_distance(b.global_position, center.global_position) < 26.0).size()
	centers.sort_custom(func(a: Building, b: Building) -> bool: return counts[a] < counts[b])
	for center in centers.slice(0, 3):
		var cell: Variant = _placer.find_cell_near(data, center.global_position, _is_avoided, center.build_radius())
		if cell != null:
			return cell
	return null


func _place_expansion(data: BuildingData) -> Variant:
	return _placer.find_expansion_cell(data, _is_avoided)


## Next to whichever income building is closest to the enemy.
func _place_outpost(data: BuildingData) -> Variant:
	var enemy := _ai.intel.enemy_home()
	var best: Building = null
	for building in _ai.buildings():
		if building.data.income > 0.0 and building.is_complete() and not _has_tower_nearby(building):
			if best == null or (enemy and building.distance_to(enemy.position)
					< best.distance_to(enemy.position)):
				best = building
	return _placer.find_cell_near(data, best.global_position, _is_avoided) if best else null


func _has_tower_nearby(building: Building) -> bool:
	for other in _ai.buildings():
		if other.data.attack and building.distance_to(other.global_position) < 12.0:
			return true
	return false


func _is_avoided(point: Vector3) -> bool:
	for place in _avoid:
		if AiPlayer.flat_distance(place, point) < AVOID_RADIUS:
			return true
	var cell := Vector2i((Vector2(point.x, point.z) / PlacementSystem.CELL).floor())
	return walls.is_in_the_way(point) or _ai.game.wanderer.is_reserved(point) or _ai.game.town_walls.is_on_ring(_ai.player_id, Rect2i(cell, Vector2i.ONE).grow(1))


## Notices new building sites, and those that were finished, lost or are taking too long.
func _review_projects() -> void:
	for place: Vector3 in _avoid.keys():
		if _avoid[place] < _ai.time:
			_avoid.erase(place)
	for building in _ai.buildings():
		if not building.is_complete() and not building.data.is_line() and not building.data.is_for_soldiers() and not _projects.has(building.entity_id):
			var project := Project.new()
			project.position = building.global_position
			project.deadline = (_ai.time + PROJECT_TIMEOUT
					+ AiPlayer.flat_distance(building.global_position, _ai.home().global_position) / 3.0)
			_projects[building.entity_id] = project
	for id: int in _projects.keys():
		var building := _ai.game.entities.get_building(id)
		var late := building != null and not building.is_complete() and _ai.time > _projects[id].deadline
		if late:
			_ai.submit(DemolishCommand.new(_ai.player_id, id))
		if building == null or late:
			_avoid[_projects[id].position] = _ai.time + AVOID_TIME
		if building == null or late or building.is_complete():
			_projects.erase(id)


## Every unfinished building gets a worker.
func _staff_building_sites() -> void:
	for site in _ai.buildings():
		if site.awaits > 0:
			_ai.settler.hurry(site)
			continue
		if site.is_complete() or site.data.is_line() or site.data.is_for_soldiers() or _has_builder(site):
			continue
		var worker := _free_worker(site.global_position)
		if worker:
			_ai.submit(AssistBuildCommand.new(
					_ai.player_id, PackedInt32Array([worker.entity_id]), site.entity_id))


func _repair_something() -> void:
	if _ai.army.under_attack or _ai.account().wood < 50.0 or _ai.account().gold < 50.0:
		return
	var worst: Building = null
	for building in _ai.buildings():
		if building.needs_repair() and building.health.fraction() < WORTH_REPAIRING:
			if _has_builder(building):
				return
			if worst == null or building.health.fraction() < worst.health.fraction():
				worst = building
	var worker := _free_worker(worst.global_position) if worst else null
	if worker:
		_ai.submit(AssistBuildCommand.new(_ai.player_id, PackedInt32Array([worker.entity_id]), worst.entity_id))


func _has_builder(site: Building) -> bool:
	return _workers().any(func(w: Unit) -> bool:
		return w.order and w.order.state == &"Build" and w.order.target_id == site.entity_id)


## Puts idle workers to work, and moves one at a time to whatever is needed more.
func _assign_gatherers() -> void:
	var trees: Variant = _nearest_trees()
	var idle: Array[Unit] = []
	var at_work: Dictionary[Account.Kind, Array] = {Account.Kind.WOOD: [], Account.Kind.ORE: [], Account.Kind.FOOD: []}
	for worker in _workers():
		if worker.is_idle():
			idle.append(worker)
		elif worker.order.state == &"Gather":
			at_work[worker.order.kind].append(worker)
	var total := idle.size() + at_work[Account.Kind.WOOD].size() + at_work[Account.Kind.ORE].size() + at_work[Account.Kind.FOOD].size()
	var choppers: int = ceili(total * (MORE_CHOPPERS if _lacks_wood() else CHOPPERS)) if trees != null else 0
	var chopping := at_work[Account.Kind.WOOD].size()
	var job := _open_job(chopping < choppers)
	if idle:
		var worker := idle[0]
		if job:
			_gather(worker, job.data.income_kind, job.global_position)
		elif trees != null:
			_gather(worker, Account.Kind.WOOD, trees)
	elif job and (chopping > choppers or (chopping > 1 and job.data.income_kind == Account.Kind.FOOD and _is_hungry())):
		_gather(at_work[Account.Kind.WOOD][0], job.data.income_kind, job.global_position)
	elif trees != null and chopping < choppers - 1 and at_work[Account.Kind.ORE] and _ai.account().ore > PLENTY_OF_ORE / 2.0:
		_gather(at_work[Account.Kind.ORE][0], Account.Kind.WOOD, trees)
	elif trees != null and chopping < choppers - 1 and at_work[Account.Kind.FOOD] and _ai.account().food > PLENTY_OF_FOOD:
		_gather(at_work[Account.Kind.FOOD][0], Account.Kind.WOOD, trees)


func _lacks_wood() -> bool:
	return _ai.account().wood < LITTLE_WOOD and _ai.account().gold > IDLE_GOLD


## The mine or mill that needs somebody most, or null. While trees need hands more, only if there is nothing to eat.
func _open_job(trees_first: bool) -> Building:
	var food := _short_place(Account.Kind.FOOD)
	if food and _is_hungry():
		return food
	if trees_first:
		return null
	var ore := _short_place(Account.Kind.ORE) if _ai.account().ore < PLENTY_OF_ORE else null
	return ore if ore else food if _ai.account().food < PLENTY_OF_FOOD else null


func _is_hungry() -> bool:
	var account := _ai.account()
	return account.food_income - account.food_upkeep < 1.5 and account.food < 400.0


func _short_place(kind: Account.Kind) -> Building:
	var home: Array[Building] = _ai.game.placement.keeps_of(_ai.player_id)
	var place := _ai.game.economy.short_of_hands(_ai.player_id, home[0].global_position if home else Vector3.ZERO, INF, kind)
	return place if place and not _placer.is_dangerous(place.global_position) else null


## Mines and mills that nobody works at yet.
func _open_places() -> int:
	return _ai.buildings().filter(func(b: Building) -> bool:
		return b.data.takes_helpers and b.is_complete() and _ai.game.economy.crew_of(b) < GatherSpot.MAX_HELPERS).size()


func _gather(worker: Unit, kind: Account.Kind, near: Vector3) -> void:
	_ai.submit(GatherCommand.new(_ai.player_id, PackedInt32Array([worker.entity_id]), kind, near))


func _nearest_trees() -> Variant:
	var forest := _ai.game.forest
	for keep in _ai.game.placement.keeps_of(_ai.player_id):
		var cell: Variant = forest.nearest(_ai.player_id, keep.global_position, GATHER_RADIUS)
		if cell != null:
			return forest.position_of(cell)
	return null


## Distance to the nearest place to bring resources to.
func _walk_from(point: Vector3) -> float:
	var building := _ai.game.economy.nearest_drop_off(_ai.player_id, point)
	return building.distance_to(point) if building else INF


func _place_near_trees(data: BuildingData) -> Variant:
	var trees: Variant = _nearest_trees()
	return _placer.find_cell_near(data, trees, _is_avoided) if trees != null else null


## The nearest worker who isn't building. Idle ones are preferred.
func _free_worker(point: Vector3) -> Unit:
	var best: Unit = null
	for worker in _workers():
		if ((worker.is_idle() or worker.order.state != &"Build")
				and (point == Vector3.ZERO or _ai.game.water.is_same_land(worker.global_position, point))):
			if best == null or _worker_rank(worker, point) < _worker_rank(best, point):
				best = worker
	return best


func _worker_rank(worker: Unit, point: Vector3) -> float:
	return AiPlayer.flat_distance(worker.global_position, point) + (0.0 if worker.is_idle() else 15.0)


func _workers() -> Array[Unit]:
	return _ai.units().filter(func(u: Unit) -> bool: return u.data.can_build())


func _count(id: StringName) -> int:
	var count := 0
	for building in _ai.buildings():
		count += int(building.data.id == id)
	return count


## The unit with the best value against what the enemy has, while keeping some variety.
## Null if nothing here is needed.
func _best_unit(choices: Array[UnitData]) -> UnitData:
	var enemies: Array[UnitData] = []
	for unit in _ai.intel.remembered_units():
		if unit.data.attack and not unit.data.is_boat:
			enemies.append(unit.data)
	if enemies.is_empty():
		enemies = choices.filter(func(u: UnitData) -> bool: return u.attack != null)
	var own := _ai.units()
	var best: UnitData = null
	var siege_units := own.filter(func(u: Unit) -> bool: return _breaks_buildings(u.data)).size()
	var best_score := -INF
	for choice in choices:
		if choice.heal_power > 0.0 and choice.cost.food <= _ai.account().food:
			var healers := own.filter(func(u: Unit) -> bool: return u.data == choice).size()
			if healers < own.size() / (FIGHTERS_PER_WITCH if choice.knows else FIGHTERS_PER_HEALER):
				return choice
		if choice.scales_walls: # One is enough, for those who hide behind walls.
			if (AiPlayer.strength(own) > 900.0 and choice.cost.ore <= _ai.account().ore and not own.any(func(u: Unit) -> bool: return u.data == choice)
					and _ai.intel.buildings().any(func(b: BuildingSighting) -> bool: return b.data.is_wall and _ai.intel.is_hostile(b.owner_id))):
				return choice
			continue
		if choice.attack == null or (choice.cost.ore > _ai.account().ore and _ai.account().ore_income <= 0.0):
			continue
		if _breaks_buildings(choice): # Useful in small numbers, with an army to protect them.
			var of_kind := own.filter(func(u: Unit) -> bool: return u.data == choice).size()
			if siege_units < mini(1 + int(_ai.time / 300.0), 6) and of_kind <= siege_units / 2 and AiPlayer.strength(own) > 900.0:
				return choice
			continue
		var score := 0.0
		for enemy in enemies:
			score += _matchup(choice, enemy) / enemies.size()
		var same := own.filter(func(u: Unit) -> bool: return u.data == choice).size()
		score *= 1.0 - 0.5 * same / maxf(own.size(), 1.0)
		if choice.is_cavalry() and _are_horsemen():
			score *= KNIGHTS
		if score > best_score:
			best = choice
			best_score = score
	return best


## Siege engines, and whatever else is mainly good for that.
static func _breaks_buildings(unit: UnitData) -> bool:
	return unit.attack != null and (unit.attack.siege or unit.attack.multipliers.get(AttackData.Armor.BUILDING, 1.0) >= 1.5)


## Damage dealt over a lifetime. Range counts because it adds free hits, and lets more
## units reach the front.
static func _power(unit: UnitData, against: UnitData) -> float:
	var damage: float = unit.attack.damage_against(against.armor) * (1.0 - against.averts.get(unit.attack.kind, 0.0)) / unit.attack.cooldown
	return damage * unit.max_health * (1.0 + unit.attack.reach * 0.1)


## How well [param unit] trades against [param enemy] for its price; 1 is even.
static func _matchup(unit: UnitData, enemy: UnitData) -> float:
	var ours := _power(unit, enemy)
	var theirs := _power(enemy, unit)
	var price := float(unit.cost.total()) / enemy.cost.total()
	return sqrt(ours / theirs) / price
