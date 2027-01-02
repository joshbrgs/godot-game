class_name WandererCommand
extends Command
## What somebody on their way up does: pitch a camp, hire a follower, buy a wagon, found a village or a keep. See
## [method WandererSystem.at_hand].

var unit_id: int
var what: StringName


func _init(p_player_id: int, p_unit_id: int, p_what: StringName) -> void:
	super(p_player_id)
	unit_id = p_unit_id
	what = p_what


func execute(game: Match) -> void:
	for unit in own_units(game, PackedInt32Array([unit_id])):
		game.wanderer.act(unit, what)
