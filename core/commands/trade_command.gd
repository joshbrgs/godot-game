class_name TradeCommand
extends Command
## Somebody led in person buys from, or sells to, whoever keeps that building; see [TradeSystem].

var unit_id: int
var building_id: int
## A kind of goods, or the name of a weapon or a piece of gear.
var what: String
var buying: bool


func _init(p_player_id: int, p_unit_id: int, p_building_id: int, p_what: String, p_buying: bool) -> void:
	super(p_player_id)
	unit_id = p_unit_id
	building_id = p_building_id
	what = p_what
	buying = p_buying


func execute(game: Match) -> void:
	for unit in own_units(game, PackedInt32Array([unit_id])):
		if unit.led():
			var reason := game.trade.trade(unit, game.entities.get_building(building_id), what, buying)
			if reason:
				EventBus.notice.emit(player_id, reason)
