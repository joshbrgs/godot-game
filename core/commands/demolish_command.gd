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
	if building == null or building.owner_id != player_id or (building.data.capturable and building.is_complete()) or building.breached:
		return
	if game.spoils.can_sack(building):
		game.spoils.sack(building)
		return
	var account := game.economy.account(player_id)
	if building.is_started():
		account.refund(building.data.cost, REFUND * building.health.fraction())
	elif building.founders > 0:
		_send_back(game, building)
	else:
		account.refund(building.data.cost)
	if building.upgrader.is_working():
		account.refund(building.upgrader.project.cost)
	for unit in building.producer.queue():
		account.refund(unit.cost)
	game.entities.remove(building_id)


## The caravans that are already there.
func _send_back(game: Match, site: Building) -> void:
	var wagon := game.get_unit_data(&"caravan")
	for i in site.founders - site.awaits:
		var beside := site.approach_point(site.global_position + Vector3.BACK.rotated(Vector3.UP, i * 1.2) * 20.0, wagon.radius + 0.5)
		game.entities.spawn_unit(wagon, player_id, game.navigation.closest_point(beside))
