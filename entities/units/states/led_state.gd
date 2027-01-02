class_name LedState
extends UnitState
## Somebody walks around as the first soldier of this unit and tells it where to go and when to strike.
## The others keep close and fight whoever comes within reach. See [LeadCommand] and [Captain].

## Share of its speed for those who don't run, and for those behind a raised weapon.
const WALK := 0.68
## On foot one walks slower than a squad marches, and comes up to speed and stops over a moment rather than at once:
## so much of a full stride gained, or lost, each second. A sprint outruns a marching squad, for as long as the breath lasts.
const STROLL := 0.38
const RUN := 1.05
const SPEEDING_UP := 2.0
const SLOWING := 3.6
const GUARDED := 0.28
## The same for going backwards, or else one could always just back away from a fight.
const BACKWARDS := 0.65
## How many soldiers' worth of harm a full blow of the captain does, and the least and most that the swing makes of it.
const WORTH := 2
## For a dagger in the back: how close, how far to the side of where one looks, and of where the other one does (cosines).
const STAB := 1.7
const AHEAD := 0.75
const ITS_BACK := 0.5
const WEAKEST := 0.5
const STRONGEST := 1.4
## Shots led by hand fly faster than those that find their target by themselves.
const SHOT_SPEED := 1.6
## How fast, of a full draw, an arrow leaves a bow that was hardly drawn: it flops out and falls short.
const BARELY_DRAWN := 0.25
## Share of the harm from the front that raising a weapon averts, and what a shield adds.
const GUARD: Dictionary[AttackData.Kind, float] = {
	AttackData.Kind.BLADE: 0.55, AttackData.Kind.ARROW: 0.15, AttackData.Kind.MAGIC: 0.15, AttackData.Kind.CRUSHING: 0.3,
}
const SHIELD := 0.3
## The same spell in both hands at once: so many times the force, and the cost.
const BOTH_FORCE := 2.0
const BOTH_COST := 1.7
## The same without a shield, for blows from the side where one holds the weapon, and from any other.
const RIGHT_SIDE: Dictionary[AttackData.Kind, float] = {AttackData.Kind.BLADE: 0.85, AttackData.Kind.CRUSHING: 0.6}
const WRONG_SIDE := 0.1
## A spell only goes off once it is gathered this far. Those from tomes that hurt are this much weaker by hand, but need no rest.
const GATHERED := 0.95
const BY_HAND := 0.35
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
## A blade drawn this far is a strong blow, if there is the stamina for it: what that costs for a weapon that swings in
## [constant STEADY] seconds, and the most it may cost. Without the stamina, it is no more than this.
const POWERED := 0.95
const POWER_COST := 22.0
const STEADY := 0.6
const MOST_POWER_COST := 40.0
const UNPOWERED := 0.8
## Seconds that a strong blow throws whoever it meets off balance, on top of what the weapon does, and how far it
## pushes somebody who stands alone.
const POWER_STAGGER := 0.6
const POWER_SHOVE := 0.5
## Striking while warding off: a push with the shield or the hilt. What it costs, how far it reaches, how much it
## hurts, how long it throws them off balance, how far it pushes them and how long until the next.
const BASH_COST := 20.0
const BASH_REACH := 1.5
const BASH_HARM := 5.0
const BASH_STAGGER := 1.0
const BASH_SHOVE := 0.9
const BASH_PAUSE := 0.8
## Stamina that running costs each second, and that warding off a blow costs. A shield takes less of it.
const RUN_COST := 9.0
const WARD_COST: Dictionary[AttackData.Kind, float] = {
	AttackData.Kind.BLADE: 9.0, AttackData.Kind.ARROW: 4.0, AttackData.Kind.MAGIC: 6.0, AttackData.Kind.CRUSHING: 16.0,
}
const SHIELD_EASE := 0.7
## When there is none left for it, the guard breaks: half of what it would have averted gets through, and one
## staggers for so many seconds.
const GUARD_BROKEN := 0.7
## How far beyond the reach of a blow those stand who may see it coming.
const SEEN_FROM := 1.5
## Seconds that changing weapons takes.
const SWAP_TIME := 0.45
## Share of the pause between two blows of a squad that a captain needs, and how soon the other hand may follow.
const RECOVERY := 0.6
const OTHER_HAND := 0.22
## Horses take this many seconds to get up to speed, and half as many to stop. They turn so many radians per second
## while standing, and at a gallop.
const GALLOP_TIME := 1.5
const TURN := 4.5
const GALLOP_TURN := 1.7
## How much harder a blow at a full gallop hits.
const RIDE_HARM := 1.0
## On foot, a blow hits this much harder for every metre a second that one closes on whoever it hits, and softer while
## backing away, within these bounds: a running blow lands about a third harder, as in Mount & Blade.
const PACE_HARM := 0.08
const MOST_PACE_HARM := 1.4
const LEAST_PACE_HARM := 0.85
## From this share of its full speed on, a horse runs people over, the same ones only after a while. It is slower then.
const TRAMPLING := 0.6
## This is all that is left when something stops it.
const BALKING := 0.25
const TRAMPLE_HARM := 16.0
const TRAMPLE_PAUSE := 1.5
const TRAMPLE_COST := 0.3
## What spears do to a horse that runs onto them at a full gallop.
const IMPALED := 46.0
## Seconds on the ground after a fall.
const DOWN := 0.8
## Engines turn slowly, and their stones go up before they come down.
const ENGINE_TURN := 1.0
const LOB := 0.42
## What flies slower than this is lobbed, and gets less of a push from [constant SHOT_SPEED].
const LOBBED := 20.0
const LOB_SPEED := 1.2
## A boat at the helm turns so many radians per second at most, takes this many seconds to get under way, and goes
## astern at this share of its speed.
const HELM_TURN := 0.6
const HEADWAY := 2.5
const ASTERN := 0.35
## A crew that takes aim itself shoots a little faster.
const SERVED := 0.8
## A crew further away than this has left.
const CREW_LEASH := 14.0

## Whether the other set is in hand; see [method UnitData.second_attack] and [Arms].
var second := false
## The weapon on a wall or tower being used, or zero. See [ManCommand].
var post_id := 0
## For engines: the squad that pushes it.
var crew_id := 0

## Whether the last blow was taken with a raised weapon.
var warded := false

var _sprinting := false
var _direction := Vector3.ZERO
## How one is moving on foot, eased towards where one wants to go; see [constant SPEEDING_UP].
var _stride := Vector3.ZERO
var _yaw := 0.0
var _runs := false
var _guards := false
var _guarding := 0.0
## Where the weapon is held up, as one of [enum Swing.Side], or everywhere a little.
var _guard_side := Swing.ANY
## The rest of the squad, each on their own; null for engines and those who are alone.
var _company: Companions
## Where a horse or an engine is headed, and how fast the horse is, as a share of its full speed.
var _heading := 0.0
var _gallop := 0.0
## Where the captain was a tick ago, and how fast he goes, in metres a second.
var _stood_at := Vector3.INF
var _moving := Vector3.ZERO
var _was_at := Vector3.ZERO
## When whom was run over, in seconds since taking over.
var _trampled: Dictionary[int, float] = {}
var _age := 0.0
var _down := 0.0
## At most one for each hand.
var _swings: Array[Swing] = []
var _left_cooldown := 0.0

static var _hooves: AttackData
static var _bash: AttackData


func enter(_context: Variant) -> void:
	_direction = Vector3.ZERO
	_stride = Vector3.ZERO
	_yaw = unit.rotation.y
	_heading = _yaw
	_gallop = 0.0
	_down = 0.0
	warded = false
	_was_at = unit.global_position
	_trampled.clear()
	_swings.clear()
	_left_cooldown = 0.0
	_guards = false
	second = false
	post_id = 0
	crew_id = 0
	unit.mover.stop()
	unit.mover.steered = true
	_line_up()
	if not unit.data.is_crewed and not unit.data.is_boat and unit.squad.alive > 1 and not unit.on_their_own:
		_company = Companions.new(unit)
		unit.squad.part_ways(_company)
	unit.refresh_stats.call_deferred() # It is led only after this.


## Beside their captain in the open, and behind where there is little room.
func _line_up() -> void:
	var wanted := Ability.Formation.TRAIL if unit.game.terrain.is_indoors(unit.global_position.x) else Ability.Formation.BESIDE
	if unit.squad.formation() != wanted:
		unit.squad.form(wanted)


func exit() -> void:
	unit.squad.part_ways(null)
	_company = null
	unit.leader_afoot = false
	unit.squad.set_mounts(unit.mounts, false)
	unit.mover.steered = false
	unit.refresh_stats.call_deferred()
	unit.mover.steering = Vector3.ZERO
	unit.squad.form(unit.active.formation if unit.active else Ability.Formation.RING)
	var crew := unit.game.entities.get_unit(crew_id)
	if crew and crew.order and crew.order.state == &"Follow" and crew.order.target_id == unit.entity_id:
		crew.clear_orders()


## What the captain is up to; [param direction] is on the ground, and no longer than 1.
func steer(direction: Vector3, yaw: float, runs: bool, guards: bool, side := Swing.ANY) -> void:
	_direction = (direction * Vector3(1, 0, 1)).limit_length(1.0)
	_yaw = yaw
	_runs = runs
	if _down > 0.0:
		_direction = Vector3.ZERO
		guards = false
	guards = guards and not strikes_left()
	if guards != _guards or side != _guard_side:
		_guards = guards
		_guard_side = side
		_guarding = 0.0


## The horse is dead, and there one lies.
func fall_off() -> void:
	_gallop = 0.0
	_down = DOWN
	_guards = false
	unit.attacker.cooldown_left = maxf(unit.attacker.cooldown_left, DOWN)


func is_down() -> bool:
	return _down > 0.0


func is_guarding() -> bool:
	return _guards


## Where, or [constant Swing.ANY] for everywhere, as behind a shield.
func guard_side() -> int:
	return Swing.ANY if off_hand() == Arms.SHIELD else _guard_side


## Takes the other set into both hands.
func swap() -> void:
	if unit.data.is_crewed or unit.data.is_boat or post():
		return
	if unit.is_changed():
		unit.use_ability(Curse.CHANGE)
		return
	second = not second
	_guards = false
	_swings.clear()
	_left_cooldown = maxf(_left_cooldown, SWAP_TIME)
	unit.attacker.cooldown_left = maxf(unit.attacker.cooldown_left, SWAP_TIME)


## What is in the right hand, or in both: see [Arms].
func weapon() -> StringName:
	if unit.is_changed():
		return &"claws"
	var chosen := _held(second, false)
	return chosen if chosen else own_weapon(second)


## What that hand was told to hold, unless it is a spell that nobody here knows.
func _held(other: bool, left: bool) -> StringName:
	var chosen := _mind().held(unit.owner_id, int(other), left)
	return Arms.OWN if Arms.is_spell(chosen) and chosen not in Arms.spells_of(unit.game, unit.owner_id, unit) else chosen


## What the soldier brought along for that set.
func own_weapon(other: bool) -> StringName:
	return brought(unit, other)


## A great weapon with a name takes the place of the usual one.
static func brought(who: Unit, other: bool) -> StringName:
	var data := who.data
	if not other and who.relic.has("arm"):
		return who.relic.arm
	if other:
		return data.second_weapon()
	return Arms.LARGE.get(data.weapon, data.weapon) if data.needs_both_hands else data.weapon


## What is in the left hand: a weapon, [constant Arms.SHIELD], or [constant Arms.NOTHING].
func off_hand() -> StringName:
	if is_serving() or arm().hands == ArmData.Hands.BOTH:
		return Arms.NOTHING
	var chosen := _held(second, true)
	if chosen in [Arms.OWN, Arms.SHIELD]:
		return Arms.SHIELD if unit.has_shield() else Arms.NOTHING
	return chosen


func arm() -> ArmData:
	var found := Arms.find(weapon())
	return found if found else Arms.find(&"sword")


## Arrows or bolts for what is in hand.
func shots_left() -> int:
	var shot := attack_in_hand()
	return unit.bolts if shot and shot.is_crossbow else unit.arrows


## Whether the left hand strikes, rather than warding off.
func strikes_left() -> bool:
	return Arms.find(off_hand()) != null


func has_light() -> bool:
	return Arms.find(off_hand()) != null and Arms.find(off_hand()).gives_light or arm().gives_light


## Whether that is the weapon that the whole squad fights with.
func _is_main(left := false) -> bool:
	return unit.is_changed() or (not left and not second and _held(false, false) == Arms.OWN and not unit.relic.has("arm"))


func attack_in_hand(left := false) -> AttackData:
	if post():
		return post().attacker.attack
	if left:
		return Arms.find(off_hand()).attack if strikes_left() else null
	if _is_main() or is_serving():
		return unit.attacker.attack
	return unit.data.second_attack() if second and _held(true, false) == Arms.OWN else arm().attack


## What it is that has to be ready again before the next blow.
func ready_in(left := false) -> float:
	if left:
		return _left_cooldown
	return (post().attacker if post() else unit.attacker).cooldown_left


## The building whose weapon is being used, or null.
func post() -> Building:
	return unit.game.entities.get_building(post_id) if post_id else null


## Whether that is done with a machine rather than by hand.
func is_serving() -> bool:
	return unit.data.is_crewed or unit.data.is_boat or post() != null


## Which way the horse or the engine faces.
func heading() -> float:
	return _heading


## How fast the horse is, as a share of its full speed.
func gallop() -> float:
	return _gallop


## Where shots come from.
func muzzle() -> Vector3:
	if post():
		return post().global_position + Vector3.UP * (post().attacker.muzzle_height + 0.3) + post().attacker.muzzle_ahead
	if unit.data.is_crewed or unit.data.is_boat:
		return unit.global_position + Vector3.UP * 1.7
	return unit.global_position + Vector3.UP * unit.eye_height()


## How fast and which way a shot leaves that is drawn that far, from 0 to 1.
func velocity_of(yaw: float, pitch: float, power: float) -> Vector3:
	var shot := attack_in_hand()
	var lobbed := shot.kind == AttackData.Kind.CRUSHING and shot.projectile_speed < LOBBED and not shot.pours
	var way := Basis.from_euler(Vector3(minf(pitch + (LOB if lobbed else 0.0), 1.3), _heading if unit.data.is_crewed else yaw, 0)) * Vector3.FORWARD
	var push := 0.5 if shot.pours else LOB_SPEED if lobbed else SHOT_SPEED
	if not is_serving() and _mind().has(unit.owner_id, CharacterSystem.Skill.FAR_SHOT):
		push *= CharacterSystem.FAR
	var least := BARELY_DRAWN if shot.kind == AttackData.Kind.ARROW and not is_serving() else 0.5
	return way * shot.projectile_speed * push * lerpf(least, 1.0, clampf(power, 0.0, 1.0))


## Whether the others are at it.
func is_fighting() -> bool:
	return _company != null and _company.is_fighting()


func physics_update(delta: float) -> void:
	var at := unit.global_position
	_moving = (at - _stood_at) * Vector3(1, 0, 1) / delta if _stood_at.is_finite() and delta > 0.0 else Vector3.ZERO
	_stood_at = at
	_guarding += delta
	_age += delta
	_left_cooldown = maxf(_left_cooldown - delta, 0.0)
	_down = maxf(_down - delta, 0.0)
	if unit.data.is_crewed:
		_push(delta)
		return
	if unit.data.is_boat:
		_sail(delta)
		return
	if post_id:
		if not _may_stay():
			post_id = 0
		_direction = Vector3.ZERO
	if unit.is_riding():
		_stride = Vector3.ZERO
		_ride(delta)
	else:
		_heading = _yaw
		_gallop = 0.0
		unit.rotation.y = _yaw
		var runs := _runs and not _guards and _direction.length() > 0.1
		if runs and (_mind().is_winded(unit.owner_id) or _mind().tire(unit.owner_id, RUN_COST * delta) < 1.0):
			runs = false
		_sprinting = runs
		var pace := GUARDED if _guards else RUN if runs else STROLL
		if _direction.dot(Vector3.FORWARD.rotated(Vector3.UP, _yaw)) < -0.5 * _direction.length():
			pace *= BACKWARDS
		var wish := _around_obstacles(_direction) * pace
		_stride = _stride.move_toward(wish, (SPEEDING_UP if wish.length() > _stride.length() else SLOWING) * delta)
		unit.mover.steering = _stride
	_swing_on(delta)
	if _company:
		_company.update(delta)
	if (Engine.get_physics_frames() + unit.entity_id) % REFILL_INTERVAL == 0:
		_line_up()
	if (Engine.get_physics_frames() + unit.entity_id) % REFILL_INTERVAL == 0 and unit.arrows < _mind().quiver(unit.owner_id) and _near_a_store():
		unit.arrows += 1
	if (Engine.get_physics_frames() + unit.entity_id) % REFILL_INTERVAL == 0 and unit.bolts < Unit.BOLTS and _near_a_store():
		unit.bolts += 1


## On foot, with breath for it.
func is_sprinting() -> bool:
	return _sprinting and not unit.is_riding()


## A blow or a shot in that direction. [param power] is how far it was drawn, from 0 to 1. A blow takes a moment to get
## there; see [Swing].
func strike(yaw: float, pitch: float, power: float, left := false, side := Swing.ANY, both := false) -> void:
	var attacker := unit.attacker
	var attack := attack_in_hand(left)
	var strength := clampf(power, 0.0, 1.0)
	if is_serving():
		_serve(yaw, pitch, strength)
		return
	if ready_in(left) > 0.0 or _guards:
		return
	var spell := (Arms.find(off_hand()) if left else arm()).spell if not left or strikes_left() else null
	if attack == null and spell == null:
		return
	_yaw = yaw
	if not unit.is_riding():
		unit.rotation.y = yaw
	var direction := Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3.FORWARD
	var eyes := muzzle()
	if spell:
		if strength >= GATHERED:
			_cast(spell, eyes, direction, left, both and casts_both())
		return
	var prey := mark() if attack.projectile_speed <= 0.0 and (Arms.find(off_hand()) if left else arm()).assassinates else []
	var powered := false
	if strength >= POWERED and attack.projectile_speed <= 0.0:
		powered = _mind().spend_stamina(unit.owner_id, power_cost(left))
		if not powered:
			strength = minf(strength, UNPOWERED)
	var harm := _skill_with(attack, left) * float(mini(WORTH, unit.squad.size)) / unit.squad.alive * lerpf(WEAKEST, STRONGEST, strength)
	var quick := _mind().quickness(unit.owner_id)
	if attack.projectile_speed > 0.0:
		if attack.kind == AttackData.Kind.ARROW:
			if shots_left() <= 0:
				EventBus.notice.emit(unit.owner_id, "No %s left. Refill at a keep, a wall or a camp" % ("bolts" if attack.is_crossbow else "arrows"))
				return
			if attack.is_crossbow:
				unit.bolts -= 1
				strength = 1.0
				harm = _skill_with(attack, left) * float(mini(WORTH, unit.squad.size)) / unit.squad.alive * STRONGEST
			else:
				unit.arrows -= 1
		attacker.cooldown_left = attack.cooldown / attacker.rate * 0.5 / quick
		unit.game.combat.shoot(attack, unit, eyes + direction * 0.4, velocity_of(yaw, pitch, strength), harm * _mind().harm_by(unit, attack) * unit.take_surprise(null))
		return
	var pause := attack.cooldown / attacker.rate * RECOVERY / quick
	if left:
		_left_cooldown = pause
		attacker.cooldown_left = maxf(attacker.cooldown_left, OTHER_HAND)
	else:
		attacker.cooldown_left = pause
		_left_cooldown = maxf(_left_cooldown, OTHER_HAND)
	var swing := Swing.new()
	swing.arm = Arms.find(off_hand()) if left else arm()
	swing.attack = attack
	swing.is_left = left
	swing.side = swing.arm.pick(side, left)
	swing.yaw = yaw
	swing.pitch = pitch
	swing.power = strength
	swing.powered = powered
	swing.harm = harm * Swing.FORCE[swing.side] / Swing.FORCE[swing.arm.natural(left)]
	swing.passes = (swing.arm.passes if swing.side in [Swing.Side.LEFT, Swing.Side.RIGHT] else 1) + int(strength >= 0.95 and _mind().has(unit.owner_id, CharacterSystem.Skill.CLEAVE))
	swing.reach = (attacker.reach if _is_main(left) else attack.reach) + unit.data.radius + (0.8 if unit.is_riding() else 0.4)
	if swing.side == Swing.Side.THRUST and swing.arm.way != ArmData.Way.THRUST:
		swing.reach += Swing.LUNGE
	_swings.append(swing)
	if prey:
		swing.passes = 0
		unit.game.combat.assassinate(unit, prey[0], prey[1], attack)
		return
	for other in unit.game.combat.units_near(unit.global_position, swing.reach + SEEN_FROM):
		if unit.game.diplomacy.are_enemies(unit.owner_id, other.owner_id):
			other.attacker.see_coming(swing.side, powered)


## Somebody right in front of one who hasn't noticed anything, seen from behind, for the dagger: [unit, which of them], or
## nothing. Only while sneaking.
func mark() -> Array:
	if not unit.sneaking or unit.is_riding() or not _has_dagger():
		return []
	var look := Vector3.FORWARD.rotated(Vector3.UP, _yaw)
	var at := unit.global_position
	var best := []
	var closest := STAB
	for other in unit.game.combat.units_near(at, STAB + CombatSystem.BODY_REACH):
		if not unit.game.combat.are_enemies(unit.owner_id, other.owner_id) or other.data.is_machine() or other.is_hidden():
			continue
		for i in other.squad.alive:
			var way := (other.squad.stands_at(i) - at) * Vector3(1, 0, 1)
			var away := maxf(way.length() - other.data.radius * float(other.squad.size == 1), 0.0)
			if away > closest or other.squad.is_mounted(i) or way.normalized().dot(look) < AHEAD or way.normalized().dot(-other.squad.facing(i).z.normalized()) < ITS_BACK:
				continue
			closest = away
			best = [other, i]
	return best if best and not unit.game.combat.is_noticed(unit, (best[0] as Unit).owner_id) else []


func _has_dagger() -> bool:
	return arm().assassinates or (strikes_left() and Arms.find(off_hand()).assassinates)


## Whether both hands hold the same spell, one that has more force that way: it hurts or heals.
func casts_both() -> bool:
	var spell := arm().spell
	return spell != null and off_hand() == spell.id and (spell.strike != null or spell.heal > 0.0)


## Magicka instead of rest. Bolts fly where one looks, and the rest lands there, or around oneself.
func _cast(spell: Ability, eyes: Vector3, direction: Vector3, left: bool, both := false) -> void:
	if spell.heal > 0.0 and unit.game.outlaw.is_outlaw(unit):
		EventBus.notice.emit(unit.owner_id, "Only rest by a fire can heal you now")
		return
	both = both and _mind().magicka(unit.owner_id) >= spell.effort * BOTH_COST # Or else with one.
	if not _mind().spend_magicka(unit.owner_id, spell.effort * (BOTH_COST if both else 1.0)):
		EventBus.notice.emit(unit.owner_id, "Not enough magicka for %s" % spell.display_name)
		return
	var pause := Arms.find(spell.id).swing / _mind().quickness(unit.owner_id)
	if both:
		_left_cooldown = pause
		unit.attacker.cooldown_left = pause
	elif left:
		_left_cooldown = pause
		unit.attacker.cooldown_left = maxf(unit.attacker.cooldown_left, OTHER_HAND)
	else:
		unit.attacker.cooldown_left = pause
		_left_cooldown = maxf(_left_cooldown, OTHER_HAND)
	var share := (1.0 if spell.id in Arms.FIRST_SPELLS or spell.strike == null else BY_HAND) * _mind().sorcery(unit.owner_id) * (BOTH_FORCE if both else 1.0)
	if spell.strike and spell.strike.projectile_speed > 0.0 and spell.shots == 1:
		var side := direction.cross(Vector3.UP).normalized() * (0.0 if both else -0.25 if left else 0.25)
		var target := eyes + direction * 14.0
		var from := eyes + direction * 0.4 + side + Vector3.DOWN * 0.15
		unit.game.combat.shoot(spell.strike, unit, from, (target - from).normalized() * spell.strike.projectile_speed * SHOT_SPEED,
				unit.spell_power() * share * unit.take_surprise(null))
		return
	unit.use_ability(spell, _spot(eyes, direction, spell.reach), share)


## Whom or what one looks at, no further than that.
func _spot(eyes: Vector3, direction: Vector3, reach: float) -> Vector3:
	if reach <= 0.0:
		return unit.global_position
	var met := unit.game.combat.body_at(unit.owner_id, eyes, eyes + direction * reach, 0.15)
	if met:
		return (met[0] as Unit).squad.stands_at(met[1])
	if unit.game.terrain.is_indoors(eyes.x):
		var down := eyes.y - unit.global_position.y
		return eyes + direction * minf(reach, down / maxf(-direction.y, 0.001))
	var ground: Variant = unit.game.terrain.intersect_ray(eyes, direction)
	return ground if ground != null else eyes + direction * reach


## Blows on their way, for those who want to see them.
func swings() -> Array[Swing]:
	return _swings


## From where the arms begin, to the tip of the blade when that much of its way is done: [hilt, tip].
func blade(swing: Swing, share: float) -> PackedVector3Array:
	var shoulder := muzzle() + Vector3.DOWN * Swing.SHOULDER * unit.data.soldier_scale
	var way := swing.direction(share, unit.is_riding())
	return [shoulder + way * Swing.GRIP, shoulder + way * swing.length(share)]


## Moves every blow on, and hits what it touches.
func _swing_on(delta: float) -> void:
	for swing in _swings.duplicate() as Array[Swing]:
		swing.yaw = _yaw
		for step in Swing.STEPS:
			swing.time += delta / Swing.STEPS
			var share := inverse_lerp(Swing.BEGINS, Swing.ENDS, swing.time / swing.arm.swing)
			if share < 0.0:
				continue
			if share > 1.0 or swing.passes <= 0:
				break
			var line := blade(swing, share)
			var met := unit.game.combat.body_at(unit.owner_id, line[0], line[1], Swing.THICKNESS, swing.touched)
			if met:
				_touch(swing, met)
			elif not swing.has_hit and share >= 0.5:
				_touch_wall(swing, line)
		if swing.is_over():
			_swings.erase(swing)


## What it does to that body depends on where one aimed: a cut to the chest may well graze a chin on its way.
func _touch(swing: Swing, met: Array) -> void:
	var other: Unit = met[0]
	var combat := unit.game.combat
	swing.touched[Swing.key(other, met[1])] = true
	swing.passes -= 1
	var shoulder := muzzle() + Vector3.DOWN * Swing.SHOULDER * unit.data.soldier_scale
	var towards := other.squad.stands_at(met[1]) - shoulder
	var aim := Basis.from_euler(Vector3(swing.pitch, atan2(-towards.x, -towards.z), 0)) * Vector3.FORWARD
	var eyes := muzzle() + Vector3.DOWN * Swing.CHIN * unit.data.soldier_scale
	var part := combat.part_along(other, met[1], eyes, eyes + aim * swing.reach)
	var harm := swing.harm * combat.strike_part(unit, other, met[1], part)
	if swing.has_hit:
		harm *= Swing.SPENT if swing.arm.passes > 1 else CharacterSystem.CLEFT
	else:
		harm *= (1.0 + RIDE_HARM * _gallop) * pace_harm(other) * unit.take_impact(other.health) * unit.take_surprise(other.health)
	swing.has_hit = true
	combat.contact.emit(unit, met[3], part)
	if other.attacker.wards(met[1], swing.side) and not (swing.arm.breaks_guards() and swing.power >= 0.95):
		harm *= 1.0 - Attacker.WARDED
		swing.passes = 0
		combat.warded_off.emit(unit, other)
	other.attacker.expect(swing.side)
	if swing.powered:
		_stagger(other, POWER_STAGGER + swing.arm.staggers, POWER_SHOVE, true)
	if swing.arm.hex and swing.power >= 0.95:
		other.lay_hex(swing.arm.hex, unit.entity_id)
	combat.hit(swing.attack, unit.entity_id, other.health, harm * _mind().harm_by(unit, swing.attack, other.health))


## What a strong blow with the weapon in that hand costs: the heavier, the more.
## How much harder a blow on foot lands for closing on [param other]; 1 on horseback, where the gallop counts instead.
func pace_harm(other: Unit) -> float:
	if _gallop > 0.0 or unit.is_riding():
		return 1.0
	var towards := (other.global_position - unit.global_position) * Vector3(1, 0, 1)
	if towards.length() < 0.05:
		return 1.0
	var closing := _moving.dot(towards.normalized())
	return clampf(1.0 + PACE_HARM * closing, LEAST_PACE_HARM, MOST_PACE_HARM)


func power_cost(left := false) -> float:
	var swung := (Arms.find(off_hand()) if left and strikes_left() else arm()).swing
	return minf(POWER_COST * maxf(swung / STEADY, 0.7), MOST_POWER_COST)


## Pushes whoever is right ahead with the shield or the hilt, while warding off.
func bash(yaw: float) -> void:
	if is_serving() or unit.is_riding() or _down > 0.0 or not _guards or ready_in() > 0.0:
		return
	if not _mind().spend_stamina(unit.owner_id, BASH_COST):
		EventBus.notice.emit(unit.owner_id, "Too tired to bash")
		return
	_yaw = yaw
	unit.rotation.y = yaw
	unit.attacker.cooldown_left = BASH_PAUSE
	# No parrying straight after.
	_guarding = maxf(_guarding, PARRY_TIME * 2.0)
	var chest := muzzle() + Vector3.DOWN * 0.45 * unit.data.soldier_scale
	var met := unit.game.combat.body_at(unit.owner_id, chest, chest + Vector3.FORWARD.rotated(Vector3.UP, yaw) * (BASH_REACH + unit.data.radius), 0.35)
	if met.is_empty():
		return
	var other: Unit = met[0]
	unit.game.combat.contact.emit(unit, met[3], HurtBoxes.Part.BODY)
	_stagger(other, BASH_STAGGER, BASH_SHOVE, false)
	if _bash == null:
		_bash = AttackData.new()
		_bash.damage = BASH_HARM
		_bash.kind = AttackData.Kind.CRUSHING
		_bash.hit_sound = &"club"
	unit.game.combat.hit(_bash, unit.entity_id, other.health, unit.attacker.damage_multiplier)


## Throws them off balance for so many seconds, and pushes them back if they stand alone.
func _stagger(other: Unit, seconds: float, shove: float, power: bool) -> void:
	if other.data.is_machine() or other.data.is_boat or other.health.is_dead():
		return
	other.attacker.stagger(seconds)
	if other.led():
		other.led().knock(seconds * 0.5)
	var away := (other.global_position - unit.global_position) * Vector3(1, 0, 1)
	if shove > 0.0 and other.squad.alive == 1 and not other.is_riding() and away.length() > 0.01:
		other.global_position += away.normalized() * shove
	unit.game.combat.staggered.emit(unit, other, power)


## Thrown off balance: for so many seconds one can neither walk nor ward off.
func knock(seconds: float) -> void:
	_down = maxf(_down, seconds)
	_guards = false


func _touch_wall(swing: Swing, line: PackedVector3Array) -> void:
	for step in 4:
		var at := line[0].lerp(line[1], (step + 1) / 4.0)
		var building := unit.game.combat.building_at(unit.owner_id, at)
		if building:
			swing.has_hit = true
			swing.passes = 0
			unit.game.combat.contact.emit(unit, at, HurtBoxes.Part.BODY)
			unit.game.combat.hit(swing.attack, unit.entity_id, building.health,
					swing.harm * _mind().harm_by(unit, swing.attack, building.health) * unit.take_impact(building.health) * unit.take_surprise(building.health))
			return


## Whatever whoever leads them has learned.
func _mind() -> CharacterSystem:
	return unit.game.characters


## With that weapon: a named one only helps with its own kind.
func _skill_with(attack: AttackData, left := false) -> float:
	var multiplier := unit.attacker.damage_multiplier
	if not _is_main(left):
		multiplier *= unit.squad.skilled_with(attack.kind) / unit.squad.skilled_damage()
	if unit.relic and not unit.is_changed():
		multiplier /= 1.0 if unit.relic_helps(attack.kind) else 1.0 + Relics.of(unit.relic).damage()
	return multiplier


## Looses an engine, or what stands on the wall.
func _serve(yaw: float, pitch: float, strength: float) -> void:
	var building := post()
	var attacker := building.attacker if building else unit.attacker
	var attack := attacker.attack
	if attack == null or attacker.cooldown_left > 0.0:
		return
	_yaw = yaw
	var account := unit.game.economy.account(unit.owner_id)
	if building and account.wood < attack.wood:
		EventBus.notice.emit(unit.owner_id, "No wood left to use this")
		return
	account.wood -= attack.wood if building else 0.0
	attacker.cooldown_left = attack.cooldown / attacker.rate * SERVED
	var harm := attacker.damage_multiplier * lerpf(WEAKEST, STRONGEST, strength)
	if attack.projectile_speed > 0.0:
		unit.game.combat.shoot(attack, unit, muzzle(), velocity_of(yaw, pitch, strength), harm)
		return
	# A ram swings at whatever stands in front of it.
	var ahead := unit.global_position - unit.global_basis.z * (unit.data.radius + attacker.reach)
	var target := unit.game.combat.find_building(unit.owner_id, ahead, attacker.reach + 0.6, {}, true)
	if target == null:
		var front := unit.global_position + Vector3.UP
		var met := unit.game.combat.body_at(unit.owner_id, front, front - unit.global_basis.z * (attacker.reach + unit.data.radius + 0.7), 0.4)
		target = (met[0] as Unit).health if met else null
	if target:
		unit.game.combat.hit(attack, unit.entity_id, target, harm)


func _may_stay() -> bool:
	var building := post()
	return (building != null and building.owner_id == unit.owner_id and not building.breached and building.attacker.attack != null
			and building.distance_to(unit.global_position) <= ManCommand.REACH + 1.0)


## A crew turns the engine where its captain looks, and pushes it back and forth.
func _push(delta: float) -> void:
	var crew := unit.game.entities.get_unit(crew_id)
	if crew == null or crew.global_position.distance_to(unit.global_position) > CREW_LEASH or crew.order == null or crew.order.state != &"Follow":
		unit.clear_orders()
		return
	_heading = rotate_toward(_heading, _yaw, ENGINE_TURN * delta)
	unit.rotation.y = _heading
	var ahead := -unit.global_basis.z
	unit.mover.steering = ahead * ahead.dot(_direction)


## A boat goes where its bow points. Left and right turn it, the more the faster it goes, and forward and back pull
## on the oars; it carries way for a while. Its crew is aboard, see [HelmCommand].
func _sail(delta: float) -> void:
	var wish := _direction.rotated(Vector3.UP, -_yaw) # x to the right, z backwards, as one looks.
	var pull := clampf(-wish.z * (1.0 if _runs else WALK), -ASTERN, 1.0)
	_gallop = move_toward(_gallop, pull, delta / HEADWAY * (1.0 if absf(pull) > absf(_gallop) else 0.6))
	_heading = wrapf(_heading - wish.x * HELM_TURN * lerpf(0.4, 1.0, absf(_gallop)) * signf(_gallop + 0.01) * delta, -PI, PI)
	unit.rotation.y = _heading
	unit.mover.steering = -unit.global_basis.z * _gallop


## Horses don't go sideways, and need a run-up.
func _ride(delta: float) -> void:
	var wish := _direction.length() * (1.0 if _runs else WALK)
	if wish > 0.05:
		var towards := atan2(-_direction.x, -_direction.z)
		var off := absf(angle_difference(_heading, towards))
		_heading = rotate_toward(_heading, towards, lerpf(TURN, GALLOP_TURN, _gallop) * delta)
		# Reined in for tight turns.
		wish *= clampf(1.3 - off, 0.0, 1.0)
	_gallop = move_toward(_gallop, wish, delta / GALLOP_TIME * (1.0 if wish > _gallop else 2.0))
	# A wall, or the edge of the water.
	var came := ((unit.global_position - _was_at) * Vector3(1, 0, 1)).length()
	_was_at = unit.global_position
	if _gallop > BALKING and came < unit.mover.speed * _gallop * delta * 0.3:
		_gallop = BALKING
	unit.rotation.y = _heading
	var ahead := -unit.global_basis.z
	if _gallop >= TRAMPLING:
		_trample(ahead)
	unit.mover.steering = (ahead if _gallop >= TRAMPLING else _around_obstacles(ahead)) * _gallop
	if _gallop >= TRAMPLING and _hits_a_trunk(ahead):
		_gallop = BALKING


## Runs over whoever is in the way. Spears stop a horse, and so does anything big.
func _trample(ahead: Vector3) -> void:
	var front := unit.global_position + ahead * unit.data.radius
	for other in unit.game.combat.units_near(front, 2.5):
		if not unit.game.diplomacy.are_enemies(other.owner_id, unit.owner_id) or absf(other.global_position.y - unit.global_position.y) > Attacker.ARMS_LENGTH:
			continue
		if ((other.global_position - front) * Vector3(1, 0, 1)).length() > other.data.radius + 0.6:
			continue
		var braced: bool = other.braces() or (other.data.attack and other.data.attack.multipliers.get(AttackData.Armor.CAVALRY, 1.0) > 1.0
				and other.data.attack.projectile_speed <= 0.0)
		if braced or other.squad.size == 1:
			if braced and _gallop >= TRAMPLING:
				unit.last_attacker = other.entity_id
				unit.hurt_mount(IMPALED * _gallop, true)
			_gallop = 0.0
			return
		if _age - _trampled.get(other.entity_id, -INF) < TRAMPLE_PAUSE:
			continue
		_trampled[other.entity_id] = _age
		if _hooves == null:
			_hooves = AttackData.new()
			_hooves.damage = TRAMPLE_HARM
			_hooves.hit_sound = &"club"
		unit.game.combat.hit(_hooves, unit.entity_id, other.health, _gallop * unit.squad.alive / unit.squad.size)
		_gallop *= 1.0 - TRAMPLE_COST


func _hits_a_trunk(ahead: Vector3) -> bool:
	return _around_obstacles(ahead).distance_to(ahead) > 0.3


## Share of such harm that gets through, coming from [param from]. Throws off whoever strikes too early.
func let_through(kind: AttackData.Kind, from: Unit) -> float:
	var frailty := _mind().frailty(unit.owner_id)
	warded = false
	if not _guards or from == null:
		return frailty
	var towards := ((from.global_position - unit.global_position) * Vector3(1, 0, 1)).normalized()
	if towards.dot(Vector3.FORWARD.rotated(Vector3.UP, _yaw)) < FRONT:
		return frailty
	var shielded := off_hand() == Arms.SHIELD
	var side := from.attacker.side if from.attacker.warns else Swing.ANY
	var knows_side := not shielded and _guard_side != Swing.ANY and side != Swing.ANY and RIGHT_SIDE.has(kind)
	if knows_side and side != _guard_side:
		return (1.0 - WRONG_SIDE) * frailty
	var parrying := PARRY_TIME * (CharacterSystem.GUARD_TIME if _mind().has(unit.owner_id, CharacterSystem.Skill.QUICK_GUARD) else 1.0)
	if _guarding < parrying and kind == AttackData.Kind.BLADE:
		from.attacker.cooldown_left += THROWN_OFF
		unit.game.combat.parried.emit(unit)
		return 0.0
	warded = true
	var shield := SHIELD if shielded else 0.0
	if shield and unit.worn(GearData.Slot.SHIELD):
		shield += unit.worn(GearData.Slot.SHIELD).guard
	var through := maxf(1.0 - (RIGHT_SIDE[kind] if knows_side else GUARD[kind]) - arm().guard - shield, 0.0)
	if _mind().tire(unit.owner_id, WARD_COST[kind] * (SHIELD_EASE if shielded else 1.0)) < 1.0:
		knock(GUARD_BROKEN)
		unit.game.combat.guard_broken.emit(unit)
		through = lerpf(through, 1.0, 0.5)
	return through * frailty


func _near_a_store() -> bool:
	var at := unit.game.interiors.outside(unit.global_position)
	for building in unit.game.entities.all_buildings():
		if (building.owner_id == unit.owner_id and building.is_complete()
				and (building.data.is_base or building.data.is_wall or building.data.is_camp or building.data.walkway > 0.0)
				and building.distance_to(at) < STORE_REACH):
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
