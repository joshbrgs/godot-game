class_name RideCommand
extends Command
## A squad gets on its horses or off them. Those who have none buy some, which only works near a stable.

const REACH := 14.0

var unit_id: int
var rides: bool


func _init(p_player_id: int, p_unit_id: int, p_rides: bool) -> void:
	super(p_player_id)
	unit_id = p_unit_id
	rides = p_rides


static func is_at_stable(game: Match, unit: Unit) -> bool:
	return game.placement.buildings_around(unit.global_position, REACH).any(func(b: Building) -> bool:
		return b.data.sells_horses and b.owner_id == unit.owner_id and b.is_complete())


func execute(game: Match) -> void:
	for unit in own_units(game, PackedInt32Array([unit_id])):
		if not unit.data.can_have_horses():
			continue
		if not rides:
			if unit.horses == Unit.Horses.RIDDEN:
				unit.set_horses(Unit.Horses.LED)
			continue
		if unit.led() and unit.led().post():
			continue
		if unit.horses == Unit.Horses.NONE:
			if not is_at_stable(game, unit):
				EventBus.notice.emit(player_id, "Horses are only sold at your stables")
				continue
			if not game.economy.account(player_id).spend(unit.horse_price()):
				EventBus.notice.emit(player_id, "Horses for all of them cost %s" % unit.horse_price().describe())
				continue
		unit.set_horses(Unit.Horses.RIDDEN)
