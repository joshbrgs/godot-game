class_name CallCommand
extends Command
## What a captain shouts to the squads within earshot.

enum Call { FOLLOW, HOLD, CHARGE }

const EARSHOT := 45.0
## A charge goes this far.
const CHARGE_LENGTH := 35.0

var unit_id: int
var what: Call


func _init(p_player_id: int, p_unit_id: int, p_what: Call) -> void:
	super(p_player_id)
	unit_id = p_unit_id
	what = p_what


func execute(game: Match) -> void:
	var captain := game.entities.get_unit(unit_id)
	if captain == null or captain.owner_id != player_id or captain.led() == null:
		return
	if captain.squad.company():
		captain.squad.company().call_out(what)
	var ids := PackedInt32Array()
	for unit in hearers(game, captain):
		match what:
			Call.FOLLOW: unit.issue_order(UnitOrder.follow(unit_id))
			Call.HOLD: unit.clear_orders()
			Call.CHARGE:
				unit.set_sneaking(false)
				ids.append(unit.entity_id)
	if ids:
		var goal := captain.global_position - captain.global_basis.z * CHARGE_LENGTH
		MoveCommand.new(player_id, ids, game.navigation.closest_point(goal), false, true).execute(game)


static func hearers(game: Match, captain: Unit) -> Array[Unit]:
	return game.combat.units_near(captain.global_position, EARSHOT).filter(func(unit: Unit) -> bool:
		return (unit != captain and unit.owner_id == captain.owner_id and not unit.data.is_machine() and not unit.data.is_lord
				and (unit.data.attack != null or unit.data.heal_power > 0.0) and unit.led() == null))
