class_name UpgradeCommand
extends Command
## Starts raising a building to its next tier.

var building_id: int


func _init(p_player_id: int, p_building_id: int) -> void:
	super(p_player_id)
	building_id = p_building_id


func execute(game: Match) -> void:
	var building := game.entities.get_building(building_id)
	if building == null or building.owner_id != player_id or not building.is_complete() or building.breached:
		return
	var tier := building.upgrader.next()
	if tier == null or building.upgrader.is_working():
		return
	if game.economy.base_tier(player_id) < tier.base_tier:
		EventBus.notice.emit(player_id, "Needs a %s first" % game.economy.base_tier_name(tier.base_tier))
	elif game.economy.try_spend(player_id, tier.cost):
		building.upgrader.start(tier)
