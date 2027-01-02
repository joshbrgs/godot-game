class_name Nerve
extends RefCounted
## Whether a squad stands its ground. Losses, blows from the flank or from behind, and friends falling or running near
## them wear it down. When it is gone they run, deaf to orders, and they rally once they have got away and caught their
## breath. Nobody runs while more than half of them stand. The dead, machines, boats, lords and whoever a captain leads
## in person never run.

## Losing the whole squad would cost this much nerve; losing some of it, that share of it.
const LOSSES := 1.35
## Each blow from the flank or from behind.
const FLANK_BLOW := 0.01
const REAR_BLOW := 0.025
## A squad of theirs within [constant NEAR] is wiped out, or runs.
const FRIEND_FELL := 0.1
const FRIEND_FLED := 0.03
const NEAR := 18.0
## And what those who see an enemy run win back.
const FOE_FLED := 0.25
## A captain or a lord of theirs within so far: they lose only this share of what they would.
const STEADIED := 0.5
const STEADY_REACH := 20.0
## Below the first they waver, below the second they run, and above the third they come back.
const WAVERS := 0.45
const BREAKS := 0.2
const RALLIES := 0.6
## Won back each second with no enemy within [constant SAFE]; seconds between looking.
const CALMS := 0.04
const SAFE := 16.0
const LOOK := 0.5

var value := 1.0
var routing := false
## They ran in this fight, and have not been given an order since: beaten, though they may have rallied.
var fled := false
var _unit: Unit
var _look_left := 0.0
var _foes_near := false


func _init(unit: Unit) -> void:
	_unit = unit


## Whether nothing makes them run.
func fearless() -> bool:
	var data := _unit.data
	return data.fearless or data.attack == null or data.is_machine() or data.is_boat or data.is_lord or _unit.led() != null


func is_wavering() -> bool:
	return not routing and value < WAVERS


func update(delta: float) -> void:
	_look_left -= delta
	if _look_left <= 0.0:
		_look_left = LOOK
		_foes_near = not foes_near(SAFE).is_empty()
	if fearless():
		if routing:
			routing = false
		return
	if not _foes_near:
		value = minf(value + CALMS * delta, 1.0)
	if routing and not _foes_near and value >= RALLIES:
		routing = false
		EventBus.tell(_unit.owner_id, "%s rally" % _unit.data.display_name, EventBus.Weight.SMALL, &"nerve")
		_unit.rally()


## Struck: [param lost] soldiers fell, and [param ahead] is how far in front the blow came from, from -1 behind to 1.
## [param share] is how much of a whole squad's blow it was.
func struck(lost: int, ahead: float, share := 1.0) -> void:
	var cost := LOSSES * lost / maxf(_unit.squad.size, 1.0)
	if ahead <= CombatSystem.BACK:
		cost += REAR_BLOW * share
	elif ahead < CombatSystem.FRONT:
		cost += FLANK_BLOW * share
	shake(cost)


func shake(cost: float) -> void:
	if fearless() or routing or cost <= 0.0 or _unit.health.is_dead():
		return
	var was_steady := value >= WAVERS
	value = maxf(value - cost * (STEADIED if _steadied() else 1.0), 0.0)
	if value < BREAKS and _unit.squad.alive * 2 > _unit.squad.size:
		value = BREAKS # They waver, but nobody runs while most of them still stand.
	if value < BREAKS:
		routing = true
		fled = true
		EventBus.tell(_unit.owner_id, "%s are fleeing!" % _unit.data.display_name, EventBus.Weight.NEWS, &"fleeing")
		_unit.rout()
		_shake_friends(FRIEND_FLED)
		for foe in foes_near(NEAR):
			if not foe.nerve.routing:
				foe.nerve.value = minf(foe.nerve.value + FOE_FLED, 1.0)
	elif was_steady and value < WAVERS:
		EventBus.tell(_unit.owner_id, "%s are wavering" % _unit.data.display_name, EventBus.Weight.SMALL, &"nerve")


## They were wiped out: it shakes those of theirs around.
func fell() -> void:
	_shake_friends(FRIEND_FELL)


## Away from the enemies around, the nearer the more; zero if there are none.
func away() -> Vector3:
	var way := Vector3.ZERO
	for foe in foes_near(SAFE):
		var off := (_unit.global_position - foe.global_position) * Vector3(1, 0, 1)
		way += off / maxf(off.length_squared(), 1.0)
	return way.normalized() if way.length() > 0.0001 else Vector3.ZERO


func foes_near(radius: float) -> Array[Unit]:
	var found: Array[Unit] = []
	var combat := _unit.game.combat
	for other in combat.units_near(_unit.global_position, radius):
		if combat.are_enemies(_unit.owner_id, other.owner_id) and other.data.attack and not other.health.is_dead():
			found.append(other)
	return found


func _steadied() -> bool:
	for other in _unit.game.combat.units_near(_unit.global_position, STEADY_REACH):
		if other != _unit and other.owner_id == _unit.owner_id and (other.led() or other.data.is_lord):
			return true
	return false


func _shake_friends(cost: float) -> void:
	for other in _unit.game.combat.units_near(_unit.global_position, NEAR):
		if other != _unit and other.owner_id == _unit.owner_id and not other.health.is_dead():
			other.nerve.shake(cost)
