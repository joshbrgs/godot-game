class_name Attacker
extends Node
## Finds targets and hits them. Moving into range is up to whoever owns this.

## Ticks between target searches; spread over units by entity id.
const SEARCH_INTERVAL := 8
## Blades don't reach anyone this much higher or lower, such as on a rampart.
const ARMS_LENGTH := 1.6
## Those on a rampart shoot further.
const HIGH_GROUND := 3.0
## Whoever strikes at a captain raises the weapon for so many seconds first, or half the time between two blows if that is
## less, so that one sees it coming. It counts towards the time between blows.
const WIND_UP := 0.45
## They lean in this far. A captain whose body the blade doesn't meet isn't hit; see [HurtBoxes]. The next blow comes in half the time.
const STRETCH := 0.2
## So late in that they no longer turn after a captain, as a share of it.
const COMMITTED := 0.5
## Where the blade comes from, as a share of their height.
const CHEST := 0.68
const FOLLOW_THROUGH := 0.25

var attack: AttackData
## Includes upgrades, unlike the values in [member attack].
var reach := 0.0
var damage_multiplier := 1.0
## What an [Ability] adds: how much more often it strikes, and how far its shots hurt others around the target.
var rate := 1.0
var splash := 0.0
## Seconds until the next strike.
var cooldown_left := 0.0

## Whether it announces its blows, because it strikes at a captain.
var warns := false
## Which one of the squad does that.
var striker := 0

var _prey: Health
## Which way the blow goes, once they are committed.
var _aim := Vector3.FORWARD
var _raising := 0.0
var _takes := 0.0
var _following := 0.0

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
	_following = maxf(_following - delta, 0.0)
	if _raising > 0.0:
		_raising -= delta
		if _raising > _takes * COMMITTED:
			_take_aim()
		if _raising <= 0.0:
			_come_down()


## Whether it struck recently enough to be in the middle of a fight.
func is_striking() -> bool:
	return cooldown_left > 0.0 or is_raising()


## Whether a blow is about to come.
func is_raising() -> bool:
	return _raising > 0.0


## How far the weapon is raised, from 0 to 1, and below zero right after a blow.
func raised() -> float:
	return 1.0 - _raising / _takes if is_raising() else -0.4 * _following / FOLLOW_THROUGH


## Whether this tick is this entity's turn to look for targets.
func may_search() -> bool:
	return attack != null and (Engine.get_physics_frames() + _entity_id) % SEARCH_INTERVAL == 0


## Nearest enemy within [param sight], or null.
func find_target(sight: float, ignored: Dictionary[int, bool] = {}) -> Health:
	if attack.pours:
		return _combat.find_below(_owner_id, _entity.global_position, sight, muzzle_height)
	if attack.siege:
		return _combat.find_building(_owner_id, _entity.global_position, sight, ignored)
	var found := _combat.find_target(_owner_id, _entity.global_position, sight, ignored, reaches_boats())
	if found and found.entity is Building and _entity is Unit:
		var outlaw := (_entity as Unit).game.outlaw
		if outlaw.is_hunter(_entity.entity_id) and (found.entity as Building).owner_id != Match.LOCAL_PLAYER:
			return null # They are after somebody, and don't lay siege to keeps on their way.
	return found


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
	if cooldown_left > 0.0 or is_raising():
		return
	var captain := target.entity as Unit
	warns = _entity is Unit and attack.projectile_speed <= 0.0 and captain != null and captain.led() != null
	if warns:
		_prey = target
		striker = (_entity as Unit).squad.closest_to(captain.global_position)
		_takes = minf(WIND_UP, attack.cooldown / rate / 2.0)
		_raising = _takes
		_take_aim()
		_combat.winding_up.emit(_entity, captain, _takes)
		return
	cooldown_left = attack.cooldown / rate
	_deliver(target)


## The end of a blow that was announced.
func _come_down() -> void:
	_following = FOLLOW_THROUGH
	cooldown_left = maxf(attack.cooldown / rate - _takes, 0.0)
	if (is_instance_valid(_prey) and not _prey.is_dead() and not _prey.sealed and can_touch(_prey) and _meets()):
		_deliver(_prey)
	else:
		cooldown_left /= 2.0


func _take_aim() -> void:
	var prey := _prey.entity as Unit if is_instance_valid(_prey) else null
	if prey:
		var way := prey.global_position + Vector3.UP * prey.squad.height_of(0) * CHEST - _hilt()
		if way.length() > 0.05:
			_aim = way.normalized()


## Where the striker holds the weapon.
func _hilt() -> Vector3:
	var squad := (_entity as Unit).squad
	return squad.stands_at(mini(striker, squad.alive - 1)) + Vector3.UP * squad.height_of(0) * CHEST


func _meets() -> bool:
	var alone := (_entity as Unit).squad.size == 1
	return _combat.blow_meets(_hilt(), _aim, full_reach() + _radius * (1.0 if alone else 0.35) + (_prey.entity as Unit).data.radius + STRETCH, _prey.entity as Unit)


func _deliver(target: Health) -> void:
	var unit := _entity as Unit
	var multiplier := damage_multiplier * (unit.take_impact(target) * unit.take_surprise(target) if unit else 1.0)
	if attack.projectile_speed > 0.0:
		_combat.launch(attack, _entity_id, _owner_id, _entity.global_position + Vector3.UP * muzzle_height + muzzle_ahead, target, multiplier, splash)
	else:
		_combat.hit(attack, _entity_id, target, multiplier)
