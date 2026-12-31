class_name FreeHands
extends RefCounted
## Free workers put up what nobody is building, like a queue: the first planned site gets the nearest of them, up to
## [constant HANDS] at a time, then the next. Workers with a job keep to it; see [Jobs]. A building ordered without anybody chosen to build it is left to them; see
## [BuildCommand]. Only for the one who plays: the computer sends its own builders.

## Ticks between looks, and how many go to one site.
const INTERVAL := 30
const HANDS := 2


## Call every tick; looks every [constant INTERVAL] of them.
static func tick(game: Match) -> void:
	if Engine.get_physics_frames() % INTERVAL == 0:
		send(game)


static func send(game: Match) -> void:
	var idle: Dictionary[int, Array] = {}
	var working: Dictionary[int, int] = {}
	for unit in game.entities.all_units():
		if unit.owner_id != Match.LOCAL_PLAYER or not unit.data.can_build() or unit.data.is_caravan:
			continue
		if unit.order and unit.order.state == &"Build":
			working[unit.order.target_id] = working.get(unit.order.target_id, 0) + 1
		elif unit.is_idle():
			idle.get_or_add(unit.owner_id, []).append(unit)
	if idle.is_empty():
		return
	for site in plans(game, Match.LOCAL_PLAYER):
		var free: Array = idle.get(site.owner_id, [])
		if free.is_empty():
			break
		for i in HANDS - working.get(site.entity_id, 0):
			if free.is_empty():
				break
			var nearest: Unit = free[0]
			for unit: Unit in free:
				if site.distance_to(unit.global_position) < site.distance_to(nearest.global_position):
					nearest = unit
			free.erase(nearest)
			nearest.issue_order(UnitOrder.build(site.entity_id))


## What that player has planned and not yet finished, the first planned first.
static func plans(game: Match, player_id: int) -> Array[Building]:
	var found: Array[Building] = []
	for site in game.entities.all_buildings():
		if site.owner_id == player_id and not site.is_complete() and site.awaits <= 0 and not site.breached:
			found.append(site)
	found.sort_custom(func(a: Building, b: Building) -> bool: return a.entity_id < b.entity_id)
	return found


## How many of that player's workers have nothing to do.
static func count(game: Match, player_id: int) -> int:
	return game.entities.units_of(player_id).filter(func(unit: Unit) -> bool:
		return unit.data.can_build() and not unit.data.is_caravan and unit.is_idle()).size()
