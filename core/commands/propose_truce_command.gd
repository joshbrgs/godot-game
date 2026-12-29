class_name ProposeTruceCommand
extends Command
## Offers another player a truce, with gold on top, or against some if that is below zero.

var other: int
var days: int
var gold: int


func _init(p_player_id: int, p_other: int, p_days: int, p_gold := 0) -> void:
	super(p_player_id)
	other = p_other
	days = p_days
	gold = p_gold


func execute(game: Match) -> void:
	game.diplomacy.propose(player_id, other, days, gold)
