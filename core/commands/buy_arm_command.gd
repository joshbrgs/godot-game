class_name BuyArmCommand
extends Command
## Has a smith make a weapon for the captain alone. It goes into their pack, for [HoldCommand].

var arm_id: StringName


func _init(p_player_id: int, p_arm_id: StringName) -> void:
	super(p_player_id)
	arm_id = p_arm_id


func execute(game: Match) -> void:
	var arm := Arms.find(arm_id)
	if arm == null:
		return
	for unit in game.entities.units_of(player_id):
		if unit.led() and game.tradesfolk.keeper_near(player_id, unit.global_position, &"smithy") == null:
			EventBus.notice.emit(player_id, "Talk to the smith at one of your smithies")
			return
	if game.characters.buy(player_id, arm):
		EventBus.notice.emit(player_id, "%s: in your pack. Take it in hand on the captain's page" % arm.display_name)
