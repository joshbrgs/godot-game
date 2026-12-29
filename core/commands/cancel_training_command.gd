class_name CancelTrainingCommand
extends Command
## Cancels the work on an upgrade, or else the most recently queued unit, for a full refund.

var building_id: int


func _init(p_player_id: int, p_building_id: int) -> void:
	super(p_player_id)
	building_id = p_building_id


func execute(game: Match) -> void:
	var building := game.entities.get_building(building_id)
	if building == null or building.owner_id != player_id:
		return
	if building.upgrader.is_working():
		game.economy.account(player_id).refund(building.upgrader.project.cost)
		building.upgrader.cancel()
		return
	var cancelled := building.producer.cancel_last()
	if cancelled:
		game.economy.account(player_id).refund(game.heroes.price_of(cancelled, player_id))
