extends UnitState


func enter(context: Variant) -> void:
	var order: UnitOrder = context
	unit.mover.move_to(order.position)


func physics_update(_delta: float) -> void:
	if not unit.mover.is_moving():
		unit.finish_order()
