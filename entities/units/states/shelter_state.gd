extends UnitState
## Run from danger to one of the owner's buildings, wait inside until it is over, then go back to work. What they did
## before is next in their orders; see [Refuge], which sends them.

const REACH := 1.6
const INTERVAL := 15
## Nobody stays in for longer than this, in seconds, however it looks out there.
const PATIENCE := 60.0

var _target_id: int
var _waited := 0.0


func enter(context: Variant) -> void:
	_target_id = (context as UnitOrder).target_id
	_waited = 0.0
	var building := unit.game.entities.get_building(_target_id)
	if building:
		unit.mover.move_to(building.approach_point(unit.global_position, unit.data.radius + 0.4))


func exit() -> void:
	unit.set_sheltered(false)


func physics_update(delta: float) -> void:
	var building := unit.game.entities.get_building(_target_id)
	if building == null or building.owner_id != unit.owner_id or building.breached:
		unit.finish_order()
		return
	if not unit.sheltered:
		if building.distance_to(unit.global_position) <= unit.data.radius + REACH:
			unit.mover.stop()
			unit.set_sheltered(true)
		elif not unit.mover.is_moving():
			unit.finish_order()
		return
	_waited += delta
	if (Engine.get_physics_frames() + unit.entity_id) % INTERVAL == 0 and (_waited > PATIENCE or unit.game.refuge.is_over(unit)):
		unit.finish_order()
