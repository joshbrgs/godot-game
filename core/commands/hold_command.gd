class_name HoldCommand
extends Command
## Puts something into one hand of the captain, in one of the two sets to change between. See [Arms].

var which: int
var left: bool
var arm_id: StringName


func _init(p_player_id: int, p_which: int, p_left: bool, p_arm_id: StringName) -> void:
	super(p_player_id)
	which = p_which
	left = p_left
	arm_id = p_arm_id


func execute(game: Match) -> void:
	game.characters.hold(player_id, clampi(which, 0, 1), left, arm_id)
