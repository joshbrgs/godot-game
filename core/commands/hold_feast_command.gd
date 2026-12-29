class_name HoldFeastCommand
extends Command

var keep_id: int


func _init(p_player_id: int, p_keep_id: int) -> void:
	super(p_player_id)
	keep_id = p_keep_id


func execute(game: Match) -> void:
	var keep := game.entities.get_building(keep_id)
	if keep and keep.owner_id == player_id:
		game.court.hold_feast(keep)
