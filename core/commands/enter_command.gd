class_name EnterCommand
extends Command
## Go into a keep or a tavern with whoever follows, or out again; see [InteriorSystem].

var unit_id: int
## Zero to go outside.
var building_id: int


func _init(p_player_id: int, p_unit_id: int, p_building_id: int) -> void:
	super(p_player_id)
	unit_id = p_unit_id
	building_id = p_building_id


func execute(game: Match) -> void:
	for unit in own_units(game, PackedInt32Array([unit_id])):
		if building_id == 0:
			game.interiors.leave(unit)
		else:
			game.interiors.enter(unit, game.entities.get_building(building_id))
