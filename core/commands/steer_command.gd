class_name SteerCommand
extends Command
## Where the captain of a unit walks and looks this tick.

var unit_id: int
var direction: Vector3
var yaw: float
var runs: bool
var guards: bool
## Where the weapon is held up, as one of [enum Swing.Side]. Otherwise everywhere, which stops less.
var side: int


func _init(p_player_id: int, p_unit_id: int, p_direction: Vector3, p_yaw: float, p_runs := false, p_guards := false, p_side := Swing.ANY) -> void:
	super(p_player_id)
	unit_id = p_unit_id
	direction = p_direction
	yaw = p_yaw
	runs = p_runs
	guards = p_guards
	side = p_side


func execute(game: Match) -> void:
	for unit in own_units(game, PackedInt32Array([unit_id])):
		if unit.led():
			unit.led().steer(direction, yaw, runs, guards, side)
