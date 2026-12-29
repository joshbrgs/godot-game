class_name Attacker
extends Node
## Finds targets and hits them. Moving into range is up to whoever owns this.

## Ticks between target searches; spread over units by entity id.
const SEARCH_INTERVAL := 8
## Blades don't reach anyone this much higher or lower, such as on a rampart.
const ARMS_LENGTH := 1.6
## Those on a rampart shoot further.
const HIGH_GROUND := 3.0

var attack: AttackData
## Includes upgrades, unlike the values in [member attack].
var reach := 0.0
var damage_multiplier := 1.0
## What an [Ability] adds: how much more often it strikes, and how far its shots hurt others around the target.
var rate := 1.0
var splash := 0.0
## Seconds until the next strike.
var cooldown_left := 0.0

var _combat: CombatSystem
var _entity: Node3D
var _entity_id: int
var _owner_id: int
## Where projectiles start, above the ground.
var muzzle_height := 0.0
## From the middle to where shots begin.
var muzzle_ahead := Vector3.ZERO

var _radius: float


func setup(combat: CombatSystem, entity: Node3D, entity_id: int, owner_id: int,
		p_attack: AttackData, radius: float, p_muzzle_height: float) -> void:
	_combat = combat
	_entity = entity
	_entity_id = entity_id
	_owner_id = owner_id
	attack = p_attack
	reach = attack.reach if attack else 0.0
	_radius = radius
	muzzle_height = p_muzzle_height
	set_physics_process(attack != null)


func _physics_process(delta: float) -> void:
	cooldown_left = maxf(cooldown_left - delta, 0.0)


## Whether it struck recently enough to be in the middle of a fight.
func is_striking() -> bool:
	return cooldown_left > 0.0


## Whether this tick is this entity's turn to look for targets.
func may_search() -> bool:
	return attack != null and (Engine.get_physics_frames() + _entity_id) % SEARCH_INTERVAL == 0


## Nearest enemy within [param sight], or null.
func find_target(sight: float, ignored: Dictionary[int, bool] = {}) -> Health:
	if attack.pours:
		return _combat.find_below(_owner_id, _entity.global_position, sight, muzzle_height)
	if attack.siege:
		return _combat.find_building(_owner_id, _entity.global_position, sight, ignored)
	return _combat.find_target(_owner_id, _entity.global_position, sight, ignored, reaches_boats())


func in_range(target: Health) -> bool:
	if not can_touch(target):
		return false
	return target.distance_to(_entity.global_position) - _radius <= full_reach()


## With what standing on a rampart adds.
func full_reach() -> float:
	var shoots := attack != null and attack.projectile_speed > 0.0
	return reach + (_combat.high_ground(_entity.global_position) if shoots and _entity is Unit else 0.0)


## Nobody wades out to a boat with a sword.
func reaches_boats() -> bool:
	return attack != null and attack.projectile_speed > 0.0 or not _entity is Unit or (_entity as Unit).data.is_boat


## False for blades when the other one is on a boat, or up on a rampart, or the other way round.
func can_touch(target: Health) -> bool:
	if attack == null or not _combat.are_enemies(_owner_id, target.owner_id):
		return false
	var unit := target.entity as Unit
	if unit and unit.data.is_boat and not reaches_boats():
		return false
	return (attack.projectile_speed > 0.0 or unit == null
			or absf(target.entity.global_position.y - _entity.global_position.y) < ARMS_LENGTH)


## Attacks if ready. Assumes the target is in range.
func strike(target: Health) -> void:
	if cooldown_left > 0.0:
		return
	cooldown_left = attack.cooldown / rate
	var unit := _entity as Unit
	var multiplier := damage_multiplier * (unit.take_impact(target) * unit.take_surprise(target) if unit else 1.0)
	if attack.projectile_speed > 0.0:
		_combat.launch(attack, _entity_id, _owner_id, _entity.global_position + Vector3.UP * muzzle_height + muzzle_ahead, target, multiplier, splash)
	else:
		_combat.hit(attack, _entity_id, target, multiplier)
