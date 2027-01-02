class_name TrophySystem
extends Node
## What hangs in the great hall: heads of monsters, and the banners of kingdoms whose keeps were taken. Each kind makes the
## lords a little prouder to serve there. Whoever takes a keep takes its share of them down, and hangs it up at home.

signal changed(player_id: int)

const BANNER := &"banner"
## What is left of whom, the finest first: that is how they are hung.
const LEFT_BY: Dictionary[StringName, StringName] = {
	&"dragon": &"dragon", &"pale_lord": &"vampire", &"ancient_vampire": &"vampire", &"barrow_king": &"barrow_king", &"cockatrice": &"cockatrice",
	&"hollow_hart": &"hollow_hart", &"mossback": &"mossback", &"fenwyrm": &"fenwyrm", &"gaunt": &"gaunt", &"brood_mother": &"spider",
	&"elder_werewolf": &"werewolf", &"werewolf": &"werewolf", &"war_troll": &"troll", &"troll": &"troll",
}
const NAMES: Dictionary[StringName, String] = {
	&"dragon": "the skull of a dragon", &"vampire": "the cloak of an old vampire", &"barrow_king": "a barrow king's crown", &"cockatrice": "a cockatrice, stuffed",
	&"hollow_hart": "the antlers of the hollow hart", &"mossback": "the shell of a mossback", &"fenwyrm": "the head of a fenwyrm", &"gaunt": "the skull of a gaunt",
	&"spider": "the fangs of a brood mother", &"werewolf": "the head of a werewolf", &"troll": "the head of a troll",
}
## How much higher the moods of lords settle for each kind, and at most.
const PRIDE := 2.0
const MOST := 14.0
## What the proud ones think of a new one.
const JOY := 4.0


class Trophy:
	var kind: StringName
	## Whose banner it is. -1 for everything else.
	var of := -1
	var count := 1


var _game: Match
var _won: Dictionary[int, Array] = {}


func setup(game: Match) -> void:
	_game = game
	game.entities.unit_lost.connect(_on_unit_lost)


## The finest first.
func of_player(player_id: int) -> Array[Trophy]:
	var own: Array[Trophy] = []
	own.assign(_won.get(player_id, []))
	var order := NAMES.keys()
	order.insert(1, BANNER)
	own.sort_custom(func(a: Trophy, b: Trophy) -> bool:
		return order.find(a.kind) < order.find(b.kind) if a.kind != b.kind else a.of < b.of)
	return own


func describe(trophy: Trophy) -> String:
	var text := "the banner of %s" % _game.diplomacy.name_of(trophy.of) if trophy.kind == BANNER else NAMES[trophy.kind]
	return "%s (%d)" % [text, trophy.count] if trophy.count > 1 else text


## What they add to where the moods of that player's lords settle.
func pride(player_id: int) -> float:
	return minf(_won.get(player_id, []).size() * PRIDE, MOST)


func win(player_id: int, kind: StringName, of := -1, count := 1) -> void:
	if player_id < 0 or player_id >= _game.player_count:
		return
	for trophy: Trophy in _won.get(player_id, []):
		if trophy.kind == kind and trophy.of == of:
			trophy.count += count
			changed.emit(player_id)
			return
	var trophy := Trophy.new()
	trophy.kind = kind
	trophy.of = of
	trophy.count = count
	(_won.get_or_add(player_id, []) as Array).append(trophy)
	_game.court.stir(player_id, JOY, "A trophy for the hall", CourtSystem.Nature.PROUD, true)
	EventBus.notice.emit(player_id, "For your hall: %s" % describe(trophy))
	changed.emit(player_id)


## Call as a keep changes hands, before it does. [param share] of what hangs there goes with it.
func hand_over(loser: int, victor: int, share: float) -> void:
	var theirs := of_player(loser)
	for trophy in theirs.slice(0, ceili(theirs.size() * share)):
		(_won[loser] as Array).erase(trophy)
		if trophy.kind != BANNER or trophy.of != victor: # That one is their own again.
			win(victor, trophy.kind, trophy.of, trophy.count)
	win(victor, BANNER, loser)
	changed.emit(loser)


func save_state() -> Dictionary:
	var states := {}
	for player_id in _won:
		states[player_id] = _won[player_id].map(func(t: Trophy) -> Array: return [t.kind, t.of, t.count])
	return states


## Empty for matches from before there were any.
func load_state(state: Dictionary) -> void:
	for player_id: int in state:
		var own := []
		for each: Array in state[player_id]:
			var trophy := Trophy.new()
			trophy.kind = each[0]
			trophy.of = each[1]
			trophy.count = each[2]
			own.append(trophy)
		_won[player_id] = own


func _on_unit_lost(unit: Unit) -> void:
	if unit.owner_id != _game.neutral or not LEFT_BY.has(unit.data.id) or not unit.health.is_dead():
		return
	var killer := _game.entities.get_health(unit.health.struck_by)
	if killer and killer.owner_id != _game.neutral:
		win(killer.owner_id, LEFT_BY[unit.data.id])
