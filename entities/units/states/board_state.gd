extends UnitState
## Walk to where a boat comes ashore, and get in once it is there.

const REACH := 9.0
## Seconds to wait on the shore for a boat that isn't coming closer.
const PATIENCE := 20.0

var _boat_id: int
var _waited := 0.0


func enter(context: Variant) -> void:
	var order: UnitOrder = context
	_boat_id = order.target_id
	_waited = 0.0
	unit.mover.move_to(unit.game.navigation.closest_point(order.position))


func physics_update(delta: float) -> void:
	var boat := unit.game.entities.get_unit(_boat_id)
	if boat == null or not boat.has_room():
		unit.finish_order()
	elif (boat.global_position - unit.global_position).length() <= REACH:
		boat.take_aboard(unit)
	elif not unit.mover.is_moving():
		_waited += 0.0 if boat.mover.is_moving() else delta
		if _waited > PATIENCE:
			unit.finish_order()
