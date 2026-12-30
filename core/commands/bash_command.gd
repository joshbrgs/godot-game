class_name BashCommand
extends Command
## The captain of a unit, warding off, pushes whoever is ahead with the shield or the hilt.

var unit_id: int
var yaw: float


func _init(p_player_id: int, p_unit_id: int, p_yaw: float) -> void:
	super(p_player_id)
	unit_id = p_unit_id
	yaw = p_yaw


func execute(game: Match) -> void:
	for unit in own_units(game, PackedInt32Array([unit_id])):
		if unit.led():
			unit.led().bash(yaw)
