class_name AiEconomy
extends RefCounted
## Decides what to buy. Every think, each possible purchase gets a score; the best one
## is bought, or saved up for. Things drop out of the list once there are enough of them,
## so lower scores get their turn whenever money is left over.

const MAX_SITES_UNDER_CONSTRUCTION := 2
const WORKERS_WANTED := 5
const TRAINING_QUEUE := 2
## Give up on a building that takes longer than this.
const PROJECT_TIMEOUT := 100.0
## Stay away from a place for this long after a building was lost there.
const AVOID_TIME := 90.0
const AVOID_RADIUS := 10.0


class Option:
	var score: float
	var cost: Cost
	var buy: Callable
	## For buildings: returns a cell, or null if there is nowhere to put it.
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


var _ai: AiPlayer
var _placer: AiPlacer
var _projects: Dictionary[int, Project] = {}
## Where buildings were lost, and until when to keep away.
var _avoid: Dictionary[Vector3, float] = {}


func _init(ai: AiPlayer) -> void:
	_ai = ai
	_placer = AiPlacer.new(ai)


func think() -> void:
	if _ai.home() == null:
		return
	_review_projects()
	_put_idle_workers_to_work()
	var options := _options()
	options.sort_custom(func(a: Option, b: Option) -> bool: return a.score > b.score)
	for option in options:
		if not option.can_place():
			continue
		if _ai.account().can_afford(option.cost):
			if option.place.is_valid():
				option.buy.call(option.cell)
			else:
				option.buy.call()
		return # If it is too expensive, save up instead of settling for less.


func _options() -> Array[Option]:
	var options: Array[Option] = []
	_add_units(options)
	if _free_worker(Vector3.ZERO) and _projects.size() < MAX_SITES_UNDER_CONSTRUCTION:
		_add_buildings(options)
	# Without essence income, saving for something that needs more would block everything.
	return options.filter(func(o: Option) -> bool:
		return o.cost.essence <= _ai.account().essence or _ai.account().essence_income > 0.0)


func _add_units(options: Array[Option]) -> void:
	var economy := _ai.game.economy
	var room := economy.population_cap(_ai.player_id) - economy.population(_ai.player_id)
	for building in _ai.buildings():
		if not building.is_complete() or building.data.trains.is_empty():
			continue
		if building.data.is_base:
			var worker := building.data.trains[0]
			var workers := _worker_count()
			if workers < WORKERS_WANTED and building.producer.queue().is_empty() and room >= worker.population:
				# One worker comes before anything, then a first market (0.9), then the rest.
				var score := 0.95 if workers == 0 else 0.85 if workers < 3 else 0.6
				options.append(Option.new(score, worker.cost, _train.bind(building, worker)))
		elif building.producer.queue().size() < TRAINING_QUEUE:
			var unit := _best_unit(building.data.trains)
			if room >= unit.population:
				var score := 0.55
				if _ai.army.under_attack:
					score = 1.0
				elif AiPlayer.strength(_ai.units()) < _ai.intel.strength():
					score = 0.7
				options.append(Option.new(score, unit.cost, _train.bind(building, unit)))


func _add_buildings(options: Array[Option]) -> void:
	var markets := _count(&"market")
	var barracks := _count(&"barracks")
	var shrines := _count(&"shrine")
	var economy := _ai.game.economy

	if markets < 6:
		var score: float = [0.9, 0.75, 0.68, 0.58, 0.5, 0.4][markets]
		_add_building(options, score, &"market", _place_on_site)
		# Bare ground earns little, so prefer an army while the scout looks for more veins.
		_add_building(options, 0.89 if markets == 0 else 0.35, &"market", _place_in_base)
	if barracks == 0:
		_add_building(options, 0.8, &"barracks", _place_in_base)
	elif barracks < 3 and _ai.account().gold_income >= 6.0 * barracks:
		_add_building(options, 0.5, &"barracks", _place_in_base)
	if shrines < 2 and markets >= 1:
		_add_building(options, 0.65 if shrines == 0 else 0.4, &"shrine", _place_on_site)
	if _count(&"watchtower") < mini(markets - 1, 4):
		_add_building(options, 0.48, &"watchtower", _place_outpost)

	var cap := economy.population_cap(_ai.player_id)
	if cap < EconomySystem.POPULATION_LIMIT and cap - economy.population(_ai.player_id) < 5:
		_add_building(options, 0.72, &"barracks" if barracks < 3 else &"keep", _place_in_base)
	elif _count(&"keep") < 2:
		_add_building(options, 0.3, &"keep", _place_in_base)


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


func _place_on_site(data: BuildingData) -> Variant:
	return _placer.find_site_cell(data, _is_avoided)


func _place_in_base(data: BuildingData) -> Variant:
	return _placer.find_cell_near(data, _ai.home().global_position, _is_avoided)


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
		if not building.is_complete() and not _projects.has(building.entity_id):
			var project := Project.new()
			project.position = building.global_position
			project.deadline = _ai.time + PROJECT_TIMEOUT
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


## Idle workers help with the nearest unfinished building.
func _put_idle_workers_to_work() -> void:
	var sites := _ai.buildings().filter(func(b: Building) -> bool: return not b.is_complete())
	if sites.is_empty():
		return
	for worker in _workers():
		if worker.is_idle():
			sites.sort_custom(func(a: Building, b: Building) -> bool:
				return a.distance_to(worker.global_position) < b.distance_to(worker.global_position))
			_ai.submit(AssistBuildCommand.new(
					_ai.player_id, PackedInt32Array([worker.entity_id]), sites[0].entity_id))


## The idle worker nearest to [param point], else one that is only helping on a site
## that others are also working on, else null.
func _free_worker(point: Vector3) -> Unit:
	var best: Unit = null
	var workers := _workers()
	var spare := workers.size() > _projects.size()
	for worker in workers:
		if worker.is_idle() or spare:
			if best == null or _worker_rank(worker, point) < _worker_rank(best, point):
				best = worker
	return best


func _worker_rank(worker: Unit, point: Vector3) -> float:
	return AiPlayer.flat_distance(worker.global_position, point) + (0.0 if worker.is_idle() else 1000.0)


func _workers() -> Array[Unit]:
	return _ai.units().filter(func(u: Unit) -> bool: return u.data.can_build())


func _worker_count() -> int:
	var count := _workers().size()
	for building in _ai.buildings():
		for unit in building.producer.queue():
			count += int(unit.can_build())
	return count


func _count(id: StringName) -> int:
	var count := 0
	for building in _ai.buildings():
		count += int(building.data.id == id)
	return count


## The unit with the best value against what the enemy has, while keeping some variety.
func _best_unit(choices: Array[UnitData]) -> UnitData:
	var enemies: Array[UnitData] = []
	for unit in _ai.intel.remembered_units():
		if unit.data.attack:
			enemies.append(unit.data)
	if enemies.is_empty():
		enemies.assign(choices)
	var own := _ai.units()
	var best: UnitData = null
	var best_score := -INF
	for choice in choices:
		if choice.cost.essence > _ai.account().essence:
			continue
		var score := 0.0
		for enemy in enemies:
			score += _matchup(choice, enemy) / enemies.size()
		var same := own.filter(func(u: Unit) -> bool: return u.data == choice).size()
		score *= 1.0 - 0.5 * same / maxf(own.size(), 1.0)
		if score > best_score:
			best = choice
			best_score = score
	return best if best else choices[0]


## Damage dealt over a lifetime. Range counts because it adds free hits, and lets more
## units reach the front.
static func _power(unit: UnitData, against: UnitData) -> float:
	var damage := unit.attack.damage_against(against.armor) / unit.attack.cooldown
	return damage * unit.max_health * (1.0 + unit.attack.reach * 0.1)


## How well [param unit] trades against [param enemy] for its price; 1 is even.
static func _matchup(unit: UnitData, enemy: UnitData) -> float:
	var ours := _power(unit, enemy)
	var theirs := _power(enemy, unit)
	var price := float(unit.cost.gold + unit.cost.essence) / (enemy.cost.gold + enemy.cost.essence)
	return sqrt(ours / theirs) / price
