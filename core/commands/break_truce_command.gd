class_name BreakTruceCommand
extends Command

var other: int


func _init(p_player_id: int, p_other: int) -> void:
	super(p_player_id)
	other = p_other


func execute(game: Match) -> void:
	game.diplomacy.break_truce(player_id, other)
