class_name QuestSystem
extends Node
## The notices on the boards of taverns and villages: what people ask for, who has taken it on, and what they get for it.
## Each of a player's boards has a few, and new ones are pinned up as the days go by. Only those who read them, which is
## whoever sits at the screen; computer players live by their own plans.

signal changed
## Somebody finished it, or gave it back.
signal ended(player_id: int, quest: Quest, is_done: bool)

## Buildings with a board beside them; see [TownDressing].
const BOARDS: Array[StringName] = [&"tavern", &"wayside_tavern", &"village"]
const INTERVAL := 30
const PER_BOARD := 2
const MOST_PINNED := 6
const MOST_TAKEN := 3
## In days: how long until the next one, and how long one stays.
const NEXT := 0.35
const STAYS := 2.5
## How close to a board one has to be in person to read it, in metres.
const READING := 9.0
const LESSON := 30.0
## Rewards for the [Beasts] hang at the closest of these and the keeps, from that day on and until somebody earns them, if it is no further than so many
## metres. Everybody pays for the dragon.
const BOUNTY_DAY := 2
const NEARBY := 260.0
## What can be hunted, with the gold for each and how many at first. The first ones come first.
const PREY: Dictionary[StringName, Vector2i] = {&"wolf": Vector2i(9, 8), &"bandit": Vector2i(11, 8), &"goblin": Vector2i(10, 8), &"troll": Vector2i(70, 2)}
const SUPPLIES: Dictionary[StringName, Vector2i] = {&"food": Vector2i(150, 90), &"wood": Vector2i(150, 80), &"ore": Vector2i(100, 95)}
const GIVERS: PackedStringArray = [
	"The innkeeper", "An old hunter", "The miller's widow", "A travelling pedlar", "The village elder", "A worried shepherd",
	"The smith's apprentice", "A hooded stranger", "Three farmers", "The ferryman", "A bard short of a tale", "The gravedigger",
]
const HUNTS: Dictionary[StringName, String] = {
	&"wolf": "Something takes our sheep at night, and it howls. We want it gone.",
	&"bandit": "They wait where the road bends. Nobody gets to market with a full purse any more.",
	&"goblin": "Hens, a kettle, the good rope. They come up out of the ground at night.",
	&"troll": "It eats the goats whole. Please send more than one of you.",
}
const ERRANDS: Dictionary[StringName, String] = {
	&"food": "The stores are low and the children are not.",
	&"wood": "The roof fell in, and it will rain by the end of the week.",
	&"ore": "A plough, two hinges and a bell. All we lack is the iron.",
}

var _game: Match
## By player.
var _pinned: Dictionary[int, Array] = {}
var _taken: Dictionary[int, Array] = {}
var _next: Dictionary[int, float] = {}
var _last_id := 0
var _finished := 0
var _random := RandomNumberGenerator.new()


func setup(game: Match) -> void:
	_game = game
	_random.seed = MatchSettings.current.map_seed
	game.combat.harmed.connect(_on_harmed)


func pinned(player_id: int) -> Array[Quest]:
	var found: Array[Quest] = []
	found.assign(_pinned.get(player_id, []))
	return found


func taken(player_id: int) -> Array[Quest]:
	var found: Array[Quest] = []
	found.assign(_taken.get(player_id, []))
	return found


func boards(player_id: int) -> Array[Building]:
	return _game.entities.all_buildings().filter(func(b: Building) -> bool:
		return _is_for(b, player_id) and b.data.id in BOARDS and b.is_complete() and not b.health.is_dead())


## Those, and the keeps, where there is a board for rewards.
func posts(player_id: int) -> Array[Building]:
	return _game.entities.all_buildings().filter(func(b: Building) -> bool:
		return _is_for(b, player_id) and (b.data.id in BOARDS or b.data.is_base) and b.is_complete() and not b.health.is_dead())


## One's own, and those of the free folk, who ask whoever comes by.
func _is_for(board: Building, player_id: int) -> bool:
	return board.owner_id == player_id or (board.owner_id == _game.free_folk and player_id == Match.LOCAL_PLAYER)


## A board that somebody who stands there can read, or null.
func board_near(player_id: int, point: Vector3) -> Building:
	for building in posts(player_id):
		if building.distance_to(_game.interiors.outside(point)) < READING:
			return building
	return null


## Why [param quest] can't be taken on, or empty.
func trouble(player_id: int, quest: Quest) -> String:
	if taken(player_id).size() >= MOST_TAKEN:
		return "You have %d on your hands already" % MOST_TAKEN
	if not _pinned.get(player_id, []).has(quest):
		return "Somebody else took it"
	return ""


func find(player_id: int, id: int) -> Quest:
	for quest: Quest in _pinned.get(player_id, []) + _taken.get(player_id, []):
		if quest.id == id:
			return quest
	return null


func take(player_id: int, id: int) -> void:
	var quest := find(player_id, id)
	if quest == null or trouble(player_id, quest):
		return
	_pinned[player_id].erase(quest)
	if not _taken.has(player_id):
		_taken[player_id] = []
	_taken[player_id].append(quest)
	if quest.has_place():
		# There is a small map on the notice.
		_game.fog.explore(player_id, quest.position, 14.0)
	changed.emit()


## It goes back on the board, for as long as it would have stayed there. What was done for it is lost.
func drop(player_id: int, id: int) -> void:
	var quest := find(player_id, id)
	if quest == null or not taken(player_id).has(quest):
		return
	_taken[player_id].erase(quest)
	quest.done = 0
	_pin(player_id, quest)
	ended.emit(player_id, quest, false)
	changed.emit()


## Hands over what was asked for, from the stores.
func deliver(player_id: int, id: int) -> void:
	var quest := find(player_id, id)
	if quest == null or not can_deliver(player_id, quest):
		return
	if _game.wanderer.is_active_for(player_id):
		_game.wanderer.pay(price_of(quest))
	else:
		_game.economy.account(player_id).spend(price_of(quest))
	quest.done = quest.needed
	_finish(player_id, quest)


func can_deliver(player_id: int, quest: Quest) -> bool:
	return quest.kind == Quest.Kind.SUPPLY and taken(player_id).has(quest) and (
			_game.wanderer.can_pay(price_of(quest)) if _game.wanderer.is_active_for(player_id) else _game.economy.account(player_id).can_afford(price_of(quest)))


static func price_of(quest: Quest) -> Cost:
	var cost := Cost.new()
	cost.set(quest.what, quest.needed)
	return cost


func title_of(quest: Quest) -> String:
	match quest.kind:
		Quest.Kind.HUNT:
			return "Hunt: %s" % _game.get_unit_data(quest.what).display_name.to_lower()
		Quest.Kind.FREE:
			return "Free the %s" % _game.get_building_data(quest.what).display_name.to_lower()
		Quest.Kind.DELVE:
			return "Clear %s" % _game.delves.get_delve(quest.target).title()
		Quest.Kind.SLAY:
			return "Slay the %s" % _game.get_unit_data(quest.what).display_name
	return "Wanted: %s" % quest.what


func text_of(quest: Quest) -> String:
	match quest.kind:
		Quest.Kind.HUNT:
			return HUNTS.get(quest.what, "")
		Quest.Kind.FREE:
			return "It used to be ours. Drive out whoever sits there now, and keep it in better hands."
		Quest.Kind.DELVE:
			return "My brother went in with a lantern and a rope. Go in yourself, down to the last chamber."
		Quest.Kind.SLAY:
			return Beasts.RUMOURS[_game.beasts.all[quest.target].kind]
	return ERRANDS.get(quest.what, "")


func progress_of(quest: Quest) -> String:
	match quest.kind:
		Quest.Kind.HUNT:
			return "%d of %d" % [quest.done, quest.needed]
		Quest.Kind.SUPPLY:
			return "%d %s" % [quest.needed, quest.what]
	return "Marked on the map"


func save_state() -> Dictionary:
	var pack := func(all: Dictionary[int, Array]) -> Dictionary:
		var packed := {}
		for player_id in all:
			packed[player_id] = all[player_id].map(func(q: Quest) -> Dictionary: return q.save_state())
		return packed
	return {pinned = pack.call(_pinned), taken = pack.call(_taken), next = _next.duplicate(), last_id = _last_id, finished = _finished, dice = _random.state}


func load_state(state: Dictionary) -> void:
	if state.is_empty():
		return
	for part: Array in [[_pinned, state.pinned], [_taken, state.taken]]:
		for player_id: int in part[1]:
			part[0][player_id] = (part[1][player_id] as Array).map(func(s: Dictionary) -> Quest: return Quest.from_state(s))
	_next.assign(state.next)
	_last_id = state.last_id
	_finished = state.finished
	_random.state = state.dice


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL == 0:
		refresh(Match.LOCAL_PLAYER)


func refresh(player_id: int) -> void:
	for quest in taken(player_id):
		_look_after(player_id, quest)
	var own := boards(player_id)
	var all := posts(player_id)
	for quest in pinned(player_id):
		var is_over := _game.time_played > quest.until or not all.any(func(b: Building) -> bool: return b.entity_id == quest.board)
		if is_over or (quest.has_place() and not _is_open(player_id, quest)):
			_pinned[player_id].erase(quest)
			changed.emit()
	_post_rewards(player_id, all)
	var most := mini(own.size() * PER_BOARD, MOST_PINNED)
	if _favours(player_id) >= most or _game.time_played < _next.get(player_id, 0.0):
		return
	var quest := _think_of(player_id, own[_random.randi() % own.size()])
	if quest:
		_pin(player_id, quest)
		# The first board has something on it at once.
		_next[player_id] = _game.time_played + (NEXT * DayNight.DAY_LENGTH if _favours(player_id) >= PER_BOARD else 0.0)
		changed.emit()


## How many notices there are besides the rewards.
func _favours(player_id: int) -> int:
	return pinned(player_id).filter(func(q: Quest) -> bool: return q.kind != Quest.Kind.SLAY).size()


func _post_rewards(player_id: int, places: Array[Building]) -> void:
	if places.is_empty() or _game.day_night.day() < BOUNTY_DAY:
		return
	var others: Array = pinned(player_id) + taken(player_id)
	for i in _game.beasts.all.size():
		var beast := _game.beasts.all[i]
		if beast.unit_id == 0 or _is_asked_for(others, Quest.Kind.SLAY, i):
			continue
		var closest: Building = null
		for place in places:
			if closest == null or place.distance_to(beast.lair) < closest.distance_to(beast.lair):
				closest = place
		if beast.kind != Beasts.Kind.DRAGON and closest.distance_to(beast.lair) > NEARBY:
			continue
		var quest := Quest.new()
		_last_id += 1
		quest.id = _last_id
		quest.kind = Quest.Kind.SLAY
		quest.board = closest.entity_id
		quest.giver = "The steward" if closest.data.is_base else _game.folk.title_of(closest)
		quest.target = i
		quest.what = Beasts.IDS[beast.kind]
		quest.position = beast.lair
		quest.gold = Beasts.BOUNTIES[beast.kind]
		_pin(player_id, quest)
		EventBus.tell(player_id, "%d gold for the %s, says the board at the %s" % [quest.gold, _game.get_unit_data(quest.what).display_name.to_lower(), closest.title().to_lower()], EventBus.Weight.SMALL, &"quest")
		changed.emit()


func _pin(player_id: int, quest: Quest) -> void:
	if not _pinned.has(player_id):
		_pinned[player_id] = []
	quest.until = INF if quest.kind == Quest.Kind.SLAY else _game.time_played + STAYS * DayNight.DAY_LENGTH
	_pinned[player_id].append(quest)


## Something new that nobody asks for yet.
func _think_of(player_id: int, board: Building) -> Quest:
	var quest := Quest.new()
	_last_id += 1
	quest.id = _last_id
	quest.board = board.entity_id
	quest.giver = GIVERS[_random.randi() % GIVERS.size()] if _random.randf() < 0.4 else _game.folk.title_of(board)
	var others: Array = pinned(player_id) + taken(player_id)
	# They ask more of somebody who has done a lot for them, and pay more for it.
	var harder := 1.0 + minf(_finished * 0.12, 1.5)
	var kinds: Array[Quest.Kind] = [Quest.Kind.HUNT, Quest.Kind.SUPPLY, Quest.Kind.FREE, Quest.Kind.DELVE]
	var pays := 1.0
	if _game.wanderer.is_active_for(player_id): # Nothing that takes an army.
		var smaller := WandererSystem.SMALLER * (WandererSystem.ALONE + (1.0 - WandererSystem.ALONE) * _game.wanderer.followers() / WandererSystem.COMPANY)
		harder *= smaller
		pays = WandererSystem.PAID / smaller
		kinds = [Quest.Kind.HUNT, Quest.Kind.SUPPLY]
	for attempt in kinds.size():
		var kind: Quest.Kind = kinds.pop_at(_random.randi() % kinds.size())
		quest.kind = kind
		match kind:
			Quest.Kind.HUNT:
				var known := PREY.keys().slice(0, mini(2 + _finished / 2, PREY.size()))
				quest.what = known[_random.randi() % known.size()]
				quest.needed = ceili(PREY[quest.what].y * harder)
				quest.gold = _round(quest.needed * PREY[quest.what].x * pays)
			Quest.Kind.SUPPLY:
				quest.what = SUPPLIES.keys()[_random.randi() % SUPPLIES.size()]
				quest.needed = _round(SUPPLIES[quest.what].x * harder)
				quest.gold = _round(SUPPLIES[quest.what].y * harder * 1.3 * pays)
			Quest.Kind.FREE:
				var place := _nearest(board, _game.entities.all_buildings().filter(func(b: Building) -> bool:
					return b.owner_id == _game.neutral and b.data.capturable and not b.data.is_haunt and b.is_complete() and not _is_asked_for(others, kind, b.entity_id))) as Building
				if place == null:
					continue
				quest.what = place.data.id
				quest.target = place.entity_id
				quest.position = place.global_position
				quest.gold = _round(120 * harder)
			Quest.Kind.DELVE:
				var closest: Delve = null
				for delve in _game.delves.delves:
					if delve.emptied == INF and not _is_asked_for(others, kind, _game.delves.id_of(delve)) and (
							closest == null or board.distance_to(delve.position) < board.distance_to(closest.position)):
						closest = delve
				if closest == null:
					continue
				quest.target = _game.delves.id_of(closest)
				quest.position = closest.position
				quest.gold = 150 + 100 * closest.level
		if not others.any(func(q: Quest) -> bool: 
				return q.kind == quest.kind and (kind == Quest.Kind.SUPPLY or (q.what == quest.what and q.target == quest.target))):
			return quest
	return null


static func _is_asked_for(others: Array, kind: Quest.Kind, target: int) -> bool:
	return others.any(func(q: Quest) -> bool: return q.kind == kind and q.target == target)


static func _nearest(from: Building, places: Array) -> Node3D:
	var closest: Node3D = null
	for place: Node3D in places:
		if closest == null or from.distance_to(place.global_position) < from.distance_to(closest.global_position):
			closest = place
	return closest


static func _round(amount: float) -> int:
	return roundi(amount / 10.0) * 10


## Whether there is still something to do there.
func _is_open(_player_id: int, quest: Quest) -> bool:
	if quest.kind == Quest.Kind.DELVE:
		return _game.delves.get_delve(quest.target).emptied == INF
	if quest.kind == Quest.Kind.SLAY:
		return _game.beasts.all[quest.target].unit_id != 0
	var place := _place_of(quest)
	return place != null and place.owner_id == _game.neutral


## By where it is: whatever changes hands is a new building.
func _place_of(quest: Quest) -> Building:
	for building in _game.placement.buildings_around(quest.position, 1.0):
		if building.data.id == quest.what:
			return building
	return null


func _look_after(player_id: int, quest: Quest) -> void:
	if not quest.has_place() or _is_open(player_id, quest):
		return
	var place := _place_of(quest) if quest.kind == Quest.Kind.FREE else null
	var is_done := place.owner_id == player_id if place else _game.beasts.all[quest.target].slain_by == player_id if quest.kind == Quest.Kind.SLAY else quest.kind == Quest.Kind.DELVE and player_id in _game.delves.get_delve(quest.target).known
	if is_done:
		_finish(player_id, quest)
		return
	_taken[player_id].erase(quest)
	EventBus.tell(player_id, "Somebody was faster: %s" % title_of(quest), EventBus.Weight.SMALL, &"quest")
	changed.emit()


func _on_harmed(attacker: Unit, target: Health, felled: int) -> void:
	var prey := target.entity as Unit
	if attacker == null or prey == null or felled <= 0 or prey.owner_id != _game.neutral:
		return
	for quest in taken(attacker.owner_id):
		if quest.kind == Quest.Kind.HUNT and quest.what == prey.data.id:
			quest.done = mini(quest.done + felled, quest.needed)
			if quest.done >= quest.needed:
				_finish(attacker.owner_id, quest)
			changed.emit()


func _finish(player_id: int, quest: Quest) -> void:
	_taken[player_id].erase(quest)
	_finished += 1
	_game.legacy.count(player_id, &"quests")
	ended.emit(player_id, quest, true)
	_game.economy.account(player_id).add(Account.Kind.GOLD, quest.gold)
	_game.characters.earn(player_id, LESSON)
	_game.renown.add(player_id, RenownSystem.Deed.QUEST)
	EventBus.tell(player_id, "Done: %s. %d gold" % [title_of(quest), quest.gold])
	if player_id == Match.LOCAL_PLAYER:
		Audio.play(&"coins")
	changed.emit()
