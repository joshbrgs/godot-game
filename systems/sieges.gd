class_name Sieges
extends Node
## Keeps don't fall in an afternoon. As long as there is something in the stores, those inside mend what is broken, so that a keep
## never has less of its health left than of its stores. A siege uses those up: enough enemies who stay around it. Burning down what
## feeds it makes that quicker, and once the enemies are gone they fill up again. Only then can it be breached; see [LordSystem].

signal changed(keep: Building)

const INTERVAL := 30
## Enemies this close cut a keep off, if there are so many squads of them and no more of its own people who fight out there.
const AROUND := 58.0
const ENOUGH := 4
## How much a building with an income near the keep was worth to it, as a share of the stores.
const LOSS := 0.04
## Seconds that they have to stay before it is a siege, and that they have to be gone before it is over. Whoever only passes by, or
## burns a mill and runs, besieges nobody.
const SETTLED := 25.0
## Stores fill up again at that share of the pace at which a siege empties them.
const REFILL := 0.5
## What whoever takes a keep finds in it.
const LEFTOVERS := 0.3
## Days that stores last, by the size of the map. Without an entry they don't matter, as in the valley.
const DAYS: Dictionary[int, float] = {256: 0.4, 512: 1.0, 768: 1.25, 1024: 1.5, 1536: 2.0, 2048: 2.0, 3072: 2.0}
## Computer players besiege nobody before that day, and rest for so many days once they have taken a keep.
const FIRST: Dictionary[int, float] = {256: 2.0, 512: 6.0, 768: 7.0, 1024: 8.0, 1536: 10.0, 2048: 12.0, 3072: 14.0}
const REST: Dictionary[int, float] = {256: 0.75, 512: 3.0, 768: 3.0, 1024: 3.5, 1536: 4.0, 2048: 4.0, 3072: 4.0}
## They leave the only keep of a kingdom alone for that many times as long as the first day: a whole kingdom doesn't fall that soon.
const LAST := 2.5

## Days that full stores last. 0 if keeps fall as soon as they are beaten down.
var lasts := 0.0
var first_day := 0.0
var rest_days := 0.0

var _game: Match
## Shares from 0 to 1 by the id of the keep; whoever isn't in it has all.
var _stores: Dictionary[int, float] = {}
## Who is being besieged now, and who told them.
var _besieged: Dictionary[int, bool] = {}
## Seconds for which that has not been so any more, or not yet.
var _turning: Dictionary[int, float] = {}
## When each player took their last keep.
var _taken: Dictionary[int, float] = {}


func setup(game: Match) -> void:
	_game = game
	game.entities.building_lost.connect(_on_building_lost)


## As on a generated map of that size.
func begin(size: int) -> void:
	lasts = DAYS.get(size, 0.0)
	first_day = FIRST.get(size, 0.0)
	rest_days = REST.get(size, 0.0)


func stores(keep: Building) -> float:
	return _stores.get(keep.entity_id, 1.0) if lasts > 0.0 else 0.0


func is_besieged(keep: Building) -> bool:
	return _besieged.has(keep.entity_id)


## Days until they are gone, if the siege goes on.
func days_left(keep: Building) -> float:
	return stores(keep) * lasts


## Whether it is time for a computer player to go after keeps. [param eager] makes them wait for a smaller share of the days.
func is_time(player_id: int, eager := 1.0) -> bool:
	var day := _game.time_played / DayNight.DAY_LENGTH
	return day >= first_day * eager and day - _taken.get(player_id, -INF) / DayNight.DAY_LENGTH >= rest_days * eager


## Whether computer players still leave this kingdom its only keep.
func is_spared(owner_id: int, eager := 1.0) -> bool:
	if _game.time_played / DayNight.DAY_LENGTH >= first_day * LAST * eager:
		return false
	return _game.entities.houses_of(owner_id).filter(func(b: Building) -> bool: return b.data.is_base and b.is_complete()).size() <= 1


## Somebody took it: call with what it is now.
func taken(keep: Building, by: int) -> void:
	_taken[by] = _game.time_played
	if lasts > 0.0:
		_stores[keep.entity_id] = LEFTOVERS
		_hold(keep)


## Squads of enemies around it that could fight. What comes out of the woods at night lays siege to nobody, nor do armies of computer
## players that only pass by or make camp on their way.
func besiegers(keep: Building) -> Array[Unit]:
	var passing: Array[int] = []
	for ai in _game.ai_players():
		if not ai.army.is_after(keep):
			passing.append(ai.player_id)
	return _game.combat.units_near(keep.global_position, AROUND).filter(func(u: Unit) -> bool:
		return u.data.attack != null and not u.data.is_boat and u.owner_id != _game.neutral and u.owner_id not in passing and _game.diplomacy.are_enemies(u.owner_id, keep.owner_id))


## For the screen.
func describe(keep: Building) -> String:
	if lasts <= 0.0 or (not is_besieged(keep) and stores(keep) >= 1.0):
		return ""
	if stores(keep) <= 0.0:
		return "The stores are empty: it can fall now\n"
	var left := DiplomacySystem.describe_days(days_left(keep))
	return ("Under siege. The stores last for %s\n" if is_besieged(keep) else "Stores for %s, and filling up\n") % left


func save_state() -> Dictionary:
	return {stores = _stores, besieged = _besieged, taken = _taken, lasts = lasts, first_day = first_day, rest_days = rest_days}


## Needs the buildings. Matches from before there were stores go on without.
func load_state(state: Dictionary) -> void:
	_stores.assign(state.get("stores", {}))
	_besieged.assign(state.get("besieged", {}))
	_taken.assign(state.get("taken", {}))
	lasts = state.get("lasts", 0.0)
	first_day = state.get("first_day", 0.0)
	rest_days = state.get("rest_days", 0.0)
	for keep in _keeps():
		_hold(keep)


func _physics_process(delta: float) -> void:
	if lasts <= 0.0 or Engine.get_physics_frames() % INTERVAL != 0:
		return
	var gone := delta * INTERVAL / (lasts * DayNight.DAY_LENGTH)
	var standing: Dictionary[int, bool] = {}
	for keep in _keeps():
		standing[keep.entity_id] = true
		_look_at(keep, gone, delta * INTERVAL)
	for id: int in _stores.keys():
		if not standing.has(id):
			_stores.erase(id)
			_besieged.erase(id)
			_turning.erase(id)


func _keeps() -> Array[Building]:
	return _game.entities.all_buildings().filter(func(b: Building) -> bool:
		return b.data.is_base and b.is_complete() and b.owner_id != _game.neutral)


func _look_at(keep: Building, gone: float, seconds: float) -> void:
	var enemies := besiegers(keep)
	var is_cut_off := enemies.size() >= ENOUGH and enemies.size() >= _defenders(keep)
	var before := stores(keep)
	var id := keep.entity_id
	var turns := is_cut_off if not _besieged.has(id) else enemies.is_empty()
	_turning[id] = _turning.get(id, 0.0) + seconds if turns else 0.0
	if is_cut_off and _besieged.has(id):
		_set_stores(keep, before - gone, enemies)
	elif before < 1.0 and enemies.is_empty():
		_set_stores(keep, before + gone * REFILL, enemies)
	if _turning[id] < SETTLED:
		pass
	elif is_cut_off and not _besieged.has(id):
		_turning[id] = 0.0
		_besieged[keep.entity_id] = true
		_tell(keep, enemies, "The %s is under siege. Its stores last for %s" % [keep.title(), DiplomacySystem.describe_days(days_left(keep))])
		changed.emit(keep)
	elif enemies.is_empty() and _besieged.has(id):
		_turning[id] = 0.0
		_besieged.erase(keep.entity_id)
		_tell(keep, enemies, "The siege of the %s is lifted" % keep.title())
		changed.emit(keep)
	_hold(keep)


## Those of its own who are out there, too.
func _defenders(keep: Building) -> int:
	return _game.combat.units_near(keep.global_position, AROUND).filter(func(u: Unit) -> bool:
		return u.owner_id == keep.owner_id and u.data.attack != null and not u.data.can_build()).size()


func _set_stores(keep: Building, share: float, enemies: Array[Unit]) -> void:
	var before := stores(keep)
	_stores[keep.entity_id] = clampf(share, 0.0, 1.0)
	if before > 0.0 and share <= 0.0:
		_tell(keep, enemies, "The stores of the %s are empty. It can fall now" % keep.title())
	_hold(keep)


func _hold(keep: Building) -> void:
	keep.health.held = stores(keep)


func _tell(keep: Building, enemies: Array[Unit], text: String) -> void:
	var told := {keep.owner_id: true}
	for enemy in enemies:
		told[enemy.owner_id] = true
	for player_id: int in told:
		if player_id != _game.neutral:
			EventBus.tell(player_id, text, EventBus.Weight.GRAVE)


## What fed it is gone, and nobody can bring anything in.
func _on_building_lost(building: Building) -> void:
	if lasts <= 0.0 or building.data.income <= 0.0 or not building.is_complete():
		return
	for keep in _keeps():
		if is_besieged(keep) and keep.owner_id == building.owner_id and keep.distance_to(building.global_position) <= keep.build_radius():
			_set_stores(keep, stores(keep) - LOSS, besiegers(keep))
			return
