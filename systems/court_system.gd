class_name CourtSystem
extends Node
## What the lords of a player's keeps think of them, and the feasts that win them round.
##
## A content lord does more for the keep, and a bitter one nothing beyond his duty. Whoever is fed up is
## lost, land and all: those of honour start a kingdom of their own, and the rest go over to a neighbour. Moods go from 0 to 100, and are kept with the lord in [member Garrison.lord].

signal changed

## What each of them minds twice as much, or enjoys more.
enum Nature { HONOURABLE, PROUD, JOVIAL }

const NATURES: PackedStringArray = ["Honourable", "Proud", "Jovial"]
const NATURE_TEXTS: PackedStringArray = [
	"Minds broken words and effigies, and thinks well of burials", "Minds land that is won and lost", "Lives for a feast"]
const INTERVAL := 30
const FRESH := 60.0
const CONTENT := 75.0
const BITTER := 25.0
## At this point they begin to talk to others, and after so many seconds they are gone.
const FED_UP := 10.0
const PATIENCE := DayNight.DAY_LENGTH / 2.0
## Moods settle here, or higher with trophies in the hall, by so much a day.
const MIDDLE := 50.0
const FORGETTING := 4.0
const HUNGER := 40.0 # A day.
## Sergeants and above have a name of their own.
const KNOWN_RANK := 2
## Of each thing, a new kingdom begins with a share of what there was, but at least this much.
const DOWRY := 250.0
## How many of the latest reasons they remember.
const REASONS := 3

const FEAST_TIME := DayNight.DAY_LENGTH / 4.0
const FEAST_JOY := 22.0
const JOVIAL_JOY := 1.5
## Another one within this time isn't special any more.
const FEAST_EVERY := DayNight.DAY_LENGTH * 2.0
const STALE := 0.4
## The price, for the house and for each guest.
const FEAST_FOOD := 60
const GUEST_FOOD := 30
const FEAST_GOLD := 30
const GUEST_GOLD := 15
## Soldiers this close to the hall get their share.
const FEAST_REACH := 30.0

## What a talk in person is worth, once a day, and a toast at a feast.
const TALK := 3.0
const TOAST := 4.0


class Feast:
	var until := 0.0
	## The keeps whose lords came, and the host's own. True for those who were toasted.
	var guests: Dictionary[int, bool] = {}


## By the keep they are held in.
var feasts: Dictionary[int, Feast] = {}

var _game: Match
var _last_feast: Dictionary[int, float] = {}
## How many ruled keeps each player had the last time.
var _land: Dictionary[int, int] = {}


func setup(game: Match) -> void:
	_game = game


## The keeps of that player that somebody rules.
func seats(player_id: int) -> Array[Building]:
	return _game.entities.all_buildings().filter(func(b: Building) -> bool:
		return b.owner_id == player_id and b.data.is_base and b.is_complete() and not b.garrison.lord.is_empty())


func mood_of(keep: Building) -> float:
	return keep.garrison.lord.get("mood", FRESH)


static func describe_mood(mood: float) -> String:
	return "Devoted" if mood >= 90.0 else "Content" if mood >= CONTENT else "Loyal" if mood >= 45.0 else "Restless" if mood >= BITTER else "Bitter" if mood > FED_UP else "About to leave"


## Changes what one lord thinks, for a reason that he will remember.
func please(keep: Building, amount: float, reason := "") -> void:
	var lord := keep.garrison.lord
	var before := mood_of(keep)
	lord.mood = clampf(before + amount, 0.0, 100.0)
	lord.best = maxf(lord.get("best", 0.0), lord.mood)
	if reason:
		var reasons: Array = lord.get_or_add("reasons", [])
		if reasons and reasons[0][0] == reason:
			reasons[0][1] += amount
		else:
			reasons.push_front([reason, amount])
			reasons.resize(mini(reasons.size(), REASONS))
	if _grade(before) != _grade(lord.mood):
		_refresh(keep)
		if lord.mood < BITTER and before >= BITTER:
			EventBus.tell(keep.owner_id, "%s is bitter. A feast might help" % lord.name)
	changed.emit()


## All lords of a player hear about it. Those of that [param nature] care twice as much; or only they do.
func stir(player_id: int, amount: float, reason: String, nature := -1, only := false) -> void:
	for keep in seats(player_id):
		var cares: bool = keep.garrison.lord.get("nature", 0) == nature
		if cares or not only:
			please(keep, amount * (2.0 if cares and not only else 1.0), reason)


## As [method stir] for honour. But cruel peoples see such things their own way: their lords make [param cruel] of it.
func judge(player_id: int, amount: float, reason: String, cruel := 0.0, only := false) -> void:
	if not _game.renown.is_cruel(player_id):
		stir(player_id, amount, reason, Nature.HONOURABLE, only)
	elif cruel != 0.0:
		stir(player_id, cruel, reason)


## What [param keep]'s lord cares about, in a few words.
func describe_nature(keep: Building) -> String:
	var nature: int = keep.garrison.lord.get("nature", 0)
	if nature == Nature.HONOURABLE and _game.renown.is_cruel(keep.owner_id):
		return "Fierce  ·  Thinks well of effigies and plunder, and nothing of mercy"
	return "%s  ·  %s" % [NATURES[nature], NATURE_TEXTS[nature]]


## What a lord adds to his talents out of joy. Bitter ones leave everything at that.
func zeal(lord: Dictionary) -> int:
	return 1 if lord.get("mood", FRESH) >= CONTENT else 0


## Whether he does nothing for his keep right now, out of spite or because he is at a feast.
func is_idle(lord: Dictionary) -> bool:
	return lord.get("mood", FRESH) < BITTER or lord.get("away", 0.0) > _game.time_played


# Feasts -----------------------------------------------------------------------------------------------------------

func feast_price(keep: Building) -> Cost:
	var guests := _guests_of(keep).size()
	var price := Cost.new()
	price.food = FEAST_FOOD + GUEST_FOOD * guests
	price.gold = FEAST_GOLD + GUEST_GOLD * guests
	return price


## Why there can't be one now, or an empty string.
func feast_trouble(keep: Building) -> String:
	if not keep.data.is_base or not keep.is_complete() or not keep.is_ruled():
		return "Only a keep with a lord has a hall for that"
	if feasts.has(keep.entity_id):
		return "They are at it already"
	if feasts.keys().any(func(id: int) -> bool: return _game.entities.get_building(id).owner_id == keep.owner_id if _game.entities.get_building(id) else false):
		return "There is a feast already"
	if _game.lords.enemies_at(keep):
		return "Not with enemies at the gate"
	if _game.economy.account(keep.owner_id).is_short:
		return "Not while people go hungry"
	if not _game.economy.account(keep.owner_id).can_afford(feast_price(keep)):
		return "A feast takes %s" % feast_price(keep).describe()
	return ""


func hold_feast(keep: Building) -> void:
	var reason := feast_trouble(keep)
	if reason:
		EventBus.notice.emit(keep.owner_id, reason)
		return
	_game.economy.account(keep.owner_id).spend(feast_price(keep))
	var feast := Feast.new()
	feast.until = _game.time_played + FEAST_TIME
	feast.guests[keep.entity_id] = false
	for guest in _guests_of(keep):
		feast.guests[guest.entity_id] = false
		guest.garrison.lord.away = feast.until
		_refresh(guest)
	feasts[keep.entity_id] = feast
	EventBus.tell(keep.owner_id, "A feast in the hall of %s%s" % [
			keep.garrison.lord.name, "" if feast.guests.size() == 1 else ", with %d guest%s" % [feast.guests.size() - 1, "" if feast.guests.size() == 2 else "s"]])
	changed.emit()


## Whether that player holds one now, which puts others in a better mood, too.
func is_feasting(player_id: int) -> bool:
	return feasts.keys().any(func(id: int) -> bool:
		var keep := _game.entities.get_building(id)
		return keep != null and keep.owner_id == player_id)


## Whoever sits in the hall of [param keep] for a feast. Empty without one.
func guests_at(keep: Building) -> Array:
	if not feasts.has(keep.entity_id):
		return []
	return feasts[keep.entity_id].guests.keys().map(_game.entities.get_building).filter(func(b: Building) -> bool: return b != null)


## The next guest nobody has drunk to yet, or null.
func next_toast(keep: Building) -> Building:
	for guest: Building in guests_at(keep):
		if not feasts[keep.entity_id].guests[guest.entity_id] and guest.owner_id == keep.owner_id and guest.is_ruled():
			return guest
	return null


## A lord leaves the feast he is at, because he is needed at home.
func call_home(keep: Building) -> void:
	if keep.garrison.lord.erase("away"):
		for id in feasts:
			if id != keep.entity_id:
				feasts[id].guests.erase(keep.entity_id)
		_refresh(keep)


# In person --------------------------------------------------------------------------------------------------------

## Whoever leads the player's soldiers has a word with a lord. Returns what he says.
func talk(keep: Building) -> String:
	var charm := _game.characters.eloquence(keep.owner_id)
	var lord := keep.garrison.lord
	var feast: Feast = null
	for id in feasts:
		if feasts[id].guests.has(keep.entity_id):
			feast = feasts[id]
	if feast and not feast.guests[keep.entity_id]:
		feast.guests[keep.entity_id] = true
		please(keep, TOAST * charm, "You drank to him")
		_game.characters.earn(keep.owner_id, CharacterSystem.TALKED)
		return "%s: To your health!" % lord.name
	if _game.time_played >= lord.get("talked", -INF) + DayNight.DAY_LENGTH:
		lord.talked = _game.time_played
		please(keep, TALK * charm, "You asked how he was")
		_game.characters.earn(keep.owner_id, CharacterSystem.TALKED)
	var reasons: Array = lord.get("reasons", [])
	var mood := mood_of(keep)
	var words := ("I'd follow you anywhere." if mood >= CONTENT else "I have no complaints." if mood >= 45.0
			else "There is talk, and it is not kind to you." if mood >= BITTER else "Others would know what I am worth.")
	if reasons and absf(reasons[0][1]) >= 1.0:
		words += " (%s)" % reasons[0][0]
	return "%s: %s" % [lord.name, words]


func save_state() -> Dictionary:
	var states := {}
	for id in feasts:
		states[id] = [feasts[id].until, feasts[id].guests]
	return {feasts = states, last_feast = _last_feast, land = _land}


## Empty for matches from before lords had moods.
func load_state(state: Dictionary) -> void:
	for id: int in state.get("feasts", {}):
		var feast := Feast.new()
		feast.until = state.feasts[id][0]
		feast.guests.assign(state.feasts[id][1])
		feasts[id] = feast
	_last_feast.assign(state.get("last_feast", {}))
	_land.assign(state.get("land", {}))


func _physics_process(delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0:
		return
	var days := delta * INTERVAL / DayNight.DAY_LENGTH
	for id: int in feasts.keys():
		_check_feast(id)
	for player_id in _game.player_count:
		var keeps := seats(player_id)
		_count_land(player_id, keeps)
		var hungry := _game.economy.account(player_id).is_short
		var settled := MIDDLE + _game.trophies.pride(player_id)
		for keep in keeps:
			var lord := keep.garrison.lord
			if not lord.has("nature"):
				lord.nature = randi() % Nature.size()
				lord.mood = FRESH
			if lord.has("away") and lord.away <= _game.time_played:
				lord.erase("away")
				_refresh(keep)
			if hungry:
				please(keep, -HUNGER * days, "People go hungry")
			else:
				please(keep, signf(settled - lord.mood) * minf(FORGETTING * days, absf(settled - lord.mood)))
			if lord.mood <= FED_UP and not keep.breached and keeps.size() > 1:
				_consider_leaving(keep, delta * INTERVAL)
			else:
				lord.erase("fed_up")


func _count_land(player_id: int, keeps: Array[Building]) -> void:
	var before: int = _land.get(player_id, keeps.size())
	_land[player_id] = keeps.size()
	if keeps.size() > before:
		stir(player_id, 6.0, "New land", Nature.PROUD)
	elif keeps.size() < before:
		stir(player_id, -10.0, "Land was lost", Nature.PROUD)


func _check_feast(id: int) -> void:
	var keep := _game.entities.get_building(id)
	var feast := feasts[id]
	if keep == null or keep.breached or _game.lords.enemies_at(keep):
		feasts.erase(id)
		_send_home(feast)
		if keep:
			EventBus.tell(keep.owner_id, "Enemies! The feast breaks up", EventBus.Weight.GRAVE)
		changed.emit()
		return
	if _game.time_played < feast.until:
		return
	feasts.erase(id)
	var player_id := keep.owner_id
	var joy := FEAST_JOY * (STALE if _game.time_played - _last_feast.get(player_id, -INF) < FEAST_EVERY else 1.0)
	_last_feast[player_id] = _game.time_played
	for guest_id in feast.guests:
		var guest := _game.entities.get_building(guest_id)
		if guest and guest.owner_id == player_id and guest.garrison.lord:
			please(guest, joy * (JOVIAL_JOY if guest.garrison.lord.get("nature", 0) == Nature.JOVIAL else 1.0), "A good feast")
	_send_home(feast)
	for unit in _game.entities.units_of(player_id):
		if keep.distance_to(unit.global_position) <= FEAST_REACH:
			_game.burials.hearten(unit)
	EventBus.tell(player_id, "The feast is over, and the lords ride home in good spirits")
	changed.emit()


func _send_home(feast: Feast) -> void:
	for id in feast.guests:
		var guest := _game.entities.get_building(id)
		if guest and guest.garrison.lord.erase("away"):
			_refresh(guest)


## The other lords, unless they are under attack themselves.
func _guests_of(keep: Building) -> Array[Building]:
	return seats(keep.owner_id).filter(func(b: Building) -> bool:
		return b != keep and not b.breached and _game.lords.enemies_at(b).is_empty())


func _consider_leaving(keep: Building, seconds: float) -> void:
	var lord := keep.garrison.lord
	if not lord.has("fed_up"):
		EventBus.tell(keep.owner_id, "%s talks to your rivals, and will be gone within the day" % lord.name, EventBus.Weight.GRAVE)
	lord.fed_up = lord.get("fed_up", 0.0) + seconds
	if lord.fed_up < PATIENCE:
		return
	lord.erase("fed_up")
	var seat := _game.found_kingdom(keep.owner_id) if stands_alone(lord) else -1
	if seat >= 0:
		_secede(keep, seat)
		return
	var next := _neighbour(keep)
	if next < 0:
		return
	lord.mood = FRESH
	lord.reasons = [["A new master", 0.0]]
	keep.garrison.release() # They stay true.
	EventBus.tell(keep.owner_id, "%s has gone over to %s, with the %s" % [lord.name, _game.diplomacy.name_of(next), keep.title()], EventBus.Weight.GRAVE)
	EventBus.tell(next, "%s comes over to you, with a %s" % [lord.name, keep.title()])
	_game.entities.change_owner(keep, next)


## Whether others would follow him: he is honourable, earned his rank in one's army, or was devoted once.
## He won't bow to the next master, but starts a kingdom of his own.
static func stands_alone(lord: Dictionary) -> bool:
	return lord.get("nature", 0) == Nature.HONOURABLE or lord.get("rank", 0) >= KNOWN_RANK or lord.get("best", 0.0) >= CONTENT


## The keep, its garrison and everything around it that isn't closer to another keep become a new kingdom.
func _secede(keep: Building, seat: int) -> void:
	var before := keep.owner_id
	var lord := keep.garrison.lord
	var others := _game.placement.keeps_of(before).filter(func(b: Building) -> bool: return b != keep)
	var land: Array[Building] = []
	for building in _game.entities.all_buildings():
		if building.owner_id != before or building == keep or building.data.is_road or building.data.is_earthwork or building.data.is_bridge:
			continue
		var gap := keep.distance_to(building.global_position)
		if gap <= keep.build_radius() and not others.any(func(b: Building) -> bool: return b.distance_to(building.global_position) < gap):
			land.append(building)
	lord.mood = 100.0
	lord.reasons = [["A crown of his own", 0.0]]
	_game.diplomacy.introduce(seat, before, "the kingdom of %s" % lord.name)
	var known := _game.entities.units_of(before).map(func(u: Unit) -> int: return u.entity_id)
	for building: Building in [keep] + land:
		building.garrison.release()
	for unit in _game.entities.units_of(before):
		if not known.has(unit.entity_id):
			_turn(unit, seat)
	var account := _game.economy.account(before)
	var part := 1.0 / (others.size() + 1)
	for kind in Account.NAMES:
		var share := account.stock(kind) * part
		account.add(kind, -share)
		_game.economy.account(seat).add(kind, maxf(share, DOWRY))
	var door := _game.navigation.closest_point(keep.door(2.0))
	for data: UnitData in [_game.worker, _game.worker, _game.soldier, _game.soldier]:
		_game.entities.spawn_unit(_game.own_unit(data, seat), seat, _game.navigation.closest_point(door + Vector3(randf_range(-4, 4), 0, randf_range(0, 4))))
	for building in land:
		_game.entities.change_owner(building, seat)
	_game.entities.change_owner(keep, seat)
	_land[seat] = 1
	for each in _game.player_count:
		if each != before and not _game.diplomacy.has_met(each, before):
			continue
		EventBus.tell(each, "%s has had enough of %s, and wears a crown now" % [lord.name, "you" if each == before else _game.diplomacy.name_of(before)], EventBus.Weight.GRAVE)
	changed.emit()


## The same people, under another banner.
func _turn(unit: Unit, player_id: int) -> void:
	var state := unit.save_state()
	state.owner = player_id
	_game.entities.remove(unit.entity_id)
	_game.entities.restore_unit(state)


## Whoever rules closest by. -1 if there is nobody else.
func _neighbour(keep: Building) -> int:
	var best := -1
	var closest := INF
	for building in _game.entities.all_buildings():
		if (building.data.is_base and building.owner_id != keep.owner_id and building.owner_id != _game.neutral
				and building.is_ruled() and keep.distance_to(building.global_position) < closest):
			best = building.owner_id
			closest = keep.distance_to(building.global_position)
	return best


static func _grade(mood: float) -> int:
	return 0 if mood < BITTER else 2 if mood >= CONTENT else 1


func _refresh(keep: Building) -> void:
	keep.refresh_stats()
	keep.producer.refresh()
	_game.economy.refresh_income()
