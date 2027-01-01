extends UnitState
## Walk to one of the owner's buildings and go in: as the lord of a keep that has none, otherwise to
## man it.

const REACH := 2.0

var _target_id: int


func enter(context: Variant) -> void:
	_target_id = (context as UnitOrder).target_id
	var building := unit.game.entities.get_building(_target_id)
	if building:
		unit.mover.move_to(building.approach_point(unit.global_position, unit.data.radius + 0.5))


func physics_update(_delta: float) -> void:
	var building := unit.game.entities.get_building(_target_id)
	if building == null or building.owner_id != unit.owner_id:
		unit.finish_order()
	elif building.distance_to(unit.global_position) <= unit.data.radius + REACH:
		if building.needs_lord() and unit.data.attack:
			building.garrison.promote(unit)
		elif building.is_complete() and not building.breached and building.garrison.room(unit) > 0:
			building.garrison.admit(unit)
		else:
			unit.finish_order()
	elif not unit.mover.is_moving():
		EventBus.notice.emit(unit.owner_id, "No way in there")
		unit.finish_order()
