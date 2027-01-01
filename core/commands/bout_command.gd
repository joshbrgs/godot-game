class_name BoutCommand
extends Command
## Whoever is led in person steps into the ring of the proving grounds they are in; see [Bouts].

var unit_id: int
var kind: Bouts.Kind


func _init(p_player_id: int, p_unit_id: int, p_kind: Bouts.Kind) -> void:
	super(p_player_id)
	unit_id = p_unit_id
	kind = p_kind


func execute(game: Match) -> void:
	for unit in own_units(game, PackedInt32Array([unit_id])):
		var room := game.interiors.room_at(unit.global_position)
		if room and room.is_there():
			game.bouts.begin(unit, room.building(), kind)
