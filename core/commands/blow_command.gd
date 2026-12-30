class_name BlowCommand
extends Command
## The captain of a unit strikes or shoots in some direction.

var unit_id: int
var yaw: float
var pitch: float
## How far it was drawn, from 0 to 1.
var power: float
## With what is in the left hand.
var left: bool
## From where, as one of [enum Swing.Side], or whichever comes naturally.
var side: int
## The same spell, gathered in both hands.
var both: bool


func _init(p_player_id: int, p_unit_id: int, p_yaw: float, p_pitch: float, p_power: float, p_left := false, p_side := Swing.ANY, p_both := false) -> void:
	super(p_player_id)
	unit_id = p_unit_id
	yaw = p_yaw
	pitch = p_pitch
	power = p_power
	left = p_left
	side = p_side
	both = p_both


func execute(game: Match) -> void:
	for unit in own_units(game, PackedInt32Array([unit_id])):
		if unit.led():
			unit.led().strike(yaw, pitch, power, left, side, both)
