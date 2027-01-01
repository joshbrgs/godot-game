class_name Feats
extends Node
## What a player has to have done, and what has to stand, before some buildings can be put up: [member BuildingData.needs],
## [member BuildingData.victories] and [member BuildingData.needs_fallen]. Counts the battles they won and their dead of rank.

var _game: Match
var _won: Dictionary[int, int] = {}
var _mourned: Dictionary[int, int] = {}


func setup(game: Match) -> void:
	_game = game
	game.battles.decided.connect(func(player_id: int, report: Dictionary) -> void:
		if report.won:
			_won[player_id] = victories(player_id) + 1)


func victories(player_id: int) -> int:
	return _won.get(player_id, 0)


## One of theirs who had a rank has fallen; see [BurialSystem].
func mourn(player_id: int) -> void:
	_mourned[player_id] = _mourned.get(player_id, 0) + 1


## What they have to do before they can build that, as a sentence, or an empty string.
func missing(data: BuildingData, player_id: int) -> String:
	var economy := _game.economy
	if data.base_tier > 0 and economy.base_tier(player_id) < data.base_tier:
		return "Needs a %s first" % economy.base_tier_name(data.base_tier)
	for id in data.needs:
		var other := _game.get_building_data(id)
		if other and _game.builds(other, player_id) and not _has(player_id, id):
			return "Needs a %s first" % other.display_name
	var short := data.victories - victories(player_id)
	if short > 0:
		return "Win %s first" % ("a battle" if short == 1 else "%d more battles" % short if victories(player_id) else "%d battles" % short)
	if data.needs_fallen and _mourned.get(player_id, 0) == 0 and _game.burials.waiting(player_id).is_empty():
		return "Once somebody of rank has fallen"
	return ""


func _has(player_id: int, id: StringName) -> bool:
	return _game.entities.all_buildings().any(func(b: Building) -> bool:
		return b.owner_id == player_id and b.data.id == id and b.is_complete())


func save_state() -> Dictionary:
	return {won = _won, mourned = _mourned}


func load_state(state: Dictionary) -> void:
	_won.assign(state.get("won", {}))
	_mourned.assign(state.get("mourned", {}))
