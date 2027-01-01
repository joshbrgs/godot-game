extends CombatState
## Travel to a spot, fighting everything met on the way.

const STOP_SHORT := 3.0

var _destination: Vector3


func enter(context: Variant) -> void:
	super(context)
	var order: UnitOrder = context
	_destination = order.position
	unit.mover.move_to(_destination)


func physics_update(delta: float) -> void:
	search()
	var target := current_target()
	var foe := target.entity as Unit if target else null
	if foe and foe.nerve.routing and not unit.attacker.in_range(target) and pursues() < INF:
		target = null # Beaten: on with what they were told to do.
	if target:
		if not fight(target, delta):
			ignore_target()
			unit.mover.move_to(_destination)
	elif _target_id != 0: # Destroyed: carry on.
		set_target(null)
		unit.mover.move_to(_destination)
	elif not unit.mover.is_moving():
		# Stopped short of it by a wall?
		if unit.mover.path_ends_near(_destination, STOP_SHORT) or not breach():
			unit.finish_order()
		elif current_target() == null:
			unit.mover.move_to(_destination)
