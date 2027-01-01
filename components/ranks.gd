class_name Ranks
extends RefCounted
## The soldiers of a unit, each of them somebody of their own: they walk to their place in the formation at their own pace,
## pick a foe, go for them, strike in their own time, are hit, give ground and fall one by one. The unit is only what they
## follow: it finds the way, and takes orders for all of them. See [Squad], which draws them and keeps their wounds.
##
## Not for whoever follows a captain in person, who are freer still; see [Companions]. And not for blows at a captain, whose
## foes fight as [Attacker] says.

## Seconds between looking around again.
const THINK := 0.4
## They are still at it for so long after their unit last told them to fight.
const AT_IT := 0.7
## How far beyond its reach a unit sees whom to step out to, and the furthest anybody goes from their place, in metres.
const LOOK := 4.0
const OUT := 3.4
## How far apart two who fight stand, besides what the weapon reaches, and how much further off a blow still lands.
const APART := 0.4
const SLACK := 1.0
## How much faster than their unit they can walk, to catch up or to step out, and how quickly they close a gap, each second.
const HURRY := 1.4
const CLOSE_UP := 2.2
const FIGHTING_PACE := 3.4
## Radians a second when turning.
const TURN := 8.0
## How long a blow takes, and until it lands.
const BLOW := 0.6
const WIND_UP := 0.32
## Between blows in a melee, as a share of what the weapon needs: they look for an opening.
const TEMPO := 1.25
## Up to so many seconds until the first blow of each.
const FIRST := 0.45
## How much closer together a shield wall stands, side by side.
const TIGHT := 0.75
## Metres added to how far away a foe seems for each of us who already fights him, so that they pair off.
const TAKEN := 1.6
## How far apart those stand who go for the same one, in radians around him.
const AROUND := 0.75
## Closer than this to where they want to be, they stay.
const THERE := 0.06
## How far somebody gives ground when struck, in metres, a shield wall less; and metres a second to win it back.
const GIVE := 0.45
const WALL_GIVES := 0.4
const REGAIN := 0.6
## How fast they go back from a blow.
const STUMBLE := 7.0
## A flinch this much harder than the last one is a new blow.
const NEW_BLOW := 0.3
## The unit was put somewhere else, rather than walking there.
const JUMP := 4.0
## Those who run don't keep their places.
const SCATTER := 2.4
## A charge lasts so long: the first blow of each within it has its force.
const BURST := 1.5
## Thrown by a blast: how fast somebody right beside it goes sideways and up, and how long they lie there before they get up,
## in seconds. On a wall they stay on it.
const FLUNG := 6.0
const FLUNG_UP := 5.5
const GRAVITY := 11.0
const LIES := Vector2(0.7, 1.9)
const TOPPLES := 0.3
const RISES := 0.45
## Looking about while nothing happens: seconds, and radians.
const IDLE := Vector2(2.5, 9.0)
const GLANCE := 0.5
## Without anything to do, they are only looked after every so many ticks.
const RESTING := 6


class One:
	## On the ground, in the world, and a tick ago.
	var at := Vector3.ZERO
	var was := Vector3.ZERO
	var turn := 0.0
	var was_turned := 0.0
	## Metres a second just now.
	var pace := 0.0
	## Seconds into a blow, or below zero between blows; and whether it has landed.
	var blow := -1.0
	var landed := true
	var ready_in := 0.0
	## Whom they fight: a unit, which of them, and from which side they come at him.
	var foe := 0
	var foe_index := 0
	var around := 0.0
	## The charge that they have spent already.
	var spent := 0
	## Ground given to blows, which they win back slowly.
	var given := Vector3.ZERO
	## In the air after a blast, or on the ground since, for so many more seconds; and how far over, from 0 to 1, which way.
	var flung := Vector3.ZERO
	var flies := false
	var lies := 0.0
	var tipped := 0.0
	var tips := Vector3.RIGHT
	var flinch := 0.0
	var glance := 0.0
	var glances_in := 0.0
	## Nobody does everything at the same moment.
	var temper := 0.5


var ones: Array[One] = []

var _squad: Squad
var _unit: Unit
var _random := RandomNumberGenerator.new()
var _think := 0.0
var _was_at := Vector3.ZERO
## Seconds left of fighting, and whom their unit goes for, a building perhaps.
var _at_it := 0.0
var _target := 0
var _shoots := false
var _facing := 0.0
var _faces := false
## The force of a charge, for how much longer, and which one.
var _force := 1.0
var _force_left := 0.0
var _charge := 0
## Nobody moves or does anything.
var _settled := false


func setup(squad: Squad, unit: Unit) -> void:
	_squad = squad
	_unit = unit
	_random.seed = unit.entity_id
	for i in squad.size:
		var one := One.new()
		one.temper = _random.randf()
		one.glances_in = _random.randf_range(0.0, IDLE.y)
		ones.append(one)
	gather()


func of(index: int) -> One:
	return ones[index] if index >= 0 and index < ones.size() else null


## Everyone to their place at once.
func gather() -> void:
	_was_at = _unit.global_position
	for i in ones.size():
		place(i, _slot(i))


func place(index: int, at: Vector3) -> void:
	var one := ones[index]
	one.at = at
	one.was = at
	one.turn = _unit.global_rotation.y
	one.was_turned = one.turn
	one.given = Vector3.ZERO
	_settled = false


## Whether their unit has just been put somewhere else and they haven't noticed yet.
func is_stale() -> bool:
	return _unit.global_position.distance_to(_was_at) > JUMP


## Nobody is on the way, and nobody fights.
func is_settled() -> bool:
	return _settled


func is_fighting() -> bool:
	return _at_it > 0.0


func stir() -> void:
	_settled = false


## The one at [param last] takes the place of whoever fell at [param index].
func replace(index: int, last: int) -> void:
	if index != last and of(index) and of(last):
		var fallen := ones[index]
		ones[index] = ones[last]
		ones[last] = fallen


## Their unit is within reach of that target: from now on everyone fights for themselves. Call it again and again while that
## lasts.
func fight(target: Health) -> void:
	if _at_it <= 0.0 or _target != target.entity_id:
		_think = 0.0
	if _at_it <= 0.0:
		for one in ones:
			one.ready_in = maxf(one.ready_in, _random.randf() * FIRST)
	_at_it = AT_IT
	_target = target.entity_id
	_shoots = _unit.attacker.attack.projectile_speed > 0.0
	_settled = false


func update(delta: float) -> void:
	var here := _unit.global_position
	var moved := (here - _was_at) * Vector3(1, 0, 1)
	if moved.length() > JUMP:
		gather()
		moved = Vector3.ZERO
	_was_at = here
	var walks := moved.length_squared() > 0.000001
	if _settled and not walks and (Engine.get_physics_frames() + _unit.entity_id) % RESTING != 0:
		return
	if _settled:
		delta *= RESTING if not walks else 1
	_at_it = maxf(_at_it - delta, 0.0)
	_force_left = maxf(_force_left - delta, 0.0)
	_think -= delta
	if _think <= 0.0:
		_think = THINK
		_look_around()
	var pace := moved.length() / delta
	var quiet := not walks and _at_it <= 0.0
	for i in _squad.alive:
		quiet = _live(ones[i], i, delta, pace) and quiet
	_settled = quiet


## Returns whether nothing is going on with that one.
func _live(one: One, index: int, delta: float, pace: float) -> bool:
	one.was = one.at
	one.was_turned = one.turn
	one.ready_in = maxf(one.ready_in - delta, 0.0)
	if one.flies or one.lies > 0.0:
		_tumble(one, delta)
		return false
	if one.blow >= 0.0:
		_strike_on(one, delta)
	var foe := _unit.game.entities.get_unit(one.foe) if one.foe else null
	if foe and (foe.squad.alive == 0 or foe.health.is_dead()):
		foe = null
		one.foe = 0
	var goal := _slot(index)
	var looks := _unit.global_rotation.y + _squad.turned_by(index)
	var most := maxf(_unit.mover.speed, pace) * HURRY
	if foe:
		var his := foe.squad.stands_at(mini(one.foe_index, foe.squad.alive - 1))
		var off := (one.at - his) * Vector3(1, 0, 1)
		var gap := _gap(foe)
		if not _shoots and not _squad.braces():
			var side := (goal - his) * Vector3(1, 0, 1)
			if side.length() < 0.05:
				side = Vector3.BACK
			var close := his + side.normalized().rotated(Vector3.UP, one.around) * gap
			goal = goal + ((close - goal) * Vector3(1, 0, 1)).limit_length(OUT)
			most = maxf(FIGHTING_PACE, pace)
		if off.length() > 0.05:
			looks = atan2(off.x, off.z)
		if one.ready_in <= 0.0 and one.blow < 0.0 and (_shoots or off.length() <= gap + SLACK * 0.5) and _at_it > 0.0:
			_begin(one)
	elif _at_it > 0.0 and _shoots and one.ready_in <= 0.0 and one.blow < 0.0:
		_begin(one) # At a building.
	if _at_it > 0.0 and not foe and _faces:
		looks = _facing
	var offset := (goal + one.given - one.at) * Vector3(1, 0, 1)
	var far := offset.length()
	var moving := far > THERE
	if moving:
		# Those at the back of the mind of their sergeant start a little later and hurry after.
		var speed := minf(most, pace + far * (CLOSE_UP + one.temper * 2.0)) if one.given.length() < GIVE * 0.5 else STUMBLE
		var step := offset.limit_length(speed * delta)
		one.at += step
		one.pace = step.length() / delta
		_stand(one)
		if not foe and one.pace > 0.8:
			looks = atan2(-step.x, -step.z)
	else:
		one.pace = 0.0
		if pace == 0.0:
			one.at.y = lerpf(one.at.y, _ground(one.at), 0.5)
	one.given = one.given.move_toward(Vector3.ZERO, REGAIN * delta)
	if not foe and not moving and _at_it <= 0.0:
		one.glances_in -= delta
		if one.glances_in <= 0.0:
			one.glances_in = _random.randf_range(IDLE.x, IDLE.y)
			one.glance = _random.randf_range(-GLANCE, GLANCE) if _random.randf() < 0.6 and not _squad.braces() else 0.0
		looks += one.glance
	one.turn = rotate_toward(one.turn, looks, TURN * delta)
	return not moving and one.blow < 0.0 and one.given == Vector3.ZERO and absf(angle_difference(one.turn, looks)) < 0.01


## A blast at [param from] takes that one off their feet, harder the closer they were; [param strength] is from 0 to 1.
func throw(index: int, from: Vector3, strength: float) -> void:
	var one := of(index)
	if one == null or one.flies:
		return
	var away := (one.at - from) * Vector3(1, 0, 1)
	if away.length() < 0.05:
		away = Vector3.BACK.rotated(Vector3.UP, one.temper * TAU)
	away = away.normalized()
	var on_wall := _unit.game.combat.is_on_wall(one.at)
	one.flung = away * FLUNG * strength * (0.0 if on_wall else 0.7 + 0.6 * one.temper) + Vector3.UP * FLUNG_UP * strength * (0.5 if on_wall else 0.75 + 0.5 * one.temper)
	one.flies = true
	one.lies = 0.0
	one.blow = -1.0
	one.pace = 0.0
	one.tips = Basis(Vector3.UP, one.turn).inverse() * Vector3.UP.cross(away)
	_settled = false


func _tumble(one: One, delta: float) -> void:
	if one.flies:
		one.flung.y -= GRAVITY * delta
		var next := one.at + one.flung * delta
		if not _is_free(one.at, next):
			next = Vector3(one.at.x, next.y, one.at.z)
			one.flung = Vector3(0, one.flung.y, 0)
		one.at = next
		one.tipped = minf(one.tipped + delta / TOPPLES, 1.0)
		var ground := _ground(one.at)
		if one.at.y <= ground and one.flung.y < 0.0:
			one.at.y = ground
			one.flies = false
			one.lies = lerpf(LIES.x, LIES.y, one.temper)
		return
	one.lies = maxf(one.lies - delta, 0.0)
	one.tipped = minf(one.tipped, smoothstep(0.0, RISES, one.lies))
	one.ready_in = maxf(one.ready_in, 0.3)


## Nobody is thrown through walls or into the lake.
func _is_free(from: Vector3, to: Vector3) -> bool:
	var placement := _unit.game.placement
	var there := placement.building_id_at(to)
	return _unit.game.terrain.height_at(to.x, to.z) > Terrain.WADING_LEVEL and (there == 0 or there == placement.building_id_at(from))


func _stand(one: One) -> void:
	one.at.y = _ground(one.at)


## Under their feet. On walls and stairs, as high as the unit is.
func _ground(at: Vector3) -> float:
	var ground := _unit.game.terrain.height_at(at.x, at.z)
	return ground if absf(ground - _unit.global_position.y) < 1.6 else _unit.global_position.y


## Where that one belongs, in the world.
func _slot(index: int) -> Vector3:
	var home := _squad.home_of(index)
	var way := _unit.global_basis
	if _faces and _at_it > 0.0:
		home = _squad.rank_spot(index) * (Vector3(TIGHT, 1, 1) if _squad.braces() and not _squad.files() else Vector3.ONE)
		way = Basis(Vector3.UP, _facing)
	elif _unit.nerve.routing:
		var aside := ones[index].temper * TAU * 3.0
		home = home * SCATTER + Vector3(sin(aside), 0, cos(aside)) * 1.2
	return _unit.global_position + way * home


func _gap(foe: Unit) -> float:
	return APART + _unit.attacker.reach + (foe.data.radius if foe.squad.size == 1 else 0.0)


func _begin(one: One) -> void:
	var attacker := _unit.attacker
	one.blow = 0.0
	one.landed = false
	one.ready_in = attacker.attack.cooldown / attacker.rate * (TEMPO if not _shoots else 1.0) * _random.randf_range(0.85, 1.15)


func _strike_on(one: One, delta: float) -> void:
	one.blow += delta
	if one.blow >= WIND_UP and not one.landed:
		one.landed = true
		_land(one)
	if one.blow >= BLOW:
		one.blow = -1.0


func _land(one: One) -> void:
	var game := _unit.game
	var attacker := _unit.attacker
	var attack := attacker.attack
	var foe := game.entities.get_unit(one.foe) if one.foe else null
	var target := foe.health if foe else game.entities.get_health(_target) if _shoots else null
	if attack == null or target == null or target.is_dead() or target.sealed or not attacker.can_touch(target):
		return
	var who := mini(one.foe_index, foe.squad.alive - 1) if foe else -1
	if not _shoots and ((foe.squad.stands_at(who) - one.at) * Vector3(1, 0, 1)).length() > _gap(foe) + SLACK:
		return # They got away.
	var share := 1.0 / maxi(_squad.alive, 1)
	var harm := attacker.damage_multiplier * share * _unit.take_surprise(target)
	if _unit.active and _unit.active.impact > 1.0:
		_force = _unit.take_impact(target)
		_force_left = BURST
		_charge += 1
	if _force_left > 0.0 and one.spent != _charge:
		one.spent = _charge
		harm *= _force
	if _shoots:
		game.combat.launch(attack, _unit.entity_id, _unit.owner_id, one.at + Vector3.UP * attacker.muzzle_height, target, harm, attacker.splash, who, share)
	else:
		game.combat.hit_one(attack, _unit.entity_id, target, harm, who, share)


## That one is struck and gives ground, [param way] as he bends, seen from where he stands; see [method Squad.show_flinch].
func shove(index: int, strength: float, way: Vector3) -> void:
	var one := of(index)
	if one == null:
		return
	if strength > one.flinch + NEW_BLOW and way.length() > 0.01:
		var back := Basis(Vector3.UP, one.turn) * Vector3(way.x, 0, way.z).normalized()
		one.given = (one.given + back * GIVE * (WALL_GIVES if _squad.braces() else 1.0)).limit_length(GIVE * 1.5)
		_settled = false
	one.flinch = strength


## How far the weapon is up for a blow, from 0 to 1, and below zero as it comes down, as [Squad] draws it.
func raised(index: int) -> float:
	var one := of(index)
	if one == null or one.blow < 0.0:
		return 0.0
	# Up slowly, down fast.
	var up := smoothstep(0.0, WIND_UP * 0.75, one.blow) * (1.0 - 1.4 * smoothstep(WIND_UP * 0.75, WIND_UP * 1.15, one.blow))
	return up * (1.0 - smoothstep(BLOW * 0.75, BLOW, one.blow))


## Whom everybody fights. Up close they face the enemy in two ranks, and each goes for the nearest foe that not too many of
## the others are at already; in a shield wall they stay in it, shoulder to shoulder. Those who shoot pick anybody.
func _look_around() -> void:
	_faces = false
	var target := _unit.game.entities.get_health(_target) if _at_it > 0.0 else null
	if target == null:
		for one in ones:
			one.foe = 0
		return
	var ahead := (target.entity.global_position - _unit.global_position) * Vector3(1, 0, 1)
	if ahead.length() > 0.05:
		_facing = atan2(-ahead.x, -ahead.z)
		_faces = true
	var main := target.entity as Unit
	if _shoots:
		for one in ones:
			one.foe = main.entity_id if main else 0
			if main and (one.foe_index >= main.squad.alive or _random.randf() < 0.3):
				one.foe_index = _random.randi() % maxi(main.squad.alive, 1)
		return
	var foes := _foes()
	var walled := _squad.braces()
	var fought: Dictionary[int, int] = {}
	for i in _squad.alive:
		var one := ones[i]
		var slot := _slot(i)
		var best := INF
		one.foe = 0
		for foe in foes:
			var far := OUT + _gap(foe) if not walled else _gap(foe) + SLACK * 0.5
			for j in foe.squad.alive:
				var at := foe.squad.stands_at(j)
				var away := Vector2(at.x - slot.x, at.z - slot.z).length()
				if away > far:
					continue
				away = away * 0.5 + Vector2(at.x - one.at.x, at.z - one.at.z).length() * 0.5 + TAKEN * fought.get(foe.entity_id * 64 + j, 0) / (1.0 if foe.squad.size > 1 else 4.0)
				if away < best:
					best = away
					one.foe = foe.entity_id
					one.foe_index = j
		if one.foe:
			var key := one.foe * 64 + one.foe_index
			var others: int = fought.get(key, 0)
			fought[key] = others + 1
			one.around = AROUND * ceilf(others / 2.0) * (1.0 if others % 2 else -1.0)


## The enemies at hand, never a captain.
func _foes() -> Array[Unit]:
	var found: Array[Unit] = []
	var combat := _unit.game.combat
	var reach := _unit.attacker.reach + _unit.data.radius + LOOK
	for other in combat.units_near(_unit.global_position, reach + 2.0):
		if (combat.are_enemies(_unit.owner_id, other.owner_id) and not other.led() and other.squad.alive > 0 and not other.health.is_dead() and not other.health.sealed
				and not other.is_hidden() and _unit.attacker.can_touch(other.health) and other.global_position.distance_to(_unit.global_position) - other.data.radius < reach):
			found.append(other)
	return found
