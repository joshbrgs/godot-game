class_name Squad
extends MultiMeshInstance3D
## The soldiers that make up a unit, and what they have learned.
##
## They share one health pool, order and path, which keeps armies cheap. As it empties,
## soldiers fall one by one. They never come back: the squad's health and damage stay lower.

signal soldiers_lost
signal promoted

const RANKS: PackedStringArray = ["Private", "Corporal", "Sergeant", "Lieutenant", "Captain"]
## Experience for each rank, as a multiple of the squad's own price. Destroying enemies
## worth that much earns it.
const THRESHOLDS: PackedFloat32Array = [0.0, 1.0, 2.5, 5.0, 10.0]
const HEALTH_PER_RANK := 0.12
const DAMAGE_PER_RANK := 0.08
## Buildings teach less than soldiers do.
const BUILDING_EXPERIENCE := 0.3

## Soldiers at full strength, and those still alive.
var size := 1
var alive := 1
var experience := 0.0
var rank := 0

var _data: UnitData
var _health: Health
var _walking := false
var _fighting := false
## Health of one soldier.
var _toughness := 1.0


func setup(data: UnitData, health: Health, material: Material) -> void:
	_data = data
	_health = health
	size = data.soldiers
	alive = size
	material_override = material
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = data.body_mesh
	multimesh.instance_count = size
	for i in size:
		multimesh.set_instance_transform(i, Transform3D(
				Basis.from_scale(Vector3.ONE * data.soldier_scale), _place(i)))
	health.changed.connect(_count_soldiers)


## Moves legs and weapons.
func animate(walking: bool, fighting: bool) -> void:
	if walking != _walking:
		_walking = walking
		set_instance_shader_parameter(&"walking", float(walking))
	if fighting != _fighting:
		_fighting = fighting
		set_instance_shader_parameter(&"fighting", float(fighting))


## Sets what one soldier can take, without healing or hurting anyone.
func set_toughness(value: float) -> void:
	_toughness = value
	_health.set_maximum(value * alive)


func health_multiplier() -> float:
	return 1.0 + HEALTH_PER_RANK * rank


## Fewer soldiers hit less hard.
func damage_multiplier() -> float:
	return (1.0 + DAMAGE_PER_RANK * rank) * alive / size


func rank_name() -> String:
	return RANKS[rank]


## Share of its original fighting power that is left. More than 1 for experienced squads.
func strength() -> float:
	return _health.current / (_toughness * size) * health_multiplier() * (1.0 + DAMAGE_PER_RANK * rank)


## What killing [param count] of these soldiers is worth.
func value_of(count: int) -> float:
	return float(_data.cost.total()) / size * count


func learn(amount: float) -> void:
	if _data.attack == null:
		return
	experience += amount
	var before := rank
	rank = _earned_rank()
	if rank > before:
		promoted.emit()


## For loading a saved match, before [method set_toughness]. Nobody is told of promotions.
func restore(p_alive: int, p_experience: float) -> void:
	alive = p_alive
	multimesh.visible_instance_count = alive
	experience = p_experience
	rank = _earned_rank()


func _earned_rank() -> int:
	var earned := 0
	while earned + 1 < RANKS.size() and experience >= THRESHOLDS[earned + 1] * _data.cost.total():
		earned += 1
	return earned


func _count_soldiers() -> void:
	var standing := clampi(ceili(_health.current / _toughness - 0.001), 0, alive)
	if standing < alive:
		alive = standing
		multimesh.visible_instance_count = alive
		if alive > 0:
			_health.maximum = _toughness * alive
			soldiers_lost.emit()


## A loose ring around one in the middle for larger squads. The front is -z.
func _place(index: int) -> Vector3:
	if size == 1:
		return Vector3.ZERO
	var in_ring := size if size < 6 else size - 1
	if index == in_ring:
		return Vector3.ZERO
	var angle := TAU * index / in_ring
	return Vector3(sin(angle), 0, -cos(angle)) * _data.radius * 0.72
