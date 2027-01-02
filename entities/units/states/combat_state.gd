class_name CombatState
extends UnitState
## Shared by every state that can fight: pick a target, chase it, hit it.

const CHASE_INTERVAL := 0.3
## Give up on a target with no path to it after this long.
const UNREACHABLE_TIME := 1.0
## How far to look for a building to break through when walled off.
const BREACH_RADIUS := 8.0
## Against a captain, between blows: how far beyond their reach they keep, and further when badly hurt (below this
## share of their health, when they also bide their time twice as long); how fast they step back after a blow, for how
## long, and how fast they circle, turning the other way every so many seconds.
const KEEP := 0.45
const WARY_KEEP := 1.6
const WARY := 0.3
## How many times longer they bide their time between blows when badly hurt.
const WARY_BIDING := 3.0
const BACK_PACE := 0.55
const BACK_TIME := 0.35
const CIRCLE_PACE := 0.35
const LEAST_TURN := 1.2
const MOST_TURN := 2.8
## They watch a captain this far beyond where they could strike, and only chase further off. They step in again this
## many seconds before they are ready.
const WATCHED := 2.5
const STEP_IN := 0.25
## After each blow they bide their time for a while before the next, rather than strike as soon as they could.
const LEAST_BIDING := 0.3
const MOST_BIDING := 0.9

var _target_id := 0
## Enemies found to be unreachable, skipped until this state is entered again.
var _ignored: Dictionary[int, bool] = {}
var _goal := Vector3.INF
var _chase_timer := 0.0
var _unreachable_time := 0.0
## Footwork against a captain: seconds left of stepping back, which way round they go and for how much longer.
var _backing := 0.0
var _round := 1.0
var _round_left := 0.0
var _was_raising := false
var _biding := 0.0


func enter(_context: Variant) -> void:
	_ignored.clear()
	set_target(null)


func set_target(target: Health) -> void:
	_target_id = target.entity_id if target else 0
	unit.quarry = _target_id
	_backing = 0.0
	_biding = 0.0
	_was_raising = false
	_goal = Vector3.INF
	_chase_timer = 0.0
	_unreachable_time = 0.0


## Null when there is none, or it is gone or lost in the fog.
func current_target() -> Health:
	return _find(_target_id)


func _find(id: int) -> Health:
	var health := unit.game.entities.get_health(id)
	return health if health and not health.sealed and unit.game.diplomacy.are_enemies(unit.owner_id, health.owner_id) and unit.game.fog.is_known(unit.owner_id, health) else null


## How far off those who run away are still worth going after: out of reach they get away, unless this squad is aggressive.
func pursues() -> float:
	return INF if unit.stance == Unit.Stance.AGGRESSIVE else unit.attacker.full_reach() + unit.data.radius


## Looks for something to fight, or something closer than a target still being chased.
func search(radius := maxf(unit.data.sight, unit.attacker.full_reach())) -> void:
	if not unit.attacker.may_search():
		return
	var current := current_target()
	if current and unit.attacker.in_range(current):
		return
	var found := unit.attacker.find_target(radius, _ignored, pursues())
	if found and found.entity_id != _target_id:
		set_target(found)


## Chases and hits [param target]. Returns false once it turns out to be unreachable.
func fight(target: Health, delta: float) -> bool:
	var mover := unit.mover
	var other := target.entity as Unit
	if other and (other.data.is_boat or other.aloft) and not unit.attacker.reaches_boats():
		return false
	if unit.attacker.is_raising(): # Nobody can change his mind halfway.
		mover.stop()
		mover.face(target.entity.global_position, delta)
		_was_raising = true
		return true
	if _was_raising:
		_was_raising = false
		_backing = BACK_TIME
		_biding = randf_range(LEAST_BIDING, MOST_BIDING) * (WARY_BIDING if unit.health.fraction() < WARY else 1.0)
	if other and _footwork(other, target, delta):
		return true
	if unit.attacker.in_range(target):
		mover.stop()
		mover.face(target.entity.global_position, delta)
		unit.attacker.strike(target)
		_unreachable_time = 0.0
		return true

	_chase_timer -= delta
	var goal := target.approach_point(unit.global_position, unit.data.radius + 0.2)
	if _chase_timer <= 0.0 and (not mover.is_moving() or goal.distance_to(_goal) > 1.0):
		mover.move_to(goal)
		_goal = goal
		_chase_timer = CHASE_INTERVAL
	# Being stuck in a crowd around the target is fine; having no path to it is not.
	var tolerance := unit.attacker.reach + unit.data.radius * 2 + 1.0
	if mover.has_path():
		var below := target.entity is Unit and not unit.attacker.can_touch(target) and not mover.path_ends_level(goal)
		if mover.path_ends_near(goal, tolerance) and not below:
			_unreachable_time = 0.0
		elif not mover.is_moving():
			_unreachable_time += delta
	return _unreachable_time < UNREACHABLE_TIME


## Whether they fight that one with footwork: a captain on foot and alone, not with a squad around, and they with a
## weapon in hand, free to move.
func _duels(other: Unit) -> bool:
	return (other.led() != null and other.squad.alive == 1 and unit.stance != Unit.Stance.HOLD and not other.is_riding() and not other.led().is_serving() and unit.attacker.attack.projectile_speed <= 0.0
			and not unit.data.is_machine() and not unit.is_riding() and not unit.data.is_boat and unit.attacker.can_touch(other.health))


## Between blows against a captain: a step back after striking or from a strong blow, then round them at the edge of
## reach, further off when badly hurt, and in again when ready. Returns whether that is what they do now.
func _footwork(other: Unit, target: Health, delta: float) -> bool:
	if not _duels(other):
		return false
	var attacker := unit.attacker
	var gap := target.distance_to(unit.global_position) - unit.data.radius - attacker.full_reach()
	if gap > WATCHED:
		return false
	var away := (unit.global_position - other.global_position) * Vector3(1, 0, 1)
	if away.length() < 0.05:
		return false
	away = away.normalized()
	var mover := unit.mover
	_backing = maxf(_backing - delta, 0.0)
	_biding = maxf(_biding - delta, 0.0)
	if _backing > 0.0 or attacker.shying > 0.0:
		mover.shuffle(away * BACK_PACE, other.global_position)
		return true
	var wary := unit.health.fraction() < WARY
	if attacker.cooldown_left <= STEP_IN and _biding <= 0.0:
		if gap <= 0.0:
			return false # Within reach: strike.
		mover.shuffle(-away, other.global_position)
		return true
	_round_left -= delta
	if _round_left <= 0.0:
		_round = -_round if randf() < 0.6 else _round
		_round_left = randf_range(LEAST_TURN, MOST_TURN)
	var keep := WARY_KEEP if wary else KEEP
	var out := clampf((keep - gap) * 1.5, -1.0, 1.0)
	mover.shuffle((away.cross(Vector3.UP) * _round + away * out).limit_length(1.0) * CIRCLE_PACE, other.global_position)
	return true


## Turns on the nearest building in the way, walls included. Returns whether there is one.
func breach() -> bool:
	if unit.game.climbs.has_way(unit): # Over it rather than through it.
		set_target(null)
		return true
	var wall := unit.game.combat.find_building(
			unit.owner_id, unit.global_position, BREACH_RADIUS, _ignored, true)
	if wall:
		set_target(wall)
	return wall != null


func ignore_target() -> void:
	_ignored[_target_id] = true
	set_target(null)
