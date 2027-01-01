class_name Companions
extends RefCounted
## The others of a squad whose captain somebody plays in person. Each one walks, looks around and fights for themselves:
## they keep near their captain, but don't turn when the captain does, wander off a little when there is nothing to do,
## pick their own enemies, and speak up. [LedState] keeps them going, and [Squad] draws them.

enum Doing { FOLLOW, IDLE, STROLL, CHAT, FIGHT }

## Who looks out for enemies how far around the captain, and how far away from the captain they let go of one.
const WATCH := 11.0
const LEASH := 13.0
## The same for a while after a call to charge.
const CHARGE_WATCH := 24.0
const CHARGE_TIME := 14.0
## Those told to wait come along anyway from here on.
const HOLD_LEASH := 30.0
## Whoever has fallen this far behind catches up unseen.
const LOST := 28.0
## The captain was put somewhere else, rather than walking there.
const JUMP := 7.0
## Where each one likes to walk, in degrees from straight ahead, and how far away.
const PLACES: Array[Vector2] = [Vector2(38, 3.3), Vector2(-44, 3.6), Vector2(118, 3.0), Vector2(-124, 2.7), Vector2(172, 3.3),
	Vector2(-90, 4.4), Vector2(88, 4.5), Vector2(-152, 4.7), Vector2(146, 4.9), Vector2(-178, 5.6), Vector2(124, 6.1)]
## Metres between them where they go in single file.
const FILE := 1.15
const CRUMB := 0.8
const CRUMBS := 40
## This close is close enough, and this far is too far, once they stand.
const ARRIVED := 0.35
const STIR := 1.5
const ELBOWS := 0.75
## The captain needs more room, so that nobody stands in the way.
const CAPTAINS_ROOM := 1.15
const TRUNK := 0.55
const TURN := 7.0
const HURRY := 1.3
const WALK := 0.45
const THINK := 0.5
## They go by where the captain will be in so many seconds, or else they would always lag behind.
const AHEAD := 0.45
## A blow: seconds until it lands, and all of it.
const WIND_UP := 0.32
const BLOW := 0.6
const ARMS := 1.25
## Seconds between two remarks, and what they notice from afar.
const QUIET := Vector2(28.0, 70.0)
const LOOKOUT := 32.0
const ALARM_PAUSE := 25.0

const SPOTTED: Array[String] = ["Over there!", "Company. Weapons out.", "Movement ahead.", "I see them.", "Steady. We aren't alone."]
const FELLED: Array[String] = ["That one's done.", "Next!", "One less.", "Stay down."]
const WORRIED: Array[String] = ["Captain, you're bleeding!", "Get behind me, Captain!", "Fall back, we have this!"]
const MOURNING: Array[String] = ["We lost one!", "No! Get up, get up...", "They'll pay for that."]
const BORED: Array[String] = ["My boots are older than this war.", "Quiet. I don't trust quiet.", "What I'd give for a warm tavern.",
	"Do you hear the wind up there?", "I could eat a whole boar.", "Wherever you lead, Captain.", "My father had a farm. Never much liked it.",
	"Somebody ought to write a song about us.", "Hold still long enough and moss grows on you."]
const AT_NIGHT: Array[String] = ["Keep the torch close.", "I hate marching in the dark.", "Things walk at night. You know that.", "We should make camp."]
const IN_WOODS: Array[String] = ["Good timber, this.", "Anyone could hide in here.", "Mind where you step. Trappers love these paths."]


class Mate:
	var at := Vector3.ZERO
	var was := Vector3.ZERO
	var turn := 0.0
	var was_turned := 0.0
	## Share of their full speed, for the legs.
	var pace := 0.0
	var doing := Doing.FOLLOW
	var goal := Vector3.ZERO
	## What they look at while they stand, or infinity.
	var looks_at := Vector3.INF
	var until := 0.0
	var path := PackedVector3Array()
	var waypoint := 0
	var searches_in := 0.0
	var thinks_in := 0.0
	var stuck := 0.0
	var foe := 0
	## Which of them.
	var foe_index := 0
	var ready_in := 0.0
	## Since a blow began, or negative.
	var blow := -1.0
	var landed := true
	## Nobody does everything at the same moment.
	var temper := randf()


var mates: Array[Mate] = []
var holding := false

var _unit: Unit
var _game: Match
## Seconds since the captain took over, stood still, called for a charge, and somebody spoke.
var _age := 0.0
var _stood := 0.0
var _charge_left := 0.0
var _silent_for := 0.0
var _next_remark := 20.0
var _alarmed := -INF
var _was_at := Vector3.ZERO
## Which way the captain has been walking, whichever way they look.
var _way := Vector3.FORWARD
var _speed := 0.0
var _crumbs: Array[Vector3] = []
var _foes: Array[Unit] = []
var _building: Health
var _in_file := false
var _count := 0
var _worried := false


func _init(unit: Unit) -> void:
	_unit = unit
	_game = unit.game
	_was_at = unit.global_position
	_way = -unit.global_basis.z
	_count = unit.squad.alive
	for i in range(1, unit.squad.alive):
		var mate := Mate.new()
		mate.at = _on_ground(unit.global_transform * unit.squad.place_of(i))
		mate.was = mate.at
		mate.turn = unit.rotation.y
		mate.was_turned = mate.turn
		mate.goal = mate.at
		mate.thinks_in = mate.temper * THINK
		mates.append(mate)


## By their number in the squad, where the captain is 0. Null for nobody.
func mate(index: int) -> Mate:
	return mates[index - 1] if index > 0 and index <= mates.size() else null


## Metres a second.
func speed_of(one: Mate) -> float:
	return one.pace * _unit.mover.speed


func is_fighting() -> bool:
	return mates.any(func(m: Mate) -> bool: return m.doing == Doing.FIGHT)


## One of them fell, and the last one takes that number.
func replace(index: int, last: int) -> void:
	if mate(index) and mate(last):
		mates[index - 1] = mates[last - 1]


## The one closest to that point, for whoever strikes at them, or 0 if that is the captain.
func closest_to(point: Vector3) -> int:
	var best := 0
	var closest := _unit.global_position.distance_to(point)
	for i in mates.size():
		if mates[i].at.distance_to(point) < closest:
			closest = mates[i].at.distance_to(point)
			best = i + 1
	return best


func call_out(what: CallCommand.Call) -> void:
	holding = what == CallCommand.Call.HOLD
	_charge_left = CHARGE_TIME if what == CallCommand.Call.CHARGE else 0.0
	for one in mates:
		one.goal = one.at
		one.looks_at = Vector3.INF
		one.until = _age
		if one.doing != Doing.FIGHT:
			one.doing = Doing.FOLLOW


func update(delta: float) -> void:
	_age += delta
	_silent_for += delta
	_charge_left = maxf(_charge_left - delta, 0.0)
	if mates.size() > _unit.squad.alive - 1:
		mates.resize(maxi(_unit.squad.alive - 1, 0))
	_watch_captain(delta)
	if (Engine.get_physics_frames() + _unit.entity_id) % 6 == 0:
		_look_out()
	for i in mates.size():
		_live(mates[i], i, delta)
	_remark()


func _watch_captain(delta: float) -> void:
	var at := _unit.global_position
	var step := (at - _was_at) * Vector3(1, 0, 1)
	if step.length() > JUMP:
		_crumbs.clear()
		for i in mates.size():
			_put_down(mates[i], _place_beside(i))
		step = Vector3.ZERO
	_was_at = at
	_speed = lerpf(_speed, step.length() / delta, 0.2)
	if step.length() / delta > 0.5:
		_way = _way.slerp(step.normalized(), 1.0 - exp(-3.0 * delta)).normalized() if _way.dot(step.normalized()) > -0.95 else step.normalized()
		_stood = 0.0
	else:
		_stood += delta
	if _crumbs.is_empty() or _crumbs[-1].distance_to(at) > CRUMB:
		_crumbs.append(at)
		if _crumbs.size() > CRUMBS:
			_crumbs.remove_at(0)
	_in_file = _game.terrain.is_indoors(at.x) or _game.combat.is_on_wall(at)


## Who there is to fight.
func _look_out() -> void:
	_foes.clear()
	_building = null
	var attacker := _unit.attacker
	if _unit.sneaking or attacker.attack == null or attacker.attack.siege or attacker.attack.pours:
		return
	var watch := CHARGE_WATCH if _charge_left > 0.0 else WATCH
	if attacker.attack.projectile_speed > 0.0:
		watch = maxf(watch, attacker.full_reach() + _unit.data.radius)
	var at := _unit.global_position
	for other in _game.combat.units_near(at, watch):
		if _is_fair_game(other):
			_foes.append(other)
	if _foes.is_empty():
		var target := attacker.find_target(attacker.full_reach() + _unit.data.radius + 0.5)
		if target and target.entity is Building and attacker.can_touch(target) and _game.fog.is_known(_unit.owner_id, target):
			_building = target


func _is_fair_game(other: Unit) -> bool:
	return (_game.combat.are_enemies(other.owner_id, _unit.owner_id) and not other.is_hidden() and not other.health.is_dead() and not other.health.sealed
			and _unit.attacker.can_touch(other.health) and _game.combat.is_noticed(other, _unit.owner_id) and _game.fog.is_known(_unit.owner_id, other.health)
			and (not _in_file or not _game.terrain.is_indoors(other.global_position.x) or _game.interiors.is_clear(_unit.global_position, other.global_position)))


func _live(one: Mate, number: int, delta: float) -> void:
	one.was = one.at
	one.was_turned = one.turn
	one.thinks_in -= delta
	one.searches_in -= delta
	one.ready_in = maxf(one.ready_in - delta, 0.0)
	var away := _flat(one.at - _unit.global_position).length()
	if away > (LOST if not holding else HOLD_LEASH + LOST) and one.doing != Doing.FIGHT:
		_put_down(one, _place_behind(number))
		return
	if one.blow >= 0.0:
		_strike_on(one, number, delta)
	if _foes or _building:
		if one.doing == Doing.FIGHT or one.thinks_in <= 0.0:
			_fight(one, delta)
			if one.doing == Doing.FIGHT:
				return
	elif one.doing == Doing.FIGHT:
		one.doing = Doing.FOLLOW
		one.goal = one.at
	if holding and away < HOLD_LEASH:
		_look(one)
		_walk(one, one.goal, WALK, delta)
		return
	_keep_up(one, number, delta)


# At peace -------------------------------------------------------------------------------------------------------------

func _keep_up(one: Mate, number: int, delta: float) -> void:
	var beside := _place_behind(number) if _in_file else _place_beside(number)
	var gap := _flat(beside - one.at).length()
	var away := _flat(_unit.global_position - one.at).length()
	if _stood > 1.5 + one.temper * 4.0 and not _in_file and not _unit.sneaking and away < 9.0:
		_pass_the_time(one, number, delta)
		return
	if one.doing != Doing.FOLLOW:
		one.doing = Doing.FOLLOW
		one.until = _age + one.temper * 0.5 # It takes a moment until they notice.
		one.looks_at = Vector3.INF
	if one.until > _age and away < 6.0:
		_walk(one, one.at, 0.0, delta)
		return
	# Those who stand stay where they are until it is worth the walk.
	if one.pace < 0.05 and gap < STIR + one.temper and away > CAPTAINS_ROOM:
		one.goal = one.at
	else:
		one.goal = beside
	var full := maxf(_unit.mover.speed, 0.1)
	_walk(one, one.goal, clampf(_speed / full * 0.95 + (gap - 0.6) * 0.3, WALK * 0.7, HURRY), delta)


## Looks around, walks a few steps, or has a word with somebody.
func _pass_the_time(one: Mate, number: int, delta: float) -> void:
	if one.until <= _age or one.doing in [Doing.FOLLOW, Doing.FIGHT]:
		one.until = _age + randf_range(3.0, 9.0)
		one.goal = one.at
		one.doing = Doing.IDLE
		var chance := randf()
		var other := mates[randi() % mates.size()]
		if chance < 0.35:
			_find_a_spot(one, number)
		elif chance < 0.55 and other != one and other.doing in [Doing.IDLE, Doing.CHAT] and _flat(other.at - one.at).length() < 8.0:
			one.doing = Doing.CHAT
			other.doing = Doing.CHAT
			other.until = one.until + 1.0
			other.goal = other.at
			other.looks_at = one.at
			one.looks_at = other.at
			one.goal = other.at + _flat(one.at - other.at).normalized() * 1.5
		elif chance < 0.7:
			one.looks_at = _unit.global_position
		else:
			one.looks_at = one.at + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * 6.0
	_look(one)
	_walk(one, one.goal, WALK, delta)


## A few steps away, or at the fire if there is one.
func _find_a_spot(one: Mate, number: int) -> void:
	one.doing = Doing.STROLL
	var fire: Building = null
	for building in _game.placement.buildings_around(_unit.global_position, 12.0):
		if building.data.is_camp and building.is_complete():
			fire = building
	if fire:
		one.goal = fire.global_position + Vector3.FORWARD.rotated(Vector3.UP, number * 1.9) * 3.2
		one.looks_at = fire.global_position
		one.until += 8.0
	else:
		var to := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(2.6, 6.5)
		one.goal = _unit.global_position + to
		one.looks_at = one.goal + to # Outwards.
	one.goal = _on_ground(_game.navigation.closest_point(one.goal))


func _look(one: Mate) -> void:
	if one.pace < 0.05 and one.looks_at != Vector3.INF:
		var towards := _flat(one.looks_at - one.at)
		if towards.length() > 0.2:
			one.turn = lerp_angle(one.turn, atan2(-towards.x, -towards.z), 0.09)


func _place_beside(number: int) -> Vector3:
	var place := PLACES[number % PLACES.size()]
	var room := 1.7 if _unit.is_riding() or _unit.data.is_cavalry() else 1.0
	# Nobody marches in step for long: they drift ahead, back and aside.
	var temper := mates[number].temper * TAU
	var aside := deg_to_rad(place.x + 16.0 * sin(_age * 0.41 + temper * 3.0))
	return _unit.global_position + _way * _speed * AHEAD + _way.rotated(Vector3.UP, aside) * place.y * room * (1.0 + 0.22 * sin(_age * 0.63 + temper * 7.0))


## In the captain's footsteps.
func _place_behind(number: int) -> Vector3:
	var back := roundi((number + 1) * FILE / CRUMB)
	return _crumbs[maxi(_crumbs.size() - 1 - back, 0)] if _crumbs else _unit.global_position


# In a fight ----------------------------------------------------------------------------------------------------------

func _fight(one: Mate, delta: float) -> void:
	var shoots := _unit.attacker.attack.projectile_speed > 0.0
	var foe := _game.entities.get_unit(one.foe) if one.foe else null
	if one.thinks_in <= 0.0 or foe == null or foe not in _foes:
		one.thinks_in = THINK * (0.7 + one.temper * 0.6)
		foe = _choose(one)
	if foe == null and _building == null:
		one.foe = 0
		one.doing = Doing.FOLLOW
		return
	one.doing = Doing.FIGHT
	var at := foe.squad.stands_at(one.foe_index) if foe else _nearest_on(_building.entity as Building, one.at)
	var towards := _flat(at - one.at)
	var reach := ARMS + _unit.attacker.reach * 0.5 + (foe.data.radius if foe and foe.squad.size == 1 else 0.0)
	if towards.length() > 0.2 and (one.pace < 0.1 or towards.length() < 3.0):
		one.turn = lerp_angle(one.turn, atan2(-towards.x, -towards.z), minf(TURN * 1.4 * delta, 1.0))
	if shoots:
		reach = _unit.attacker.full_reach()
	if towards.length() > reach:
		_walk(one, at, HURRY * 0.85, delta)
		return
	_walk(one, one.at, 0.0, delta)
	if one.ready_in <= 0.0 and one.blow < 0.0:
		var attacker := _unit.attacker
		var bearer := CharacterSystem.BEARER if _game.characters.has(_unit.owner_id, CharacterSystem.Skill.STANDARD_BEARER) else 1.0
		one.ready_in = attacker.attack.cooldown / attacker.rate / bearer * randf_range(0.85, 1.15)
		one.blow = 0.0
		one.landed = false


## The closest enemy, preferring those nobody else is busy with. Those told to wait let them come.
func _choose(one: Mate) -> Unit:
	var best: Unit = null
	var closest := INF
	var limit := LEASH if _charge_left <= 0.0 else CHARGE_WATCH
	for foe in _foes:
		if not is_instance_valid(foe) or foe.health.is_dead():
			continue
		for i in foe.squad.alive:
			var at := foe.squad.stands_at(i)
			var distance := _flat(at - one.at).length()
			if _unit.attacker.attack.projectile_speed <= 0.0 and (_flat(at - _unit.global_position).length() > limit or (holding and distance > 5.0)):
				continue
			for other in mates:
				if other != one and other.doing == Doing.FIGHT and other.foe == foe.entity_id and other.foe_index == i:
					distance += 1.6
			if distance < closest:
				closest = distance
				best = foe
				one.foe_index = i
	one.foe = best.entity_id if best else 0
	return best


func _strike_on(one: Mate, number: int, delta: float) -> void:
	one.blow += delta
	if one.blow >= WIND_UP and not one.landed:
		one.landed = true
		_land(one, number)
	if one.blow >= BLOW:
		one.blow = -1.0


func _land(one: Mate, number: int) -> void:
	var attacker := _unit.attacker
	var attack := attacker.attack
	var foe := _game.entities.get_unit(one.foe) if one.foe else null
	var target := foe.health if foe else _building
	if attack == null or not is_instance_valid(target) or target.is_dead() or target.sealed or not attacker.can_touch(target):
		return
	var harm := attacker.damage_multiplier * _game.characters.harm_by_others(_unit) / maxi(_unit.squad.alive, 1)
	if attack.projectile_speed > 0.0:
		_game.combat.launch(attack, _unit.entity_id, _unit.owner_id, one.at + Vector3.UP * attacker.muzzle_height, target, harm, 0.0)
		return
	if foe:
		var index := mini(one.foe_index, foe.squad.alive - 1)
		if _flat(foe.squad.stands_at(index) - one.at).length() > ARMS + attacker.reach + foe.data.radius + 0.8:
			return # They got away.
		foe.squad.struck = index
	var before := foe.squad.alive if foe else 0
	_game.combat.by_companion = true
	_game.combat.hit(attack, _unit.entity_id, target, harm)
	_game.combat.by_companion = false
	if foe and foe.squad.alive < before and randf() < 0.3:
		_say(number + 1, FELLED, 6.0)


func _nearest_on(building: Building, from: Vector3) -> Vector3:
	var area := _game.placement.cells_to_world(building.cells)
	var flat := Vector2(from.x, from.z).clamp(area.position, area.end)
	return Vector3(flat.x, from.y, flat.y)


# Walking -------------------------------------------------------------------------------------------------------------

## Towards [param goal] with that share of their speed, around what is in the way.
func _walk(one: Mate, goal: Vector3, share: float, delta: float) -> void:
	var offset := _flat(goal - one.at)
	var wish := Vector3.ZERO
	if offset.length() > ARRIVED and share > 0.0:
		wish = _towards(one, goal, offset).normalized() * minf(share, offset.length() * 1.2 + 0.1)
	wish += _elbow_room(one)
	if wish.length() < 0.06:
		one.pace = move_toward(one.pace, 0.0, delta * 5.0)
		one.stuck = 0.0
		return
	wish = _around_trunks(one, wish)
	var most := _unit.mover.speed * _game.navigation.pace_at(one.at)
	var from := one.at
	var wanted := from + wish * most * delta
	var next := _game.navigation.clamp_to_navmesh(wanted, _unit.owner_id)
	next.y = from.y
	next = from.move_toward(next, most * HURRY * delta)
	one.at = _on_ground(next)
	if absf(one.at.y - from.y) > Mover.DROP:
		one.at = from # Nobody jumps off a wall.
	var came := _flat(one.at - from)
	one.pace = lerpf(one.pace, clampf(came.length() / maxf(most * delta, 0.001), 0.0, 1.2), 0.25)
	if came.length() > 0.004 and share > 0.0 and one.doing != Doing.FIGHT or came.length() > most * delta * 0.4:
		one.turn = lerp_angle(one.turn, atan2(-came.x, -came.z), minf(TURN * delta, 1.0))
	one.stuck = one.stuck + delta if came.length() < wish.length() * most * delta * 0.25 else 0.0
	if one.stuck > 0.6:
		one.path.clear()
	if one.stuck > 3.0 and one.doing == Doing.FOLLOW and offset.length() > 5.0:
		_put_down(one, _place_behind(0))


## Straight there if it isn't far, or else along a path.
func _towards(one: Mate, goal: Vector3, offset: Vector3) -> Vector3:
	if offset.length() < 2.5 and one.stuck < 0.4:
		one.path.clear()
		return offset
	if one.path.is_empty() or one.searches_in <= 0.0:
		one.searches_in = THINK * (0.8 + one.temper * 0.5)
		one.path = _game.navigation.find_path(one.at, goal, _unit.owner_id)
		one.waypoint = 1
	while one.waypoint < one.path.size() - 1 and _flat(one.path[one.waypoint] - one.at).length() < 0.5:
		one.waypoint += 1
	return _flat(one.path[mini(one.waypoint, one.path.size() - 1)] - one.at) if one.path.size() > 1 else offset


## Makes way for the captain and the others.
func _elbow_room(one: Mate) -> Vector3:
	var push := _shove(one.at - _unit.global_position, CAPTAINS_ROOM)
	for other in mates:
		if other != one:
			push += _shove(one.at - other.at, ELBOWS * (1.8 if _unit.is_riding() else 1.0)) * 0.6
	return push.limit_length(0.8)


func _shove(apart: Vector3, room: float) -> Vector3:
	apart = _flat(apart)
	var gap := apart.length()
	if gap >= room:
		return Vector3.ZERO
	return (apart / gap if gap > 0.01 else Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)) * (1.0 - gap / room)


func _around_trunks(one: Mate, wish: Vector3) -> Vector3:
	var cell := Vector2i((Vector2(one.at.x, one.at.z) / PlacementSystem.CELL).floor())
	for y in range(-1, 2):
		for x in range(-1, 2):
			if not _game.forest.has_tree(cell + Vector2i(x, y)):
				continue
			var towards := _flat(_game.forest.position_of(cell + Vector2i(x, y)) - one.at)
			if towards.length() > TRUNK or towards.length() < 0.01:
				continue
			var into := wish.dot(towards.normalized())
			if into > 0.0: # Along it, on whichever side is closer.
				var along := towards.normalized().cross(Vector3.UP)
				wish = along * (1.0 if wish.dot(along) >= 0.0 else -1.0) * wish.length()
	return wish


func _put_down(one: Mate, at: Vector3) -> void:
	one.at = _on_ground(_game.navigation.closest_point(at))
	one.was = one.at
	one.turn = atan2(-_way.x, -_way.z)
	one.was_turned = one.turn
	one.goal = one.at
	one.path.clear()
	one.stuck = 0.0
	one.pace = 0.0
	one.doing = Doing.FOLLOW


func _on_ground(at: Vector3) -> Vector3:
	return Vector3(at.x, _game.terrain.height_at(at.x, at.z) + _game.navigation.lift_at(at, _unit.owner_id), at.z)


static func _flat(offset: Vector3) -> Vector3:
	return offset * Vector3(1, 0, 1)


# What they say -------------------------------------------------------------------------------------------------------

func _remark() -> void:
	if mates.is_empty() or _unit.sneaking:
		return
	if _unit.squad.alive < _count:
		_say(_anyone(), MOURNING, 4.0)
	_count = _unit.squad.alive
	if _unit.vigour < 0.35 and not _worried:
		_say(_anyone(), WORRIED, 3.0)
	_worried = _unit.vigour < 0.5
	if (Engine.get_physics_frames() + _unit.entity_id) % 15 == 0 and _age - _alarmed > ALARM_PAUSE and _spots_somebody():
		_say(_anyone(), SPOTTED, 3.0)
	if _age > _next_remark and _foes.is_empty():
		_next_remark = _age + randf_range(QUIET.x, QUIET.y)
		var words := BORED
		if not _game.terrain.is_indoors(_unit.global_position.x) and randf() < 0.6:
			if _game.day_night.is_night():
				words = AT_NIGHT
			elif _game.forest.trees_near(_unit.global_position, 8.0) > 5:
				words = IN_WOODS
		_say(_anyone(), words, 10.0)


## Those already close by don't need to be pointed out. Whoever sees one looks that way.
func _spots_somebody() -> bool:
	for other in _game.combat.units_near(_unit.global_position, LOOKOUT):
		if other.data.attack and _is_fair_game_from_afar(other):
			_alarmed = _age
			for one in mates:
				one.looks_at = other.global_position
				one.until = maxf(one.until, _age + 2.0)
			return true
	return false


func _is_fair_game_from_afar(other: Unit) -> bool:
	return (_game.combat.are_enemies(other.owner_id, _unit.owner_id) and not other.is_hidden() and _game.combat.is_noticed(other, _unit.owner_id)
			and _game.fog.is_known(_unit.owner_id, other.health) and _game.terrain.is_indoors(other.global_position.x) == _game.terrain.is_indoors(_unit.global_position.x))


func _anyone() -> int:
	return randi_range(1, mates.size())


func _say(who: int, words: Array[String], pause: float) -> void:
	if _silent_for < pause or who > mates.size():
		return
	_silent_for = 0.0
	_unit.squad.introduce(_game.faction_of(_unit.owner_id))
	var said: String = words.pick_random()
	_unit.squad.rig_speaks(who, said)
	EventBus.spoke.emit(_unit, who, said)
