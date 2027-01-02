class_name CompanySystem
extends Node
## What keeps soldiers with their captain. Whoever is led in person, and everyone who follows them, eats from the pack or from a
## wagon beside them, unless they are somewhere with a roof, where the realm feeds them. Going hungry, marching on without sleep, comrades
## who fall and a realm in want cost them their spirits; full stomachs, victories, feasts and a round in the tavern win them back.
## Those who have had enough grumble first, and then leave.

const INTERVAL := 30
## What one soldier eats in a day.
const RATION := 1.5
## What they are like when nothing happens, and below which they grumble, and mean to go.
const CONTENT := 0.75
const GRUMBLES := 0.4
const MEANS_IT := 0.2
## Changes in a day.
const FED := 0.25
const HUNGRY := -0.6
const WANT := -0.35
const SLEEPLESS := -0.35
const SETTLES := 0.2
## At once: a fight won and lost, and for each of their own squads that is wiped out close by.
const WON := 0.12
const LOST := -0.1
const MOURNS := -0.05
const NEAR := 45.0
const TREATED := 0.2
## Seconds between telling the player that there is no food.
const REMINDS := 150.0

var _game: Match
## Meals eaten that are not taken from anywhere yet, by player.
var _owed: Dictionary[int, float] = {}
var _hungry: Dictionary[int, bool] = {}
var _remind_at := 0.0


func setup(game: Match) -> void:
	_game = game
	game.battles.decided.connect(_on_decided)
	game.entities.unit_lost.connect(_on_lost)


## Who has a mind to leave at all.
static func is_free(unit: Unit) -> bool:
	return Sections.marches(unit) and not unit.data.is_machine() and not unit.data.fearless and unit.data.lifetime <= 0.0 and unit.data.attack != null


## Whoever is led in person, and everyone who follows them. Empty while nobody is.
func party_of(player_id: int) -> Array[Unit]:
	var captain: Unit = null
	for unit in _game.entities.units_of(player_id):
		if unit.led():
			captain = unit
			break
	if captain == null:
		return []
	var party: Array[Unit] = [captain]
	for unit in _game.entities.units_of(player_id):
		if unit != captain and unit.order and unit.order.state == &"Follow" and unit.order.target_id == captain.entity_id:
			party.append(unit)
	return party


func is_hungry(player_id: int) -> bool:
	return _hungry.get(player_id, false)


## How much they all eat in a day.
func eats(party: Array[Unit]) -> float:
	var mouths := 0
	for unit in party:
		if _game.rest.tires(unit) and not unit.data.is_caravan:
			mouths += unit.squad.alive
	return mouths * RATION


## What they have with them.
func provisions(party: Array[Unit]) -> float:
	var food := 0.0
	for bearer in _bearers(party):
		food += bearer.haul.get("food", 0.0)
	return food


func _bearers(party: Array[Unit]) -> Array[Unit]:
	var all := party.duplicate()
	var wagon := _game.spoils.wagon_of(party[0]) if party else null
	if wagon and wagon not in all:
		all.append(wagon)
	return all


## The realm feeds them: under a roof, or as long as there is no keep yet to leave.
func _is_home(unit: Unit) -> bool:
	return _game.rest.has_roof(unit.owner_id, unit.global_position) or not _game.entities.all_buildings().any(func(b: Building) -> bool:
		return b.owner_id == unit.owner_id and b.data.is_base)


func _physics_process(delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0:
		return
	var days := delta * INTERVAL / DayNight.DAY_LENGTH
	for player_id in _game.player_count:
		if player_id == _game.neutral or _game.outlaw.is_active_for(player_id):
			continue
		var party := party_of(player_id)
		_eat(player_id, party, days)
		for unit in _game.entities.units_of(player_id):
			if is_free(unit):
				_feel(unit, days, unit in party)


func _eat(player_id: int, party: Array[Unit], days: float) -> void:
	_hungry[player_id] = false
	if party.is_empty():
		return
	_owed[player_id] = _owed.get(player_id, 0.0) + eats(party) * days
	while _owed[player_id] >= 1.0:
		_owed[player_id] -= 1.0
		if _is_home(party[0]):
			var account := _game.economy.account(player_id)
			account.food = maxf(account.food - 1.0, 0.0)
		elif not _take(party):
			_hungry[player_id] = true
	# Between two meals nobody knows yet, but an empty pack says it all.
	if not _is_home(party[0]) and eats(party) > 0.0 and provisions(party) < 1.0:
		_hungry[player_id] = true
	if _hungry[player_id] and party.size() > 1 and player_id == Match.LOCAL_PLAYER and _game.time_played >= _remind_at:
		_remind_at = _game.time_played + REMINDS
		EventBus.tell(player_id, "Your party has nothing left to eat. Buy food, or go home", EventBus.Weight.GRAVE)


func _take(party: Array[Unit]) -> bool:
	for bearer in _bearers(party):
		if bearer.haul.get("food", 0.0) >= 1.0:
			var haul := bearer.haul.duplicate(true)
			haul.food -= 1.0
			if haul.food < 1.0:
				haul.erase("food")
			bearer.set_haul(haul)
			return true
	return false


func _feel(unit: Unit, days: float, with_captain: bool) -> void:
	var change := 0.0
	if with_captain:
		change += HUNGRY if is_hungry(unit.owner_id) else FED
		if RestSystem.fatigue_of(unit.weariness) == RestSystem.Fatigue.EXHAUSTED:
			change += SLEEPLESS
	elif _game.economy.account(unit.owner_id).is_short:
		change += WANT
	else:
		unit.spirits = move_toward(unit.spirits, CONTENT, SETTLES * days)
	cheer(unit, change * days)


## Makes them happier, or less so, and has them say what they think of it.
func cheer(unit: Unit, by: float) -> void:
	if not is_free(unit) or by == 0.0:
		return
	var was := unit.spirits
	unit.spirits = clampf(was + by, 0.0, 1.0)
	if unit.spirits >= was:
		return
	if was >= GRUMBLES and unit.spirits < GRUMBLES:
		EventBus.tell(unit.owner_id, "%s grumble: %s" % [unit.data.display_name, why(unit)], EventBus.Weight.SMALL, &"grumble")
	elif was >= MEANS_IT and unit.spirits < MEANS_IT:
		EventBus.tell(unit.owner_id, "%s will leave you soon: %s" % [unit.data.display_name, why(unit)])
	elif unit.spirits <= 0.0 and not unit.health.is_dead():
		EventBus.tell(unit.owner_id, "%s have had enough, and leave you" % unit.data.display_name)
		_game.entities.remove(unit.entity_id)


## What weighs on them most right now.
func why(unit: Unit) -> String:
	if unit in party_of(unit.owner_id):
		if is_hungry(unit.owner_id):
			return "they are hungry"
		if RestSystem.fatigue_of(unit.weariness) == RestSystem.Fatigue.EXHAUSTED:
			return "they never get to sleep"
	elif _game.economy.account(unit.owner_id).is_short:
		return "people go hungry at home"
	return "too many have died"


func _on_decided(player_id: int, report: Dictionary) -> void:
	if report.undecided:
		return
	for unit in _game.combat.units_near(report.position, NEAR):
		if unit.owner_id == player_id:
			cheer(unit, WON if report.won else LOST)


func _on_lost(unit: Unit) -> void:
	if not unit.health.is_dead() or unit.data.attack == null or unit.data.is_machine():
		return
	for other in _game.combat.units_near(unit.global_position, NEAR):
		if other.owner_id == unit.owner_id and other != unit:
			cheer(other, MOURNS)
