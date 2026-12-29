class_name LedState
extends UnitState
## Somebody walks around as the first soldier of this unit and tells it where to go and when to strike.
## The others keep close and fight whoever comes within reach. See [LeadCommand] and [Captain].

## Share of its speed for those who don't run, and for those behind a raised weapon.
const WALK := 0.68
const GUARDED := 0.45
## How many soldiers' worth of harm a full blow of the captain does, and the least and most that the swing makes of it.
const WORTH := 3
const WEAKEST := 0.5
const STRONGEST := 1.5
## Shots led by hand fly faster than those that find their target by themselves.
const SHOT_SPEED := 1.6
## Share of the harm from the front that raising a weapon averts, and what a shield adds.
const GUARD: Dictionary[AttackData.Kind, float] = {
	AttackData.Kind.BLADE: 0.55, AttackData.Kind.ARROW: 0.15, AttackData.Kind.MAGIC: 0.15, AttackData.Kind.CRUSHING: 0.3,
}
const SHIELD := 0.3
## Whoever strikes at a weapon raised no longer ago than this is thrown off for a moment.
const PARRY_TIME := 0.3
const THROWN_OFF := 0.9
## Cosine of how far to the side one can still ward off a blow.
const FRONT := 0.35
## Arrows are refilled this close to a keep, a wall or a camp.
const STORE_REACH := 7.0
const REFILL_INTERVAL := 6
## Room that trunks and others take up.
const TRUNK := 0.5
const ELBOW_ROOM := 0.35

var _direction := Vector3.ZERO
var _yaw := 0.0
var _runs := false
var _guards := false
var _guarding := 0.0
## Until the others strike again.
var _rest := 0.0


func enter(_context: Variant) -> void:
	_direction = Vector3.ZERO
	_yaw = unit.rotation.y
	_guards = false
	unit.mover.stop()
	unit.mover.steered = true
	unit.squad.form(Ability.Formation.TRAIL)


func exit() -> void:
	unit.mover.steered = false
	unit.mover.steering = Vector3.ZERO
	unit.squad.form(unit.active.formation if unit.active else Ability.Formation.RING)


## What the captain is up to; [param direction] is on the ground, and no longer than 1.
func steer(direction: Vector3, yaw: float, runs: bool, guards: bool) -> void:
	_direction = (direction * Vector3(1, 0, 1)).limit_length(1.0)
	_yaw = yaw
	_runs = runs
	if guards != _guards:
		_guards = guards
		_guarding = 0.0


func is_guarding() -> bool:
	return _guards


## Whether the others are at it.
func is_fighting() -> bool:
	return _rest > 0.0


func physics_update(delta: float) -> void:
	_guarding += delta
	unit.rotation.y = _yaw
	var pace := GUARDED if _guards else 1.0 if _runs else WALK
	unit.mover.steering = _around_obstacles(_direction) * pace
	_rest = maxf(_rest - delta, 0.0)
	if not unit.sneaking and _rest <= 0.0 and unit.squad.alive > 1:
		_let_others_strike()
	if (Engine.get_physics_frames() + unit.entity_id) % REFILL_INTERVAL == 0 and unit.arrows < Unit.QUIVER and _near_a_store():
		unit.arrows += 1


## A blow or a shot in that direction. [param power] is how far it was drawn, from 0 to 1.
func strike(yaw: float, pitch: float, power: float) -> void:
	var attacker := unit.attacker
	var attack := attacker.attack
	if attacker.cooldown_left > 0.0 or _guards:
		return
	_yaw = yaw
	unit.rotation.y = yaw
	var direction := Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3.FORWARD
	var eyes := unit.global_position + Vector3.UP * unit.eye_height()
	var strength := clampf(power, 0.0, 1.0)
	var harm := attacker.damage_multiplier * float(mini(WORTH, unit.squad.size)) / unit.squad.alive * lerpf(WEAKEST, STRONGEST, strength)
	if attack.projectile_speed > 0.0:
		if attack.kind == AttackData.Kind.ARROW:
			if unit.arrows <= 0:
				EventBus.notice.emit(unit.owner_id, "No arrows left. Refill at a keep, a wall or a camp")
				return
			unit.arrows -= 1
		attacker.cooldown_left = attack.cooldown / attacker.rate * 0.5
		var speed := attack.projectile_speed * SHOT_SPEED * lerpf(0.5, 1.0, strength)
		unit.game.combat.shoot(attack, unit, eyes + direction * 0.4, direction * speed, harm * unit.take_surprise(null))
		return
	attacker.cooldown_left = attack.cooldown / attacker.rate * 0.6
	var target := unit.game.combat.find_ahead(unit, eyes, direction, attacker.reach + unit.data.radius + 0.7)
	if target:
		unit.game.combat.hit(attack, unit.entity_id, target, harm * unit.take_impact(target) * unit.take_surprise(target))


## Share of such harm that gets through, coming from [param from]. Throws off whoever strikes too early.
func let_through(kind: AttackData.Kind, from: Unit) -> float:
	if not _guards or from == null:
		return 1.0
	var towards := ((from.global_position - unit.global_position) * Vector3(1, 0, 1)).normalized()
	if towards.dot(-unit.global_basis.z) < FRONT:
		return 1.0
	if _guarding < PARRY_TIME and kind == AttackData.Kind.BLADE:
		from.attacker.cooldown_left += THROWN_OFF
		unit.game.combat.parried.emit(unit)
		return 0.0
	return 1.0 - GUARD[kind] - (SHIELD if unit.data.has_shield else 0.0)


func _let_others_strike() -> void:
	var attacker := unit.attacker
	if not attacker.may_search():
		return
	var target := attacker.find_target(attacker.full_reach() + unit.data.radius + 0.5)
	if target == null or not attacker.can_touch(target) or not unit.game.fog.is_known(unit.owner_id, target):
		return
	_rest = attacker.attack.cooldown / attacker.rate
	var harm := attacker.damage_multiplier * (unit.squad.alive - 1) / unit.squad.alive
	if attacker.attack.projectile_speed > 0.0:
		unit.game.combat.launch(attacker.attack, unit.entity_id, unit.owner_id,
				unit.global_position + Vector3.UP * attacker.muzzle_height, target, harm, attacker.splash)
	else:
		unit.game.combat.hit(attacker.attack, unit.entity_id, target, harm)


func _near_a_store() -> bool:
	for building in unit.game.entities.all_buildings():
		if (building.owner_id == unit.owner_id and building.is_complete()
				and (building.data.is_base or building.data.is_wall or building.data.is_camp or building.data.walkway > 0.0)
				and building.distance_to(unit.global_position) < STORE_REACH):
			return true
	return false


## Slides along trunks and enemies instead of walking through them.
func _around_obstacles(direction: Vector3) -> Vector3:
	if direction == Vector3.ZERO:
		return direction
	var at := unit.global_position
	var cell := Vector2i((Vector2(at.x, at.z) / PlacementSystem.CELL).floor())
	for y in range(-1, 2):
		for x in range(-1, 2):
			if unit.game.forest.has_tree(cell + Vector2i(x, y)):
				direction = _slide(direction, unit.game.forest.position_of(cell + Vector2i(x, y)), TRUNK)
	for other in unit.game.combat.units_near(at, 3.0):
		if other.owner_id != unit.owner_id and absf(other.global_position.y - at.y) < Attacker.ARMS_LENGTH:
			direction = _slide(direction, other.global_position, other.data.radius + ELBOW_ROOM)
	return direction


func _slide(direction: Vector3, obstacle: Vector3, room: float) -> Vector3:
	var towards := (obstacle - unit.global_position) * Vector3(1, 0, 1)
	if towards.length() > room or towards.length() < 0.01:
		return direction
	towards = towards.normalized()
	return direction - towards * maxf(direction.dot(towards), 0.0)
