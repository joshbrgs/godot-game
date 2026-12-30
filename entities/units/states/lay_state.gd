extends UnitState
## Go to a stretch of road, or a path in the woods, and lay a trap there; see [TrapSystem].

const SECONDS := 4.0
const REACH := 1.6

var _at := Vector3.ZERO
var _left := SECONDS


func enter(context: Variant) -> void:
	_at = (context as UnitOrder).position
	_left = SECONDS
	unit.mover.move_to(_at)


func physics_update(delta: float) -> void:
	if ((unit.global_position - _at) * Vector3(1, 0, 1)).length() <= REACH:
		unit.mover.stop()
		_left -= delta
		if _left <= 0.0:
			unit.game.traps.lay(unit.owner_id, _at, unit.entity_id)
			unit.finish_order()
	elif not unit.mover.is_moving():
		unit.finish_order()
