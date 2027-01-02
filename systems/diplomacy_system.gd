class_name DiplomacySystem
extends Node
## Truces between players. Everybody else is an enemy, and those who hold land in the wild always are.
##
## Whoever has been met can be offered one, with gold on top or against gold. Breaking one is allowed, but everybody
## remembers it.

signal changed

const INTERVAL := 30
const LONGEST := 2
## Seconds that an offer stands, and until the same one can be asked again after a refusal.
const PATIENCE := 90.0
const SULKING := 60.0
## Before the next truce with the same ones there is war for at least this long. In the end only one kingdom is left.
const RESPITE := DayNight.DAY_LENGTH
## They are told so long before one ends.
const WARNING := DayNight.DAY_LENGTH / 8.0
## A grudge at most, thanks at most, and how much of either is forgotten in a day.
const MOST_GRUDGE := 3.0
const MOST_THANKS := 1.0
const FORGIVING := 0.25


class Offer:
	var from: int
	var to: int
	var days: int
	## Paid by whoever offers; below zero they ask for it.
	var gold: int
	var until: float


var offers: Array[Offer] = []

var _game: Match
## When each truce ends, by both players, the lower number first.
var _truces: Dictionary[Vector2i, float] = {}
## By who has met whom.
var _met: Dictionary[Vector2i, bool] = {}
## How many truces each has broken.
var _broken: Dictionary[int, int] = {}
## When they will listen again, by who offers and to whom.
var _refused: Dictionary[Vector2i, float] = {}
## When the last truce ended, by both players.
var _ended: Dictionary[Vector2i, float] = {}
## Of kingdoms that split off.
var _names: Dictionary[int, String] = {}
var _warned: Dictionary[Vector2i, bool] = {}
## When the peace ends that everybody began with.
var _peace_until := 0.0
var _peace_told := false
## What each holds against another, by who remembers and whom. Below zero it is thanks. It fades.
var _grudges: Dictionary[Vector2i, float] = {}


func setup(game: Match) -> void:
	_game = game


## Nobody makes war on anybody for so many days, while the land is settled. Breaking it is breaking one's word, as with any truce.
func begin_peace(days: float) -> void:
	if days <= 0.0:
		return
	_peace_until = _game.time_played + days * DayNight.DAY_LENGTH
	for a in _game.founder_count():
		for b in range(a + 1, _game.founder_count()):
			_truces[_pair(a, b)] = _peace_until
	changed.emit()


func is_settling() -> bool:
	return _game.time_played < _peace_until


func are_enemies(a: int, b: int) -> bool:
	if _game.free_folk >= 0 and (a == _game.free_folk or b == _game.free_folk):
		return false
	return a != b and (_truces.is_empty() or not _truces.has(_pair(a, b)))


## Seconds left of the truce between them. Zero without one.
func truce_left(a: int, b: int) -> float:
	return maxf(_truces.get(_pair(a, b), 0.0) - _game.time_played, 0.0)


func has_met(a: int, b: int) -> bool:
	return _met.has(_pair(a, b))


func truces_broken_by(player_id: int) -> int:
	return _broken.get(player_id, 0)


## The other players who are still in it, as far as [param player_id] has met them.
func known_rivals(player_id: int) -> Array[int]:
	var found: Array[int] = []
	for other in _game.player_count:
		if other != player_id and has_met(player_id, other) and is_alive(other) and not _game.wanderer.is_active_for(other) and not _game.wanderer.is_active_for(player_id):
			found.append(other)
	return found


static func at_start(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)


## Boats and walls that were left behind are no kingdom.
func is_alive(player_id: int) -> bool:
	if player_id == _game.free_folk:
		return false # No kingdom.
	return _game.entities.units_of(player_id).any(func(u: Unit) -> bool: return not u.data.is_boat) or _game.entities.all_buildings().any(
			func(b: Building) -> bool: return b.owner_id == player_id and not b.data.is_line())


## Whether that seat is or was somebody's.
func is_taken(player_id: int) -> bool:
	return player_id == _game.free_folk or player_id < _game.founder_count() or _names.has(player_id)


## A new kingdom, which everybody knows whom [param from] knows.
func introduce(player_id: int, from: int, called: String) -> void:
	_names[player_id] = called
	_met[_pair(player_id, from)] = true
	for other in _game.player_count:
		if other != player_id and has_met(from, other):
			_met[_pair(player_id, other)] = true
	changed.emit()


## Nobody minds that player for now: to the others they are nobody.
func overlook(player_id: int) -> void:
	for other in _game.founder_count():
		if other != player_id:
			_truces[_pair(player_id, other)] = INF
	changed.emit()


## Now they do, and leave them alone for so many more days.
func notice_someone(player_id: int, days: float) -> void:
	for pair: Vector2i in _truces:
		if player_id in [pair.x, pair.y] and _truces[pair] == INF:
			_truces[pair] = maxf(_peace_until, _game.time_played + days * DayNight.DAY_LENGTH)
	changed.emit()


## What that player is called, in the middle of a sentence.
func name_of(player_id: int) -> String:
	if _names.has(player_id):
		return _names[player_id]
	if player_id == _game.free_folk:
		return "the free folk"
	var faction := _game.faction_of(player_id)
	return faction.display_name.replace("The ", "the ") if faction else "Player %d" % (player_id + 1)


func offer_between(from: int, to: int) -> Offer:
	for offer in offers:
		if offer.from == from and offer.to == to:
			return offer
	return null


## Why that can't be offered now, or an empty string.
func trouble(from: int, to: int, gold: int) -> String:
	if to < 0 or to >= _game.player_count or from == to or not has_met(from, to) or not is_alive(to):
		return "Nobody to talk to"
	if _game.outlaw.is_active_for(from) or _game.outlaw.is_active_for(to):
		return "Nobody makes peace with an outlaw"
	if _game.wanderer.is_upstart(from) or _game.wanderer.is_upstart(to):
		return "They don't deal with upstarts. Your name is worth %d, and a ruler's %d" % [_game.wanderer.fame, WandererSystem.RECOGNISED]
	if not are_enemies(from, to):
		return "There is a truce already"
	if _game.time_played < _ended.get(_pair(from, to), -INF) + RESPITE:
		return "Too soon after the last truce"
	if offer_between(from, to):
		return "They are thinking about it"
	if _refused.get(Vector2i(from, to), 0.0) > _game.time_played:
		return "They won't hear of it again so soon"
	if gold > _game.economy.account(from).gold:
		return "You don't have that much gold"
	return ""


func propose(from: int, to: int, days: int, gold: int) -> void:
	var reason := trouble(from, to, gold)
	if reason:
		EventBus.notice.emit(from, reason)
		return
	var other := offer_between(to, from)
	if other: # They were asking for the same.
		offers.erase(other)
	var offer := Offer.new()
	offer.from = from
	offer.to = to
	offer.days = clampi(days, 1, LONGEST)
	offer.gold = gold
	offer.until = _game.time_played + PATIENCE
	offers.append(offer)
	EventBus.tell(to, at_start("%s ask for a truce. See the Court (K)" % name_of(from)))
	changed.emit()


## [param player_id] answers what [param from] offered.
func answer(player_id: int, from: int, accepts: bool) -> void:
	var offer := offer_between(from, player_id)
	if offer == null:
		return
	offers.erase(offer)
	var payer := from if offer.gold >= 0 else player_id
	var account := _game.economy.account(payer)
	if accepts and account.gold < absi(offer.gold):
		EventBus.notice.emit(player_id, "There isn't enough gold for that any more")
		accepts = false
	if not accepts:
		_refused[Vector2i(from, player_id)] = _game.time_played + SULKING
		EventBus.tell(from, at_start("%s want no truce" % name_of(player_id)))
		changed.emit()
		return
	account.gold -= absi(offer.gold)
	_game.economy.account(player_id if payer == from else from).gold += absi(offer.gold)
	_truces[_pair(from, player_id)] = _game.time_played + offer.days * DayNight.DAY_LENGTH
	for each: Array in [[from, player_id], [player_id, from]]:
		_game.renown.add(each[0], RenownSystem.Deed.TRUCE)
		EventBus.tell(each[0], "Truce with %s, for %s" % [name_of(each[1]), describe_days(offer.days)])
	changed.emit()


func break_truce(player_id: int, other: int) -> void:
	if are_enemies(player_id, other) or player_id == other:
		return
	_truces.erase(_pair(player_id, other))
	_ended[_pair(player_id, other)] = _game.time_played
	_broken[player_id] = truces_broken_by(player_id) + 1
	_game.court.judge(player_id, -8.0, "You broke your word")
	_game.renown.add(player_id, RenownSystem.Deed.BROKEN_WORD)
	for each in _game.player_count:
		if each != player_id:
			EventBus.tell(each, at_start("%s broke their truce with %s" % [name_of(player_id), "you" if each == other else name_of(other)]), EventBus.Weight.GRAVE)
	EventBus.tell(player_id, "The truce with %s is broken" % name_of(other))
	changed.emit()


## [param player_id] did something to [param victim] that they will remember. Below zero, something good.
func wrong(player_id: int, victim: int, amount: float) -> void:
	if player_id == victim or maxi(player_id, victim) >= _game.player_count:
		return
	_grudges[Vector2i(victim, player_id)] = clampf(grudge(victim, player_id) + amount, -MOST_THANKS, MOST_GRUDGE)


## What [param player_id] holds against [param other].
func grudge(player_id: int, other: int) -> float:
	return _grudges.get(Vector2i(player_id, other), 0.0)


## Nobody keeps their word to somebody without a keep.
func end_truces(player_id: int) -> void:
	for pair: Vector2i in _truces.keys():
		if pair.x == player_id or pair.y == player_id:
			_truces.erase(pair)
			_warned.erase(pair)
			_ended[pair] = _game.time_played
	offers.assign(offers.filter(func(o: Offer) -> bool: return o.from != player_id and o.to != player_id))
	changed.emit()


static func describe_days(days: float) -> String:
	if days < 1.0:
		var hours := maxi(ceili(days * 24.0), 1)
		return "1 hour" if hours == 1 else "%d hours" % hours
	return "1 day" if roundi(days) == 1 else "%d days" % roundi(days)


func save_state() -> Dictionary:
	return {truces = _truces, met = _met, broken = _broken, refused = _refused, ended = _ended, names = _names, grudges = _grudges, peace_until = _peace_until,
		offers = offers.map(func(o: Offer) -> Array: return [o.from, o.to, o.days, o.gold, o.until])}


## Empty for matches from before there were truces.
func load_state(state: Dictionary) -> void:
	_truces.assign(state.get("truces", {}))
	_met.assign(state.get("met", {}))
	_broken.assign(state.get("broken", {}))
	_refused.assign(state.get("refused", {}))
	_ended.assign(state.get("ended", {}))
	_names.assign(state.get("names", {}))
	_grudges.assign(state.get("grudges", {}))
	_peace_until = state.get("peace_until", 0.0)
	for each: Array in state.get("offers", []):
		var offer := Offer.new()
		offer.from = each[0]
		offer.to = each[1]
		offer.days = each[2]
		offer.gold = each[3]
		offer.until = each[4]
		offers.append(offer)


func _physics_process(delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0:
		return
	_meet()
	for pair in _grudges:
		_grudges[pair] = move_toward(_grudges[pair], 0.0, FORGIVING * delta * INTERVAL / DayNight.DAY_LENGTH)
	_end_peace()
	for pair: Vector2i in _truces.keys():
		if _truces[pair] - _game.time_played <= WARNING and not _warned.has(pair):
			_warned[pair] = true
			for each: Array in [[pair.x, pair.y], [pair.y, pair.x]]:
				EventBus.tell(each[0], "The truce with %s ends in %s" % [name_of(each[1]), describe_days(truce_left(pair.x, pair.y) / DayNight.DAY_LENGTH)])
		if _truces[pair] <= _game.time_played:
			_truces.erase(pair)
			_warned.erase(pair)
			_ended[pair] = _game.time_played
			for each: Array in [[pair.x, pair.y], [pair.y, pair.x]]:
				EventBus.tell(each[0], "The truce with %s is over" % name_of(each[1]), EventBus.Weight.GRAVE)
			changed.emit()
	for offer: Offer in offers.duplicate():
		if offer.until <= _game.time_played:
			answer(offer.to, offer.from, false)


## All at once, and told once, rather than as so many truces.
func _end_peace() -> void:
	if _peace_until <= 0.0 or _peace_until - _game.time_played > WARNING:
		return
	var is_over := _peace_until <= _game.time_played
	for pair: Vector2i in _truces.keys():
		if _truces[pair] == _peace_until:
			_warned[pair] = true
			if is_over: # No respite after it: whoever wants a truce can ask for one at once.
				_truces.erase(pair)
				_warned.erase(pair)
	if is_over:
		_peace_until = 0.0
		EventBus.tell(Match.LOCAL_PLAYER, "The land is settled, and the peace is over. From now on kingdoms make war", EventBus.Weight.GRAVE)
		changed.emit()
	elif not _peace_told:
		_peace_told = true
		EventBus.tell(Match.LOCAL_PLAYER, "The peace between the kingdoms ends in %s. See to your walls" % describe_days(WARNING / DayNight.DAY_LENGTH), EventBus.Weight.GRAVE)


## Whoever has seen a building or soldiers of the others can send somebody over.
func _meet() -> void:
	for player_id in _game.player_count:
		for sighting in _game.fog.known_buildings(player_id):
			if sighting.owner_id != _game.neutral and sighting.owner_id != player_id:
				_met[_pair(player_id, sighting.owner_id)] = true
		for other in _game.player_count:
			if other != player_id and not has_met(player_id, other) and _game.entities.units_of(other).any(
					func(u: Unit) -> bool: return _game.fog.can_see_unit(player_id, u)):
				_met[_pair(player_id, other)] = true


static func _pair(a: int, b: int) -> Vector2i:
	return Vector2i(mini(a, b), maxi(a, b))
