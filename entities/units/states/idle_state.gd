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
## Squads this far from their place in a formation go back to it, looking every so many ticks; see [member Unit.spot].
const OUT_OF_PLACE := 1.2
const RETURN_INTERVAL := 45
## Every other try goes round whoever is in the way, by so far to one side and then the other.
const DETOUR := 2.6

var _home: Vector3
var _returning := false
var _tries := 0
var _detour := Vector3.INF


func enter(context: Variant) -> void:
	super(context)
	_home = unit.global_position if unit.spot == Vector3.INF else unit.spot
	_returning = false
	unit.mover.stop()
	unit.health.damaged.connect(_on_damaged)


func exit() -> void:
	unit.health.damaged.disconnect(_on_damaged)


func physics_update(delta: float) -> void:
	if _returning:
		_returning = unit.mover.is_moving()
		if not _returning and _detour != Vector3.INF:
			_detour = Vector3.INF
			_go_home()
		return
	# Pushed out of its place in a formation: back to it, once there is room.
	if unit.spot != Vector3.INF and _target_id == 0 and (Engine.get_physics_frames() + unit.entity_id) % RETURN_INTERVAL == 0:
		if unit.global_position.distance_to(_home) <= OUT_OF_PLACE:
			_tries = 0
		else:
			_tries += 1
			var way := (_home - unit.global_position) * Vector3(1, 0, 1)
			if _tries % 2 == 0 and way.length() > 0.1:
				var side := way.normalized().cross(Vector3.UP) * (DETOUR if _tries % 4 == 0 else -DETOUR)
				_detour = unit.game.navigation.clamp_to_navmesh(unit.global_position + side + way * 0.5)
			_go_home()
			return
	if unit.faces and _target_id == 0 and not unit.mover.is_moving():
		unit.mover.face(unit.global_position + unit.faces, delta)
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
		var beaten := target.entity is Unit and (target.entity as Unit).nerve.routing and pursues() < INF
		if (strayed or beaten) and not unit.attacker.in_range(target):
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
	unit.mover.move_to(_home if _detour == Vector3.INF else _detour)


## Hit from beyond sight: go after the attacker instead of standing there.
func _on_damaged(attacker_id: int) -> void:
	if unit.stance != Unit.Stance.HOLD and unit.data.attack and not unit.data.attack.siege and not _returning and current_target() == null:
		set_target(unit.game.entities.get_health(attacker_id))
