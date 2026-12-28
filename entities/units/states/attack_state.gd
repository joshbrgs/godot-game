extends CombatState
## Attack one specific enemy until it is destroyed.

## How far to look for a building to break through when the target is walled off.
const BREACH_RADIUS := 8.0

var _ordered_id: int


func enter(context: Variant) -> void:
	super(context)
	var order: UnitOrder = context
	_ordered_id = order.target_id


func physics_update(delta: float) -> void:
	var ordered := unit.game.entities.get_health(_ordered_id)
	if ordered == null:
		unit.finish_order()
		return
	if current_target() == null: # Just started, or broke through a wall.
		set_target(ordered)
	if fight(current_target(), delta):
		return
	ignore_target()
	var wall := unit.game.combat.find_building(
			unit.owner_id, unit.global_position, BREACH_RADIUS, _ignored)
	if wall:
		set_target(wall)
	else:
		EventBus.notice.emit(unit.owner_id, "Can't reach that target")
		unit.finish_order()
