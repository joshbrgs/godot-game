class_name EnterCommand
extends Command
## Go into a keep, a tavern, or a mine in the mountains with whoever follows, or out again; see [InteriorSystem].

var unit_id: int
## Zero to go outside. Less than that for a mine or a temple; see [method DelveSystem.id_of].
var building_id: int


func _init(p_player_id: int, p_unit_id: int, p_building_id: int) -> void:
	super(p_player_id)
	unit_id = p_unit_id
	building_id = p_building_id


func execute(game: Match) -> void:
	for unit in own_units(game, PackedInt32Array([unit_id])):
		if building_id == 0:
			game.interiors.leave(unit)
		elif building_id < 0:
			if game.delves.get_delve(building_id):
				game.interiors.enter_delve(unit, game.delves.get_delve(building_id))
		else:
			game.interiors.enter(unit, game.entities.get_building(building_id))
