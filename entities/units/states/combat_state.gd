class_name CombatState
extends UnitState
## Shared by every state that can fight: pick a target, chase it, hit it.

const CHASE_INTERVAL := 0.3
## Give up on a target with no path to it after this long.
const UNREACHABLE_TIME := 1.0
## How far to look for a building to break through when walled off.
const BREACH_RADIUS := 8.0

var _target_id := 0
## Enemies found to be unreachable, skipped until this state is entered again.
var _ignored: Dictionary[int, bool] = {}
var _goal := Vector3.INF
var _chase_timer := 0.0
var _unreachable_time := 0.0


func enter(_context: Variant) -> void:
	_ignored.clear()
	set_target(null)


func set_target(target: Health) -> void:
	_target_id = target.entity_id if target else 0
	_goal = Vector3.INF
	_chase_timer = 0.0
	_unreachable_time = 0.0


## Null when there is none, or it is gone or lost in the fog.
func current_target() -> Health:
	return _find(_target_id)


func _find(id: int) -> Health:
	var health := unit.game.entities.get_health(id)
	return health if health and not health.sealed and unit.game.diplomacy.are_enemies(unit.owner_id, health.owner_id) and unit.game.fog.is_known(unit.owner_id, health) else null


## Looks for something to fight, or something closer than a target still being chased.
func search(radius := maxf(unit.data.sight, unit.attacker.full_reach())) -> void:
	if not unit.attacker.may_search():
		return
	var current := current_target()
	if current and unit.attacker.in_range(current):
		return
	var found := unit.attacker.find_target(radius, _ignored)
	if found and found.entity_id != _target_id:
		set_target(found)


## Chases and hits [param target]. Returns false once it turns out to be unreachable.
func fight(target: Health, delta: float) -> bool:
	var mover := unit.mover
	var other := target.entity as Unit
	if other and other.data.is_boat and not unit.attacker.reaches_boats():
		return false
	if unit.attacker.is_raising(): # Nobody can change his mind halfway.
		mover.stop()
		mover.face(target.entity.global_position, delta)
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
