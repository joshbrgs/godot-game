class_name UnitOrder
extends RefCounted
## One entry in a unit's order queue. [member state] names the state that carries it out.

var state: StringName
var position: Vector3
var target_id: int


static func move(to: Vector3) -> UnitOrder:
	var order := UnitOrder.new()
	order.state = &"Move"
	order.position = to
	return order


static func attack_move(to: Vector3) -> UnitOrder:
	var order := UnitOrder.new()
	order.state = &"AttackMove"
	order.position = to
	return order


static func attack(enemy_id: int) -> UnitOrder:
	var order := UnitOrder.new()
	order.state = &"Attack"
	order.target_id = enemy_id
	return order


static func build(building_id: int) -> UnitOrder:
	var order := UnitOrder.new()
	order.state = &"Build"
	order.target_id = building_id
	return order
