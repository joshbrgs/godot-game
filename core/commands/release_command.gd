class_name ReleaseCommand
extends Command
## Sends a building's garrison out.

var building_id: int


func _init(p_player_id: int, p_building_id: int) -> void:
	super(p_player_id)
	building_id = p_building_id


func execute(game: Match) -> void:
	var building := game.entities.get_building(building_id)
	if building and building.owner_id == player_id:
		building.garrison.release()
