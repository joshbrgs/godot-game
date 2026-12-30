extends UnitState
## Fetch loads of one resource and bring them home, until there is nothing left nearby.

enum Phase { GOING, WORKING, DELIVERING }

## How far from the last tree to look for the next one: further and further, before they stop.
const WIDER: Array[float] = [18.0, 40.0, 80.0]
## Give up after failing to reach this many spots in a row.
const MAX_FAILURES := 4
const DROP_REACH := 2.5

var _phase: Phase
var _order: UnitOrder
var _spot: GatherSpot
var _drop_off_id := 0
var _skipped: Dictionary[Vector2i, bool] = {}
var _failures := 0


func enter(context: Variant) -> void:
	_order = context
	_skipped.clear()
	_failures = 0
	if unit.cargo > 0.0 and unit.cargo_kind != _order.kind:
		unit.set_cargo(_order.kind, 0.0)
	_continue()


func exit() -> void:
	_leave_spot()


func physics_update(delta: float) -> void:
	match _phase:
		Phase.GOING: _go()
		Phase.WORKING: _work(delta)
		Phase.DELIVERING: _deliver()


func _go() -> void:
	if not _spot.is_valid():
		_leave_spot()
		_continue()
	elif _flat_distance(_spot.stand) <= _spot.reach or (not unit.mover.is_moving() and _spot.is_close_enough(unit.global_position)):
		_failures = 0
		_phase = Phase.WORKING
		_spot.begin()
		unit.mover.stop()
	elif not unit.mover.is_moving():
		_spot.skip(_skipped)
		_leave_spot()
		_failures += 1
		if _failures < MAX_FAILURES:
			_continue()
		else:
			_give_up("Worker can't get there")


func _work(delta: float) -> void:
	unit.mover.face(_spot.center, delta)
	if _spot.is_workplace():
		if not _spot.is_valid():
			_leave_spot()
			_continue()
		return
	var room := unit.cargo_room()
	unit.set_cargo(_order.kind, unit.cargo + _spot.take(minf(unit.gather_speed(_order.kind) * _spot.pace * delta, room)))
	if not _spot.is_valid():
		_leave_spot()
		_continue()
	elif unit.cargo_room() <= 0.001:
		_continue()


func _deliver() -> void:
	var building := unit.game.entities.get_building(_drop_off_id)
	if building == null:
		_start_delivery()
	elif building.distance_to(unit.global_position) <= DROP_REACH:
		unit.game.economy.account(unit.owner_id).add(unit.cargo_kind, unit.cargo)
		unit.set_cargo(_order.kind, 0.0)
		_continue()
	elif not unit.mover.is_moving():
		_give_up("Worker can't get there")


## Decides what to do next: fill up, or bring home what we have.
func _continue() -> void:
	if unit.cargo_room() <= 0.001 and _order.kind == Account.Kind.WOOD:
		_start_delivery()
		return
	if _spot == null:
		for radius in WIDER:
			_spot = GatherSpot.claim(unit, _order.kind, _order.position, radius, _skipped)
			if _spot:
				break
	if _spot:
		_order.position = _spot.center # Work outwards from here.
		_phase = Phase.GOING
		unit.mover.move_to(_spot.stand)
	elif unit.cargo > 0.0:
		_start_delivery()
	else:
		_give_up("Nothing left to gather there" if _order.kind == Account.Kind.WOOD else "There are enough workers already")


func _start_delivery() -> void:
	var building := unit.game.economy.nearest_drop_off(unit.owner_id, unit.global_position)
	if building == null:
		_give_up("Build a keep or lumber yard to bring this to")
		return
	_drop_off_id = building.entity_id
	_phase = Phase.DELIVERING
	unit.mover.move_to(building.approach_point(unit.global_position, unit.data.radius + 0.5))


func _give_up(reason: String) -> void:
	EventBus.notice.emit(unit.owner_id, reason)
	unit.finish_order()


func _leave_spot() -> void:
	if _spot:
		_spot.release()
		_spot = null


func _flat_distance(to: Vector3) -> float:
	return Vector2(to.x - unit.global_position.x, to.z - unit.global_position.z).length()
