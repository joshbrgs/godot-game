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
const WIND_UP := 0.6
## They lean in this far. A captain whose body the blade doesn't meet isn't hit; see [HurtBoxes]. The next blow comes in half the time.
const STRETCH := 0.2
## So late in that they no longer turn after a captain, as a share of it.
const COMMITTED := 0.5
## Where the blade comes from, as a share of their height.
const CHEST := 0.68
const FOLLOW_THROUGH := 0.25
## Between blows, whoever stands closest to a captain holds the weapon up on one side for so many seconds, within so many
## metres. Blows from there lose this share of their force. So often they go where the last blow came from.
const WARD_TIME := 1.5
const WARD_REACH := 4.5
const WARDED := 0.65
const LEARNS := 0.6
## When a captain's blow is on its way, the share who see from where in time and hold a weapon up there, more of them
## behind a shield; and the share who step back from a strong one instead, for so many seconds.
const READS := 0.35
const READS_SHIELDED := 0.55
const SHIES := 0.35
const SHYING := 0.45
## Against a captain alone, no more of a squad than this come at him at once, and each blow counts for this much more,
## so that a fight in person is short: a captain who only stands there falls to one foe in four or five blows.
const CROWD := 2
## While everybody strikes in their own time, they are told again every so many seconds; see [Ranks].
const BUSY := 0.3
const DUEL_HARM := 1.85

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
## Where that blow comes from, as one of [enum Swing.Side], as the captain sees it: this is where to hold up a weapon.
var side := Swing.ANY
## Where they hold theirs, seen the same way, and which one of them does.
var ward := Swing.ANY
var warder := 0

var _ward_left := 0.0
## Seconds left of stepping back from a strong blow; see [CombatState].
var shying := 0.0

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
	shying = maxf(shying - delta, 0.0)
	_following = maxf(_following - delta, 0.0)
	if warns:
		_hold_up(delta)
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


## How far to the side they lean with it: below zero to their left, above to their right.
func leaning() -> float:
	var towards := side if is_raising() else ward
	var strength := raised() if is_raising() else 0.5
	return strength * (-1.0 if towards == Swing.Side.RIGHT else 1.0 if towards == Swing.Side.LEFT else 0.0)


## Whether that one of them wards off a blow from there.
func wards(index: int, from: int) -> bool:
	return ward != Swing.ANY and ward == from and index == warder


## Knocked off balance: a blow on its way comes to nothing, and the next one waits so many seconds longer.
func stagger(seconds: float) -> void:
	if is_raising():
		_raising = 0.0
		cooldown_left = maxf(cooldown_left, attack.cooldown / rate - _takes)
	_following = 0.0
	ward = Swing.ANY
	_ward_left = 0.0
	cooldown_left += seconds


## A captain's blow is on its way from there, a strong one if [param powered]. Some see it in time: they hold a
## weapon up on that side, or step back from a strong blow. Not while they raise their own.
func see_coming(from: int, powered: bool) -> void:
	if not warns or is_raising() or not _can_ward():
		return
	if powered and randf() < SHIES:
		shying = SHYING
		return
	var unit := _entity as Unit
	if randf() < (READS_SHIELDED if unit.has_shield() else READS):
		ward = from
		warder = unit.squad.closest_to(_prey.entity.global_position) if is_instance_valid(_prey) else warder
		_ward_left = WARD_TIME


## A captain struck them from there, and may well do so again.
func expect(from: int) -> void:
	if warns and _can_ward():
		ward = from if randf() < LEARNS else _any_side()
		_ward_left = WARD_TIME


## Whether this tick is this entity's turn to look for targets.
func may_search() -> bool:
	return attack != null and (Engine.get_physics_frames() + _entity_id) % SEARCH_INTERVAL == 0


## Nearest enemy within [param sight], or null. Those who run away only count within [param running].
func find_target(sight: float, ignored: Dictionary[int, bool] = {}, running := INF) -> Health:
	if attack.pours:
		return _combat.find_below(_owner_id, _entity.global_position, sight, muzzle_height)
	if attack.siege:
		return _combat.find_building(_owner_id, _entity.global_position, sight, ignored)
	var found := _combat.find_target(_owner_id, _entity.global_position, sight, ignored, reaches_boats(), running)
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
	if unit and (unit.data.is_boat or unit.aloft) and not reaches_boats():
		return false
	return (attack.projectile_speed > 0.0 or unit == null
			or absf(target.entity.global_position.y - _entity.global_position.y) < ARMS_LENGTH)


## Attacks if ready. Assumes the target is in range.
func strike(target: Health) -> void:
	if cooldown_left > 0.0 or is_raising():
		return
	if _entity is Unit and (_entity as Unit).squad.fight_apart(target):
		warns = false
		cooldown_left = BUSY
		return
	var captain := target.entity as Unit
	warns = _entity is Unit and attack.projectile_speed <= 0.0 and captain != null and captain.led() != null
	if warns:
		_prey = target
		side = _pick_side()
		ward = Swing.ANY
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


## Between two blows, not while they strike: that is when to hit them.
func _hold_up(delta: float) -> void:
	_ward_left -= delta
	var captain := _prey.entity as Unit if is_instance_valid(_prey) and not _prey.is_dead() else null
	if captain == null or is_raising() or _following > 0.0 or not _can_ward() or captain.global_position.distance_to(_entity.global_position) > WARD_REACH:
		ward = Swing.ANY
		return
	warder = (_entity as Unit).squad.closest_to(captain.global_position)
	if ward == Swing.ANY or _ward_left <= 0.0:
		ward = _any_side()
		_ward_left = WARD_TIME


## Beasts and machines have nothing to hold up, and riders have their hands full.
func _can_ward() -> bool:
	var unit := _entity as Unit
	var arm := Arms.find(unit.data.weapon) if unit else null
	return arm != null and arm.attack != null and attack.projectile_speed <= 0.0 and arm.id != &"claws" and not unit.data.is_machine() and not unit.is_riding() and not unit.is_changed()


static func _any_side() -> int:
	return [Swing.Side.LEFT, Swing.Side.RIGHT, Swing.Side.ABOVE].pick_random()


func _pick_side() -> int:
	var arm := Arms.find((_entity as Unit).data.weapon)
	if arm and arm.way == ArmData.Way.THRUST:
		return Swing.Side.THRUST if randf() < 0.65 else Swing.Side.ABOVE
	if arm and arm.thrusts and randf() < 0.2:
		return Swing.Side.THRUST
	return _any_side()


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
	var captain := target.entity as Unit
	if unit and attack.projectile_speed <= 0.0 and captain and captain.led() and captain.squad.alive == 1 and unit.squad.alive > 0:
		multiplier *= DUEL_HARM * minf(unit.squad.alive, CROWD) / unit.squad.alive
	if attack.projectile_speed > 0.0:
		_combat.launch(attack, _entity_id, _owner_id, _entity.global_position + Vector3.UP * muzzle_height + muzzle_ahead, target, multiplier, splash)
	else:
		_combat.hit(attack, _entity_id, target, multiplier)
