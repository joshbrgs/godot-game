class_name RenownSystem
extends Node
## What each player is known for, from -100 for mercy to 100 for cruelty. Effigies, broken words, sacked keeps and
## villages, burnt homes and dead prisoners raise it; burials, truces, favours and prisoners who may go home lower it, and it fades. Some peoples respect the one ([member Faction.is_cruel]) and the
## rest the other: it shows in the truces they agree to. Vampires stay away from whoever is feared.

enum Deed { EFFIGY, BROKEN_WORD, SACKED, BURNT_HOME, ATE_THE_DEAD, BURIED, TRUCE, QUEST, SACKED_VILLAGE, EXECUTED, EXECUTED_LORD, FREED, FREED_LORD }

const WORTH: Dictionary[Deed, float] = {
	Deed.EFFIGY: 12.0, Deed.BROKEN_WORD: 10.0, Deed.SACKED: 14.0, Deed.BURNT_HOME: 2.0, Deed.ATE_THE_DEAD: 3.0,
	Deed.BURIED: -5.0, Deed.TRUCE: -6.0, Deed.QUEST: -2.0,
	Deed.SACKED_VILLAGE: 9.0, Deed.EXECUTED: 5.0, Deed.EXECUTED_LORD: 12.0, Deed.FREED: -3.0, Deed.FREED_LORD: -8.0,
}
const INTERVAL := 30
const MOST := 100.0
## Towards what a people is known for anyway, a day.
const FORGETTING := 4.0
const CRUEL_BY_NAME := 20.0
## The steps on the way to either end, and what one is called there.
const FEARED := 50.0
const KNOWN := 15.0
const NAMES: PackedStringArray = ["Merciful", "Fair", "Unknown", "Harsh", "Feared"]
## What the most extreme name does to the offer of a truce; see [method AiDiplomat.appeal].
const WEIGHT := 0.6

signal changed

var _game: Match
var _renown: Dictionary[int, float] = {}


func setup(game: Match) -> void:
	_game = game


func is_cruel(player_id: int) -> bool:
	var faction := _game.faction_of(player_id)
	return faction != null and faction.is_cruel


func of(player_id: int) -> float:
	return _renown.get(player_id, _natural(player_id))


func is_feared(player_id: int) -> bool:
	return of(player_id) >= FEARED


func describe(player_id: int) -> String:
	return NAMES[_grade(of(player_id))]


func add(player_id: int, deed: Deed, times := 1) -> void:
	if player_id < 0 or player_id == _game.neutral or player_id >= _game.player_count:
		return
	var before := of(player_id)
	_renown[player_id] = clampf(before + WORTH[deed] * times, -MOST, MOST)
	if _grade(before) != _grade(of(player_id)) and _grade(of(player_id)) != 2:
		EventBus.notice.emit(player_id, "Your name travels: %s" % describe(player_id).to_lower())
	changed.emit()


## What [param by] makes of the name of [param of_player], from -1 to 1.
func regard(of_player: int, by: int) -> float:
	return of(of_player) / MOST * (1.0 if is_cruel(by) else -1.0)


## Whether effigies impress that unit rather than frighten it.
func respects_effigies(unit: Unit) -> bool:
	return is_cruel(unit.owner_id) or (unit.curse != null and unit.curse.is_vampire())


func save_state() -> Dictionary:
	return _renown.duplicate()


func load_state(state: Dictionary) -> void:
	_renown.assign(state)


func _physics_process(delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL == 0:
		for player_id in _renown:
			_renown[player_id] = move_toward(_renown[player_id], _natural(player_id), FORGETTING * delta * INTERVAL / DayNight.DAY_LENGTH)


func _natural(player_id: int) -> float:
	return CRUEL_BY_NAME if is_cruel(player_id) else 0.0


static func _grade(value: float) -> int:
	return 4 if value >= FEARED else 3 if value >= KNOWN else 0 if value <= -FEARED else 1 if value <= -KNOWN else 2
