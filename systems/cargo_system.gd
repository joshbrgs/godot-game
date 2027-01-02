class_name CargoSystem
extends Node
## What caravans carry, and the armoury of each player. Finds are only worth something once a wagon has reached one of
## its owner's keeps. A loaded wagon that is beaten isn't destroyed: it changes hands, with everything on it.
##
## A load is plain data: gold, ore, weapons with a name, and the fallen; see [DigSystem] and [BurialSystem] for those. Armour and shields for a squad are
## kept along with the weapons; see [GearData].

signal delivered(player_id: int, haul: Dictionary)

## What armour costs born smiths ([member Faction.smithcraft]), as a share.
const MASTERS_PRICE := 0.75
## Everything there is, the plainest first; see [GearData].
const GEAR: Array[GearData] = [
	preload("res://data/gear/padded.tres"), preload("res://data/gear/mail.tres"), preload("res://data/gear/plate.tres"),
	preload("res://data/gear/round_shield.tres"), preload("res://data/gear/kite_shield.tres"),
	preload("res://data/gear/barrow_mail.tres"), preload("res://data/gear/oathwall.tres"),
]
const INTERVAL := 10
## A wagon this close to the walls of a keep is unloaded, in metres.
const GATE := 6.0
## Squads only have to be around for that.
const DOORWAY := 16.0
## Weapons are handed out around keeps.
const ARMOURY_REACH := 30.0
## Health of a wagon that was taken, as a share.
const BATTERED := 0.4

var _game: Match
## Weapons and gear by player.
var _armouries: Dictionary[int, Array] = {}


func setup(game: Match) -> void:
	_game = game
	game.entities.unit_lost.connect(_change_hands)


func armoury(player_id: int) -> Array:
	return _armouries.get_or_add(player_id, [])


static func get_gear(id: StringName) -> GearData:
	for gear in GEAR:
		if gear.id == id:
			return gear
	return null


## For the screen: what it is and what it does.
static func describe_item(item: Dictionary) -> String:
	if item.has("gear"):
		var gear := get_gear(item.gear)
		return "%s\n%s" % [gear.description, gear.describe()] if gear else ""
	var made := Relics.of(item)
	var said := "%s\n%s" % [made.description, made.describe()] if made.description else made.describe()
	return "%s\nFor a captain: %s" % [said, Arms.find(made.arm).describe().to_lower()] if made.arm else said


static func slot_of(item: Dictionary) -> GearData.Slot:
	return get_gear(item.gear).slot if item.has("gear") else GearData.Slot.WEAPON


## Whether they could wear that. Trolls and machines can't wear anything.
static func fits(unit: Unit, gear: GearData) -> bool:
	if unit.data.attack == null or unit.data.is_machine() or (unit.data.soldiers == 1 and not unit.data.is_lord):
		return false
	if gear.slot == GearData.Slot.SHIELD and unit.data.needs_both_hands:
		return false
	return not (gear.only_melee and unit.data.attack.projectile_speed > 0.0) and not (gear.has_iron and unit.data.attack.kind == AttackData.Kind.MAGIC)


## What the smiths of that player know how to make, as good as their best smithy.
func wares(player_id: int) -> Array[GearData]:
	var best := smithing(player_id)
	return GEAR.filter(func(g: GearData) -> bool: return not g.is_rare() and g.tier <= best)


## How good their best smithy is, or zero without one.
func smithing(player_id: int) -> int:
	var best := 0
	for smithy in _smithies(player_id):
		best = maxi(best, smithy.upgrader.tier + int(_are_masters(player_id)))
	return best


## Born smiths make everything a tier earlier, and cheaper.
func _are_masters(player_id: int) -> bool:
	var faction := _game.faction_of(player_id)
	return faction != null and faction.smithcraft > 0.0


## What that costs this player.
func price(player_id: int, gear: GearData) -> Cost:
	return price_of(player_id, gear.cost)


func price_of(player_id: int, cost: Cost) -> Cost:
	return cost.scaled(MASTERS_PRICE) if _are_masters(player_id) else cost


## Into the armoury with it. False if they can't make or pay for it.
func buy(player_id: int, gear: GearData) -> bool:
	if gear not in wares(player_id):
		EventBus.notice.emit(player_id, "No smithy of yours can make that")
		return false
	if not _game.economy.account(player_id).spend(price(player_id, gear)):
		EventBus.notice.emit(player_id, "%s cost %s" % [gear.display_name, price(player_id, gear).describe()])
		return false
	armoury(player_id).append(gear.item())
	return true


static func describe(haul: Dictionary) -> String:
	var parts := PackedStringArray()
	for kind: String in SpoilsSystem.KINDS:
		if haul.get(kind, 0.0) >= 1.0:
			parts.append("%d %s" % [haul[kind], kind])
	var counts: Dictionary[String, int] = {}
	for weapon: Dictionary in haul.get("weapons", []):
		counts[weapon.name] = counts.get(weapon.name, 0) + 1
	for called in counts:
		parts.append(called if counts[called] == 1 else "%d × %s" % [counts[called], called])
	for dead: Dictionary in haul.get("fallen", []):
		parts.append(Fallen.title_of(dead))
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


## Those on the road that carry something: wagons, and squads with what they took.
func laden(player_id: int) -> Array[Unit]:
	return _game.entities.units_of(player_id).filter(func(u: Unit) -> bool: return not u.haul.is_empty())


## Squads do the same with what they took from a battlefield.
func unload(wagon: Unit) -> void:
	var haul := wagon.haul
	wagon.set_haul({})
	var account := _game.economy.account(wagon.owner_id)
	for kind: Account.Kind in Account.COLORS:
		account.add(kind, haul.get(Account.NAMES[kind], 0.0))
	armoury(wagon.owner_id).append_array(haul.get("weapons", []))
	if haul.get("fallen", []):
		_game.burials.bury(wagon.owner_id, haul.fallen, wagon.global_position)
		haul.erase("fallen")
	if describe(haul):
		EventBus.tell(wagon.owner_id, ("A wagon is home with %s" if wagon.data.is_caravan else "Spoils brought home: %s") % describe(haul))
	delivered.emit(wagon.owner_id, haul)


func _smithies(player_id: int) -> Array[Building]:
	return _game.entities.houses_of(player_id).filter(func(b: Building) -> bool:
		return b.data.id == &"smithy" and b.is_complete())


## All of [param units], which are that player's, for whom [method is_at_armoury] is so. Much quicker than asking for each.
func those_at_armoury(player_id: int, units: Array[Unit]) -> Array[Unit]:
	var places := _keeps(player_id) + _smithies(player_id)
	return units.filter(func(u: Unit) -> bool:
		var at := _game.interiors.outside(u.global_position)
		return places.any(func(k: Building) -> bool: return k.distance_to(at) <= ARMOURY_REACH))


## Whether weapons can be handed to that unit, or taken from it, where it is.
func is_at_armoury(unit: Unit) -> bool:
	var at := _game.interiors.outside(unit.global_position)
	return (_keeps(unit.owner_id) + _smithies(unit.owner_id)).any(func(k: Building) -> bool: return k.distance_to(at) <= ARMOURY_REACH)


## Gives a unit something from the armoury, and puts back what it had in its place. Without a name, only the latter,
## with what is in [param slot].
func equip(unit: Unit, item_name: String, slot := GearData.Slot.WEAPON) -> void:
	if not is_at_armoury(unit):
		EventBus.notice.emit(unit.owner_id, "Only close to one of your keeps or smithies")
		return
	var store := armoury(unit.owner_id)
	var found := store.filter(func(w: Dictionary) -> bool: return w.name == item_name)
	if item_name and (found.is_empty() or not _game.digs.suits(unit, found[0])):
		EventBus.notice.emit(unit.owner_id, "They have no use for that")
		return
	if found:
		slot = slot_of(found[0])
		store.remove_at(store.find(found[0]))
	if slot == GearData.Slot.WEAPON and unit.relic:
		store.append(unit.relic)
		unit.relic = {}
		unit.refresh_stats()
	elif unit.worn(slot):
		store.append(unit.worn(slot).item())
		unit.wear(slot, null)
	if found:
		_game.digs.arm(unit, found[0])


func save_state() -> Dictionary:
	return {armouries = _armouries}


func load_state(state: Dictionary) -> void:
	_armouries.assign(state.armouries)


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0:
		return
	for player_id in _game.player_count:
		for wagon in laden(player_id):
			if _keeps(player_id).any(func(k: Building) -> bool: return k.distance_to(wagon.global_position) <= (GATE if wagon.data.is_caravan else DOORWAY)):
				unload(wagon)


func _keeps(player_id: int) -> Array[Building]:
	return _game.entities.houses_of(player_id).filter(func(b: Building) -> bool:
		return b.data.is_base and b.is_complete() and not b.breached)


## Whoever beat it takes it along.
func _change_hands(wagon: Unit) -> void:
	for dead: Dictionary in wagon.haul.get("fallen", []):
		_game.burials.lay_down(dead, wagon.global_position)
	wagon.haul.erase("fallen")
	if describe(wagon.haul).is_empty() or not wagon.data.is_caravan:
		return # What squads carry is left on the ground; see [SpoilsSystem].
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
	EventBus.tell(wagon.owner_id, "They took a wagon with %s. Win it back before it reaches their keep" % describe(haul))
	EventBus.tell(taker, "A wagon with %s is yours, if you bring it home" % describe(haul))
