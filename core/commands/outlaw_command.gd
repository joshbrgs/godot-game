class_name OutlawCommand
extends Command
## Something that only somebody on the run does: chop wood, pitch a camp, talk to an old friend. See
## [method OutlawSystem.at_hand].

var unit_id: int
var what: StringName


func _init(p_player_id: int, p_unit_id: int, p_what: StringName) -> void:
	super(p_player_id)
	unit_id = p_unit_id
	what = p_what


func execute(game: Match) -> void:
	for unit in own_units(game, PackedInt32Array([unit_id])):
		if game.outlaw.is_outlaw(unit):
			game.outlaw.act(unit, what)
