class_name AiWalls
extends RefCounted
## Plans a square wall around the first keep. Gates go up before anything else, so that it
## never locks itself in, then the stretches between them, then towers and better stone.
## Whatever is destroyed, or had trees in the way, is tried again.

## From the keep's middle to the wall, in cells.
const HALF := 14
## Cells from one gate to the next; there are two on each side, and towers half way between.
const SPACING := 14
const STRETCH := 8
const START_TIME := 270.0

enum Role { PLAIN, GATE, TOWER }

var _ai: AiPlayer


func _init(ai: AiPlayer) -> void:
	_ai = ai


## The valley is too small for it.
func is_wanted() -> bool:
	return _ai.time > START_TIME and _ai.game.terrain.size > 128


## Cells to wall next, as a line from the first to the last. Empty if all is done for now.
func next_stretch() -> Array[Vector2i]:
	var ring := _ring()
	for i in ring.size():
		if _role(i) == Role.GATE and _is_free(ring[i]):
			return [ring[i]]
	if not _gates_are_open(ring):
		return [] # Closing the ring now would shut everyone in.
	for i in ring.size():
		if _is_free(ring[i]):
			var stretch: Array[Vector2i] = [ring[i]]
			while (stretch.size() < STRETCH and i + stretch.size() < ring.size()
					and _is_free(ring[i + stretch.size()]) and _is_straight(stretch, ring[i + stretch.size()])):
				stretch.append(ring[i + stretch.size()])
			return stretch
	return []


## A section and what to add to it next, or an empty array.
func next_fitting() -> Array:
	var game := _ai.game
	var ring := _ring()
	for i in ring.size():
		var wall := _section(ring[i])
		if wall == null or not wall.is_complete() or wall.upgrader.is_working():
			continue
		var wanted: Array[StringName] = []
		match _role(i):
			Role.GATE: wanted = [&"gate"]
			Role.TOWER: wanted = [&"ballista_tower", &"crossbow_tower", &"arrow_tower"]
		for id in wanted:
			var technology := game.research.get_technology(id)
			var status := game.research.status(wall, technology)
			if status == ResearchSystem.Status.DONE:
				break # Nothing better to be had yet.
			if status == ResearchSystem.Status.AVAILABLE:
				return [wall, technology]
	return []


func unfinished() -> Array[Building]:
	return _ai.buildings().filter(func(b: Building) -> bool: return b.data.is_wall and not b.is_complete())


func _gates_are_open(ring: Array[Vector2i]) -> bool:
	var open := 0
	for i in ring.size():
		if _role(i) == Role.GATE:
			var wall := _section(ring[i])
			if wall and not _ai.game.navigation.has_passage(wall.entity_id):
				return false
			open += int(wall != null)
	return open > 0


## All cells in order around the keep, beginning with the side that faces the enemy.
func _ring() -> Array[Vector2i]:
	var middle := _ai.home().cells.get_center()
	var ring: Array[Vector2i] = []
	var enemy := _ai.intel.enemy_home()
	var towards := (enemy.position if enemy else Vector3.ZERO) - _ai.home().global_position
	var steps: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
	steps.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _facing(a, towards) > _facing(b, towards))
	for step in steps:
		var side := Vector2i(-step.y, step.x)
		for i in range(-HALF, HALF):
			ring.append(middle + step * i - side * HALF)
	return ring


## How much the side that runs along [param step] looks towards the enemy.
func _facing(step: Vector2i, towards: Vector3) -> float:
	return step.y * towards.x - step.x * towards.z


func _role(index: int) -> Role:
	var along := index % SPACING
	return Role.GATE if along == SPACING / 2 else Role.TOWER if along == 0 else Role.PLAIN


func _section(cell: Vector2i) -> Building:
	var building := _ai.game.entities.get_building(_ai.game.placement.building_id_in(cell))
	return building if building and building.data.is_wall and building.owner_id == _ai.player_id else null


func _is_free(cell: Vector2i) -> bool:
	var game := _ai.game
	if game.placement.check(game.get_building_data(&"wall"), cell, 0, _ai.player_id) != PlacementSystem.Result.OK:
		return false
	var at := game.placement.cells_to_world(Rect2i(cell, Vector2i.ONE)).get_center()
	return not game.economy.sites().any(func(site: ResourceSite) -> bool:
		return Vector2(site.position.x, site.position.z).distance_to(at) < AiPlacer.SITE_CLEARANCE)


func _is_straight(stretch: Array[Vector2i], next: Vector2i) -> bool:
	return next.x == stretch[0].x or next.y == stretch[0].y
