class_name AttackCommand
extends Command

var unit_ids: PackedInt32Array
var target_id: int
var queued: bool


func _init(p_player_id: int, p_unit_ids: PackedInt32Array, p_target_id: int, p_queued := false) -> void:
	super(p_player_id)
	unit_ids = p_unit_ids
	target_id = p_target_id
	queued = p_queued


func execute(game: Match) -> void:
	var target := game.entities.get_health(target_id)
	if target == null or target.owner_id == player_id or not game.fog.is_known(player_id, target):
		return
	for unit in own_units(game, unit_ids):
		if unit.data.attack:
			unit.issue_order(UnitOrder.attack(target_id), queued)
