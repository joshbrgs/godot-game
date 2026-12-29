class_name CargoSystem
extends Node
## What caravans carry, and the armoury of each player. Finds are only worth something once a wagon has reached one of
## its owner's keeps. A loaded wagon that is beaten isn't destroyed: it changes hands, with everything on it.
##
## A load is plain data: gold, ore and weapons with a name; see [DigSystem] for those.

signal delivered(player_id: int, haul: Dictionary)

const INTERVAL := 10
## A wagon this close to the walls of a keep is unloaded, in metres.
const GATE := 6.0
## Weapons are handed out around keeps.
const ARMOURY_REACH := 30.0
## Health of a wagon that was taken, as a share.
const BATTERED := 0.4

var _game: Match
## Weapons by player.
var _armouries: Dictionary[int, Array] = {}


func setup(game: Match) -> void:
	_game = game
	game.entities.unit_lost.connect(_change_hands)


func armoury(player_id: int) -> Array:
	return _armouries.get_or_add(player_id, [])


static func describe(haul: Dictionary) -> String:
	var parts := PackedStringArray()
	for kind: String in ["gold", "ore"]:
		if haul.get(kind, 0.0) >= 1.0:
			parts.append("%d %s" % [haul[kind], kind])
	for weapon: Dictionary in haul.get("weapons", []):
		parts.append(weapon.name)
	return ", ".join(parts)


## Puts that on a wagon, which sets off for the nearest keep.
func load_up(wagon: Unit, haul: Dictionary) -> void:
	if describe(haul).is_empty():
		return
	wagon.set_haul(haul)
	var goal: Variant = way_home(wagon)
	if goal != null:
		wagon.issue_order(UnitOrder.move(goal))


## A place next to the closest keep where it can unload, or null.
func way_home(wagon: Unit) -> Variant:
	var best: Building = null
	for keep in _keeps(wagon.owner_id):
		if best == null or keep.distance_to(wagon.global_position) < best.distance_to(wagon.global_position):
			best = keep
	return best.approach_point(wagon.global_position, wagon.data.radius + 0.5) if best else null


## Those on the road that carry something.
func laden(player_id: int) -> Array[Unit]:
	return _game.entities.units_of(player_id).filter(func(u: Unit) -> bool: return not u.haul.is_empty())


func unload(wagon: Unit) -> void:
	var haul := wagon.haul
	wagon.set_haul({})
	var account := _game.economy.account(wagon.owner_id)
	account.gold += haul.get("gold", 0.0)
	account.ore += haul.get("ore", 0.0)
	armoury(wagon.owner_id).append_array(haul.get("weapons", []))
	EventBus.notice.emit(wagon.owner_id, "A wagon is home with %s" % describe(haul))
	delivered.emit(wagon.owner_id, haul)


## Whether weapons can be handed to that unit, or taken from it, where it is.
func is_at_armoury(unit: Unit) -> bool:
	return _keeps(unit.owner_id).any(func(k: Building) -> bool: return k.distance_to(unit.global_position) <= ARMOURY_REACH)


## Gives a unit a weapon from the armoury, and puts back the one it had. Without a name, only the latter.
func equip(unit: Unit, weapon_name: String) -> void:
	if not is_at_armoury(unit):
		EventBus.notice.emit(unit.owner_id, "Only close to one of your keeps")
		return
	var store := armoury(unit.owner_id)
	var found := store.filter(func(w: Dictionary) -> bool: return w.name == weapon_name)
	if weapon_name and (found.is_empty() or not _game.digs.suits(unit, found[0])):
		EventBus.notice.emit(unit.owner_id, "They have no use for that")
		return
	if unit.relic:
		store.append(unit.relic)
		unit.relic = {}
	if found:
		store.erase(found[0])
		_game.digs.arm(unit, found[0])
	else:
		unit.refresh_stats()


func save_state() -> Dictionary:
	return {armouries = _armouries}


func load_state(state: Dictionary) -> void:
	_armouries.assign(state.armouries)


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0:
		return
	for player_id in _game.player_count:
		for wagon in laden(player_id):
			if _keeps(player_id).any(func(k: Building) -> bool: return k.distance_to(wagon.global_position) <= GATE):
				unload(wagon)


func _keeps(player_id: int) -> Array[Building]:
	return _game.entities.all_buildings().filter(func(b: Building) -> bool:
		return b.data.is_base and b.owner_id == player_id and b.is_complete() and not b.breached)


## Whoever beat it takes it along.
func _change_hands(wagon: Unit) -> void:
	if wagon.haul.is_empty():
		return
	var health := _game.entities.get_health(wagon.last_attacker)
	var taker := health.owner_id if health else _game.neutral
	if taker == wagon.owner_id:
		return
	var haul := wagon.haul
	wagon.haul = {}
	var taken := _game.entities.spawn_unit(wagon.data, taker, wagon.global_position)
	taken.rotation.y = wagon.rotation.y
	taken.health.restore(taken.health.maximum * BATTERED)
	load_up(taken, haul)
	EventBus.notice.emit(wagon.owner_id, "They took a wagon with %s. Win it back before it reaches their keep" % describe(haul))
	EventBus.notice.emit(taker, "A wagon with %s is yours, if you bring it home" % describe(haul))
