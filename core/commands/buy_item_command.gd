class_name BuyItemCommand
extends Command
## The hero buys something at a building nearby, and trades in what it replaces.

var building_id: int
var item_id: StringName


func _init(p_player_id: int, p_building_id: int, p_item_id: StringName) -> void:
	super(p_player_id)
	building_id = p_building_id
	item_id = p_item_id


func execute(game: Match) -> void:
	var building := game.entities.get_building(building_id)
	var unit := game.heroes.unit_of(player_id)
	var item := game.heroes.item(item_id)
	if (building == null or unit == null or item == null or building.owner_id != player_id
			or item not in game.heroes.stock(building)):
		return
	var hero := game.heroes.of(player_id)
	if hero.items.get(item.slot) == item:
		return
	if not game.heroes.is_at(unit, building):
		EventBus.notice.emit(player_id, "%s has to go there first" % hero.name)
	elif game.economy.try_spend(player_id, item.cost):
		var old := game.heroes.equip(hero, item)
		if old:
			game.economy.account(player_id).refund(old.cost, HeroSystem.RESALE)
