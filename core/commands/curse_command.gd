class_name CurseCommand
extends Command
## What cursed squads are to do about it: live with it, or have it cured. See [CurseSystem].

var unit_ids: PackedInt32Array
var choice: Curse.Choice


func _init(p_player_id: int, p_unit_ids: PackedInt32Array, p_choice: Curse.Choice) -> void:
	super(p_player_id)
	unit_ids = p_unit_ids
	choice = p_choice


func execute(game: Match) -> void:
	for unit in own_units(game, unit_ids):
		game.curses.choose(unit, choice)
