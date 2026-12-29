extends CombatState
## Fight whatever comes close, then go back. How close, and how far to chase it, is up to
## the unit's stance. Healers look for someone to tend instead.

## How far a unit will be drawn from where it was standing, by stance.
const LEASH: Dictionary[Unit.Stance, float] = {
	Unit.Stance.AGGRESSIVE: 40.0, Unit.Stance.DEFENSIVE: 14.0, Unit.Stance.HOLD: 0.0,
}
## Aggressive units notice enemies from this much further away.
const EAGERNESS := 1.7
## How far healers go to a patient, and the ticks between looking for one.
const TEND_RADIUS := 14.0
const TEND_INTERVAL := 15
## How many enemies below the wall guards pass over before they look at each again.
const GUARD_MEMORY := 12

var _home: Vector3
var _returning := false


func enter(context: Variant) -> void:
	super(context)
	_home = unit.global_position
	_returning = false
	unit.mover.stop()
	unit.health.damaged.connect(_on_damaged)


func exit() -> void:
	unit.health.damaged.disconnect(_on_damaged)


func physics_update(delta: float) -> void:
	if _returning:
		_returning = unit.mover.is_moving()
		return
	if unit.data.heal_power > 0.0:
		_tend()
		return
	if unit.sneaking and _target_id == 0:
		return # Lets them pass, until told or found.
	var on_wall := unit.game.combat.is_on_wall(unit.global_position)
	var shoots := unit.attacker.attack != null and unit.attacker.attack.projectile_speed > 0.0
	if unit.stance == Unit.Stance.HOLD or (on_wall and shoots):
		_hold(delta)
		return
	search(maxf(unit.data.sight * (EAGERNESS if unit.stance == Unit.Stance.AGGRESSIVE else 1.0), unit.attacker.reach))
	var target := current_target()
	if target and on_wall and not unit.game.combat.is_on_wall(target.entity.global_position):
		# Guards don't leave the wall for those below, but look again, for someone may climb it.
		if _ignored.size() >= GUARD_MEMORY:
			_ignored.clear()
		ignore_target()
	elif target:
		var strayed := unit.global_position.distance_to(_home) > LEASH[unit.stance]
		if strayed and not unit.attacker.in_range(target):
			_go_home()
		elif not fight(target, delta):
			ignore_target()
	elif _target_id != 0:
		_go_home()


## Hits what is in range without taking a step.
func _hold(delta: float) -> void:
	if unit.mover.is_moving():
		unit.mover.stop() # Told to while chasing.
	search(unit.attacker.full_reach() + unit.data.radius)
	var target := current_target()
	if target and unit.attacker.in_range(target):
		fight(target, delta)
	elif _target_id != 0:
		set_target(null)


func _tend() -> void:
	if unit.stance == Unit.Stance.HOLD or (Engine.get_physics_frames() + unit.entity_id) % TEND_INTERVAL != 0:
		return
	var patient := unit.game.recovery.find_patient(unit, TEND_RADIUS)
	if patient and unit.global_position.distance_to(_home) <= LEASH[unit.stance]:
		if unit.global_position.distance_to(patient.global_position) > unit.data.heal_reach * 0.8:
			unit.mover.move_to(patient.global_position)
		else:
			unit.mover.stop()
	elif unit.global_position.distance_to(_home) > 2.0:
		_go_home()


func _go_home() -> void:
	set_target(null)
	_returning = true
	unit.mover.move_to(_home)


## Hit from beyond sight: go after the attacker instead of standing there.
func _on_damaged(attacker_id: int) -> void:
	if unit.stance != Unit.Stance.HOLD and unit.data.attack and not unit.data.attack.siege and not _returning and current_target() == null:
		set_target(unit.game.entities.get_health(attacker_id))
