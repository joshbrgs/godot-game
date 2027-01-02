class_name RecoverySystem
extends Node
## Gives health back: slowly to anyone resting near a keep, or for boats a boathouse, faster to whoever a healer tends.
## Only wounds close. Fallen soldiers of a squad stay dead.

## Ticks between rounds.
const INTERVAL := 15
## How far from a keep's walls units can rest, in metres.
const REST_RADIUS := 16.0
## Seconds without being hit before resting helps.
const REST_DELAY := 8.0
## Share of full health regained per second of rest.
const REST_RATE := 0.015
## The same for a captain's own wounds, anywhere.
const BREATHER := 0.006
## Peoples who mend by themselves do so at this share of that rate, and at full rate where there are trees.
const ALONE := 0.5
## Share of a shield that is mended per second.
const MENDING := 0.025

var _game: Match


func setup(game: Match) -> void:
	_game = game


func _physics_process(delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0:
		return
	var seconds := delta * INTERVAL
	for unit in _game.entities.awake_units():
		if unit.data.heal_power > 0.0:
			var patient := find_patient(unit, unit.data.heal_reach)
			if patient:
				patient.health.heal(unit.data.heal_power * unit.squad.alive / unit.squad.size * seconds)
		if (unit.shield_wear > 0.0 or unit.own_shield_wear > 0.0) and _is_resting(unit):
			unit.mend_shields(MENDING * seconds)
		if unit.vigour < 1.0 and unit.can_heal() and _game.time_played - unit.last_hurt >= REST_DELAY:
			unit.vigour = minf(unit.vigour + (REST_RATE * 2.0 if _is_resting(unit) else BREATHER) * seconds, 1.0)
		if _is_hurt(unit):
			if _is_resting(unit):
				if not _game.outlaw.is_outlaw(unit) or _game.outlaw.eat(REST_RATE * seconds):
					unit.health.heal(unit.health.maximum * REST_RATE * seconds)
			elif mends_alone(unit) and _game.time_played - unit.last_hurt >= REST_DELAY:
				unit.health.heal(unit.health.maximum * REST_RATE * (1.0 if unit.is_among_trees() else ALONE) * seconds)


## Without a keep, a fire or a healer. What has no life of its own doesn't.
func mends_alone(unit: Unit) -> bool:
	var faction := _game.faction_of(unit.owner_id)
	return faction != null and faction.mends_alone and not unit.data.is_machine() and not unit.data.is_boat


## Whoever of the same side near [param healer] is worst off, or null. Nobody tends those who have turned.
func find_patient(healer: Unit, radius: float) -> Unit:
	var best: Unit = null
	for unit in _game.combat.units_near(healer.global_position, radius):
		if (unit.owner_id == healer.owner_id and unit != healer and _is_hurt(unit) and not unit.data.is_machine() and not (unit.curse and unit.curse.is_turned())
				and (best == null or unit.health.fraction() < best.health.fraction())):
			best = unit
	return best


func _is_hurt(unit: Unit) -> bool:
	return unit.health.fraction() < 0.999 and unit.can_heal()


func _is_resting(unit: Unit) -> bool:
	if _game.time_played - unit.last_hurt < REST_DELAY:
		return false
	if unit.data.is_boat:
		var harbour := _game.economy.nearest_boathouse(unit.owner_id, unit.global_position)
		return harbour != null and harbour.distance_to(unit.global_position) <= REST_RADIUS
	if _game.wanderer.is_welcome(unit):
		return true
	if _game.rest.camp_near(unit.owner_id, unit.global_position):
		return true
	return _game.placement.keeps_of(unit.owner_id).any(func(keep: Building) -> bool:
		return keep.distance_to(unit.global_position) <= REST_RADIUS)
