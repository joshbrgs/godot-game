class_name AppetiteSystem
extends Node
## Peoples who live on meat ([member Faction.eats_meat]) take it from battlefields as well: whoever of others falls near
## them ends up in their stores, and bodies that lie around don't lie there for long.

const INTERVAL := 30
## How far from a fallen enemy they have to be, and what one is worth for each head it takes in population.
const REACH := 16.0
const MEAL := 12.0
## A body of rank is gone after they have been this close to it for so many seconds, with no enemies about. Until then it
## can still become an effigy.
const BESIDE_IT := 9.0
const EATEN_AFTER := 35.0
const BODY := 20.0
## Meals are told of together, this many seconds apart.
const TELL_EVERY := 25.0

var _game: Match
## Food eaten since the last time that a player was told, and when that was.
var _eaten: Dictionary[int, float] = {}
var _told: Dictionary[int, float] = {}
var _gnawed: Dictionary[Fallen, float] = {}


func setup(game: Match) -> void:
	_game = game
	game.entities.unit_lost.connect(_on_lost)


func eats_meat(player_id: int) -> bool:
	var faction := _game.faction_of(player_id)
	return faction != null and faction.eats_meat


## Flesh and blood, and not an animal: those leave their meat for whoever comes along.
static func is_edible(unit: Unit) -> bool:
	return (not unit.data.is_machine() and unit.data.lifetime <= 0.0 and unit.data.meat == 0 and not unit.data.has_nothing
			and not unit.data.burns_in_daylight and not (unit.curse and unit.curse.is_vampire()))


func _on_lost(unit: Unit) -> void:
	if not is_edible(unit):
		return
	var eater := _eater_near(unit.global_position, REACH, unit.owner_id)
	if eater:
		_feed(eater.owner_id, MEAL * maxi(unit.data.population, 1))


func _physics_process(delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0:
		return
	for fallen: Fallen in _gnawed.keys():
		if fallen not in _game.burials.lying:
			_gnawed.erase(fallen)
	for fallen: Fallen in _game.burials.lying.duplicate():
		var eater := _eater_near(fallen.position, BESIDE_IT, fallen.owner_id)
		if eater == null or _game.burials.is_dangerous(eater.owner_id, fallen.position):
			continue
		_gnawed[fallen] = _gnawed.get(fallen, 0.0) + delta * INTERVAL
		if _gnawed[fallen] >= EATEN_AFTER:
			_gnawed.erase(fallen)
			_game.burials.devour(fallen, eater.owner_id)
			_feed(eater.owner_id, BODY)
	for player_id: int in _eaten.keys():
		if _game.time_played - _told.get(player_id, -INF) >= TELL_EVERY:
			EventBus.tell(player_id, "The fallen fill your stores: %d food" % roundi(_eaten[player_id]), EventBus.Weight.SMALL, &"feed")
			_told[player_id] = _game.time_played
			_eaten.erase(player_id)


func _feed(player_id: int, food: float) -> void:
	_game.economy.account(player_id).food += food
	_eaten[player_id] = _eaten.get(player_id, 0.0) + food


## The closest squad of theirs, but none that belongs to [param owner_id] or has a truce with it.
func _eater_near(at: Vector3, reach: float, owner_id: int) -> Unit:
	var best: Unit = null
	for unit in _game.combat.units_near(at, reach):
		if (eats_meat(unit.owner_id) and not unit.data.is_machine() and not unit.health.is_dead() and _game.diplomacy.are_enemies(unit.owner_id, owner_id)
				and (best == null or unit.global_position.distance_squared_to(at) < best.global_position.distance_squared_to(at))):
			best = unit
	return best
