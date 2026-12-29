class_name SpendPointCommand
extends Command
## A point for a stat, or for a skill, of whoever the player is in person.

var is_skill: bool
var which: int


func _init(p_player_id: int, p_is_skill: bool, p_which: int) -> void:
	super(p_player_id)
	is_skill = p_is_skill
	which = p_which


func execute(game: Match) -> void:
	if is_skill:
		game.characters.learn(player_id, which as CharacterSystem.Skill)
	else:
		game.characters.raise(player_id, which as CharacterSystem.Stat)
