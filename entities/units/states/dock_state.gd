extends UnitState
## Roll up to an enemy wall, then stay there so that the owner's units can climb over it.

const REACH := 1.5

var _wall_id: int
var _docked := false


func enter(context: Variant) -> void:
	var order: UnitOrder = context
	_wall_id = order.target_id
	_docked = false
	var wall := unit.game.entities.get_building(_wall_id)
	if wall:
		unit.mover.move_to(wall.approach_point(unit.global_position, unit.data.radius + 0.5))


func exit() -> void:
	if _docked:
		unit.game.navigation.close_passage(unit.entity_id)
		unit.mover.avoidance_enabled = true


func physics_update(delta: float) -> void:
	var wall := unit.game.entities.get_building(_wall_id)
	if wall == null:
		unit.finish_order()
	elif _docked:
		unit.mover.face(wall.global_position, delta)
	elif wall.distance_to(unit.global_position) <= unit.data.radius + REACH:
		_dock(wall)
	elif not unit.mover.is_moving():
		_give_up("Siege tower can't reach that wall")


func _dock(wall: Building) -> void:
	unit.mover.stop()
	if not unit.game.navigation.open_passage(
			unit.entity_id, wall.footprint, unit.owner_id, wall.data.height, _way_up(wall)):
		unit.game.navigation.close_passage(unit.entity_id)
		_give_up("No way over the wall there: try a straight part")
		return
	_docked = true
	# Others have to get past it to climb.
	unit.mover.avoidance_enabled = false


## Onto a finished rampart, from the side it stands at. Over any other wall, zero.
func _way_up(wall: Building) -> Vector2:
	if not (wall.data.is_rampart() and wall.is_complete()):
		return Vector2.ZERO
	var at := Vector2(unit.global_position.x, unit.global_position.z)
	var gap := at.clamp(wall.footprint.position, wall.footprint.end) - at
	return Vector2(signf(gap.x), 0) if absf(gap.x) > absf(gap.y) else Vector2(0, signf(gap.y))


func _give_up(reason: String) -> void:
	EventBus.notice.emit(unit.owner_id, reason)
	unit.finish_order()
