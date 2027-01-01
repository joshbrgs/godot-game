class_name UnitOrder
extends RefCounted
## One entry in a unit's order queue. [member state] names the state that carries it out.

var state: StringName
var position: Vector3
var target_id: int
var kind: Account.Kind
## Goes back to the end of the queue when done.
var repeats := false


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


## Stand against an enemy wall and let others climb over.
static func dock(wall_id: int) -> UnitOrder:
	var order := UnitOrder.new()
	order.state = &"Dock"
	order.target_id = wall_id
	return order


## Lay a trap there.
static func lay_trap(at: Vector3) -> UnitOrder:
	var order := UnitOrder.new()
	order.state = &"Lay"
	order.position = at
	return order


## Put a ladder up at an enemy wall.
static func raise_ladder(wall_id: int) -> UnitOrder:
	var order := UnitOrder.new()
	order.state = &"Raise"
	order.target_id = wall_id
	return order


## Go into one of our own buildings.
static func garrison(building_id: int) -> UnitOrder:
	var order := UnitOrder.new()
	order.state = &"Garrison"
	order.target_id = building_id
	return order


## Get into a boat that comes to [param at].
static func board(boat_id: int, at: Vector3) -> UnitOrder:
	var order := UnitOrder.new()
	order.state = &"Board"
	order.target_id = boat_id
	order.position = at
	return order


## Let everyone off as close to there as possible.
static func land(to: Vector3) -> UnitOrder:
	var order := UnitOrder.new()
	order.state = &"Land"
	order.position = to
	return order


## Go back and forth between the shoal nearest to there and a boathouse.
static func fish(near: Vector3) -> UnitOrder:
	var order := UnitOrder.new()
	order.state = &"Fish"
	order.position = near
	return order


## Stay with one of our own units.
static func follow(leader_id: int) -> UnitOrder:
	var order := UnitOrder.new()
	order.state = &"Follow"
	order.target_id = leader_id
	return order


## Hide in one of our own buildings until it is quiet again; see [Refuge].
static func shelter(building_id: int) -> UnitOrder:
	var order := UnitOrder.new()
	order.state = &"Shelter"
	order.target_id = building_id
	return order


static func build(building_id: int) -> UnitOrder:
	var order := UnitOrder.new()
	order.state = &"Build"
	order.target_id = building_id
	return order


## Gather from the free source nearest to [param near], then carry on with others around it.
static func gather(what: Account.Kind, near: Vector3) -> UnitOrder:
	var order := UnitOrder.new()
	order.state = &"Gather"
	order.kind = what
	order.position = near
	return order


func save_state() -> Array:
	return [state, position, target_id, kind, repeats]


static func from_state(saved: Array) -> UnitOrder:
	var order := UnitOrder.new()
	order.state = saved[0]
	order.position = saved[1]
	order.target_id = saved[2]
	order.kind = saved[3]
	order.repeats = saved[4]
	return order
