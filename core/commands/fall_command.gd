class_name FallCommand
extends Command
## Whoever the player was in person has died.


func execute(game: Match) -> void:
	game.characters.fall(player_id)
