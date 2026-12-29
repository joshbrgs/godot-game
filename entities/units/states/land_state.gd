extends UnitState
## Sail to the shore nearest to a place and let everyone off, who then go on to that place.

## How far from the boat they can wade ashore.
const REACH := 12.0

var _goal: Vector3


func enter(context: Variant) -> void:
	_goal = (context as UnitOrder).position
	var water := unit.game.water
	unit.mover.move_to(water.closest(_goal, water.body_at(unit.global_position)))


func physics_update(_delta: float) -> void:
	if unit.mover.is_moving():
		return
	if not unit.put_ashore(_goal, REACH):
		EventBus.notice.emit(unit.owner_id, "There is no shore to land on")
	unit.finish_order()
