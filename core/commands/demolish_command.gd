class_name DemolishCommand
extends Command

## Share of the cost returned for a building in perfect health. Sites nobody has
## started on are returned in full.
const REFUND := 0.5

var building_id: int


func _init(p_player_id: int, p_building_id: int) -> void:
	super(p_player_id)
	building_id = p_building_id


func execute(game: Match) -> void:
	var building := game.entities.get_building(building_id)
	if building == null or building.owner_id != player_id or building.data.capturable or building.breached:
		return
	var account := game.economy.account(player_id)
	account.refund(building.data.cost, REFUND * building.health.fraction() if building.is_started() else 1.0)
	if building.upgrader.is_working():
		account.refund(building.upgrader.project.cost)
	for unit in building.producer.queue():
		account.refund(game.heroes.price_of(unit, player_id))
	game.entities.remove(building_id)
