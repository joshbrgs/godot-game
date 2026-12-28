extends UnitState
## Walk to a building site, then work on it until it is complete.

const REACH := 2.5

var _target_id: int


func enter(context: Variant) -> void:
	var order: UnitOrder = context
	_target_id = order.target_id
	var building := unit.game.entities.get_building(_target_id)
	if building:
		unit.mover.move_to(building.approach_point(unit.global_position, unit.data.radius + 0.5))


func physics_update(delta: float) -> void:
	var building := unit.game.entities.get_building(_target_id)
	if building == null or building.is_complete():
		unit.finish_order()
		return
	# Distance is zero inside the footprint: step out first instead of building on ourselves.
	var distance := building.distance_to(unit.global_position)
	if distance > 0.0 and distance <= REACH:
		unit.mover.stop()
		unit.mover.face(building.global_position, delta)
		building.add_work(unit.data.build_power * delta)
	elif not unit.mover.is_moving():
		EventBus.notice.emit(unit.owner_id, "Builder can't reach the site")
		unit.finish_order()
