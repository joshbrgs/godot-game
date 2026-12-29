class_name SneakCommand
extends Command
## Go on crouched, or get up. See [method Unit.set_sneaking].

var unit_ids: PackedInt32Array
var sneaks: bool


func _init(p_player_id: int, p_unit_ids: PackedInt32Array, p_sneaks: bool) -> void:
	super(p_player_id)
	unit_ids = p_unit_ids
	sneaks = p_sneaks


func execute(game: Match) -> void:
	for unit in own_units(game, unit_ids):
		if unit.data.can_sneak():
			unit.set_sneaking(sneaks)
