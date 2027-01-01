class_name AiPlacer
extends RefCounted
## Finds places to build. All results are cells for an unrotated building, or null.

## Keep other buildings this far from ore, so as not to waste it.
const SITE_CLEARANCE := 6.0
const DANGER_RADIUS := 16.0
## Metres further out that the best yield is worth, compared to none.
const YIELD_WEIGHT := 24.0
## And for each home that a shop reaches, or shop that a home does.
const CUSTOMER_WEIGHT := 3.0
## How many of the best candidates to test for a walkable route.
const ROUTE_CHECKS := 4

var _ai: AiPlayer


func _init(ai: AiPlayer) -> void:
	_ai = ai


## The best place for a mine on ground that we have explored. A person finds those by moving the
## mine around and watching the number.
## [param avoided] takes a point and says whether to stay away from it.
func find_mine_cell(data: BuildingData, avoided: Callable) -> Variant:
	var home := _ai.home().global_position
	var enemy := _ai.intel.enemy_home()
	var candidates: Array[Vector2i] = []
	var scores: Dictionary[Vector2i, float] = {}
	for deposit in _ai.game.economy.deposits:
		var at := deposit * Vector3(1, 0, 1)
		if not _ai.game.fog.is_explored(_ai.player_id, at):
			continue # We don't know about it yet.
		var cell := _cell_at(data, at)
		if avoided.call(at) or not _is_free(data, cell) or is_dangerous(at):
			continue
		var distance := AiPlayer.flat_distance(home, at)
		if enemy and AiPlayer.flat_distance(enemy.position, at) < distance:
			continue # A foothold there would draw the whole army into their base.
		candidates.append(cell)
		scores[cell] = _yield(data, cell) * 30.0 - distance
	return _best_with_route(data, candidates, scores)


## Room for a keep or village next to ore that none of ours covers yet.
func find_expansion_cell(data: BuildingData, avoided: Callable) -> Variant:
	var game := _ai.game
	var home := _ai.home().global_position
	var enemy := _ai.intel.enemy_home()
	var open: Array[Vector3] = []
	for deposit in game.economy.deposits:
		var at := deposit * Vector3(1, 0, 1)
		if (game.fog.is_explored(_ai.player_id, at) and game.placement.building_id_at(at) == 0
				and not game.placement.is_in_reach(Vector2(at.x, at.z), _ai.player_id, true)
				and not avoided.call(at) and not is_dangerous(at)
				and (enemy == null or AiPlayer.flat_distance(enemy.position, at) > AiPlayer.flat_distance(home, at))):
			open.append(at)
	var worth := func(at: Vector3) -> float:
		var others := open.filter(func(o: Vector3) -> bool:
			return AiPlayer.flat_distance(o, at) < data.build_radius - 10.0)
		return others.size() * 40.0 - AiPlayer.flat_distance(home, at)
	open.sort_custom(func(a: Vector3, b: Vector3) -> bool: return worth.call(a) > worth.call(b))
	for at: Vector3 in open.slice(0, 2):
		var cell: Variant = find_cell_near(data, at, avoided)
		if cell != null:
			return cell
	return null


## What it would add there, next to those we have, as a share of the most one can bring in.
func _yield(data: BuildingData, cell: Vector2i) -> float:
	return _ai.game.economy.income_at(data,
			_ai.game.placement.cells_to_world(Rect2i(cell, data.size)), _ai.player_id) / data.income


## The best place within [param radius] metres of a spot. They need the wood, so trees only make way with [param among_trees].
func find_cell_near(data: BuildingData, center: Vector3, avoided: Callable, radius := 21.0, among_trees := false) -> Variant:
	var enemy := _ai.intel.enemy_home()
	var to_enemy := (enemy.position - center).normalized() if enemy else Vector3.ZERO
	var candidates: Array[Vector2i] = []
	var scores: Dictionary[Vector2i, float] = {}
	for ring in int((radius - 6.0) / 5.0) + 1:
		var spots := 12 + ring * 3
		for i in spots:
			var direction := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + ring * 0.5) / spots)
			var point := center + direction * (6.0 + ring * 5.0)
			var cell := _cell_at(data, point)
			if scores.has(cell) or avoided.call(point) or not _is_free(data, cell, among_trees):
				continue
			if not _has_room_around(data, cell, among_trees) or _is_near_site(point) or is_dangerous(point):
				continue
			# Close in; things that shoot in front, everything else behind.
			var facing := direction.dot(to_enemy) * (4.0 if data.attack else -2.0)
			candidates.append(cell)
			scores[cell] = facing - ring * 2.0
			if data.source != BuildingData.Source.NOTHING:
				scores[cell] += YIELD_WEIGHT * _yield(data, cell)
			elif data.spending > 0.0 or data.villagers > 0:
				scores[cell] += CUSTOMER_WEIGHT * _customers(data, point)
	return _best_with_route(data, candidates, scores)


## The nearest place to a spot where it could go right now.
func find_open_cell(data: BuildingData, center: Vector3, radius: float) -> Variant:
	for ring in int(radius / 3.0) + 1:
		for i in maxi(ring * 6, 1):
			var at := center + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / maxi(ring * 6, 1)) * ring * 3.0
			var cell := _cell_at(data, at)
			if _is_free(data, cell):
				return cell
	return null


func _best_with_route(data: BuildingData, candidates: Array[Vector2i], scores: Dictionary[Vector2i, float]) -> Variant:
	candidates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return scores[a] > scores[b])
	var game := _ai.game
	var start := game.navigation.closest_point(
			_ai.home().approach_point(_ai.home().global_position + Vector3.BACK * 20, 1.5))
	for cell in candidates.slice(0, ROUTE_CHECKS):
		var center := game.placement.cells_to_world(Rect2i(cell, data.size)).get_center()
		var goal := Vector3(center.x, game.terrain.height_at(center.x, center.y), center.y)
		var path := game.navigation.find_path(start, goal, _ai.player_id)
		if not path.is_empty() and AiPlayer.flat_distance(path[-1], goal) < 2.0:
			return cell
	return null


## For a shop, how many homes are close enough; for a home, how many shops.
func _customers(data: BuildingData, point: Vector3) -> int:
	return _ai.buildings().filter(func(b: Building) -> bool:
		return ((b.data.spending > 0.0 if data.villagers > 0 else b.data.villagers > 0)
				and AiPlayer.flat_distance(b.global_position, point) < EconomySystem.SHOPPING_RADIUS)).size()


func _cell_at(data: BuildingData, point: Vector3) -> Vector2i:
	return _ai.game.placement.cells_at(data, point, 0).position


func _is_free(data: BuildingData, cell: Vector2i, among_trees := false) -> bool:
	return (_ai.game.placement.check(data, cell, 0, _ai.player_id) == PlacementSystem.Result.OK
			and (among_trees or _lives_in_woods() or not _ai.game.placement.has_trees(Rect2i(cell, data.size))))


## Trees come back to those, and stand all over their towns.
func _lives_in_woods() -> bool:
	var faction := _ai.game.faction_of(_ai.player_id)
	return faction != null and faction.grows_woods


## Leaves a lane around every building, so that a base never walls itself in.
func _has_room_around(data: BuildingData, cell: Vector2i, among_trees := false) -> bool:
	var around := Rect2i(cell, data.size).grow(1)
	for y in range(around.position.y, around.end.y):
		for x in range(around.position.x, around.end.x):
			if _ai.game.placement.check_cell(Vector2i(x, y), _ai.player_id) != PlacementSystem.Result.OK or (not among_trees and not _lives_in_woods() and _ai.game.forest.has_tree(Vector2i(x, y))):
				return false
	return true


func _is_near_site(point: Vector3) -> bool:
	return _ai.game.economy.is_near_deposit(Vector2(point.x, point.z), SITE_CLEARANCE)


func is_dangerous(point: Vector3) -> bool:
	if _ai.intel.strength_near(point, DANGER_RADIUS) > 0.0:
		return true
	for building in _ai.intel.buildings():
		if building.data.attack and building.distance_to(point) < DANGER_RADIUS:
			return true
	return false
