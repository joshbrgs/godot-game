class_name TownWalls
extends Node
## Walls all the way around a keep or village, ordered at once: a palisade with a gate on each side, then another ring further out,
## and stone for either. It goes around whatever stands there, and leaves out water and cliffs, which nobody crosses anyway.
## Workers put up a few sections at a time as wood allows, gates first, and close gaps that somebody made later.

const INTERVAL := 30
## From the middle to the wall, in cells, and how much of the corners is cut off.
const KEEP := 14
const VILLAGE := 10
const CORNER := 4
## Room between one ring and the next, in cells.
const BETWEEN := 7
const MOST_RINGS := 2
## Sections planned but not built yet, at most, and how many are turned to stone at a time.
const AT_ONCE := 10
const MASONS := 12
## Left alone, so that other things can still be bought.
const SPARE_WOOD := 40.0
const SPARE_GOLD := 60.0


class Ring:
	## The first cell of the keep or village it goes around: that stays the same when it changes hands.
	var at: Vector2i
	var owner_id: int
	var layer := 0
	var inside: Dictionary[Vector2i, bool] = {}
	## In order around the middle.
	var cells: Array[Vector2i] = []
	var gates: Array[Vector2i] = []
	## How good the sections should be.
	var tier := 1
	var paused := false
	## Whether it was finished once, and somebody was told.
	var told := false


var rings: Array[Ring] = []
var _game: Match


func setup(game: Match) -> void:
	_game = game


func rings_of(centre: Building) -> Array[Ring]:
	return rings.filter(func(r: Ring) -> bool: return r.at == centre.cells.position and r.owner_id == centre.owner_id)


static func can_have(centre: Building) -> bool:
	return centre.data.build_radius > 0.0 and centre.is_complete() and not centre.breached and not centre.needs_lord()


func _exit_tree() -> void:
	WallPlan.forget_all()


## What its owner can order there now.
func plans(centre: Building) -> Array[WallPlan]:
	var found: Array[WallPlan] = []
	if not can_have(centre):
		return found
	var own := rings_of(centre)
	if own.any(func(r: Ring) -> bool: return r.paused):
		found.append(WallPlan.of(&"resume"))
	elif own.any(func(r: Ring) -> bool: return not is_done(r)):
		found.append(WallPlan.of(&"pause"))
	elif own.size() < MOST_RINGS:
		found.append(WallPlan.of(&"ring" if own.is_empty() else &"outer"))
	if own and own.all(func(r: Ring) -> bool: return missing(r).is_empty()):
		var next := _next_tier(own)
		if next:
			found.append(WallPlan.of(&"stone" if next == 2 else &"fortify"))
	return found


## Carries out one of [method plans].
func decide(centre: Building, plan: StringName) -> void:
	var own := rings_of(centre)
	match plan:
		&"ring", &"outer":
			var ring := trace(centre, own.size())
			if own.is_empty() and _has_square(centre):
				ring = trace(centre, 0, true)
			if ring.cells.is_empty():
				EventBus.notice.emit(centre.owner_id, "There is no room for a wall")
				return
			rings.append(ring)
			EventBus.notice.emit(centre.owner_id, "%d sections of wall and %d gates are planned. They go up as wood comes in" % [ring.cells.size(), ceili(ring.gates.size() / 2.0)])
			_work_on(ring)
		&"pause", &"resume":
			for ring in own:
				ring.paused = plan == &"pause"
		&"stone", &"fortify":
			var tier := 2 if plan == &"stone" else 3
			var base := _game.get_building_data(&"wall").upgrades[tier - 2].base_tier
			if _game.economy.base_tier(centre.owner_id) < base:
				EventBus.notice.emit(centre.owner_id, "Needs a %s first" % _game.economy.base_tier_name(base))
				return
			for ring in own:
				ring.tier = maxi(ring.tier, tier)


func section(ring: Ring, cell: Vector2i) -> Building:
	var building := _game.entities.get_building(_game.placement.building_id_in(cell))
	return building if building and building.data.is_wall and building.owner_id == ring.owner_id else null


## Where there is no wall, though there could be one.
func missing(ring: Ring) -> Array[Vector2i]:
	return ring.cells.filter(func(cell: Vector2i) -> bool: return section(ring, cell) == null and _game.placement.building_id_in(cell) == 0)


func is_done(ring: Ring) -> bool:
	return ring.cells.all(func(cell: Vector2i) -> bool:
		var wall := section(ring, cell)
		return (wall != null and wall.is_complete() and (wall.data.is_rampart() or wall.upgrader.tier >= ring.tier)) or (wall == null and _game.placement.building_id_in(cell) != 0))


## For the screen.
func describe(centre: Building) -> String:
	var text := ""
	for ring in rings_of(centre):
		var standing := ring.cells.filter(func(cell: Vector2i) -> bool:
			var wall := section(ring, cell)
			return wall != null and wall.is_complete() and (wall.data.is_rampart() or wall.upgrader.tier >= ring.tier)).size()
		if standing < ring.cells.size():
			text += "%s: %d of %d sections%s\n" % ["Outer wall" if ring.layer else "Wall", standing, ring.cells.size(), ", on hold" if ring.paused else ""]
	return text


## Call when a keep or village changed hands: its walls come with it.
func hand_over(centre: Building, from: int) -> void:
	for ring in rings:
		if ring.at == centre.cells.position and ring.owner_id == from:
			for cell in ring.cells:
				var wall := section(ring, cell)
				if wall:
					wall.garrison.release()
					_game.entities.change_owner(wall, centre.owner_id)
			ring.owner_id = centre.owner_id
			ring.paused = true # Whoever has it now decides.


## Whether walls stand there already, in the square that computer players begin with; see [AiWalls].
func _has_square(centre: Building) -> bool:
	return trace(centre, 0, true).cells.filter(func(cell: Vector2i) -> bool:
		var wall := _game.entities.get_building(_game.placement.building_id_in(cell))
		return wall != null and wall.data.is_wall and wall.owner_id == centre.owner_id).size() > 12


## Whether that is where a wall should go and nothing else.
func is_on_ring(player_id: int, cells: Rect2i) -> bool:
	return rings.any(func(r: Ring) -> bool:
		return r.owner_id == player_id and r.cells.any(func(c: Vector2i) -> bool: return cells.has_point(c)))


## Works out where a ring goes. [param square] keeps the corners, for [AiWalls].
func trace(centre: Building, layer: int, square := false) -> Ring:
	var ring := Ring.new()
	ring.at = centre.cells.position
	ring.owner_id = centre.owner_id
	ring.layer = layer
	var middle := centre.cells.get_center()
	var half := KEEP if centre.data.is_base else VILLAGE
	var inner: Ring = null
	for other in rings_of(centre):
		if other.layer == layer - 1:
			inner = other
	if inner:
		ring.inside = _grown(inner.inside, BETWEEN)
	else:
		for y in range(1 - half, half):
			for x in range(1 - half, half):
				if square or absi(x) + absi(y) <= half * 2 - 2 - CORNER:
					ring.inside[middle + Vector2i(x, y)] = true
	_take_in_buildings(ring)
	_fill_pockets(ring)
	var around := _edge(ring.inside)
	ring.cells = around.filter(func(cell: Vector2i) -> bool: return not _is_barrier(cell))
	ring.cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return Vector2(a - middle).angle() < Vector2(b - middle).angle())
	ring.gates = _find_gates(ring, middle)
	if ring.gates.is_empty() and ring.cells.size() == around.size():
		ring.cells.clear() # Nobody would get in or out.
	return ring


## Whatever would be in the way ends up inside.
func _take_in_buildings(ring: Ring) -> void:
	for again in 12:
		var grew := false
		for building in _game.entities.all_buildings():
			if building.data.is_line() or building.data.is_stairs:
				continue
			var with_room := _cells_in(building.cells.grow(1))
			if not with_room.all(func(c: Vector2i) -> bool: return ring.inside.has(c)) and _cells_in(building.cells.grow(2)).any(func(c: Vector2i) -> bool: return ring.inside.has(c)):
				for cell in with_room:
					ring.inside[cell] = true
				grew = true
		if not grew:
			return


static func _cells_in(area: Rect2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			cells.append(Vector2i(x, y))
	return cells


static func _grown(cells: Dictionary[Vector2i, bool], by: int) -> Dictionary[Vector2i, bool]:
	var all := cells.duplicate()
	for i in by:
		for cell in _edge(all, i % 2 == 0): # Now and then not at the corners, so that it gets rounder.
			all[cell] = true
	return all


## All around, each sharing a side with the next.
static func _edge(cells: Dictionary[Vector2i, bool], corners := true) -> Array[Vector2i]:
	var found: Dictionary[Vector2i, bool] = {}
	for cell in cells:
		for y in range(-1, 2):
			for x in range(-1, 2):
				if not cells.has(cell + Vector2i(x, y)) and (corners or x == 0 or y == 0):
					found[cell + Vector2i(x, y)] = true
	return found.keys()


## Holes that only the inside surrounds need no wall of their own.
static func _fill_pockets(ring: Ring) -> void:
	var box := Rect2i(ring.inside.keys()[0], Vector2i.ONE)
	for cell in ring.inside:
		box = box.expand(cell)
	box = box.grow(2)
	var outside: Dictionary[Vector2i, bool] = {box.position: true}
	var open: Array[Vector2i] = [box.position]
	while open:
		var at: Vector2i = open.pop_back()
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := at + step
			if box.has_point(next) and not outside.has(next) and not ring.inside.has(next):
				outside[next] = true
				open.append(next)
	for cell in _cells_in(box):
		if not outside.has(cell):
			ring.inside[cell] = true


func _is_barrier(cell: Vector2i) -> bool:
	return _game.placement.check_cell(cell, _game.neutral) not in [PlacementSystem.Result.OK, PlacementSystem.Result.OCCUPIED, PlacementSystem.Result.UNEXPLORED]


## Two sections side by side on each side of it, in a straight part, where there is a road or else near the middle.
func _find_gates(ring: Ring, middle: Vector2i) -> Array[Vector2i]:
	var on: Dictionary[Vector2i, bool] = {}
	for cell in ring.cells:
		on[cell] = true
	var gates: Array[Vector2i] = []
	for out: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var along := Vector2i(absi(out.y), absi(out.x))
		var best := Vector2i.MAX
		var least := INF
		for cell in ring.cells:
			if not range(-1, 3).all(func(i: int) -> bool: return on.has(cell + along * i) and ring.inside.has(cell + along * i - out) and not on.has(cell + along * i + out)):
				continue
			if range(1, 4).any(func(i: int) -> bool: return _is_barrier(cell + out * i) or _is_barrier(cell + along + out * i) or _game.placement.building_id_in(cell + out * i) != 0):
				continue
			if [cell, cell + along].any(func(c: Vector2i) -> bool: return section(ring, c) != null and not section(ring, c).is_gate()):
				continue
			var away := Vector2((cell - middle) * along).length()
			var score := away - (30.0 if _game.roads.road_in(cell) != RoadSystem.Kind.NONE else 0.0) - (60.0 if section(ring, cell) else 0.0)
			if score < least:
				least = score
				best = cell
		if best != Vector2i.MAX:
			gates.append(best)
			gates.append(best + along)
	return gates


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0:
		return
	for ring: Ring in rings.duplicate():
		if _centre_of(ring) == null:
			rings.erase(ring) # What stands of it stays.
		elif not ring.paused:
			_work_on(ring)


func _centre_of(ring: Ring) -> Building:
	var centre := _game.entities.get_building(_game.placement.building_id_in(ring.at))
	return centre if centre and centre.owner_id == ring.owner_id and centre.data.build_radius > 0.0 else null


func _work_on(ring: Ring) -> void:
	_fit_gates(ring)
	var account := _game.economy.account(ring.owner_id)
	var data := _game.get_building_data(&"wall")
	var open := missing(ring)
	var planned := ring.cells.filter(func(cell: Vector2i) -> bool: return section(ring, cell) != null and not section(ring, cell).is_complete()).size()
	# Gates first, and nothing else before one of them can be used: or everyone would be locked in.
	var gates := open.filter(func(cell: Vector2i) -> bool: return cell in ring.gates)
	var wanted: Array = gates if gates or not _has_way_out(ring) else open
	for cell: Vector2i in wanted:
		if planned >= AT_ONCE or account.wood < data.cost.wood + SPARE_WOOD or not account.can_afford(data.cost):
			break
		if _game.placement.check(data, cell, 0, ring.owner_id) != PlacementSystem.Result.OK or not _game.economy.try_spend(ring.owner_id, data.cost):
			continue
		_game.entities.spawn_building(data, ring.owner_id, cell, 0)
		planned += 1
	if ring.tier > 1 and planned == 0:
		_lay_stone(ring, account)
	if not ring.told and is_done(ring):
		ring.told = true
		EventBus.tell(ring.owner_id, "The %s around your %s stands" % ["outer wall" if ring.layer else "wall", _centre_of(ring).title()])


func _has_way_out(ring: Ring) -> bool:
	return ring.gates.is_empty() or ring.gates.any(func(cell: Vector2i) -> bool:
		var wall := section(ring, cell)
		return wall != null and _game.navigation.has_passage(wall.entity_id))


## At once, for the price of a gate.
func _fit_gates(ring: Ring) -> void:
	var gate := _game.research.get_technology(&"gate")
	for cell in ring.gates:
		var wall := section(ring, cell)
		if wall and wall.is_complete() and not wall.is_gate() and not wall.data.is_rampart() and not wall.upgrader.is_working() and _game.economy.account(ring.owner_id).can_afford(gate.cost):
			_game.economy.try_spend(ring.owner_id, gate.cost)
			wall.upgrader.gain(gate)
			wall.upgrader.upgraded.emit(gate)


func _lay_stone(ring: Ring, account: Account) -> void:
	var walls: Array[Building] = []
	for cell in ring.cells:
		var wall := section(ring, cell)
		if wall and wall.is_complete() and not wall.data.is_rampart():
			walls.append(wall)
	var busy := walls.filter(func(w: Building) -> bool: return w.upgrader.is_working()).size()
	for wall in walls:
		var next := wall.upgrader.next()
		if busy >= MASONS:
			return
		if next == null or wall.upgrader.tier >= ring.tier or wall.upgrader.is_working():
			continue
		if account.gold < next.cost.gold + SPARE_GOLD or not account.can_afford(next.cost):
			return
		_game.economy.try_spend(ring.owner_id, next.cost)
		wall.upgrader.start(next)
		busy += 1


## The tier after the one that all of them should have, or 0.
func _next_tier(own: Array[Ring]) -> int:
	var tier: int = own.reduce(func(least: int, r: Ring) -> int: return mini(least, r.tier), 9)
	return tier + 1 if tier < 3 else 0


func save_state() -> Array:
	return rings.map(func(r: Ring) -> Array: return [r.at, r.owner_id, r.layer, r.inside.keys(), r.cells, r.gates, r.tier, r.paused, r.told])


func load_state(states: Array) -> void:
	for state: Array in states:
		var ring := Ring.new()
		ring.at = state[0]
		ring.owner_id = state[1]
		ring.layer = state[2]
		for cell: Vector2i in state[3]:
			ring.inside[cell] = true
		ring.cells.assign(state[4])
		ring.gates.assign(state[5])
		ring.tier = state[6]
		ring.paused = state[7]
		ring.told = state[8]
		rings.append(ring)
