class_name AiDiplomat
extends RefCounted
## Weighs offers of a truce, asks for one when things look bad, and keeps the lords of its keeps happy.

## Seconds to think an offer over, and between asking for one itself.
const THINKING := 3.0
const ASK_EVERY := 300.0
## Asks once the others look this many times as strong.
const OUTMATCHED := 1.5
## The last two don't talk unless one of them is this badly off: only one kingdom can be left.
const DESPERATE := 3.0
const RIVALRY := 0.7
## What it offers at most, as a share of its gold and in all.
const GIFT := 0.4
const MOST_GIFT := 300
## This much gold is worth as much as the others being twice as strong.
const PERSUASION := 250.0
## How much what was done to it weighs; see [method DiplomacySystem.wrong].
const RESENTS := 0.4
## It holds a feast below this mood, with so many times the price at hand.
const GLOOM := 42.0
const PLENTY := 2.0

var _ai: AiPlayer
## How strong the others looked at their best, which fades slowly.
var _feared: Dictionary[int, float] = {}
var _next_ask := 0.0


func _init(ai: AiPlayer) -> void:
	_ai = ai


func think() -> void:
	var diplomacy := _ai.game.diplomacy
	for rival in _ai.game.player_count:
		if rival != _ai.player_id:
			_feared[rival] = maxf(_feared.get(rival, 0.0) * 0.995, _ai.intel.strength_of(rival))
	for offer: DiplomacySystem.Offer in diplomacy.offers.duplicate():
		if offer.to == _ai.player_id and offer.until - _ai.game.time_played < DiplomacySystem.PATIENCE - THINKING:
			_ai.submit(AnswerTruceCommand.new(_ai.player_id, offer.from, appeal(offer.from, offer.days, offer.gold) > 0.0))
	if _ai.time >= _next_ask:
		_ask()
	_feast()


## How much it likes the idea; above zero it agrees.
func appeal(from: int, days: int, gold: int) -> float:
	var game := _ai.game
	var own := AiPlayer.strength(_ai.units())
	var score := clampf((_feared.get(from, 0.0) - own) / maxf(own, 200.0), -1.0, 1.5) - 0.1
	score += gold / PERSUASION * (0.5 if _is_last_rival() else 1.0)
	score -= 0.25 * (days - 1)
	score -= 0.6 * game.diplomacy.truces_broken_by(from)
	if _ai.army.under_attack:
		score += 0.4
	score += -RIVALRY if _is_last_rival() else 0.2 # Otherwise it is one less to worry about.
	if game.court.is_feasting(from):
		score += 0.3
	score += game.charm_of(from)
	score += RenownSystem.WEIGHT * game.renown.regard(from, _ai.player_id)
	for building in game.entities.all_buildings():
		if not game.renown.is_cruel(_ai.player_id) and building.data.is_effigy and building.owner_id == from and game.burials.likeness(building) and game.burials.likeness(building).owner_id == _ai.player_id:
			score -= 0.3
	score -= game.diplomacy.grudge(_ai.player_id, from) * RESENTS
	if _ai.army.is_attacking():
		score -= 0.4
	return score


func save_state() -> Dictionary:
	return {feared = _feared, next_ask = _next_ask}


func load_state(state: Dictionary) -> void:
	_feared.assign(state.get("feared", {}))
	_next_ask = state.get("next_ask", 0.0)


## Whether only one other kingdom is left.
func _is_last_rival() -> bool:
	return range(_ai.game.player_count).filter(func(p: int) -> bool: return p != _ai.player_id and _ai.game.diplomacy.is_alive(p)).size() <= 1


func _ask() -> void:
	var own := AiPlayer.strength(_ai.units())
	for rival in _ai.game.diplomacy.known_rivals(_ai.player_id):
		var looks_bad: bool = _feared.get(rival, 0.0) > maxf(own, 100.0) * (DESPERATE if _is_last_rival() else OUTMATCHED)
		if not looks_bad or _ai.game.diplomacy.trouble(_ai.player_id, rival, 0):
			continue
		_next_ask = _ai.time + ASK_EVERY
		var gift := mini(int(_ai.account().gold * GIFT / 10.0) * 10, MOST_GIFT)
		_ai.submit(ProposeTruceCommand.new(_ai.player_id, rival, 1, gift))
		return


func _feast() -> void:
	var court := _ai.game.court
	var seats := court.seats(_ai.player_id)
	if not seats.any(func(b: Building) -> bool: return court.mood_of(b) < GLOOM):
		return
	var account := _ai.account()
	for keep in seats:
		var price := court.feast_price(keep)
		if account.food >= price.food * PLENTY and account.gold >= price.gold * PLENTY and court.feast_trouble(keep).is_empty():
			_ai.submit(HoldFeastCommand.new(_ai.player_id, keep.entity_id))
			return
