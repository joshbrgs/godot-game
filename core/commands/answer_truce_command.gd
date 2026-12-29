class_name AnswerTruceCommand
extends Command

var from: int
var accepts: bool


func _init(p_player_id: int, p_from: int, p_accepts: bool) -> void:
	super(p_player_id)
	from = p_from
	accepts = p_accepts


func execute(game: Match) -> void:
	game.diplomacy.answer(player_id, from, accepts)
