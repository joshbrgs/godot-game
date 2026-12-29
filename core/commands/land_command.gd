class_name LandCommand
extends Command
## Boats let everyone off at the shore nearest to a place.

var unit_ids: PackedInt32Array
var target: Vector3
var queued: bool


func _init(p_player_id: int, p_unit_ids: PackedInt32Array, p_target: Vector3, p_queued := false) -> void:
	super(p_player_id)
	unit_ids = p_unit_ids
	target = p_target
	queued = p_queued


func execute(game: Match) -> void:
	for unit in own_units(game, unit_ids):
		if unit.data.is_boat and unit.passengers:
			unit.issue_order(UnitOrder.land(target), queued)
