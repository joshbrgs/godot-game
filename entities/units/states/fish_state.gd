extends UnitState
## Fill up at a shoal, bring it to the nearest boathouse, and start over.

const DROP_REACH := 13.0
## Others may be in the way for a while: seconds between trying again, and how often.
const WAIT := 2.0
const TRIES := 8

var _order: UnitOrder
var _shoal := Vector3.INF
var _delivering := false
var _wait := 0.0
var _tries := 0
## How good its people are at this, as a factor.
var _skill := 1.0


func enter(context: Variant) -> void:
	_order = context
	var faction := unit.game.faction_of(unit.owner_id)
	_skill = 1.0 + faction.fishing if faction else 1.0
	_tries = 0
	_wait = 0.0
	_shoal = unit.game.water.shoal_near(_order.position, INF, unit.game.water.body_at(unit.global_position))
	if _shoal == WaterSystem.NOWHERE:
		_give_up("There are no fish there")
		return
	_continue()


func physics_update(delta: float) -> void:
	if _delivering:
		_deliver(delta)
	elif _distance_to(_shoal) <= WaterSystem.SHOAL_REACH:
		unit.mover.stop()
		_tries = 0
		unit.set_cargo(Account.Kind.FOOD, minf(unit.cargo + unit.data.fish_rate * _skill * unit.game.water.catch_at(_shoal) * delta, unit.data.carry_capacity))
		if unit.cargo_room() <= 0.001:
			_continue()
	elif not unit.mover.is_moving():
		_try_again(delta, "That boat can't get there")


func _continue() -> void:
	_delivering = unit.cargo_room() <= 0.001
	if not _delivering:
		unit.mover.move_to(_shoal)
		return
	var home := unit.game.economy.nearest_boathouse(unit.owner_id, unit.global_position)
	if home == null:
		_give_up("Build a boathouse to bring the catch to")
		return
	unit.mover.move_to(home.global_position)


func _deliver(delta: float) -> void:
	var home := unit.game.economy.nearest_boathouse(unit.owner_id, unit.global_position)
	if home and home.distance_to(unit.global_position) <= DROP_REACH:
		unit.game.economy.account(unit.owner_id).add(Account.Kind.FOOD, unit.cargo)
		unit.set_cargo(Account.Kind.FOOD, 0.0)
		_tries = 0
		_continue()
	elif not unit.mover.is_moving():
		_try_again(delta, "That boat can't get home")


func _try_again(delta: float, or_else: String) -> void:
	_wait += delta
	if _wait < WAIT:
		return
	_wait = 0.0
	_tries += 1
	if _tries > TRIES:
		_give_up(or_else)
	else:
		_continue()


func _distance_to(point: Vector3) -> float:
	return Vector2(point.x - unit.global_position.x, point.z - unit.global_position.z).length()


func _give_up(reason: String) -> void:
	EventBus.notice.emit(unit.owner_id, reason)
	unit.finish_order.call_deferred() # It may only just have begun.
