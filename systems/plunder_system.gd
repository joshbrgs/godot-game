class_name PlunderSystem
extends Node
## Sacking villages. Soldiers who stand in an enemy's village, with nobody left to defend it, can go from door to door: they take
## gold, food and wood, a share of what its ruler has in store, and arms that hung over a fireplace. The villagers flee, and the
## houses burn. It stands there still, and may recover.
##
## Whoever does it is feared for it, honourable lords frown, and the ruler who was robbed doesn't forget; see
## [method DiplomacySystem.wrong].

## Somebody sacked that village, and took this.
signal sacked(hall: Building, player_id: int, haul: Dictionary)

const INTERVAL := 10
## Seconds that it takes, and how long it stops for before they have to begin again.
const TAKES := 12.0
const PAUSE := 4.0
## How close to the hall the soldiers have to be, and how far away defenders have to stay.
const REACH := 14.0
const DEFENDED := 20.0
## There is nothing left to take for so many seconds.
const BARE := DayNight.DAY_LENGTH * 1.5
## What there is for each villager, and for the hall and each home as such.
const GOLD := 9.0
const FOOD := 8.0
const WOOD := 3.0
const HEARTH := 12.0
## Of what its ruler has in store, this share is kept here.
const TITHE := 0.08
## What hangs over the fireplaces, one chance for each so many homes.
const KEEPSAKES: LootTable = preload("res://data/loot/soldier_kit.tres")
const PER_HOME := 2
## Share of their health that is left of the houses at most. Below half they burn.
const LEFT := 0.4
const GRUDGE := 1.0


class Sack:
	var player_id := 0
	var done := 0.0
	var idle := 0.0


var _game: Match
## By the id of the hall. Not saved: whoever was at it starts over.
var _sacks: Dictionary[int, Sack] = {}
var _last: Dictionary[int, float] = {}
var _random := RandomNumberGenerator.new()


func setup(game: Match) -> void:
	_game = game
	_random.randomize()


static func is_village(data: BuildingData) -> bool:
	return data.build_radius > 0.0 and not data.is_base and data.villagers > 0


## The hall, and the homes that belong to it.
func homes_of(hall: Building) -> Array[Building]:
	return _game.entities.all_buildings().filter(func(b: Building) -> bool:
		return b.owner_id == hall.owner_id and b.data.villagers > 0 and b.is_complete() and (b == hall or (not is_village(b.data) and hall.distance_to(b.global_position) <= hall.build_radius())))


## Why that player can't sack it now, or an empty string.
func trouble(player_id: int, hall: Building) -> String:
	if not is_village(hall.data) or not hall.is_complete() or not _game.diplomacy.are_enemies(player_id, hall.owner_id) or hall.owner_id == _game.neutral:
		return "There is nothing to sack"
	if is_bare(hall.entity_id):
		return "There is nothing left here"
	if hall.garrison.size() > 0:
		return "Soldiers hold the hall"
	var is_there := false
	for unit in _game.combat.units_near(hall.global_position, DEFENDED + hall.footprint.size.length() / 2.0):
		if unit.data.attack == null or unit.health.is_dead() or unit.nerve.routing or unit.data.is_boat:
			continue
		if unit.owner_id == player_id:
			is_there = is_there or (hall.distance_to(unit.global_position) <= REACH and not unit.data.is_machine())
		elif _game.diplomacy.are_enemies(unit.owner_id, player_id) and hall.distance_to(unit.global_position) <= DEFENDED:
			return "It is still defended"
	return "" if is_there else "Your soldiers have to be there"


## The village that those close to [param at] could sack now, or null.
func target_near(player_id: int, at: Vector3) -> Building:
	for building in _game.placement.buildings_around(at, REACH):
		if is_village(building.data) and not is_at_it(building) and trouble(player_id, building) == "":
			return building
	return null


func is_at_it(hall: Building) -> bool:
	return _sacks.has(hall.entity_id)


## Who is at it there, or -1.
func sacker_of(hall: Building) -> int:
	return _sacks[hall.entity_id].player_id if is_at_it(hall) else -1


## Whether that hall was sacked not long ago.
func is_bare(hall_id: int) -> bool:
	return _game.time_played < _last.get(hall_id, -INF) + BARE


## From 0 to 1.
func progress(hall: Building) -> float:
	return _sacks[hall.entity_id].done / TAKES if is_at_it(hall) else 0.0


func begin(player_id: int, hall: Building) -> void:
	if is_at_it(hall):
		return
	var reason := trouble(player_id, hall)
	if reason:
		EventBus.notice.emit(player_id, reason)
		return
	var sack := Sack.new()
	sack.player_id = player_id
	_sacks[hall.entity_id] = sack
	EventBus.notice.emit(player_id, "They go from door to door. Hold the village for a moment")
	EventBus.notice.emit(hall.owner_id, DiplomacySystem.at_start("%s are sacking your village!" % _game.diplomacy.name_of(player_id)))


func save_state() -> Dictionary:
	return _last.duplicate()


## Empty for matches from before there was any of it.
func load_state(state: Dictionary) -> void:
	_last.assign(state)


func _physics_process(delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0 or _sacks.is_empty():
		return
	for id: int in _sacks.keys():
		var hall := _game.entities.get_building(id)
		if hall == null:
			_sacks.erase(id)
			continue
		var sack := _sacks[id]
		if trouble(sack.player_id, hall) == "":
			sack.done += delta * INTERVAL
			sack.idle = 0.0
		else:
			sack.idle += delta * INTERVAL
		hall.show_capture(progress(hall))
		if sack.done >= TAKES:
			_sacks.erase(id)
			hall.show_capture(0.0)
			_finish(hall, sack.player_id)
		elif sack.idle > PAUSE:
			_sacks.erase(id)
			hall.show_capture(0.0)
			EventBus.notice.emit(sack.player_id, "The village got away with it")


func _finish(hall: Building, player_id: int) -> void:
	var victim := hall.owner_id
	var homes := homes_of(hall)
	var haul := _plunder(hall, homes, player_id)
	_last[hall.entity_id] = _game.time_played
	for home in homes:
		home.residents = 0.0
		home.last_hurt = _game.time_played
		home.health.restore(minf(home.health.current, home.health.maximum * LEFT))
	_game.economy.refresh_income()
	_game.renown.add(player_id, RenownSystem.Deed.SACKED_VILLAGE)
	_game.court.judge(player_id, -8.0, "You sacked a village", 6.0)
	_game.court.stir(victim, -4.0, "A village was sacked", CourtSystem.Nature.PROUD)
	_game.diplomacy.wrong(player_id, victim, GRUDGE)
	_hand_over(haul, player_id, hall)
	EventBus.notice.emit(player_id, "The village is sacked: %s" % BattleReport.loot_of(haul))
	EventBus.notice.emit(victim, DiplomacySystem.at_start("%s sacked your village. Whoever lived there has fled" % _game.diplomacy.name_of(player_id)))
	if player_id == Match.LOCAL_PLAYER:
		Audio.play(&"coins")
	sacked.emit(hall, player_id, haul)


func _plunder(hall: Building, homes: Array[Building], player_id: int) -> Dictionary:
	var people := homes.reduce(func(total: int, b: Building) -> int: return total + b.villagers(), 0) as int
	var more := _game.spoils.looting(player_id)
	var haul := {
		gold = roundf((GOLD * people + HEARTH * homes.size()) * more),
		food = roundf(FOOD * people * more),
		wood = roundf(WOOD * people * more),
	}
	var store := _game.economy.account(hall.owner_id)
	for kind: Account.Kind in Account.COLORS:
		var share := floorf(store.stock(kind) * TITHE)
		store.add(kind, -share)
		haul[Account.NAMES[kind]] = haul.get(Account.NAMES[kind], 0.0) + share
	var found := {}
	for i in 1 + homes.size() / PER_HOME:
		var roll := LootRoll.new(_random, 1.0)
		roll.weapon = AttackData.Kind.BLADE
		KEEPSAKES.roll_into(found, roll)
	SpoilsSystem.merge(haul, found)
	return haul


## To their keep, or onto the ground if they have none.
func _hand_over(haul: Dictionary, player_id: int, hall: Building) -> void:
	if not _game.entities.all_buildings().any(func(b: Building) -> bool: return b.data.is_base and b.owner_id == player_id and b.is_complete()):
		_game.spoils.drop(hall.door(2.5), haul)
		return
	var account := _game.economy.account(player_id)
	for kind: Account.Kind in Account.COLORS:
		account.add(kind, haul.get(Account.NAMES[kind], 0.0))
	_game.cargo.armoury(player_id).append_array(haul.get("weapons", []))
