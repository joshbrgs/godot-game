class_name LegacySystem
extends Node
## What the player in this seat makes of a realm, besides being the last one standing: ambitions in three steps each, and the chronicle
## of what happened. Each step is worth something to their [House], for good. None of it changes the match, so it is nobody
## else's business and needs no commands.

signal changed

## What each of the three steps is worth.
const WORTH: PackedInt32Array = [5, 15, 40]
const INTERVAL := 60
const MOST_ENTRIES := 250
## Discoveries this close together are one.
const PLACE := 8.0
## The kinds of [Landmarks] that somebody has to find.
const TO_FIND: Array[Landmarks.Kind] = [Landmarks.Kind.INN, Landmarks.Kind.ENEMY, Landmarks.Kind.LAIR, Landmarks.Kind.DEPTHS, Landmarks.Kind.DIG, Landmarks.Kind.TOME]
## Id: name, what to do, and how many for each step.
const AMBITIONS: Dictionary[StringName, Array] = {
	&"people": ["Hearths", "Villagers in your towns: %d", [40, 100, 200]],
	&"land": ["Dominion", "Keeps at once: %d", [2, 4, 7]],
	&"keeps": ["Conquest", "Keeps taken from others: %d", [1, 3, 6]],
	&"battles": ["Glory", "Battles won: %d", [5, 20, 50]],
	&"places": ["Horizons", "Places found: %d", [6, 15, 30]],
	&"depths": ["Depths", "Mines and temples emptied: %d", [1, 3, 6]],
	&"monsters": ["The hunt", "Kinds of monster on the walls of your hall: %d", [1, 4, 8]],
	&"quests": ["A helping hand", "Notices answered: %d", [3, 10, 25]],
	&"level": ["A name in person", "Level as captain: %d", [5, 12, 20]],
	&"gold": ["Treasury", "Gold in your coffers at once: %d", [2000, 6000, 15000]],
	&"days": ["The long reign", "Days on the throne: %d", [6, 20, 50]],
}


class Entry:
	var time: float
	var text: String
	var is_grave := false


## Oldest first.
var chronicle: Array[Entry] = []

var _game: Match
## Steps taken, by ambition.
var _reached: Dictionary[StringName, int] = {}
## Of what has to be counted as it happens.
var _counts: Dictionary[StringName, int] = {}
var _places: Array[Vector3] = []
var _outcome := ""


func setup(game: Match) -> void:
	_game = game
	EventBus.notice.connect(_on_notice)
	EventBus.match_ended.connect(_on_match_ended)


## Something that nobody could tell from looking at the realm later. Only the local player's are kept.
func count(player_id: int, what: StringName) -> void:
	if player_id == Match.LOCAL_PLAYER:
		_counts[what] = _counts.get(what, 0) + 1


## How far that ambition has come.
func progress(id: StringName) -> int:
	var me := Match.LOCAL_PLAYER
	match id:
		&"people": return _game.settlements.villagers(me)
		&"land": return _game.entities.all_buildings().filter(func(b: Building) -> bool: return b.owner_id == me and b.data.is_base and b.is_complete()).size()
		&"battles": return _game.feats.victories(me)
		&"places": return _places.size()
		&"monsters": return _game.trophies.of_player(me).filter(func(t: TrophySystem.Trophy) -> bool: return t.kind != TrophySystem.BANNER).size()
		&"level": return _game.characters.of(me).level
		&"gold": return int(_game.economy.account(me).gold)
		&"days": return int(_game.time_played / DayNight.DAY_LENGTH)
	return _counts.get(id, 0)


func reached(id: StringName) -> int:
	return _reached.get(id, 0)


## How many it takes for the next step, or for the last one once all are done.
func goal(id: StringName) -> int:
	return AMBITIONS[id][2][mini(reached(id), 2)]


func describe(id: StringName) -> String:
	return AMBITIONS[id][1] % goal(id)


## What this realm has earned its house so far.
func points() -> int:
	var total := 0
	for id in _reached:
		for i in _reached[id]:
			total += WORTH[i]
	return total


## For the screen: the day and the hour of something.
static func when(time: float) -> String:
	var hours := DayNight.FIRST_HOUR + time / DayNight.DAY_LENGTH * 24.0
	return "Day %d, %02d:00" % [int(hours / 24.0) + 1, int(fposmod(hours, 24.0))]


## Tells the house how this realm is doing. Not for matches that run inside something else, such as tests.
func hand_down() -> void:
	if get_tree().current_scene != _game or (points() == 0 and _outcome.is_empty()):
		return
	House.enter(as_realm())


func as_realm() -> Dictionary:
	var faction := _game.faction_of(Match.LOCAL_PLAYER)
	var own := (_game.get_node("PlayerController") as PlayerController).captain.own()
	return {
		id = _game.save_name,
		people = faction.display_name if faction else "",
		leader = "%s %s" % [own.squad.rank_name(), own.squad.names[0]] if own and own.squad.names else "",
		days = int(_game.time_played / DayNight.DAY_LENGTH) + 1,
		points = points(),
		deeds = _deeds(),
		outcome = _outcome,
	}


## What the house gives somebody who sets out.
func bring(heirloom: StringName) -> void:
	var me := Match.LOCAL_PLAYER
	var own := _game.entities.units_of(me)
	var fighters := own.filter(func(u: Unit) -> bool: return u.data.can_be_led())
	match heirloom:
		&"map":
			var home := own[0].global_position if own else Vector3.ZERO
			var ways := _game.delves.delves.filter(func(d: Delve) -> bool: return d.kind != Delve.Kind.CASTLE)
			ways.sort_custom(func(a: Delve, b: Delve) -> bool: return a.position.distance_squared_to(home) < b.position.distance_squared_to(home))
			for delve: Delve in ways.slice(0, 3):
				_game.fog.explore(me, delve.position, 12.0)
		&"veterans":
			for unit: Unit in fighters:
				unit.squad.learn(Squad.needed_for(unit.data, 2))
		&"chest":
			_game.economy.account(me).add(Account.Kind.GOLD, 200.0)
			_game.economy.account(me).add(Account.Kind.WOOD, 100.0)
			_game.economy.account(me).add(Account.Kind.FOOD, 100.0)
		&"blade":
			if fighters:
				var random := RandomNumberGenerator.new()
				random.seed = hash([MatchSettings.current.map_seed, "heirloom"])
				var weapon := _game.digs.find_heirloom((fighters[0] as Unit).data.attack.kind, random)
				if weapon:
					_game.digs.arm(fighters[0], weapon)
		&"wagon":
			var wagons := own.filter(func(u: Unit) -> bool: return u.data.is_caravan)
			if wagons:
				var last: Unit = wagons[-1]
				_game.entities.spawn_unit(_game.caravan, me, _game.navigation.closest_point(last.global_position + Vector3(4.5, 0, 0)))


func save_state() -> Dictionary:
	return {reached = _reached, counts = _counts, places = _places, outcome = _outcome,
		chronicle = chronicle.map(func(e: Entry) -> Array: return [e.time, e.text, e.is_grave])}


## Empty for matches from before there was any.
func load_state(state: Dictionary) -> void:
	_reached.assign(state.get("reached", {}))
	_counts.assign(state.get("counts", {}))
	_places.assign(state.get("places", []))
	_outcome = state.get("outcome", "")
	for each: Array in state.get("chronicle", []):
		_write(each[0], each[1], each[2])


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0 or _game.time_played < 2.0:
		return
	_look_around()
	for id in AMBITIONS:
		var steps: Array = AMBITIONS[id][2]
		if reached(id) < steps.size() and progress(id) >= steps[reached(id)]:
			var words := describe(id)
			_reached[id] = reached(id) + 1
			EventBus.tell(Match.LOCAL_PLAYER, "%s. %s. Your house gains %d renown" % [AMBITIONS[id][0], words, WORTH[_reached[id] - 1]])
			hand_down()
			changed.emit()
			return # One at a time.


func _look_around() -> void:
	for mark in _game.landmarks.all():
		if mark.kind in TO_FIND and not _places.any(func(at: Vector3) -> bool: return Vector2(at.x - mark.at.x, at.z - mark.at.z).length() < PLACE):
			_places.append(mark.at)


func _on_notice(player_id: int, text: String) -> void:
	if player_id == Match.LOCAL_PLAYER and EventBus.weight >= EventBus.Weight.NEWS:
		if chronicle and chronicle[-1].text == text:
			return
		_write(_game.time_played, text, EventBus.weight == EventBus.Weight.GRAVE)
		changed.emit()


func _write(time: float, text: String, is_grave: bool) -> void:
	var entry := Entry.new()
	entry.time = time
	entry.text = text
	entry.is_grave = is_grave
	chronicle.append(entry)
	if chronicle.size() > MOST_ENTRIES:
		chronicle.pop_front()


func _on_match_ended(winner: int) -> void:
	_outcome = "The last one standing" if winner == Match.LOCAL_PLAYER else "Nobody was left" if winner == VictorySystem.DRAW else "Fallen"
	_write(_game.time_played, _outcome, true)
	hand_down()


## The ambitions that came furthest, for the book of the house.
func _deeds() -> PackedStringArray:
	var best := _reached.keys()
	best.sort_custom(func(a: StringName, b: StringName) -> bool: return _reached[a] > _reached[b])
	var deeds := PackedStringArray()
	for id: StringName in best.slice(0, 3):
		deeds.append(AMBITIONS[id][1] % AMBITIONS[id][2][_reached[id] - 1])
	return deeds
