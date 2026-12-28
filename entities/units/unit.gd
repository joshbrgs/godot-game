class_name Unit
extends CharacterBody3D
## Thin shell: components do the work, states decide what to do, orders say why.

var game: Match
var data: UnitData
var entity_id: int
var owner_id: int

## The order being carried out; null when idle.
var order: UnitOrder
## What a worker is carrying.
var cargo := 0.0
var cargo_kind := ResourceSite.Kind.WOOD

var _orders: Array[UnitOrder] = []

@onready var mover: Mover = $Mover
@onready var health: Health = $Health
@onready var attacker: Attacker = $Attacker
@onready var selectable: Selectable = $Selectable
@onready var _states: StateMachine = $StateMachine
@onready var _cargo_mesh: MeshInstance3D = $Cargo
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
	mover.radius = data.radius
	selectable.setup(self, entity_id, owner_id, data.id, data.radius + 0.2)
	var top := data.body_mesh.get_aabb().size.y
	health.setup(self, entity_id, owner_id, data.max_health, data.armor, data.radius, top / 2)
	attacker.setup(game.combat, self, entity_id, owner_id, data.attack, data.radius, top * 0.75)
	($HealthBar as HealthBar).setup(health, selectable, top + 0.5, 1.2)
	_body_mesh.mesh = data.body_mesh
	_body_mesh.position.y = top / 2
	_body_mesh.material_override = game.get_player_material(owner_id)
	refresh_stats()
	_states.transition(&"Idle")


## Call when the owner's research changes.
func refresh_stats() -> void:
	health.set_maximum(data.max_health * _multiplier(TechEffect.Stat.HEALTH))
	if data.attack:
		attacker.reach = data.attack.reach * _multiplier(TechEffect.Stat.REACH)
		attacker.damage_multiplier = _multiplier(TechEffect.Stat.DAMAGE)
	mover.speed = data.speed * _multiplier(TechEffect.Stat.SPEED)
	mover.max_speed = mover.speed


func issue_order(new_order: UnitOrder, queued := false) -> void:
	if queued and not is_idle():
		_orders.append(new_order)
		return
	_orders.clear()
	# Called away to build: go back to gathering afterwards.
	if new_order.state == &"Build" and order and order.state == &"Gather":
		_orders.append(order)
	_start(new_order)


## Called by states when their order is done or impossible.
func finish_order() -> void:
	_start(null if _orders.is_empty() else _orders.pop_front())


func clear_orders() -> void:
	_orders.clear()
	_start(null)


func is_idle() -> bool:
	return _states.current.name == &"Idle"


func build_speed() -> float:
	return data.build_power * _multiplier(TechEffect.Stat.BUILD_SPEED)


func gather_speed(kind: ResourceSite.Kind) -> float:
	return data.gather_rate * _multiplier(TechEffect.Stat.GATHER_WOOD
			if kind == ResourceSite.Kind.WOOD else TechEffect.Stat.GATHER_GOLD)


func cargo_room() -> float:
	return data.carry_capacity * _multiplier(TechEffect.Stat.CARRY) - cargo


func set_cargo(kind: ResourceSite.Kind, amount: float) -> void:
	if amount > 0.0 and (cargo <= 0.0 or cargo_kind != kind):
		_cargo_mesh.material_override = game.get_cargo_material(kind)
	cargo_kind = kind
	cargo = amount
	_cargo_mesh.visible = amount > 0.0


func _start(new_order: UnitOrder) -> void:
	order = new_order
	if order:
		_states.transition(order.state, order)
	else:
		_states.transition(&"Idle")


func _multiplier(stat: TechEffect.Stat) -> float:
	return game.research.multiplier(owner_id, stat, data.id)
