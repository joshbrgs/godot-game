class_name AiEconomy
extends RefCounted
## Decides what to buy. Every think, each possible purchase gets a score; the best one
## is bought, or saved up for. Things drop out of the list once there are enough of them,
## so lower scores get their turn whenever money is left over.

const MAX_SITES_UNDER_CONSTRUCTION := 2
const TRAINING_QUEUE := 2
## Give up on a building that takes longer than this.
const PROJECT_TIMEOUT := 100.0
## Stay away from a place for this long after a building was lost there.
const AVOID_TIME := 90.0
const AVOID_RADIUS := 10.0
## How far from home to look for trees and veins.
const GATHER_RADIUS := 45.0
## Trees further than this from a keep or storehouse call for a new storehouse.
const LONG_WALK := 14.0
const FIGHTERS_PER_HEALER := 12
## Repair what has less than this share of its health, one building at a time.
const WORTH_REPAIRING := 0.75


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
var _walls: AiWalls
var _roads: AiRoads
## The best purchase that we can't afford yet.
var _saving_for: Cost
var _projects: Dictionary[int, Project] = {}
## Where buildings were lost, and until when to keep away.
var _avoid: Dictionary[Vector3, float] = {}


func _init(ai: AiPlayer) -> void:
	_ai = ai
	_placer = AiPlacer.new(ai)
	_walls = AiWalls.new(ai)
	_roads = AiRoads.new(ai, _placer)


func save_state() -> Dictionary:
	var projects := {}
	for id in _projects:
		projects[id] = [_projects[id].position, _projects[id].deadline]
	return {projects = projects, avoid = _avoid}


func load_state(state: Dictionary) -> void:
	for id: int in state.projects:
		var project := Project.new()
		project.position = state.projects[id][0]
		project.deadline = state.projects[id][1]
		_projects[id] = project
	_avoid.assign(state.avoid)


func think() -> void:
	if _ai.home() == null:
		return
	_review_projects()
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
		if not option.can_place():
			continue
		if not _ai.account().can_afford(option.cost):
			_saving_for = option.cost
			continue
		if option.place.is_valid():
			option.buy.call(option.cell)
		else:
			option.buy.call()
		return


## Whether buying this leaves enough for what we are saving up for. Gold may still be
## spent while waiting for wood, for example.
func _affords_beside_savings(cost: Cost) -> bool:
	if _saving_for == null:
		return true
	var account := _ai.account()
	return ((cost.gold == 0 or account.gold >= cost.gold + _saving_for.gold)
			and (cost.wood == 0 or account.wood >= cost.wood + _saving_for.wood)
			and (cost.essence == 0 or account.essence >= cost.essence + _saving_for.essence))


func _options() -> Array[Option]:
	var options: Array[Option] = []
	_add_units(options)
	if not _ai.army.under_attack:
		_add_upgrades(options)
		_add_research(options)
		if _walls.is_wanted():
			_add_walls(options)
		if _roads.is_wanted():
			_add_road(options)
	if _free_worker(Vector3.ZERO) and _projects.size() < MAX_SITES_UNDER_CONSTRUCTION:
		_add_buildings(options)
	# Without essence income, saving for something that needs more would block everything.
	return options.filter(func(o: Option) -> bool:
		return o.cost.essence <= _ai.account().essence or _ai.account().essence_income > 0.0)


func _add_units(options: Array[Option]) -> void:
	var economy := _ai.game.economy
	var room := economy.population_cap(_ai.player_id) - economy.population(_ai.player_id)
	for building in _ai.buildings():
		if not building.is_complete() or building.trainable().is_empty():
			continue
		if building.data.is_base:
			var worker := building.data.trains[0]
			var workers := economy.worker_count(_ai.player_id)
			if workers < economy.worker_limit(_ai.player_id) and building.producer.queue().is_empty() and room >= worker.population:
				# One worker comes before anything, then a first market (0.9), then the rest.
				var score := 0.95 if workers == 0 else 0.85 if workers < 5 else 0.62
				options.append(Option.new(score, worker.cost, _train.bind(building, worker)))
		elif building.producer.queue().size() < TRAINING_QUEUE and not building.upgrader.is_upgrading():
			var unit := _best_unit(building.trainable())
			if unit and room >= unit.population:
				var score := 0.55
				if _ai.army.under_attack:
					score = 1.0
				elif AiPlayer.strength(_ai.units()) < maxf(_ai.intel.strength(), _wanted_strength()):
					score = 0.7
				options.append(Option.new(score, unit.cost, _train.bind(building, unit)))


func _add_upgrades(options: Array[Option]) -> void:
	var base_tier := _ai.game.economy.base_tier(_ai.player_id)
	var markets := _count(&"market")
	var offered: Dictionary[BuildingData, bool] = {}
	for building in _ai.buildings():
		var tier := building.upgrader.next()
		if (tier == null or not building.is_complete() or building.upgrader.is_working()
				or base_tier < tier.base_tier or offered.has(building.data)):
			continue
		offered[building.data] = true # One of each kind at a time.
		var second := building.upgrader.tier == 1
		var score := 0.0
		match building.data.id:
			&"keep": score = 0.6 if second else 0.52
			&"barracks": score = 0.66 if second else 0.56
			&"market": score = 0.57
			&"shrine": score = 0.54
			&"watchtower": score = 0.3
			&"wall": score = 0.33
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
		for technology in research.tree(building.data.id):
			if technology.is_fitting or offered.has(technology) or research.status(building, technology) != ResearchSystem.Status.AVAILABLE:
				continue
			offered[technology] = true # In one place at a time.
			options.append(Option.new(_research_score(technology), technology.cost, _research.bind(building, technology)))


func _research_score(technology: Technology) -> float:
	var score := 0.38
	if technology.effects.any(func(e: TechEffect) -> bool: return e.stat == TechEffect.Stat.INCOME):
		score = 0.61
	elif technology.shared:
		score = {&"keep": 0.64, &"barracks": 0.58, &"shrine": 0.5}.get(technology.building, 0.42)
	return score - 0.02 * (technology.tier - 1)


func _add_walls(options: Array[Option]) -> void:
	var fitting := _walls.next_fitting()
	if fitting:
		var wall: Building = fitting[0]
		var technology: Technology = fitting[1]
		# A section meant as a gate is in the way until it is one.
		options.append(Option.new(0.7 if technology.is_gate else 0.45, technology.cost, _research.bind(wall, technology)))
	if _walls.unfinished():
		return
	var data := _ai.game.get_building_data(&"wall")
	var stretch := _walls.next_stretch()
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
	return cost


func _build_line(data: BuildingData, stretch: Array[Vector2i]) -> void:
	var at := (Vector2(stretch[0]) + Vector2.ONE / 2.0) * PlacementSystem.CELL
	var worker := _free_worker(Vector3(at.x, 0, at.y))
	if worker:
		_ai.submit(BuildWallCommand.new(_ai.player_id, PackedInt32Array([worker.entity_id]), data.id, stretch[0], stretch[-1]))


## One worker for all of a wall or road, if the one who was at it is gone.
func _staff_lines() -> void:
	var sites := _walls.unfinished() + _roads.unfinished()
	if sites.is_empty() or sites.any(_has_builder):
		return
	var worker := _free_worker(sites[0].global_position)
	if worker:
		for i in sites.size():
			_ai.submit(AssistBuildCommand.new(
					_ai.player_id, PackedInt32Array([worker.entity_id]), sites[i].entity_id, i > 0))


## Army to have before spending on upgrades and skills.
func _wanted_strength() -> float:
	return minf(ARMY_PER_MINUTE * _ai.time / 60.0, MAX_WANTED_ARMY)


func _add_buildings(options: Array[Option]) -> void:
	var markets := _count(&"market")
	var barracks := _count(&"barracks")
	var shrines := _count(&"shrine")
	var economy := _ai.game.economy

	var keeps := _count(&"keep")
	if markets < 3 + 3 * keeps:
		var score: float = [0.9, 0.75, 0.68, 0.58, 0.5, 0.4][mini(markets, 5)]
		_add_building(options, score, &"market", _place_on_site)
		# Bare ground earns little, so prefer an army while the scout looks for more veins.
		_add_building(options, 0.89 if markets == 0 else 0.35, &"market", _place_in_base)
	if barracks == 0:
		_add_building(options, 0.8, &"barracks", _place_in_base)
	elif barracks < 2 + keeps and _ai.account().gold_income >= 6.0 * barracks:
		_add_building(options, 0.5, &"barracks", _place_in_base)
	var trees: Variant = _nearest_trees()
	if trees != null and _walk_from(trees) > LONG_WALK:
		_add_building(options, 0.86, &"storehouse", _place_near_trees)
	if shrines < 1 + keeps and markets >= 1:
		_add_building(options, 0.65 if shrines == 0 else 0.4, &"shrine", _place_on_site)
	if _count(&"watchtower") < mini(markets - 1, 2 + 2 * keeps):
		_add_building(options, 0.48, &"watchtower", _place_outpost)

	# Homes that are still filling count as full.
	var cap := economy.population_cap(_ai.player_id) + _empty_rooms()
	if cap < economy.population_limit and cap - economy.population(_ai.player_id) < 8:
		_add_building(options, 0.74, &"house", _place_house)
	elif cap < economy.population_limit:
		_add_building(options, 0.46, &"house", _place_house)
	if _count(&"village") < 1 + _ai.game.terrain.size / 512 and markets >= 2 and barracks >= 1:
		_add_building(options, 0.55, &"village", _place_expansion)
	if keeps < 2:
		_add_building(options, 0.3, &"keep", _place_in_base)
	# More land means more income, which matters more once home is built up.
	if markets >= 2 and barracks >= 1 and keeps < 2 + _ai.game.terrain.size / 256:
		_add_building(options, 0.6 if markets >= 3 else 0.5, &"keep", _place_expansion)


## [param place] takes the building's data and returns a cell, or null if there is none.
func _add_building(options: Array[Option], score: float, id: StringName, place: Callable) -> void:
	var data := _ai.game.get_building_data(id)
	var option := Option.new(score, data.cost, Callable())
	option.place = place.bind(data)
	option.buy = func(cell: Vector2i) -> void: _build(data, cell)
	options.append(option)


func _build(data: BuildingData, cell: Vector2i) -> void:
	var area := _ai.game.placement.cells_to_world(Rect2i(cell, data.size))
	var worker := _free_worker(Vector3(area.get_center().x, 0, area.get_center().y))
	if worker == null:
		return
	_ai.submit(BuildCommand.new(_ai.player_id, PackedInt32Array([worker.entity_id]), data.id, cell))


func _train(building: Building, unit: UnitData) -> void:
	_ai.submit(TrainCommand.new(_ai.player_id, building.entity_id, unit.id))


func _upgrade(building: Building) -> void:
	_ai.submit(UpgradeCommand.new(_ai.player_id, building.entity_id))


func _research(building: Building, technology: Technology) -> void:
	_ai.submit(ResearchCommand.new(_ai.player_id, building.entity_id, technology.id))


func _place_on_site(data: BuildingData) -> Variant:
	return _placer.find_site_cell(data, _is_avoided)


func _place_in_base(data: BuildingData) -> Variant:
	return _placer.find_cell_near(data, _ai.home().global_position, _is_avoided)


func _empty_rooms() -> int:
	var total := 0
	for building in _ai.buildings():
		if building.data.villagers > 0:
			total += building.data.villagers - building.villagers()
	return maxi(total, 0)


## Around the keep or village with the fewest homes that has room.
func _place_house(data: BuildingData) -> Variant:
	var centers := _ai.game.placement.centers_of(_ai.player_id, true)
	var homes: Dictionary[Building, int] = {}
	for center in centers:
		homes[center] = _ai.buildings().filter(func(b: Building) -> bool:
			return b.data == data and AiPlayer.flat_distance(b.global_position, center.global_position) < 26.0).size()
	centers.sort_custom(func(a: Building, b: Building) -> bool: return homes[a] < homes[b])
	for center in centers.slice(0, 3):
		var cell: Variant = _placer.find_cell_near(data, center.global_position, _is_avoided)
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
	return false


## Notices new building sites, and those that were finished, lost or are taking too long.
func _review_projects() -> void:
	for place: Vector3 in _avoid.keys():
		if _avoid[place] < _ai.time:
			_avoid.erase(place)
	for building in _ai.buildings():
		if not building.is_complete() and not building.data.is_line() and not _projects.has(building.entity_id):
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
		if site.is_complete() or site.data.is_line() or _has_builder(site):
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
	var vein: Variant = _nearest_open_vein()
	var idle: Array[Unit] = []
	var chopping: Array[Unit] = []
	var mining: Array[Unit] = []
	for worker in _workers():
		if worker.is_idle():
			idle.append(worker)
		elif worker.order.state == &"Gather":
			(chopping if worker.order.kind == ResourceSite.Kind.WOOD else mining).append(worker)
	var total := idle.size() + chopping.size() + mining.size()
	var wanted := roundi(total * _wood_share())
	if vein == null:
		wanted = total
	elif trees == null:
		wanted = 0
	var tolerance := 2 if total > 2 else 1
	var choppers := chopping.size()
	for worker in idle:
		if choppers < wanted and trees != null:
			_gather(worker, ResourceSite.Kind.WOOD, trees)
			choppers += 1
		elif vein != null:
			_gather(worker, ResourceSite.Kind.GOLD, vein)
	if idle.is_empty() and choppers <= wanted - tolerance and mining and trees != null:
		_gather(mining[0], ResourceSite.Kind.WOOD, trees)
	elif idle.is_empty() and choppers >= wanted + tolerance and vein != null:
		_gather(chopping[0], ResourceSite.Kind.GOLD, vein)


func _gather(worker: Unit, kind: ResourceSite.Kind, near: Vector3) -> void:
	_ai.submit(GatherCommand.new(_ai.player_id, PackedInt32Array([worker.entity_id]), kind, near))


## Share of the gatherers that should chop. Markets make gold by themselves, and
## whatever is piling up needs fewer hands.
func _wood_share() -> float:
	var account := _ai.account()
	if _saving_for:
		var lacks_gold := account.gold < _saving_for.gold
		if lacks_gold != (account.wood < _saving_for.wood):
			return 0.2 if lacks_gold else 0.8
	if account.wood > account.gold + 150.0:
		return 0.15
	if account.gold > account.wood + 250.0:
		return 0.85
	return clampf(0.45 + 0.05 * _count(&"market"), 0.45, 0.65)


func _nearest_trees() -> Variant:
	var forest := _ai.game.forest
	for keep in _ai.game.placement.keeps_of(_ai.player_id):
		var cell: Variant = forest.nearest(_ai.player_id, keep.global_position, GATHER_RADIUS)
		if cell != null:
			return forest.position_of(cell)
	return null


## One that isn't built on and that workers can walk home from.
func _nearest_open_vein() -> Variant:
	var best: Variant = null
	var best_walk := LONG_WALK * 1.5
	for site in _ai.game.economy.sites():
		if (site.is_open_to_miners(_ai.player_id, _ai.game) and _ai.game.fog.is_explored(_ai.player_id, site.position)
				and not _placer.is_dangerous(site.position) and _walk_from(site.position) < best_walk):
			best = site.position
			best_walk = _walk_from(site.position)
	return best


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
		if worker.is_idle() or worker.order.state != &"Build":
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
		if unit.data.attack:
			enemies.append(unit.data)
	if enemies.is_empty():
		enemies = choices.filter(func(u: UnitData) -> bool: return u.attack != null)
	var own := _ai.units()
	var best: UnitData = null
	var siege_units := own.filter(func(u: Unit) -> bool: return u.data.attack and u.data.attack.siege).size()
	var best_score := -INF
	for choice in choices:
		if choice.heal_power > 0.0 and choice.cost.essence <= _ai.account().essence:
			var healers := own.filter(func(u: Unit) -> bool: return u.data == choice).size()
			if healers < own.size() / FIGHTERS_PER_HEALER:
				return choice
		if choice.attack == null or choice.cost.essence > _ai.account().essence:
			continue
		if choice.attack.siege: # Useful in small numbers, with an army to protect them.
			var of_kind := own.filter(func(u: Unit) -> bool: return u.data == choice).size()
			if siege_units < mini(1 + int(_ai.time / 300.0), 6) and of_kind <= siege_units / 2 and AiPlayer.strength(own) > 900.0:
				return choice
			continue
		var score := 0.0
		for enemy in enemies:
			score += _matchup(choice, enemy) / enemies.size()
		var same := own.filter(func(u: Unit) -> bool: return u.data == choice).size()
		score *= 1.0 - 0.5 * same / maxf(own.size(), 1.0)
		if score > best_score:
			best = choice
			best_score = score
	return best


## Damage dealt over a lifetime. Range counts because it adds free hits, and lets more
## units reach the front.
static func _power(unit: UnitData, against: UnitData) -> float:
	var damage := unit.attack.damage_against(against.armor) / unit.attack.cooldown
	return damage * unit.max_health * (1.0 + unit.attack.reach * 0.1)


## How well [param unit] trades against [param enemy] for its price; 1 is even.
static func _matchup(unit: UnitData, enemy: UnitData) -> float:
	var ours := _power(unit, enemy)
	var theirs := _power(enemy, unit)
	var price := float(unit.cost.total()) / enemy.cost.total()
	return sqrt(ours / theirs) / price
