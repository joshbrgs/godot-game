class_name AssistBuildCommand
extends Command
## Sends builders to an unfinished building, or to repair a damaged one.

var unit_ids: PackedInt32Array
var target_id: int
var queued: bool


func _init(p_player_id: int, p_unit_ids: PackedInt32Array, p_target_id: int, p_queued := false) -> void:
	super(p_player_id)
	unit_ids = p_unit_ids
	target_id = p_target_id
	queued = p_queued


func execute(game: Match) -> void:
	var building := game.entities.get_building(target_id)
	if building == null or building.owner_id != player_id or (building.is_complete() and not building.needs_repair()):
		return
	for unit in own_units(game, unit_ids):
		if unit.data.can_build() or (unit.data.is_caravan and building.awaits > 0 and (unit.haul.is_empty() or building.data.is_base)) or (unit.data.can_place(building.data) and building.data.is_camp):
			unit.issue_order(UnitOrder.build(target_id), queued)
