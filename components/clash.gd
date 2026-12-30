class_name Clash
extends RefCounted
## Two squads at each other, for the eye: the front ones step out to a foe of their own, face him and strike in their
## own time, and the rest wait behind, facing the enemy. The squad still fights as one, with one blow and one pool of
## health; see [Squad]. Not against a captain, whose foes fight as [Attacker] says.

## Seconds between looking around again.
const THINK := 0.4
## How far beyond its reach a squad sees whom to step out to.
const LOOK := 2.0
## Share of them who step out; the rest stay in their places.
const FRONT := 0.6
## The furthest anybody steps from their place, in metres.
const OUT := 1.8
## How far apart two who fight stand, besides what the weapon reaches.
const APART := 0.55
## Metres a second when stepping out or back, and radians a second when turning.
const PACE := 1.8
const TURN := 7.0
## Seconds between one blow of somebody and the next, and how long a blow takes: up, then down.
const LEAST_PAUSE := 0.7
const MOST_PAUSE := 1.8
const BLOW := 0.6
const WIND_UP := 0.32
## Metres added to how far away a foe seems for each of us who already fights him, so that they pair off.
const TAKEN := 1.6
## Closer than this to where they want to be, they are there.
const THERE := 0.25


class One:
	## Seen from the middle of the unit: how far from their place, and which way they look compared with it.
	var drift := Vector3.ZERO
	var turn := 0.0
	## Metres a second just now.
	var pace := 0.0
	## Seconds into a blow, or below zero between blows.
	var blow := -1.0
	var pause := 0.0
	var foe := -1
	var wanted := Vector3.ZERO
	var looks := 0.0


var _squad: Squad
var _unit: Unit
var _ones: Array[One] = []
var _think := 0.0
var _enemy: Unit
var _random := RandomNumberGenerator.new()
var _on := false


func setup(squad: Squad, unit: Unit) -> void:
	_squad = squad
	_unit = unit
	_random.seed = unit.entity_id
	for i in squad.size:
		var one := One.new()
		one.pause = _random.randf_range(0.0, MOST_PAUSE)
		_ones.append(one)


## Whether anybody is out of their place or in the middle of a blow.
func is_on() -> bool:
	return _on


func of(index: int) -> One:
	return _ones[index] if index < _ones.size() else null


## Moves everyone on. Returns whether anybody is out of their place.
func update(delta: float) -> bool:
	_think -= delta
	if _think <= 0.0:
		_think = THINK
		_look_around()
	var anybody := false
	for i in _squad.alive:
		var one := _ones[i]
		var was := one.drift
		one.drift = one.drift.move_toward(one.wanted, PACE * delta)
		one.pace = was.distance_to(one.drift) / maxf(delta, 0.0001)
		one.turn = rotate_toward(one.turn, one.looks, TURN * delta)
		if one.foe >= 0 and one.drift.distance_to(one.wanted) < THERE:
			_strike(one, delta)
		elif one.blow >= 0.0:
			_strike(one, delta) # A blow once begun goes on.
		anybody = anybody or one.drift.length() > 0.02 or absf(one.turn) > 0.02 or one.blow >= 0.0
	_on = anybody or _enemy != null
	return _on


func _strike(one: One, delta: float) -> void:
	if one.blow >= 0.0:
		one.blow += delta
		if one.blow >= BLOW:
			one.blow = -1.0
			one.pause = _random.randf_range(LEAST_PAUSE, MOST_PAUSE)
		return
	one.pause -= delta
	if one.pause <= 0.0:
		one.blow = 0.0


## How far the weapon is up for a blow, from 0 to 1, and below zero as it comes down, as [Squad] draws it.
func raised(index: int) -> float:
	var one := of(index)
	if one == null or one.blow < 0.0:
		return 0.0
	# Up slowly, down fast.
	var up := smoothstep(0.0, WIND_UP * 0.75, one.blow) * (1.0 - 1.4 * smoothstep(WIND_UP * 0.75, WIND_UP * 1.15, one.blow))
	return up * (1.0 - smoothstep(BLOW * 0.75, BLOW, one.blow))


## Whom to fight: the nearest squad of the enemy at hand, and for each of the front ones a foe of their own.
func _look_around() -> void:
	_enemy = _find_enemy()
	if _enemy == null:
		for one in _ones:
			one.wanted = Vector3.ZERO
			one.looks = 0.0
			one.foe = -1
		return
	var middle := _enemy.global_position
	var order: Array[int] = []
	for i in _squad.alive:
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		return _squad.stands_at(a).distance_squared_to(middle) < _squad.stands_at(b).distance_squared_to(middle))
	var front := ceili(_squad.alive * FRONT)
	var fought := PackedInt32Array()
	fought.resize(_enemy.squad.alive)
	var gap := APART + _unit.attacker.reach
	var unit_turn := _unit.global_rotation.y
	for rank in order.size():
		var i := order[rank]
		var one := _ones[i]
		var at := _squad.stands_at(i)
		var foe := -1
		if rank < front:
			var best := INF
			for j in _enemy.squad.alive:
				var far := _enemy.squad.stands_at(j).distance_to(at) + TAKEN * fought[j]
				if far < best:
					best = far
					foe = j
		one.foe = foe
		var towards := middle
		if foe >= 0:
			fought[foe] += 1
			towards = _enemy.squad.stands_at(foe)
			var away := (at - towards) * Vector3(1, 0, 1)
			var spot := towards + (away.normalized() if away.length() > 0.05 else Vector3.BACK) * gap
			one.wanted = (_squad.to_local_of_unit(spot) - _squad.place_of(i)) * Vector3(1, 0, 1)
			one.wanted = one.wanted.limit_length(OUT)
		else:
			one.wanted = Vector3.ZERO
		var look := (towards - at) * Vector3(1, 0, 1)
		one.looks = angle_difference(unit_turn, atan2(-look.x, -look.z)) if look.length() > 0.05 else 0.0


## The nearest enemy squad within reach and a little more, while this one fights; never a captain.
func _find_enemy() -> Unit:
	if _unit.led() or not _squad.is_fighting() or _unit.attacker.attack == null or _unit.attacker.attack.projectile_speed > 0.0:
		return null
	var best: Unit = null
	var closest := INF
	var reach := _unit.attacker.full_reach() + _unit.data.radius + LOOK
	for other in _unit.game.combat.units_near(_unit.global_position, reach + 3.0):
		if not _unit.game.combat.are_enemies(_unit.owner_id, other.owner_id) or other.led() or other.data.is_boat:
			continue
		if other.squad.alive == 0 or other.health.is_dead() or not _unit.attacker.can_touch(other.health):
			continue
		var far := other.global_position.distance_to(_unit.global_position) - other.data.radius
		if far < reach and far < closest:
			closest = far
			best = other
	return best
