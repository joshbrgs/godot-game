class_name Entities
extends Node3D
## Spawns, removes and looks up everything that has an entity id.

signal unit_added(unit: Unit)
signal building_added(building: Building)
## Killed or destroyed, rather than gone inside or changing hands.
signal unit_lost(unit: Unit)
signal building_lost(building: Building)

## Share of its health that a unit loses when the rampart below it is destroyed.
const FALL_DAMAGE := 0.35

var _game: Match
## Goes up whenever a building appears or goes, for anything that caches them.
var building_changes := 0

var _next_id := 1
var _restoring := false
var _units: Dictionary[int, Unit] = {}
var _buildings: Dictionary[int, Building] = {}
var _by_owner: Dictionary[int, Dictionary] = {}
## The same for buildings, and once more without walls and roads, which are most of them.
var _held: Dictionary[int, Dictionary] = {}
var _houses: Dictionary[int, Dictionary] = {}
## All but those that [Slumber] put to sleep.
var _awake: Dictionary[int, Unit] = {}


func setup(game: Match) -> void:
	_game = game


func spawn_unit(data: UnitData, owner_id: int, at: Vector3) -> Unit:
	var unit: Unit = data.scene.instantiate()
	add_child(unit)
	unit.global_position = Vector3(at.x, _game.terrain.height_at(at.x, at.z), at.z)
	if data.is_boat:
		unit.global_position.y = Terrain.WATER_LEVEL
	unit.reset_physics_interpolation()
	unit.setup(_game, data, take_id(), owner_id)
	unit.health.died.connect(remove.bind(unit.entity_id))
	_units[unit.entity_id] = unit
	_awake[unit.entity_id] = unit
	_by_owner.get_or_add(owner_id, {})[unit.entity_id] = unit
	_game.fog.on_unit_spawned(unit)
	unit_added.emit(unit)
	return unit


## Assumes the spot was validated with [method PlacementSystem.check].
func spawn_building(data: BuildingData, owner_id: int, cell: Vector2i, turns: int) -> Building:
	var building: Building = data.scene.instantiate()
	add_child(building)
	building.setup(_game, data, take_id(), owner_id, Rect2i(cell, data.rotated_size(turns)), turns)
	building.reset_physics_interpolation()
	building.health.died.connect(remove.bind(building.entity_id))
	_buildings[building.entity_id] = building
	_held.get_or_add(owner_id, {})[building.entity_id] = building
	if not data.is_line():
		_houses.get_or_add(owner_id, {})[building.entity_id] = building
	building_changes += 1
	_game.fog.on_building_spawned(building)
	_game.scenery.clear(building.cells, true)
	if not _restoring:
		_game.forest.clear(building.cells)
	_game.placement.reserve(building.cells, building.entity_id)
	building_added.emit(building)
	if data.is_shore:
		_game.water.refresh(building.footprint)
	if data.is_road:
		building.completed.connect(_finish_road.bind(building))
		return building
	if data.is_earthwork:
		building.completed.connect(_finish_earthwork.bind(building))
		return building
	if data.is_bridge:
		building.completed.connect(_open_bridge.bind(building))
		return building
	building.construction_started.connect(func() -> void:
		if data.is_wall and not _restoring:
			_game.earthworks.level(building)
		_game.navigation.set_obstacle(building.entity_id, building.footprint)
		_game.roads.remove(building.cells))
	building.completed.connect(_game.economy.refresh_income)
	if data.open_front > 0.0:
		building.completed.connect(func() -> void: _game.navigation.set_obstacle(building.entity_id, building.blocked()))
	if data.walkway > 0.0:
		building.completed.connect(_open_walkway.bind(building))
	if data.row_models:
		building.completed.connect(update_joints.bind(building))
	if data.walkway > 0.0 or data.is_wall:
		update_joints(building)
	return building


## Ruins that only somebody's memory still holds go [param quietly]: what they left behind lies there already.
func remove(id: int, quietly := false) -> void:
	if _units.has(id):
		if _units[id].health.is_dead():
			unit_lost.emit(_units[id])
			if _units[id].passengers:
				EventBus.tell(_units[id].owner_id, "A %s went down with %s" % [_units[id].data.display_name, _units[id].describe_passengers()])
		_game.navigation.close_passage(id)
		_by_owner[_units[id].owner_id].erase(id)
		_awake.erase(id)
		var worked := _units[id].order != null and _units[id].order.state == &"Gather"
		_units[id].queue_free()
		_units.erase(id)
		if worked:
			_game.economy.refresh_income()
	elif _buildings.has(id):
		var building := _buildings[id]
		if building.health.is_dead() and not quietly:
			building_lost.emit(building)
		building.garrison.release(building.health.is_dead())
		_game.interiors.on_building_removed(building)
		_buildings.erase(id)
		_held[building.owner_id].erase(id)
		_houses.get_or_add(building.owner_id, {}).erase(id)
		building_changes += 1
		_game.placement.release(building.cells)
		_game.navigation.close_passage(id)
		_game.navigation.remove_obstacle(id)
		_game.fog.on_building_removed(building)
		building.queue_free()
		if building.data.is_bridge and building.is_complete():
			_drop_bridge(building)
		if building.data.is_shore:
			_game.water.refresh(building.footprint)
		if building.data.walkway > 0.0:
			_drop_walkway(building)
		if building.data.walkway > 0.0 or building.data.is_wall or building.data.row_models:
			update_joints(building)
		_game.economy.refresh_income()


## Replaces a building by the same one in other hands. It gets a new id, so that orders,
## selections and everyone's memories of it end or go stale as if it were another one.
func change_owner(building: Building, owner_id: int) -> void:
	var state := building.save_state()
	var before := building.owner_id
	var room := _game.interiors.detach(building.entity_id)
	remove(building.entity_id)
	state.id = _next_id
	state.owner = owner_id
	state.producer.queue = []
	state.upgrader.elapsed = -1.0 # Whatever it was working on is lost.
	load_building(state)
	_game.fog.remember(before, _buildings[state.id])
	_game.interiors.attach(room, _buildings[state.id])


## Takes a building down and puts it up again somewhere else, with everything that it had become. It gets a new id,
## and [param work] of what it takes to build it is still done.
func relocate(building: Building, cell: Vector2i, turns: int, work: float) -> Building:
	building.garrison.release()
	var state := building.save_state()
	remove(building.entity_id)
	state.id = _next_id
	state.cell = cell
	state.turns = turns
	state.work = work
	state.producer.queue = []
	state.producer.rally += _game.placement.middle_of(Rect2i(cell, building.data.rotated_size(turns))) - _game.placement.middle_of(building.cells)
	state.upgrader.elapsed = -1.0
	load_building(state)
	_next_id = maxi(_next_id, state.id + 1)
	return _buildings[state.id]


## Null when the unit no longer exists.
func get_unit(id: int) -> Unit:
	return _units.get(id)


## Null when the building no longer exists.
func get_building(id: int) -> Building:
	return _buildings.get(id)


## The targetable part of a unit or building. Null when it no longer exists.
func get_health(id: int) -> Health:
	if _units.has(id):
		return _units[id].health
	if _buildings.has(id):
		return _buildings[id].health
	return null


func all_buildings() -> Array[Building]:
	return _buildings.values()


func all_units() -> Array[Unit]:
	return _units.values()


## Much quicker than going through all of them.
func buildings_of(owner_id: int) -> Array[Building]:
	var found: Array[Building] = []
	found.assign(_held.get(owner_id, {}).values())
	return found


## Quicker still: without walls, roads and bridges.
func houses_of(owner_id: int) -> Array[Building]:
	var found: Array[Building] = []
	found.assign(_houses.get(owner_id, {}).values())
	return found


## Much quicker than going through all of them.
func units_of(owner_id: int) -> Array[Unit]:
	var units: Array[Unit] = []
	units.assign(_by_owner.get(owner_id, {}).values())
	return units


## Leaves out neutrals that nobody is near.
func awake_units() -> Array[Unit]:
	return _awake.values()


func set_asleep(unit: Unit, asleep: bool) -> void:
	if asleep == not _awake.has(unit.entity_id):
		return
	if asleep:
		_awake.erase(unit.entity_id)
		unit.visible = not _game.fog.enabled
	else:
		_awake[unit.entity_id] = unit
	unit.process_mode = Node.PROCESS_MODE_DISABLED if asleep else Node.PROCESS_MODE_INHERIT


func save_state() -> Dictionary:
	return {
		next_id = _next_id,
		buildings = _buildings.values().map(func(b: Building) -> Dictionary: return b.save_state()),
		units = _units.values().map(func(u: Unit) -> Dictionary: return u.save_state()),
	}


## Everything keeps its id. Call [method resume_orders] afterwards.
func load_state(state: Dictionary) -> void:
	for each: Dictionary in state.buildings:
		load_building(each)
	for each: Dictionary in state.units:
		restore_unit(each)
	_next_id = state.next_id


## Brings back a unit as it was, with its old id but without its orders.
func restore_unit(state: Dictionary) -> Unit:
	var next := _next_id
	_next_id = state.id
	var unit := spawn_unit(_game.get_unit_data(state.type), state.owner, state.position)
	if _game.navigation.is_in_tunnel(state.position, state.owner):
		unit.global_position.y = state.position.y
	unit.load_state(state)
	_next_id = next
	return unit


func load_building(state: Dictionary) -> void:
	var data := _game.get_building_data(state.type)
	_next_id = state.id
	_restoring = true # The ground below is already the way it should be.
	spawn_building(data, state.owner, state.cell, state.turns).load_state(state)
	_restoring = false


func resume_orders(state: Dictionary) -> void:
	for each: Dictionary in state.units:
		_units[each.id].resume_orders(each)


## The ground is as it was wanted.
func _finish_earthwork(building: Building) -> void:
	remove(building.entity_id)
	_game.earthworks.shape(building)


## From here on it is part of the ground.
func _finish_road(building: Building) -> void:
	_game.roads.pave(building.cells.position)
	remove(building.entity_id)


func _open_bridge(building: Building) -> void:
	_game.terrain.set_deck(building.cells.position, building.deck_corners(building.cells.position))
	_game.navigation.refresh_ground(building.footprint)
	_game.water.refresh(building.footprint)


## Whoever stood on it is lost, unless the water is shallow.
func _drop_bridge(building: Building) -> void:
	_game.terrain.clear_deck(building.cells.position)
	_game.navigation.refresh_ground(building.footprint)
	_game.water.refresh(building.footprint)
	for unit in awake_units():
		var at := unit.global_position
		if building.footprint.has_point(Vector2(at.x, at.z)) and not unit.data.is_boat and _game.terrain.height_at(at.x, at.z) < Terrain.WADING_LEVEL:
			unit.health.take_damage(INF, 0)


## It no longer blocks the way: the ground there is now its top.
func _open_walkway(building: Building) -> void:
	for cell in _cells_in(building.cells):
		_game.terrain.set_deck(cell, building.deck_corners(cell))
	_game.navigation.remove_obstacle(building.entity_id)
	_game.navigation.refresh_ground(building.footprint)


## Whoever stood on it falls to the ground.
func _drop_walkway(building: Building) -> void:
	for cell in _cells_in(building.cells):
		_game.terrain.clear_deck(cell)
	_game.navigation.refresh_ground(building.footprint)
	for unit in awake_units():
		var at := unit.global_position
		var fell := at.y > _game.terrain.height_at(at.x, at.z) + building.data.walkway / 2.0
		if building.is_complete() and building.footprint.has_point(Vector2(at.x, at.z)) and fell:
			unit.global_position.y = _game.terrain.height_at(at.x, at.z)
			unit.health.take_damage(unit.health.maximum * FALL_DAMAGE, 0)


func update_joints(building: Building) -> void:
	var around := building.cells.grow(1)
	var told: Dictionary[int, bool] = {building.entity_id: true}
	for cell in _cells_in(around):
		var id := _game.placement.building_id_in(cell)
		if id and not told.has(id):
			told[id] = true
			if _buildings.has(id) and (_buildings[id].data.is_wall or _buildings[id].data.row_models):
				_buildings[id].update_joints()
				if _buildings[id].may_join(): # What is on it may be part of a row, all of which looks different now.
					for other in _along(_buildings[id]):
						if not told.has(other.entity_id):
							told[other.entity_id] = true
							other.update_joints()
	if _buildings.has(building.entity_id):
		building.update_joints()


## The sections near this one that could be in a row with it.
func _along(wall: Building) -> Array[Building]:
	var found: Array[Building] = []
	for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		for i in range(1, Building.WIDEST * 2 + 1):
			var other := get_building(_game.placement.building_id_in(wall.cells.position + way * wall.cells.size * i))
			if other == null or not other.may_join():
				break
			found.append(other)
	return found


static func _cells_in(area: Rect2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			cells.append(Vector2i(x, y))
	return cells


## The next free one.
func take_id() -> int:
	_next_id += 1
	return _next_id - 1
