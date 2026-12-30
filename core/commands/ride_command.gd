class_name RideCommand
extends Command
## A squad gets on its horses or off them. Those who have none, or too few, catch loose ones or buy some, which only works
## near a stable; a captain led in person has to ask the stable master. A captain without a horse takes that of a comrade.

const REACH := 14.0

enum Way { NOTHING, TAKE, CATCH, MOUNT, BUY, DISMOUNT }

var unit_id: int
var rides: bool


func _init(p_player_id: int, p_unit_id: int, p_rides: bool) -> void:
	super(p_player_id)
	unit_id = p_unit_id
	rides = p_rides


static func is_at_stable(game: Match, unit: Unit) -> bool:
	# A captain led in person has to go and ask the stable master.
	if unit.led():
		return game.tradesfolk.keeper_near(unit.owner_id, unit.global_position, &"stable") != null
	return game.placement.buildings_around(unit.global_position, REACH).any(func(b: Building) -> bool:
		return b.data.sells_horses and b.owner_id == unit.owner_id and b.is_complete())


## What they would do next about their horses, right here.
static func way_for(game: Match, unit: Unit) -> Way:
	if not (unit.data.can_have_horses() or unit.data.is_cavalry()) or unit.is_changed() or game.terrain.is_indoors(unit.global_position.x):
		return Way.NOTHING
	if unit.leader_afoot and unit.mounts > 0:
		return Way.TAKE
	if game.mounts.catchable(unit, MountSystem.REACH if unit.led() else MountSystem.CATCH):
		return Way.CATCH
	if unit.horses == Unit.Horses.LED:
		return Way.MOUNT
	if unit.mounts < unit.squad.alive and is_at_stable(game, unit):
		return Way.BUY
	return Way.DISMOUNT if unit.horses == Unit.Horses.RIDDEN else Way.NOTHING


func execute(game: Match) -> void:
	for unit in own_units(game, PackedInt32Array([unit_id])):
		if not rides:
			if unit.horses == Unit.Horses.RIDDEN:
				unit.set_horses(Unit.Horses.LED)
			continue
		if unit.led() and unit.led().post():
			continue
		match way_for(game, unit):
			Way.TAKE:
				unit.take_comrades_mount()
			Way.CATCH:
				game.mounts.catch_one(unit, game.mounts.catchable(unit, MountSystem.REACH if unit.led() else MountSystem.CATCH))
			Way.MOUNT:
				unit.set_horses(Unit.Horses.RIDDEN)
			Way.BUY:
				if game.economy.account(player_id).spend(unit.horse_price()):
					unit.gain_mounts(unit.squad.alive - unit.mounts)
				else:
					EventBus.notice.emit(player_id, "Horses for all of them cost %s" % unit.horse_price().describe())
			Way.NOTHING:
				if unit.data.can_have_horses():
					EventBus.notice.emit(player_id, "Horses are only sold at your stables")
