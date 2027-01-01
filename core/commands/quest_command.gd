class_name QuestCommand
extends Command
## Takes a notice from the board, puts it back, or hands over what it asks for.

enum Act { TAKE, DROP, DELIVER }

var act: Act
var quest_id: int


func _init(p_player_id: int, p_act: Act, p_quest_id: int) -> void:
	super(p_player_id)
	act = p_act
	quest_id = p_quest_id


func execute(game: Match) -> void:
	match act:
		Act.TAKE:
			game.quests.take(player_id, quest_id)
		Act.DROP:
			game.quests.drop(player_id, quest_id)
		Act.DELIVER:
			game.quests.deliver(player_id, quest_id)
