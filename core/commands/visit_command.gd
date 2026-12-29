class_name VisitCommand
extends Command
## Do what there is to do where the captain stands in a room; see [method Interior.at_hand].

var unit_id: int
var what: StringName


func _init(p_player_id: int, p_unit_id: int, p_what: StringName) -> void:
	super(p_player_id)
	unit_id = p_unit_id
	what = p_what


func execute(game: Match) -> void:
	for unit in own_units(game, PackedInt32Array([unit_id])):
		if unit.led():
			game.interiors.visit(unit, what)
