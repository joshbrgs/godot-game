class_name Health
extends Node
## Makes its parent something that can be targeted, damaged and destroyed.

signal changed
signal damaged(attacker_id: int)
signal died
## Down to nothing, but not destroyed; see [member stands].
signal gave_in(attacker_id: int)

const NOTHING := 0.01

var entity: Node3D
var entity_id: int
var owner_id: int
## Who hurts them right now, or did it last. Known as early as [signal changed].
var struck_by := 0
var armor: AttackData.Armor
var maximum := 1.0
var current := 1.0
## Share of all damage that is averted.
var protection := 0.0
## Whether it gives in rather than die. A keep with a lord does; see [LordSystem].
var stands := false
## Out of the fight: can't be targeted or hurt.
var sealed := false

var _radius := 0.0
var _aim_height := 0.0


func setup(p_entity: Node3D, p_entity_id: int, p_owner_id: int, p_maximum: float,
		p_armor: AttackData.Armor, radius: float, aim_height: float) -> void:
	entity = p_entity
	entity_id = p_entity_id
	owner_id = p_owner_id
	maximum = p_maximum
	current = p_maximum
	armor = p_armor
	_radius = radius
	_aim_height = aim_height


func is_dead() -> bool:
	return current <= 0.0


func fraction() -> float:
	return current / maximum


## As long as that share of it can't be beaten out of it; see [Sieges].
var held := 0.0


func take_damage(amount: float, attacker_id: int) -> void:
	if is_dead() or sealed:
		return
	struck_by = attacker_id
	current = maxf(current - amount * (1.0 - protection), maxf(1.0 if stands else 0.0, minf(current, maximum * held)))
	if current < NOTHING: # Rounding would keep somebody alive whose last soldier has fallen.
		current = 0.0
	changed.emit()
	damaged.emit(attacker_id)
	if is_dead():
		died.emit()
	elif stands and current <= 1.0:
		gave_in.emit(attacker_id)


func heal(amount: float) -> void:
	if not is_dead() and not sealed:
		current = minf(current + amount, maximum)
		changed.emit()


## Keeps the same share of health.
func set_maximum(value: float) -> void:
	current *= value / maximum
	maximum = value
	changed.emit()


## Sets it outright, for loading a saved match.
func restore(value: float) -> void:
	current = value
	changed.emit()


func aim_point() -> Vector3:
	return entity.global_position + Vector3.UP * _aim_height


## Ground distance from [param point] to this entity's edge.
func distance_to(point: Vector3) -> float:
	var building := entity as Building
	if building:
		return building.distance_to(point)
	var offset := (entity.global_position - point) * Vector3(1, 0, 1)
	return maxf(offset.length() - _radius, 0.0)


## Where to walk in order to get next to this entity.
func approach_point(from: Vector3, gap: float) -> Vector3:
	var building := entity as Building
	return building.approach_point(from, gap) if building else entity.global_position
