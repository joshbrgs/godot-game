class_name Unit
extends CharacterBody3D
## Thin shell: components do the work, states decide what to do, orders say why.

var game: Match
var data: UnitData
var entity_id: int
var owner_id: int

var _orders: Array[UnitOrder] = []

@onready var mover: Mover = $Mover
@onready var health: Health = $Health
@onready var attacker: Attacker = $Attacker
@onready var selectable: Selectable = $Selectable
@onready var _states: StateMachine = $StateMachine
@onready var _body_mesh: MeshInstance3D = $Body


## Call after adding to the tree.
func setup(p_game: Match, p_data: UnitData, p_entity_id: int, p_owner_id: int) -> void:
	game = p_game
	data = p_data
	entity_id = p_entity_id
	owner_id = p_owner_id
	mover.terrain = game.terrain
	mover.navigation = game.navigation
	mover.set_navigation_map(game.navigation.map)
	mover.speed = data.speed
	mover.max_speed = data.speed
	mover.radius = data.radius
	selectable.setup(self, entity_id, owner_id, data.id, data.radius + 0.2)
	var top := data.body_mesh.get_aabb().size.y
	health.setup(self, entity_id, owner_id, data.max_health, data.armor, data.radius, top / 2)
	attacker.setup(game.combat, self, entity_id, owner_id, data.attack, data.radius, top * 0.75)
	($HealthBar as HealthBar).setup(health, selectable, top + 0.5, 1.2)
	_body_mesh.mesh = data.body_mesh
	_body_mesh.position.y = top / 2
	_body_mesh.material_override = game.get_player_material(owner_id)
	_states.transition(&"Idle")


func issue_order(order: UnitOrder, queued := false) -> void:
	if queued and not is_idle():
		_orders.append(order)
		return
	_orders.clear()
	_states.transition(order.state, order)


## Called by states when their order is done or impossible.
func finish_order() -> void:
	if _orders.is_empty():
		_states.transition(&"Idle")
	else:
		var next: UnitOrder = _orders.pop_front()
		_states.transition(next.state, next)


func clear_orders() -> void:
	_orders.clear()
	_states.transition(&"Idle")


func is_idle() -> bool:
	return _states.current.name == &"Idle"
