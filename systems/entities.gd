class_name Entities
extends Node3D
## Spawns, removes and looks up everything that has an entity id.

var _game: Match
var _next_id := 1
var _units: Dictionary[int, Unit] = {}
var _buildings: Dictionary[int, Building] = {}


func setup(game: Match) -> void:
	_game = game


func spawn_unit(data: UnitData, owner_id: int, at: Vector3) -> Unit:
	var unit: Unit = data.scene.instantiate()
	add_child(unit)
	unit.global_position = Vector3(at.x, _game.terrain.height_at(at.x, at.z), at.z)
	unit.reset_physics_interpolation()
	unit.setup(_game, data, _take_id(), owner_id)
	unit.health.died.connect(remove.bind(unit.entity_id))
	_units[unit.entity_id] = unit
	_game.fog.on_unit_spawned(unit)
	return unit


## Assumes the spot was validated with [method PlacementSystem.check].
func spawn_building(data: BuildingData, owner_id: int, cell: Vector2i, turns: int) -> Building:
	var building: Building = data.scene.instantiate()
	add_child(building)
	building.setup(_game, data, _take_id(), owner_id, Rect2i(cell, data.rotated_size(turns)))
	building.reset_physics_interpolation()
	building.health.died.connect(remove.bind(building.entity_id))
	_buildings[building.entity_id] = building
	_game.fog.on_building_spawned(building)
	_game.placement.reserve(building.cells, building.entity_id)
	building.construction_started.connect(
			_game.navigation.set_obstacle.bind(building.entity_id, building.footprint))
	building.completed.connect(_game.economy.refresh_income)
	return building


func remove(id: int) -> void:
	if _units.has(id):
		_units[id].queue_free()
		_units.erase(id)
	elif _buildings.has(id):
		var building := _buildings[id]
		_buildings.erase(id)
		_game.placement.release(building.cells)
		_game.navigation.remove_obstacle(id)
		_game.fog.on_building_removed(building)
		building.queue_free()
		_game.economy.refresh_income()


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


func _take_id() -> int:
	_next_id += 1
	return _next_id - 1
