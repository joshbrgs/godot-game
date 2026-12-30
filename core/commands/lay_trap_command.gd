class_name LayTrapCommand
extends Command
## The closest of these squads lays a trap on the road or in the woods near it, or uses powder if its people have
## any: against an enemy building close by, or else in the ground. A captain does so at once.

## How close a captain must be, and how long he has his hands full.
const REACH := 3.0
const BUSY := 1.5

var unit_ids: PackedInt32Array
## Where, more or less. INF for wherever they stand.
var near: Vector3


func _init(p_player_id: int, p_unit_ids: PackedInt32Array, p_near := Vector3.INF) -> void:
	super(p_player_id)
	unit_ids = p_unit_ids
	near = p_near


func execute(game: Match) -> void:
	var best: Unit = null
	var best_spot: Variant = null
	for unit in own_units(game, unit_ids):
		if not TrapSystem.may_lay(unit):
			continue
		var spot: Variant = game.traps.spot_for(unit, near if near != Vector3.INF and unit.led() == null else unit.global_position, REACH if unit.led() else TrapSystem.REACH)
		if spot != null and (best == null or unit.global_position.distance_to(spot) < best.global_position.distance_to(best_spot)):
			best = unit
			best_spot = spot
	if best == null:
		return
	if best.led() == null:
		var reason := game.traps.trouble(player_id, game.powder.is_at_target(player_id, best_spot))
		if reason:
			EventBus.notice.emit(player_id, reason)
		else:
			best.issue_order(UnitOrder.lay_trap(best_spot))
	elif best.attacker.cooldown_left <= 0.0 and game.traps.lay(player_id, best_spot, best.entity_id):
		best.attacker.cooldown_left = BUSY
