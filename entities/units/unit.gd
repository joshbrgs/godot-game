class_name Unit
extends CharacterBody3D
## Thin shell: components do the work, states decide what to do, orders say why.

## What an idle unit does about enemies: hunt them down, see them off, or stay put.
enum Stance { AGGRESSIVE, DEFENSIVE, HOLD }

const STANCE_NAMES: PackedStringArray = ["Aggressive", "Defensive", "Hold position"]

var game: Match
var data: UnitData
var entity_id: int
var owner_id: int

## The order being carried out; null when idle.
var order: UnitOrder
## What a worker is carrying.
var cargo := 0.0
var cargo_kind := Account.Kind.WOOD

var stance := Stance.DEFENSIVE
## Match time at which it last took damage.
var last_hurt := -INF

var _orders: Array[UnitOrder] = []

@onready var mover: Mover = $Mover
@onready var health: Health = $Health
@onready var attacker: Attacker = $Attacker
@onready var selectable: Selectable = $Selectable
@onready var squad: Squad = $Squad
@onready var _states: StateMachine = $StateMachine
@onready var _cargo_mesh: MeshInstance3D = $Cargo


## Call after adding to the tree.
func setup(p_game: Match, p_data: UnitData, p_entity_id: int, p_owner_id: int) -> void:
	game = p_game
	data = p_data
	entity_id = p_entity_id
	owner_id = p_owner_id
	mover.terrain = game.terrain
	mover.navigation = game.navigation
	mover.player_id = owner_id
	mover.set_navigation_map(game.navigation.map)
	mover.radius = data.radius
	selectable.setup(self, entity_id, owner_id, data.id, data.radius + 0.2)
	var top := data.body_mesh.get_aabb().end.y * data.soldier_scale
	health.setup(self, entity_id, owner_id, data.max_health, data.armor, data.radius, top / 2)
	# Before the health bar, which shows the result.
	squad.setup(data, health, game.get_player_material(owner_id))
	squad.soldiers_lost.connect(refresh_stats)
	squad.promoted.connect(_on_promoted)
	health.damaged.connect(func(_attacker_id: int) -> void: last_hurt = game.time_played)
	attacker.setup(game.combat, self, entity_id, owner_id, data.attack, data.radius, top * 0.75)
	($HealthBar as HealthBar).setup(health, selectable, top + 0.5, 1.2)
	($RankBadge as RankBadge).setup(squad, top + 1.2)
	refresh_stats()
	_states.transition(&"Idle")


func _physics_process(_delta: float) -> void:
	if visible:
		squad.animate(mover.is_moving(), is_working() or attacker.is_striking())


## Building or gathering, rather than on the way there.
func is_working() -> bool:
	return order != null and order.state in [&"Build", &"Gather"] and not mover.is_moving()


## Call when the owner's research or the squad changes.
func refresh_stats() -> void:
	squad.set_toughness(data.max_health / data.soldiers * _multiplier(TechEffect.Stat.HEALTH) * squad.health_multiplier())
	if data.attack:
		attacker.reach = data.attack.reach * _multiplier(TechEffect.Stat.REACH)
		attacker.damage_multiplier = _multiplier(TechEffect.Stat.DAMAGE) * squad.damage_multiplier()
	mover.speed = data.speed * _multiplier(TechEffect.Stat.SPEED)
	mover.max_speed = mover.speed * RoadSystem.PACE[RoadSystem.Kind.PAVED]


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
	if order and order.repeats:
		_orders.append(order)
	_start(null if _orders.is_empty() else _orders.pop_front())


func clear_orders() -> void:
	_orders.clear()
	_start(null)


func is_idle() -> bool:
	return _states.current.name == &"Idle"


func build_speed() -> float:
	return data.build_power * _multiplier(TechEffect.Stat.BUILD_SPEED)


func gather_speed(kind: Account.Kind) -> float:
	match kind:
		Account.Kind.WOOD: return data.gather_rate * _multiplier(TechEffect.Stat.GATHER_WOOD)
		Account.Kind.ORE: return data.gather_rate * _multiplier(TechEffect.Stat.GATHER_ORE)
	return data.gather_rate


func cargo_room() -> float:
	return data.carry_capacity * _multiplier(TechEffect.Stat.CARRY) - cargo


func set_cargo(kind: Account.Kind, amount: float) -> void:
	if amount > 0.0 and (cargo <= 0.0 or cargo_kind != kind):
		_cargo_mesh.material_override = game.get_cargo_material(kind)
	cargo_kind = kind
	cargo = amount
	_cargo_mesh.visible = amount > 0.0


func save_state() -> Dictionary:
	var orders := _orders.duplicate()
	if order:
		orders.push_front(order)
	return {
		id = entity_id,
		type = data.id,
		owner = owner_id,
		position = global_position,
		yaw = rotation.y,
		alive = squad.alive,
		experience = squad.experience,
		health = health.current,
		maximum = health.maximum,
		cooldown = attacker.cooldown_left,
		stance = stance,
		cargo = cargo,
		cargo_kind = cargo_kind,
		orders = orders.map(func(each: UnitOrder) -> Array: return each.save_state()),
	}


## Without its orders, which may refer to units that aren't there yet.
func load_state(state: Dictionary) -> void:
	rotation.y = state.yaw
	reset_physics_interpolation()
	squad.restore(state.alive, state.experience)
	refresh_stats()
	health.restore(state.health)
	($RankBadge as RankBadge).refresh()
	attacker.cooldown_left = state.cooldown
	stance = state.stance
	set_cargo(state.cargo_kind, state.cargo)


func resume_orders(state: Dictionary) -> void:
	for each: Array in state.orders:
		_orders.append(UnitOrder.from_state(each))
	finish_order()


func _on_promoted() -> void:
	refresh_stats()
	EventBus.notice.emit(owner_id, "%s promoted to %s" % [data.display_name, squad.rank_name()])


func _start(new_order: UnitOrder) -> void:
	order = new_order
	if order:
		_states.transition(order.state, order)
	else:
		_states.transition(&"Idle")


func _multiplier(stat: TechEffect.Stat) -> float:
	return game.research.multiplier(owner_id, stat, data.id)
