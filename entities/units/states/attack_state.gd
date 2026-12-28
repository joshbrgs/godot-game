extends CombatState
## Attack one specific enemy until it is destroyed.

var _ordered_id: int


func enter(context: Variant) -> void:
	super(context)
	var order: UnitOrder = context
	_ordered_id = order.target_id


func physics_update(delta: float) -> void:
	var ordered := _find(_ordered_id)
	if ordered == null:
		unit.finish_order()
		return
	if current_target() == null: # Just started, or broke through a wall.
		set_target(ordered)
	if fight(current_target(), delta):
		return
	ignore_target()
	if not breach():
		EventBus.notice.emit(unit.owner_id, "Can't reach that target")
		unit.finish_order()
