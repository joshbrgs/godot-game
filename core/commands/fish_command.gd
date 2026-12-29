class_name FishCommand
extends Command
## Sends fishing boats to the shoal nearest to a point.

var unit_ids: PackedInt32Array
var near: Vector3
var queued: bool


func _init(p_player_id: int, p_unit_ids: PackedInt32Array, p_near: Vector3, p_queued := false) -> void:
	super(p_player_id)
	unit_ids = p_unit_ids
	near = p_near
	queued = p_queued


func execute(game: Match) -> void:
	for unit in own_units(game, unit_ids):
		if unit.data.fish_rate > 0.0:
			unit.issue_order(UnitOrder.fish(near), queued)
