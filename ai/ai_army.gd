class_name AiArmy
extends RefCounted
## Runs the fighting units: gather at a rally point, defend the base, and attack in
## waves that travel together, retreating when badly outmatched.

const DEFEND_RADIUS := 20.0
## An attack force this close to home turns back to help defend.
const RECALL_RADIUS := 45.0
## Length of each leg of an advance. Fast units wait at its end for slow ones.
const LEG := 16.0
const SKIRMISH_RADIUS := 20.0

var under_attack := false

var _ai: AiPlayer
var _force: Dictionary[int, bool] = {}
var _target_id := 0
var _waves := 0
## Where the force is looking for something to attack.
var _search_goal := Vector3.INF
## Where each unit was last sent, to avoid repeating orders.
var _sent: Dictionary[int, Vector3] = {}


func _init(ai: AiPlayer) -> void:
	_ai = ai


func is_attacking() -> bool:
	return not _force.is_empty()


func waves_launched() -> int:
	return _waves


func think() -> void:
	if _ai.home() == null:
		return
	var soldiers := _ai.units().filter(func(u: Unit) -> bool: return u.data.attack != null)
	_ai.scout.think(soldiers)
	soldiers = soldiers.filter(func(u: Unit) -> bool: return not _ai.scout.is_scout(u))
	var force := soldiers.filter(func(u: Unit) -> bool: return _force.has(u.entity_id))
	var reserve := soldiers.filter(func(u: Unit) -> bool: return not _force.has(u.entity_id))
	_forget_dead(soldiers)

	var threat: Variant = _find_threat()
	under_attack = threat != null
	if threat != null:
		if force and AiPlayer.flat_distance(_center(force), threat) < RECALL_RADIUS:
			reserve.append_array(force)
			force.clear()
			_force.clear()
		_send(reserve, threat)
	else:
		_gather(reserve)
		if force.is_empty() and _is_ready_to_attack(reserve):
			_launch(reserve)
			force = reserve
	if force:
		_advance(force)


func save_state() -> Dictionary:
	return {force = _force.keys(), target = _target_id, waves = _waves, goal = _search_goal, sent = _sent}


func load_state(state: Dictionary) -> void:
	for id: int in state.force:
		_force[id] = true
	_target_id = state.target
	_waves = state.waves
	_search_goal = state.goal
	_sent.assign(state.sent)


func _is_ready_to_attack(reserve: Array[Unit]) -> bool:
	if _ai.time < _ai.attack_time():
		return false
	var economy := _ai.game.economy
	var population := economy.population(_ai.player_id)
	var wanted := _ai.first_attack_strength + _waves * _ai.attack_growth
	return AiPlayer.strength(reserve) >= wanted or population >= EconomySystem.POPULATION_LIMIT - 2


func _launch(units: Array[Unit]) -> void:
	_waves += 1
	_search_goal = Vector3.INF
	_target_id = 0
	for unit in units:
		_force[unit.entity_id] = true


func _advance(force: Array[Unit]) -> void:
	var center := _center(force)
	var ours := AiPlayer.strength(force)
	var theirs := _ai.intel.strength_near(center, SKIRMISH_RADIUS)
	if theirs > ours * 2.0:
		_force.clear()
		_send(force, _rally_point(), false)
		return

	var target := _ai.game.fog.recall_building(_ai.player_id, _target_id)
	if target == null:
		target = _pick_target(center, ours)
	# Without anything to attack, go and look for it.
	_target_id = target.entity_id if target else 0
	if target == null and (_search_goal == Vector3.INF or _ai.game.fog.can_see(_ai.player_id, _search_goal)):
		_search_goal = _ai.scout.next_point(center)
	_send(force, _next_leg(center, target.position if target else _search_goal))


## The way to the goal, but no further than one leg ahead of the group's centre.
func _next_leg(center: Vector3, goal: Vector3) -> Vector3:
	var navigation := _ai.game.navigation
	var path := navigation.find_path(navigation.closest_point(center), goal)
	var left := LEG
	for i in range(1, path.size()):
		var length := path[i - 1].distance_to(path[i])
		if length >= left:
			return path[i - 1].lerp(path[i], left / length)
		left -= length
	return goal


## Exposed income first; the keep once we clearly have the upper hand.
func _pick_target(from: Vector3, ours: float) -> BuildingSighting:
	var dominant := ours > _ai.intel.strength() * 1.3
	var best: BuildingSighting = null
	var best_score := -INF
	for building in _ai.intel.buildings():
		var score := 10.0
		if building.data.is_base:
			score = 80.0 if dominant else 20.0
		elif building.data.income > 0.0:
			score = 30.0
		score -= building.distance_to(from) / 5.0
		score -= _ai.intel.strength_near(building.position, SKIRMISH_RADIUS) / 40.0
		if score > best_score:
			best = building
			best_score = score
	return best


## Position of the enemies nearest to one of our buildings, or null.
func _find_threat() -> Variant:
	var best: Variant = null
	var best_distance := DEFEND_RADIUS
	var buildings := _ai.buildings()
	for enemy in _ai.intel.visible_units():
		if enemy.data.attack == null:
			continue
		for building in buildings:
			var distance := building.distance_to(enemy.global_position)
			if distance < best_distance:
				best = enemy.global_position
				best_distance = distance
	return best


func _gather(units: Array[Unit]) -> void:
	var rally := _rally_point()
	_send(units, rally)
	for building in _ai.buildings():
		if (building.is_complete() and building.trainable() and not building.data.is_base
				and AiPlayer.flat_distance(building.producer.rally, rally) > 3.0):
			_ai.submit(RallyCommand.new(_ai.player_id, building.entity_id, rally))


## In front of the keep, towards the enemy, or the middle of the map until we find them.
func _rally_point() -> Vector3:
	var home := _ai.home()
	var enemy := _ai.intel.enemy_home()
	var towards := enemy.position if enemy else Vector3.ZERO
	var direction := ((towards - home.global_position) * Vector3(1, 0, 1)).normalized()
	return _ai.game.navigation.closest_point(home.global_position + direction * 14.0)


## Orders units that aren't already on their way to, or at, [param point].
func _send(units: Array[Unit], point: Vector3, aggressive := true) -> void:
	var ids := PackedInt32Array()
	for unit in units:
		var changed: bool = not _sent.has(unit.entity_id) or AiPlayer.flat_distance(_sent[unit.entity_id], point) > 6.0
		var strayed := unit.is_idle() and AiPlayer.flat_distance(unit.global_position, point) > 12.0
		if changed or strayed:
			ids.append(unit.entity_id)
			_sent[unit.entity_id] = point
	if ids:
		_ai.submit(MoveCommand.new(_ai.player_id, ids, point, false, aggressive))


func _forget_dead(soldiers: Array[Unit]) -> void:
	var alive: Dictionary[int, bool] = {}
	for unit in soldiers:
		alive[unit.entity_id] = true
	for id: int in _force.keys():
		if not alive.has(id):
			_force.erase(id)
	for id: int in _sent.keys():
		if not alive.has(id):
			_sent.erase(id)


func _center(units: Array[Unit]) -> Vector3:
	var total := Vector3.ZERO
	for unit in units:
		total += unit.global_position
	return total / units.size()
