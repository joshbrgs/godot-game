class_name GatherSpot
extends RefCounted
## One worker's place at a tree, a mine or a mill. Held until released, so that workers
## spread out instead of crowding the same spot.

## Workers who can help at one building at the same time.
const MAX_HELPERS := 3

var kind: Account.Kind
## The tree or building itself.
var center: Vector3
## Where the worker stands, and how close is close enough.
var stand: Vector3
var reach: float
## How much faster or slower than usual the work goes here.
var pace := 1.0

var _game: Match
var _unit_id: int
var _owner_id: int
var _cell: Vector2i
## The mine or mill; 0 at a tree.
var _building_id := 0


## Finds and claims the free spot nearest to [param near]. Null if there is none.
static func claim(unit: Unit, p_kind: Account.Kind, near: Vector3, radius: float,
		skipped: Dictionary[Vector2i, bool]) -> GatherSpot:
	var spot := GatherSpot.new()
	spot.kind = p_kind
	spot._game = unit.game
	spot._unit_id = unit.entity_id
	spot._owner_id = unit.owner_id
	var found := (spot._claim_tree(unit, near, radius, skipped) if p_kind == Account.Kind.WOOD
			else spot._claim_workplace(near, radius))
	return spot if found else null


func is_valid() -> bool:
	if _building_id:
		return _game.economy.is_workplace(_game.entities.get_building(_building_id), kind, _owner_id)
	return _game.forest.has_tree(_cell)


## A mine or a mill, where one stays and nothing has to be carried away.
func is_workplace() -> bool:
	return _building_id != 0


## Somebody else may stand in the way. As long as one is at the building, that will do.
func is_close_enough(point: Vector3) -> bool:
	var building := _game.entities.get_building(_building_id)
	return building != null and building.distance_to(point) < 3.0


func begin() -> void:
	if _building_id:
		_game.economy.start_work(_unit_id)


## Returns how much was gathered.
func take(amount: float) -> float:
	return amount if _building_id else _game.forest.chop(_cell, amount)


func release() -> void:
	if _building_id:
		_game.economy.leave_work(_building_id, _unit_id)
	else:
		_game.forest.release(_cell, _unit_id)


## Remembers this spot as one to skip in later searches.
func skip(skipped: Dictionary[Vector2i, bool]) -> void:
	if _building_id == 0:
		skipped[_cell] = true


func _claim_tree(unit: Unit, near: Vector3, radius: float, skipped: Dictionary[Vector2i, bool]) -> bool:
	var cell: Variant = _game.forest.nearest(unit.owner_id, near, radius, unit.entity_id, skipped)
	if cell == null:
		return false
	_cell = cell
	_game.forest.claim(_cell, _unit_id)
	center = _game.forest.position_of(_cell)
	stand = center
	reach = 1.6
	pace = _game.economy.chopping_pace(_owner_id, center)
	return true


func _claim_workplace(near: Vector3, radius: float) -> bool:
	var building := _game.economy.workplace_near(near, kind, _owner_id, radius, _unit_id)
	if building == null:
		return false
	_building_id = building.entity_id
	var place := _game.economy.join_work(_building_id, _unit_id)
	center = building.global_position
	var direction := Vector3.RIGHT.rotated(Vector3.UP, TAU * (place + 0.5) / MAX_HELPERS)
	stand = building.approach_point(center + direction * 20.0, 0.9)
	stand.y = _game.terrain.height_at(stand.x, stand.z)
	reach = 1.0
	return true
