extends UnitState
## Walk to a building site and work on it until it is complete, or repair a finished building.

const REACH := 2.5
## The next piece of a bridge is worked on from the last one.
const BRIDGE_REACH := 6.0

var _target_id: int
var _repairing := false


func enter(context: Variant) -> void:
	var order: UnitOrder = context
	_target_id = order.target_id
	var building := unit.game.entities.get_building(_target_id)
	if building:
		_repairing = building.is_complete()
		unit.mover.move_to(building.approach_point(unit.global_position, unit.data.radius + 0.5))


func physics_update(delta: float) -> void:
	var building := unit.game.entities.get_building(_target_id)
	if building == null or (not building.needs_repair() if _repairing else building.is_complete()):
		unit.finish_order()
		return
	# Distance is zero inside the footprint: step out first instead of building on ourselves.
	var distance := building.distance_to(unit.global_position)
	if distance > 0.0 and distance <= (BRIDGE_REACH if building.data.is_bridge else REACH):
		unit.mover.stop()
		unit.mover.face(building.global_position, delta)
		if not _repairing:
			building.add_work(unit.build_speed() * delta)
		elif not building.repair(unit.build_speed() * delta):
			EventBus.notice.emit(unit.owner_id, "Not enough resources to repair")
			unit.finish_order()
	elif not unit.mover.is_moving():
		EventBus.notice.emit(unit.owner_id, "Builder can't reach the building")
		unit.finish_order()
