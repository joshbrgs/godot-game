class_name Clash
extends RefCounted
## Two squads at each other, for the eye: they stand in two ranks facing the enemy, the front rank steps out to a foe
## each, faces him and strikes in its own time, and the rear rank waits behind. A shield wall holds its rank instead. The squad still fights as one, with one blow and one pool of
## health; see [Squad]. Not against a captain, whose foes fight as [Attacker] says.

## Seconds between looking around again.
const THINK := 0.4
## How far beyond its reach a squad sees whom to step out to.
const LOOK := 2.0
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
## How much closer together a shield wall stands, side by side.
const TIGHT := 0.75
## Metres added to how far away a foe seems for each of us who already fights him, so that they pair off.
const TAKEN := 1.6
## Closer than this to where they want to be, they are there.
const THERE := 0.25
## How far somebody gives ground when struck, in metres, a shield wall less; and metres a second to win it back.
const GIVE := 0.45
const WALL_GIVES := 0.4
const REGAIN := 0.6
## A flinch this much harder than the last one is a new blow.
const NEW_BLOW := 0.3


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
	## Ground given to blows, seen from the middle of the unit, which they win back slowly.
	var given := Vector3.ZERO
	var flinch := 0.0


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
		one.given = one.given.move_toward(Vector3.ZERO, REGAIN * delta)
		if one.foe >= 0 and one.drift.distance_to(one.wanted) < THERE:
			_strike(one, delta)
		elif one.blow >= 0.0:
			_strike(one, delta) # A blow once begun goes on.
		anybody = anybody or one.given.length() > 0.02 or one.drift.length() > 0.02 or absf(one.turn) > 0.02 or one.blow >= 0.0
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


## That one is struck and gives ground, [param way] as he bends, seen from the middle of the unit; see
## [method Squad.show_flinch].
func shove(index: int, strength: float, way: Vector3) -> void:
	var one := of(index)
	if one == null:
		return
	if strength > one.flinch + NEW_BLOW and way.length() > 0.01:
		var back := Vector3(way.x, 0, way.z).normalized()
		one.given = (one.given + back * GIVE * (WALL_GIVES if _squad.braces() else 1.0)).limit_length(GIVE * 1.5)
	one.flinch = strength


## How far the weapon is up for a blow, from 0 to 1, and below zero as it comes down, as [Squad] draws it.
func raised(index: int) -> float:
	var one := of(index)
	if one == null or one.blow < 0.0:
		return 0.0
	# Up slowly, down fast.
	var up := smoothstep(0.0, WIND_UP * 0.75, one.blow) * (1.0 - 1.4 * smoothstep(WIND_UP * 0.75, WIND_UP * 1.15, one.blow))
	return up * (1.0 - smoothstep(BLOW * 0.75, BLOW, one.blow))


## Whom to fight: the nearest squad of the enemy at hand. They stand in two ranks facing it; each of the front rank
## steps out to a foe of their own, or in a shield wall stays in it, shoulder to shoulder, and the rear rank waits.
func _look_around() -> void:
	_enemy = _find_enemy()
	if _enemy == null:
		for one in _ones:
			one.wanted = Vector3.ZERO
			one.looks = 0.0
			one.foe = -1
		return
	var middle := _enemy.global_position
	var unit_turn := _unit.global_rotation.y
	var ahead := _squad.to_local_of_unit(middle) * Vector3(1, 0, 1)
	var facing := Basis(Vector3.UP, atan2(-ahead.x, -ahead.z)) if ahead.length() > 0.05 else Basis.IDENTITY
	var walled := _squad.braces()
	var front := _squad.front_rank()
	var fought := PackedInt32Array()
	fought.resize(_enemy.squad.alive)
	var gap := APART + _unit.attacker.reach
	for i in _squad.alive:
		var one := _ones[i]
		var spot := _squad.rank_spot(i) * (Vector3(TIGHT, 1, 1) if walled else Vector3.ONE)
		var rank := facing * spot - _squad.place_of(i)
		one.wanted = rank
		one.foe = -1
		var at := _squad.to_global_of_unit(facing * spot)
		var towards := middle
		if i < front:
			var best := INF
			for j in _enemy.squad.alive:
				var far := _enemy.squad.stands_at(j).distance_to(at) + TAKEN * fought[j]
				if far < best:
					best = far
					one.foe = j
		if one.foe >= 0:
			fought[one.foe] += 1
			towards = _enemy.squad.stands_at(one.foe)
			if not walled:
				var away := (at - towards) * Vector3(1, 0, 1)
				var close := towards + (away.normalized() if away.length() > 0.05 else Vector3.BACK) * gap
				var step := ((_squad.to_local_of_unit(close) - _squad.place_of(i)) * Vector3(1, 0, 1) - rank).limit_length(OUT)
				one.wanted = rank + step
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
