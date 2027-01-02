class_name SackCommand
extends Command
## Soldiers plunder a village that nobody defends any more; see [PlunderSystem].

var building_id: int


func _init(p_player_id: int, p_building_id: int) -> void:
	super(p_player_id)
	building_id = p_building_id


func execute(game: Match) -> void:
	var hall := game.entities.get_building(building_id)
	if hall:
		game.plunder.begin(player_id, hall)
