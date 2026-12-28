class_name StanceCommand
extends Command

var unit_ids: PackedInt32Array
var stance: Unit.Stance


func _init(p_player_id: int, p_unit_ids: PackedInt32Array, p_stance: Unit.Stance) -> void:
	super(p_player_id)
	unit_ids = p_unit_ids
	stance = p_stance


func execute(game: Match) -> void:
	for unit in own_units(game, unit_ids):
		unit.stance = stance
