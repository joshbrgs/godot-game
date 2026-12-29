class_name DigCommand
extends Command
## Decides what happens at a dig. See [DigChoice].

var building_id: int
var choice: StringName


func _init(p_player_id: int, p_building_id: int, p_choice: StringName) -> void:
	super(p_player_id)
	building_id = p_building_id
	choice = p_choice


func execute(game: Match) -> void:
	var camp := game.entities.get_building(building_id)
	if camp and camp.owner_id == player_id and DigChoice.ALL.has(choice) and DigChoice.of(choice) in game.digs.choices(camp):
		game.digs.decide(camp, choice)
