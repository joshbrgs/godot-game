class_name Jobs
extends RefCounted
## What each worker does is up to the player: so many chop wood, so many dig ore, so many work the fields or hunt. A
## worker taken off a job is free, and the free put up what is planned, the first planned first; see [FreeHands]. Nobody
## takes up a job on their own.

enum Job { WOOD, ORE, FIELDS, HUNTING }

const NAMES: PackedStringArray = ["Wood", "Ore", "Fields", "Hunting"]
const TIPS: PackedStringArray = [
	"Chop trees near a lumber yard or the keep",
	"Dig at a mine",
	"Work the fields of a mill",
	"Hunt from a hunting lodge",
]


## Which job that worker has, or -1 if none. Builders keep the job they go back to afterwards.
static func job_of(game: Match, unit: Unit) -> int:
	var gathering := unit.order if unit.order and unit.order.state == &"Gather" else null
	if gathering == null:
		for queued in unit.queued_orders():
			if queued.state == &"Gather":
				gathering = queued
	if gathering == null:
		return -1
	match gathering.kind:
		Account.Kind.WOOD: return Job.WOOD
		Account.Kind.ORE: return Job.ORE
		Account.Kind.FOOD:
			var place := game.economy.workplace_near(gathering.position, Account.Kind.FOOD, unit.owner_id, INF)
			return Job.HUNTING if place and place.data.source == BuildingData.Source.WOODS else Job.FIELDS
	return -1


static func count(game: Match, player_id: int, job: Job) -> int:
	return workers_at(game, player_id, job).size()


static func workers_at(game: Match, player_id: int, job: Job) -> Array[Unit]:
	var found: Array[Unit] = []
	for unit in game.entities.units_of(player_id):
		if _is_worker(unit) and job_of(game, unit) == job:
			found.append(unit)
	return found


## Workers with nothing to do.
static func free_workers(game: Match, player_id: int) -> Array[Unit]:
	var found: Array[Unit] = []
	for unit in game.entities.units_of(player_id):
		if _is_worker(unit) and unit.is_idle():
			found.append(unit)
	return found


## Where a worker would go for that job, or null if there is nowhere: a workplace with room, or for wood the nearest
## lumber yard or other drop-off.
static func place_for(game: Match, player_id: int, job: Job, near: Vector3) -> Building:
	if job == Job.WOOD:
		var yard: Building = null
		for building in game.entities.all_buildings():
			if building.owner_id == player_id and building.is_complete() and building.data.speeds_chopping and (yard == null or building.distance_to(near) < yard.distance_to(near)):
				yard = building
		return yard if yard else game.economy.nearest_drop_off(player_id, near)
	var best: Building = null
	for building in game.entities.all_buildings():
		if (_does(building, job) and game.economy.is_workplace(building, building.data.income_kind, player_id)
				and game.economy.crew_of(building) < GatherSpot.MAX_HELPERS
				and (best == null or building.distance_to(near) < best.distance_to(near))):
			best = building
	return best


## Sends a free worker to that job. Returns why not, or "" if one went.
static func assign(game: Match, player_id: int, job: Job) -> String:
	var free := free_workers(game, player_id)
	if free.is_empty():
		return "No free workers"
	var middle := Vector3.ZERO
	for unit in free:
		middle += unit.global_position / free.size()
	var place := place_for(game, player_id, job, middle)
	if place == null:
		return ["Build a lumber yard or a keep first", "No mine with room", "No mill with room", "No hunting lodge with room"][job]
	var nearest: Unit = free[0]
	for unit in free:
		if place.distance_to(unit.global_position) < place.distance_to(nearest.global_position):
			nearest = unit
	var kind := Account.Kind.WOOD if job == Job.WOOD else place.data.income_kind
	nearest.issue_order(UnitOrder.gather(kind, place.global_position))
	return ""


## Takes one worker off that job, who is then free. Returns false if nobody has it.
static func release(game: Match, player_id: int, job: Job) -> bool:
	var at := workers_at(game, player_id, job)
	if at.is_empty():
		return false
	# Whoever is not carrying anything loses least.
	at.sort_custom(func(a: Unit, b: Unit) -> bool: return a.cargo < b.cargo)
	at[0].clear_orders()
	return true


static func _does(building: Building, job: Job) -> bool:
	if not building.data.takes_helpers:
		return false
	match job:
		Job.ORE: return building.data.income_kind == Account.Kind.ORE
		Job.FIELDS: return building.data.income_kind == Account.Kind.FOOD and building.data.source != BuildingData.Source.WOODS
		Job.HUNTING: return building.data.income_kind == Account.Kind.FOOD and building.data.source == BuildingData.Source.WOODS
	return false


static func _is_worker(unit: Unit) -> bool:
	return unit.data.can_gather() and unit.data.can_build() and not unit.data.is_caravan
