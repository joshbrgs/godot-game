class_name AiSpells
extends RefCounted
## Decides when casters use what they know, and when to fetch another tome.

## Friends hurt this badly are worth healing, and so many enemies are worth a spell.
const HURT := 0.6
const CROWD := 2
## Fetch a tome when this much stronger than whoever is seen next to it.
const ODDS := 1.6
const MIN_FORCE := 200.0
const GUARD_RADIUS := 14.0

var _ai: AiPlayer


func _init(ai: AiPlayer) -> void:
	_ai = ai


## The nearest tome that [param force] could take, or INF.
func tome_for(force: Array[Unit]) -> Vector3:
	var best := Vector3.INF
	var home := _ai.home().global_position
	var ours := AiPlayer.strength(force)
	if ours < MIN_FORCE:
		return best
	for at in _ai.game.tomes.wanted_by(_ai.player_id):
		if (_ai.game.water.is_same_land(home, at) and _ai.intel.strength_near(at, GUARD_RADIUS) * ODDS < ours
				and AiPlayer.flat_distance(home, at) < AiPlayer.flat_distance(home, best)):
			best = at
	return best


## Where to use an ability right now, or null to wait. [param enemies] are those nearby that can be seen.
func spot_for(unit: Unit, ability: Ability, enemies: Array[Unit]) -> Variant:
	if ability.leaps and ability.strike == null:
		# Only good for getting away.
		var home := _ai.home()
		return home.global_position if home and unit.health.fraction() < HURT / 2.0 else null
	if ability.heal > 0.0:
		var hurt := _ai.game.combat.units_near(unit.global_position, ability.radius).filter(func(u: Unit) -> bool:
			return u.owner_id == unit.owner_id and u.health.fraction() < HURT)
		return unit.global_position if hurt.size() >= CROWD or unit.health.fraction() < HURT else null
	if ability.summons:
		return unit.global_position if enemies.size() >= CROWD else null
	if ability.hex:
		enemies = enemies.filter(func(u: Unit) -> bool: return u.hex == null)
	var best: Variant = null
	var most := 0
	for enemy in enemies:
		# Around the caster, or around whoever has the most others next to them.
		var at := enemy.global_position if ability.is_aimed() else unit.global_position
		if AiPlayer.flat_distance(at, unit.global_position) > ability.reach + 0.1:
			continue
		var hit := enemies.filter(func(u: Unit) -> bool: return AiPlayer.flat_distance(u.global_position, at) <= ability.radius).size()
		if hit > most or best == null:
			most = hit
			best = at
	return best if most >= CROWD else null
