class_name Folk
extends Node
## The people at the doors of their buildings as somebody of their own: a name, something to say, news of what is out there,
## work they want done, and a memory of whether one was any help. Who they are and where they stand is up to [Tradesfolk],
## the work is [QuestSystem]'s, and [TalkView] is the conversation. Only whoever is led in person talks to them.

## What they think of one goes up by this much for work done and for coming by each day, and down for work given back.
const FOR_WORK := 1.0
const FOR_COMING := 0.1
const FOR_NOTHING := -0.5
const LEAST := -2.0
const MOST := 5.0
## From here on they know one as a friend, and sell for less, by this share for each point; never below the last one.
const FRIEND := 1.0
const CHEAPER := 0.05
const CHEAPEST := 0.8
## How much of the map around what they tell of one sees then, in metres, and how far they know their way about.
const SHOWN := 14.0
const HEARSAY := 320.0

const FIRST_MEETING: Dictionary[StringName, String] = {
	&"stable": "Mind the grey one, it bites. I'm %s. The horses are mine until you pay for them.",
	&"smithy": "Stand where I can see you, not where the sparks go. %s. I make things with edges.",
	&"market": "Everything here fell off an honest wagon. %s, at your service.",
	&"tavern": "Boots off or money out. I'm %s, and it's warm in here.",
	&"wayside_tavern": "Not many come by this way. Fewer leave again. I'm %s. Sit down.",
	&"mill": "If it's about the flour, it was the mice. %s. I farm here.",
	&"boathouse": "Keep your voice down, they're biting. %s. I fish.",
	&"village": "So you're the one they talk about. I'm %s. Somebody has to speak for this place, and nobody else wanted to.",
}
const HELLOS: Dictionary[StringName, PackedStringArray] = {
	&"stable": ["They're fed. I'm not. What is it?", "You walk like somebody who wants a horse."],
	&"smithy": ["If it's broken, I didn't make it.", "Speak up, I've been hitting things all day."],
	&"market": ["For you? The same price as for everybody.", "Look with your eyes, then with your purse."],
	&"tavern": ["Soup's hot. Don't ask what's in it.", "You again. Good. Yesterday's lot broke two chairs."],
	&"wayside_tavern": ["Shut the door, something's out there.", "The bed by the wall is free. Its owner didn't come back."],
	&"mill": ["Rain would be good. Not too much, though.", "The dog likes you. It doesn't like many."],
	&"boathouse": ["The water's too quiet today.", "Small ones today. The big ones know something."],
	&"village": ["Everybody's still here. I counted.", "What now? No, sit, sit. What now?"],
}
const ABOUT: Dictionary[StringName, String] = {
	&"stable": "My mother broke horses for a lord. Then one broke her. I'm gentler with them, and they're gentler with me. Mostly.",
	&"smithy": "Nine years at the anvil. I can tell from a dent who was running away. You'd be surprised.",
	&"market": "I had a shop in a city once. Then there was no city. People still need spoons, though.",
	&"tavern": "I bought this place for the view. Then you people built a war in front of it.",
	&"wayside_tavern": "I leave a light in the window all night. Some of those who come to it even need a bed.",
	&"mill": "My grandfather cleared this field. He said the last stump screamed. We don't plough that corner.",
	&"boathouse": "I went out past the shallows once, as a child. My brother rowed. I don't have a brother.",
	&"village": "I was born in the third house. It was the only house then. I'd like it if somebody were born in the twentieth.",
}
const FALLBACKS: PackedStringArray = [
	"Nothing new. Believe me, that's the best kind of news.", "They say it'll be a long winter. They say that every year, and every year they're right.",
	"Somebody saw a light in the woods. It was the moon. We think it was the moon.",
]


class Memory:
	## From [constant LEAST] to [constant MOST].
	var favour := 0.0
	## The last day somebody came to talk, or 0.
	var seen := 0
	## How many pieces of work were done for them.
	var helped := 0


var _game: Match
## By building id, once they have met somebody.
var _known: Dictionary[int, Memory] = {}


func setup(game: Match) -> void:
	_game = game
	game.quests.ended.connect(_on_ended)


## Given name and byname; the same for the same building, and in the way of its people.
func name_of(building: Building) -> String:
	return Names.of(building.entity_id, _game.faction_of(building.owner_id))


static func first_name(whole: String) -> String:
	return whole.get_slice(" ", 0)


## "Runa the Quiet, the innkeeper".
func title_of(building: Building) -> String:
	return "%s, the %s" % [name_of(building), Tradesfolk.keeper_name(building)]


## The building of whoever one could talk to right there, or null: one's own people, and those one isn't at war with.
func near(unit: Unit) -> Building:
	var best: Building = null
	var closest := Tradesfolk.TALK_REACH
	for building in _game.placement.buildings_around(unit.global_position, Tradesfolk.TALK_REACH + 12.0):
		if (Tradesfolk.keeper_name(building) == "" or not _game.tradesfolk.is_open(building) or building.owner_id == _game.neutral
				or _game.diplomacy.are_enemies(building.owner_id, unit.owner_id)):
			continue
		var gap := ((_game.tradesfolk.place_of(building) - unit.global_position) * Vector3(1, 0, 1)).length()
		if gap < closest:
			best = building
			closest = gap
	return best


func favour_of(building: Building) -> float:
	return _known[building.entity_id].favour if _known.has(building.entity_id) else 0.0


func has_met(building: Building) -> bool:
	return _known.has(building.entity_id)


func is_friend(building: Building) -> bool:
	return favour_of(building) >= FRIEND


## What they ask of one, as a share of what they ask of everybody.
func discount(building: Building) -> float:
	return maxf(1.0 - CHEAPER * favour_of(building), CHEAPEST) if is_friend(building) else 1.0


## What they say first. Ask before [method meet].
func greeting(building: Building, who: Unit) -> String:
	var trade := building.data.id
	if not has_met(building):
		return FIRST_MEETING[trade] % first_name(name_of(building))
	var memory := _known[building.entity_id]
	if who.curse:
		return "You look pale. No, stay there. I can hear you from there."
	if building.health.fraction() < 0.6:
		return "Look at this place. Half of it's ash. Tell me somebody is going to do something."
	if memory.favour < 0.0:
		return "You said you'd help. People heard you say it. What do you want?"
	if _game.renown.is_feared(who.owner_id):
		return "I don't want any trouble. Take what you came for. Please."
	if memory.favour >= FRIEND:
		return ("There you are! Your money's hardly any good here." if memory.helped > 1
				else "I haven't forgotten what you did for us. Come, come.")
	if _game.day_night.is_night():
		return "You're out at this hour? Then you're brave, or you're one of them. Show me your teeth."
	var lines := HELLOS[trade]
	return lines[posmod(building.entity_id + _game.day_night.day(), lines.size())]


func about(building: Building) -> String:
	return ABOUT[building.data.id]


## What they have heard, the same all day: {text}, and {place} if they can show it on the map.
func news(building: Building) -> Dictionary:
	var heard: Array[Dictionary] = []
	for beast in _game.beasts.all:
		if beast.unit_id:
			_hear(heard, building, beast.lair, Beasts.RUMOURS[beast.kind])
	for land in _game.dark_lands.lands:
		if not land.is_free:
			_hear(heard, building, land.at, "There's a village where nobody opens a shutter by day, and a castle above it that somebody lights at night. My cousin went to ask for work. He writes that it's lovely. He can't write.")
	for delve in _game.delves.delves:
		if delve.emptied == INF and not _is_dark_castle(delve):
			_hear(heard, building, delve.position, "You know %s? An old door in the rock. People go in with torches. The torches come out." % delve.title())
	var food := _game.economy.account(building.owner_id).food
	if food < 60.0:
		heard.append({text = "The news is that the stores are empty. A hungry village is a quiet one, and then it's an empty one."})
	for rival in _game.diplomacy.known_rivals(building.owner_id):
		heard.append({text = "A pedlar came from %s's people. Nice boots. He counted our walls when he thought I wasn't looking." % _game.diplomacy.name_of(rival)})
	heard.append({text = FALLBACKS[posmod(building.entity_id, FALLBACKS.size())]})
	return heard[posmod(building.entity_id * 7 + _game.day_night.day(), heard.size())]


func _hear(heard: Array[Dictionary], building: Building, place: Vector3, text: String) -> void:
	if building.distance_to(place) < HEARSAY:
		heard.append({text = text, place = place})


func _is_dark_castle(delve: Delve) -> bool:
	return _game.dark_lands.lands.any(func(land: DarkLands.Land) -> bool: return _game.dark_lands.castle_of(land) == delve)


## What they want done, and what one has promised them.
func work(building: Building, player_id: int) -> Array[Quest]:
	return (_game.quests.pinned(player_id) + _game.quests.taken(player_id)).filter(func(q: Quest) -> bool: return q.board == building.entity_id)


## Where to ask for work, from somebody who has none.
func where_work_is(player_id: int) -> String:
	var board: Building = null
	for each in _game.quests.boards(player_id):
		if _game.quests.pinned(player_id).any(func(q: Quest) -> bool: return q.board == each.entity_id):
			board = each
	if board == null:
		return "Me? No. And I've heard of nobody else. Ask again tomorrow."
	return "Not me. But %s at the %s was asking around." % [first_name(name_of(board)), board.title().to_lower()]


# Changes, from [TalkCommand] ------------------------------------------------------------------------------------------

## Somebody comes up to them.
func meet(building: Building) -> void:
	var memory := _memory(building.entity_id)
	var today := _game.day_night.day() + 1
	if memory.seen != today:
		if memory.seen > 0:
			_think(memory, FOR_COMING)
		memory.seen = today


## They draw on the table where it is.
func tell(building: Building, player_id: int) -> void:
	var heard := news(building)
	if heard.has("place"):
		_game.fog.explore(player_id, heard.place, SHOWN)


func _on_ended(_player_id: int, quest: Quest, is_done: bool) -> void:
	if quest.board == 0:
		return
	var memory := _memory(quest.board)
	_think(memory, FOR_WORK if is_done else FOR_NOTHING)
	memory.helped += int(is_done)


func _memory(id: int) -> Memory:
	if not _known.has(id):
		_known[id] = Memory.new()
	return _known[id]


func _think(memory: Memory, more: float) -> void:
	memory.favour = clampf(memory.favour + more, LEAST, MOST)


func save_state() -> Dictionary:
	var packed := {}
	for id in _known:
		if _game.entities.get_building(id):
			packed[id] = [_known[id].favour, _known[id].seen, _known[id].helped]
	return packed


func load_state(state: Dictionary) -> void:
	for id: int in state:
		var memory := _memory(id)
		memory.favour = state[id][0]
		memory.seen = state[id][1]
		memory.helped = state[id][2]
