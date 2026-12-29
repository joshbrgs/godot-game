class_name AiWalls
extends RefCounted
## Plans a square wall around the first keep: a rampart with stairs on the side that faces the enemy, thin wall
## on the others, and wherever the ground is too steep for a rampart. Gates go up before anything else, so that it
## never locks itself in, then the stretches between them, then towers and better stone.
## Whatever is destroyed, or had trees in the way, is tried again.

## From the keep's middle to the wall, in cells.
const HALF := 14
## Cells from one gate to the next; there are two on each side, and towers half way between.
const SPACING := 14
const STRETCH := 8
const START_TIME := 270.0
## How many sections of rampart make up a side, and to order at once.
const SECTIONS := HALF
const RAMPART_STRETCH := 4
## Which of them get what. Archer posts go up on [constant POSTS]; the catapult needs a better rampart first.
const GATES: Array[int] = [3, 10]
const CAULDRONS: Array[int] = [4, 9]
const POSTS: Array[int] = [5, 8, 2, 11]
const CATAPULT := 7
## Where to try to put stairs, best first: along this section and the one before, away from the gates.
const STAIRS: Array[int] = [6, 12, 1, 8, 13, 2, 7, 5, 9]
const ENOUGH_STAIRS := 2
## Cells to keep free of other buildings on both sides of the line, and inside where the stairs go.
const CLEARANCE := 2.5
const STAIRS_CLEARANCE := 3.5
## Ore is left free for a mine, unless there is one this close, or so much of it that nobody wants another.
const MINE_RADIUS := 14.0
const PLENTY := AiEconomy.PLENTY_OF_ORE

enum Role { PLAIN, GATE, TOWER }

var _ai: AiPlayer
## Which way the side with the rampart runs, and around which keep. Decided once, for a wall can't turn around when
## enemies turn out to be somewhere else.
var _front := Vector2i.ZERO
var _front_of := 0


func _init(ai: AiPlayer) -> void:
	_ai = ai


func save_state() -> Dictionary:
	return {front = _front, front_of = _front_of}


func load_state(state: Dictionary) -> void:
	_front = state.get("front", Vector2i.ZERO)
	_front_of = state.get("front_of", 0)


## The valley is too small for it.
func is_wanted() -> bool:
	return _ai.time > START_TIME and _ai.game.terrain.size > 128


## Cells to wall next, as a line from the first to the last. Empty if all is done for now.
func next_stretch() -> Array[Vector2i]:
	var ring := _ring()
	for i in ring.size():
		if _role(i) == Role.GATE and _wants_wall(ring, i):
			return [ring[i]]
	if not _gates_are_open(ring):
		return [] # Closing the ring now would shut everyone in.
	for i in ring.size():
		if _wants_wall(ring, i):
			var stretch: Array[Vector2i] = [ring[i]]
			while (stretch.size() < STRETCH and i + stretch.size() < ring.size()
					and _wants_wall(ring, i + stretch.size()) and _is_straight(stretch, ring[i + stretch.size()])):
				stretch.append(ring[i + stretch.size()])
			return stretch
	return []


## Sections of rampart to build next, by their first cells, or an empty array.
func next_ramparts() -> Array[Vector2i]:
	var ring := _ring()
	for i in GATES:
		if _is_open_to_rampart(_rampart_cell(ring, i)):
			return [_rampart_cell(ring, i)]
	if not _gates_are_open(ring):
		return []
	var stretch: Array[Vector2i] = []
	for i in SECTIONS:
		var cell := _rampart_cell(ring, i)
		if _is_open_to_rampart(cell):
			stretch.append(cell)
			if stretch.size() == RAMPART_STRETCH:
				break
		elif stretch:
			break
	return stretch


## The cell and turns for stairs up to the rampart. Empty if there are enough, or no room.
func next_stairs() -> Array:
	var game := _ai.game
	var data := game.get_building_data(&"stairs")
	if _ai.buildings().filter(func(b: Building) -> bool: return b.data.is_stairs).size() >= ENOUGH_STAIRS:
		return []
	var ring := _ring()
	var inwards := _inwards(ring)
	var turns := 0 if inwards.y == 0 else 1
	for i in STAIRS:
		if [_rampart_at(ring, i - 1), _rampart_at(ring, i)].any(func(r: Building) -> bool: return r == null or not r.is_complete()):
			continue
		# Along both sections, just inside.
		var ends := Rect2i(ring[i * 2 - 2] + inwards, Vector2i.ONE).merge(Rect2i(ring[i * 2 + 1] + inwards, Vector2i.ONE))
		if game.placement.check(data, ends.position, turns, _ai.player_id) == PlacementSystem.Result.OK:
			return [ends.position, turns]
	return []


## The sections that one can walk to from finished stairs, those worth guarding most first.
func posts() -> Array[Building]:
	var reached: Array[Building] = []
	for stairs in _ai.buildings():
		if stairs.data.is_stairs and stairs.is_complete():
			var wall := _ai.game.placement.wall_beside_stairs(stairs.cells, stairs.facing, _ai.player_id)
			var above := _section(PlacementSystem.stairs_landing(stairs.cells, stairs.facing) + wall) if wall else null
			if above and not above.is_complete():
				continue
			if above and above not in reached:
				reached.append(above)
	var next := 0
	while next < reached.size():
		for beside in _ai.game.placement.joined_ramparts(reached[next]):
			if beside.owner_id == _ai.player_id and beside not in reached:
				reached.append(beside)
		next += 1
	var worth: Dictionary[Building, int] = {}
	for section in reached:
		var fitting := section.upgrader.fitting()
		# Nobody stands well next to a cauldron.
		worth[section] = 0 if fitting == null else 3 if fitting.needs_crew else 2 if fitting.cover > 0.0 else 1 if fitting.is_gate else -1
	reached.sort_custom(func(a: Building, b: Building) -> bool:
		return worth[a] > worth[b] or (worth[a] == worth[b] and a.entity_id < b.entity_id))
	return reached


## The section for the catapult comes before the others.
func may_upgrade(rampart: Building) -> bool:
	var wanted := _rampart_at(_ring(), CATAPULT)
	return wanted == null or wanted == rampart or wanted.upgrader.tier > 1


## Whether another building there would stand where the wall or its stairs should go.
func is_in_the_way(point: Vector3) -> bool:
	if _ai.game.terrain.size <= 128:
		return false
	# Asked for every spot that anything might go to, so without working out the ring.
	var keep := _ai.game.entities.get_building(_front_of)
	if keep == null or keep.owner_id != _ai.player_id:
		_ring()
		keep = _ai.home()
	var middle := Vector2(keep.cells.get_center()) + Vector2.ONE / 2.0
	var offset := Vector2(point.x, point.z) / PlacementSystem.CELL - middle
	if absf(maxf(absf(offset.x), absf(offset.y)) - HALF) <= CLEARANCE:
		return true
	var inwards := Vector2(-_front.y, _front.x)
	var depth := HALF + offset.dot(inwards)
	return depth >= -CLEARANCE and depth <= STAIRS_CLEARANCE and absf(offset.dot(inwards.orthogonal())) <= 5.0


## A section and what to add to it next, or an empty array.
func next_fitting() -> Array:
	var game := _ai.game
	var ring := _ring()
	for i in SECTIONS:
		var id := (&"rampart_gate" if i in GATES else &"cauldron" if i in CAULDRONS else &"archer_post" if i in POSTS
				else &"wall_catapult" if i == CATAPULT else &"")
		var rampart := _rampart_at(ring, i)
		if id == &"" or rampart == null or not rampart.is_complete() or rampart.upgrader.is_working():
			continue
		var technology := game.research.get_technology(id)
		if rampart.upgrader.fitting() != technology and game.research.status(rampart, technology) == ResearchSystem.Status.AVAILABLE:
			return [rampart, technology]
	for i in ring.size():
		var wall := _thin_wall_at(ring[i])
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
			var wall := _thin_wall_at(ring[i])
			if wall and not _ai.game.navigation.has_passage(wall.entity_id):
				return false
			open += int(wall != null)
	for i in GATES:
		var rampart := _rampart_at(ring, i)
		if rampart and not _ai.game.navigation.has_passage(rampart.entity_id):
			return false
		open += int(rampart != null)
	return open > 0


## The first cell of a section of rampart, whose outer half is in front of the ring.
func _rampart_cell(ring: Array[Vector2i], section: int) -> Vector2i:
	var inner := ring[section * 2]
	return Rect2i(inner, Vector2i.ONE).merge(Rect2i(ring[section * 2 + 1] - _inwards(ring), Vector2i.ONE)).position


func _rampart_at(ring: Array[Vector2i], section: int) -> Building:
	var building := _section(_rampart_cell(ring, section))
	return building if building and building.data.is_rampart() else null


## From the side with the rampart towards the keep.
func _inwards(ring: Array[Vector2i]) -> Vector2i:
	var along := ring[1] - ring[0]
	return Vector2i(-along.y, along.x)


func _is_open_to_rampart(cell: Vector2i) -> bool:
	return _is_free(cell, &"rampart")


## Whether a thin wall should go there now.
func _wants_wall(ring: Array[Vector2i], index: int) -> bool:
	if index < SECTIONS * 2:
		var rampart := _ai.game.get_building_data(&"rampart")
		if (_ai.game.placement.check(rampart, _rampart_cell(ring, index / 2), 0, _ai.player_id)
				!= PlacementSystem.Result.TOO_STEEP):
			return false
	return _is_free(ring[index])


## All cells in order around the keep, beginning with the side that has the rampart, or should get it: the one
## that faces the enemy.
func _ring() -> Array[Vector2i]:
	var middle := _ai.home().cells.get_center()
	var ring: Array[Vector2i] = []
	var enemy := _ai.intel.enemy_home()
	var towards := (enemy.position if enemy else Vector3.ZERO) - _ai.home().global_position
	var steps: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
	steps.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _facing(a, towards) > _facing(b, towards))
	if _front_of != _ai.home().entity_id:
		_front_of = _ai.home().entity_id
		_front = steps[0]
	steps.erase(_front)
	steps.push_front(_front)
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


func _thin_wall_at(cell: Vector2i) -> Building:
	var building := _section(cell)
	return building if building and not building.data.is_rampart() else null


func _section(cell: Vector2i) -> Building:
	var building := _ai.game.entities.get_building(_ai.game.placement.building_id_in(cell))
	return building if building and building.data.is_wall and building.owner_id == _ai.player_id else null


func _is_free(cell: Vector2i, id := &"wall") -> bool:
	var game := _ai.game
	var data := game.get_building_data(id)
	if game.placement.check(data, cell, 0, _ai.player_id) != PlacementSystem.Result.OK:
		return false
	var at := game.placement.cells_to_world(Rect2i(cell, data.size)).get_center()
	return not game.economy.is_near_deposit(at, AiPlacer.SITE_CLEARANCE) or _ai.account().ore >= PLENTY or _has_mine_near(at)


## Then the ore there is being dug already, and needs no more room.
func _has_mine_near(at: Vector2) -> bool:
	return _ai.buildings().any(func(b: Building) -> bool:
		return b.data.id == &"mine" and b.is_complete() and b.distance_to(Vector3(at.x, 0, at.y)) < MINE_RADIUS)


func _is_straight(stretch: Array[Vector2i], next: Vector2i) -> bool:
	return next.x == stretch[0].x or next.y == stretch[0].y
