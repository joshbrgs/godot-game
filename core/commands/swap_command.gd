class_name SwapCommand
extends Command
## The captain of a unit takes the other weapon into his hands. See [member LedState.second].

var unit_id: int


func _init(p_player_id: int, p_unit_id: int) -> void:
	super(p_player_id)
	unit_id = p_unit_id


func execute(game: Match) -> void:
	for unit in own_units(game, PackedInt32Array([unit_id])):
		if unit.led():
			unit.led().swap()
