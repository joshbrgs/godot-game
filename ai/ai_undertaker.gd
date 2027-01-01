class_name AiUndertaker
extends RefCounted
## Looks after battlefields: sends wagons for spoils. And after the dead: sends wagons for its own, has effigies made of others, and those of its own torn down.

## Never goes further from the keep than this for any of it.
const FAR := 220.0
## An effigy is worth a trip up to here.
const HOME_LAND := 60.0
## No more of them at a time, and not next to each other.
const MOST_EFFIGIES := 2
const MOST_IF_CRUEL := 5
const APART := 45.0
## From this much on it sends a wagon for what lies on a battlefield.
const WORTH_IT := 60.0
const WRECKERS := 3

var _ai: AiPlayer


func _init(ai: AiPlayer) -> void:
	_ai = ai


## Its own dead that a wagon could fetch now, the closest first.
func waiting() -> Array[Fallen]:
	var home := _ai.home()
	if home == null:
		return []
	var found := _ai.game.burials.lying.filter(func(f: Fallen) -> bool:
		return (f.owner_id == _ai.player_id and AiPlayer.flat_distance(f.position, home.global_position) < FAR
				and _ai.game.water.is_same_land(home.global_position, f.position) and not _ai.economy.is_dangerous(f.position)
				and not _ai.game.burials.is_dangerous(_ai.player_id, f.position)))
	found.sort_custom(func(a: Fallen, b: Fallen) -> bool:
		return AiPlayer.flat_distance(a.position, home.global_position) < AiPlayer.flat_distance(b.position, home.global_position))
	return found


## One wagon at a time; it looks for others by itself once it is there.
func fetch() -> void:
	var dead := waiting()
	var spoils := _spoils() if dead.is_empty() else ([] as Array[Spoils])
	if dead.is_empty() and spoils.is_empty():
		return
	var goal := _ai.game.navigation.closest_point(dead[0].position if dead else spoils[0].position)
	var free := _ai.game.placement.free_caravans(_ai.player_id)
	if free.any(func(u: Unit) -> bool: return u.order and AiPlayer.flat_distance(u.order.position, goal) < BurialSystem.PICKUP):
		return
	free = free.filter(func(u: Unit) -> bool: return u.is_idle())
	if free:
		_ai.submit(MoveCommand.new(_ai.player_id, PackedInt32Array([free[0].entity_id]), goal))


## Heaps that are worth a trip, the largest first.
func _spoils() -> Array[Spoils]:
	var home := _ai.home()
	if home == null:
		return []
	var found := _ai.game.spoils.known_to(_ai.player_id).filter(func(h: Spoils) -> bool:
		return (h.battle == null and SpoilsSystem.weight(h.haul) + 100.0 * h.haul.get("weapons", []).size() >= WORTH_IT and AiPlayer.flat_distance(h.position, home.global_position) < FAR
				and _ai.game.water.is_same_land(home.global_position, h.position) and not _ai.economy.is_dangerous(h.position)
				and not _ai.game.burials.is_dangerous(_ai.player_id, h.position)))
	found.sort_custom(func(a: Spoils, b: Spoils) -> bool: return SpoilsSystem.weight(a.haul) > SpoilsSystem.weight(b.haul))
	return found


## Whether it should train a wagon for them.
func needs_wagon() -> bool:
	return not waiting().is_empty() and not _ai.units().any(func(u: Unit) -> bool: return u.data.is_caravan)


## Returns the units that it leaves for others.
func think(reserve: Array[Unit]) -> Array[Unit]:
	var busy := reserve.filter(func(u: Unit) -> bool: return _is_at_it(u))
	var free := reserve.filter(func(u: Unit) -> bool: return u not in busy)
	if busy:
		return free
	var target := _effigy_to_wreck()
	if target and free.size() > WRECKERS:
		var strong := free.filter(func(u: Unit) -> bool: return not u.data.is_machine())
		strong.sort_custom(func(a: Unit, b: Unit) -> bool: return target.distance_to(a.global_position) < target.distance_to(b.global_position))
		return _send(free, strong.slice(0, WRECKERS), func(ids: PackedInt32Array) -> Command:
			return AttackCommand.new(_ai.player_id, ids, target.entity_id))
	var data := _ai.game.get_building_data(&"effigy")
	var standing := _ai.buildings().filter(func(b: Building) -> bool: return b.data.is_effigy)
	if standing.size() >= (MOST_IF_CRUEL if _ai.game.renown.is_cruel(_ai.player_id) else MOST_EFFIGIES) or not _ai.account().can_afford(data.cost):
		return free
	for unit in free:
		var fallen := _ai.game.burials.enemy_near(unit.global_position, _ai.player_id, BurialSystem.RAISING) if unit.data.can_place(data) and not unit.data.can_build() else null
		if fallen == null or standing.any(func(b: Building) -> bool: return b.distance_to(fallen.position) < APART) or _ai.game.burials.is_dangerous(_ai.player_id, fallen.position):
			continue
		var cell: Variant = _ai.economy.find_open_cell(data, fallen.position, BurialSystem.NEXT_TO_IT - 2.0)
		if cell != null:
			return _send(free, [unit], func(ids: PackedInt32Array) -> Command: return BuildCommand.new(_ai.player_id, ids, data.id, cell))
	return free


func _send(free: Array[Unit], chosen: Array, order: Callable) -> Array[Unit]:
	var ids := PackedInt32Array()
	for unit: Unit in chosen:
		ids.append(unit.entity_id)
	_ai.submit(order.call(ids))
	return free.filter(func(u: Unit) -> bool: return u not in chosen)


## Still raising one, or on the way to wreck one.
func _is_at_it(unit: Unit) -> bool:
	if unit.order == null or unit.order.target_id == 0:
		return false
	var building := _ai.game.entities.get_building(unit.order.target_id)
	return building != null and building.data.is_effigy and (building.owner_id != _ai.player_id or not building.is_complete())


func _effigy_to_wreck() -> BuildingSighting:
	if _ai.game.renown.is_cruel(_ai.player_id):
		return null # They don't mind it.
	var home := _ai.home().global_position
	for sighting in _ai.intel.buildings():
		if not sighting.data.is_effigy or sighting.distance_to(home) > HOME_LAND or _ai.economy.is_dangerous(sighting.position):
			continue
		var effigy := _ai.game.entities.get_building(sighting.entity_id)
		var fallen := _ai.game.burials.likeness(effigy) if effigy else null
		if fallen and fallen.owner_id == _ai.player_id and _ai.intel.is_hostile(sighting.owner_id):
			return sighting
	return null
