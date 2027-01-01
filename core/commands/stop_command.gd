class_name StopCommand
extends Command

var unit_ids: PackedInt32Array


func _init(p_player_id: int, p_unit_ids: PackedInt32Array) -> void:
	super(p_player_id)
	unit_ids = p_unit_ids


func execute(game: Match) -> void:
	for unit in own_units(game, unit_ids):
		game.watch.relieve(unit)
		unit.clear_orders()
