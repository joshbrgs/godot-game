extends UnitState
## Carry a ladder to an enemy wall and put it up. Once it stands, whoever is on our side can climb it; see [DockState].

const SECONDS := 3.0
const REACH := 1.8

var _wall_id := 0
var _foot := Vector3.ZERO
var _left := SECONDS


func enter(context: Variant) -> void:
	_wall_id = (context as UnitOrder).target_id
	_left = SECONDS
	var wall := unit.game.entities.get_building(_wall_id)
	if wall:
		_foot = unit.foot_of_ladder(wall)
		if _foot != Vector3.INF:
			unit.mover.move_to(_foot)


func physics_update(delta: float) -> void:
	var wall := unit.game.entities.get_building(_wall_id)
	if wall == null or not unit.game.diplomacy.are_enemies(unit.owner_id, wall.owner_id):
		unit.finish_order()
	elif _foot == Vector3.INF:
		_give_up("No room for a ladder there: try a straight part of the wall")
	elif ((unit.global_position - _foot) * Vector3(1, 0, 1)).length() <= REACH:
		unit.mover.stop()
		unit.mover.face(wall.global_position, delta)
		_left -= delta
		if _left <= 0.0:
			unit.raise_ladder(wall)
			unit.finish_order()
	elif not unit.mover.is_moving():
		_give_up("They can't get to that wall with a ladder")


func _give_up(reason: String) -> void:
	EventBus.notice.emit(unit.owner_id, reason)
	unit.finish_order()
