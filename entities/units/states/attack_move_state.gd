extends CombatState
## Travel to a spot, fighting everything met on the way.

var _destination: Vector3


func enter(context: Variant) -> void:
	super(context)
	var order: UnitOrder = context
	_destination = order.position
	unit.mover.move_to(_destination)


func physics_update(delta: float) -> void:
	search()
	var target := current_target()
	if target:
		if not fight(target, delta):
			ignore_target()
			unit.mover.move_to(_destination)
	elif _target_id != 0: # Destroyed: carry on.
		set_target(null)
		unit.mover.move_to(_destination)
	elif not unit.mover.is_moving():
		unit.finish_order()
