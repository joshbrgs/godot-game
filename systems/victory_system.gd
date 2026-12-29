class_name VictorySystem
extends Node
## The last one standing wins. Whoever loses the last keep is out, unless there are enough caravans for another one.
## Before the first, a village or any caravan will do. Those who never had any of that don't take part, so sandboxes
## don't end.

const CHECK_INTERVAL := 10
const DRAW := -1

var _game: Match
var _contenders: Dictionary[int, bool] = {}
## Who has had a keep.
var _settled: Dictionary[int, bool] = {}


func setup(game: Match) -> void:
	_game = game


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % CHECK_INTERVAL != 0:
		return
	var standing: Dictionary[int, bool] = {}
	var wagons: Dictionary[int, int] = {}
	var villages: Dictionary[int, bool] = {}
	for building in _game.entities.all_buildings():
		if building.data.is_base and building.is_complete():
			standing[building.owner_id] = true
			_settled[building.owner_id] = true
		elif building.founders > 0:
			wagons[building.owner_id] = wagons.get(building.owner_id, 0) + building.founders - building.awaits
		elif building.data.build_radius > 0.0:
			villages[building.owner_id] = true
	var needed := _game.get_building_data(&"keep").caravans
	for player_id in _game.player_count:
		var left: int = wagons.get(player_id, 0) + _game.entities.units_of(player_id).filter(func(u: Unit) -> bool: return u.data.is_caravan).size()
		if left >= needed or (not _settled.has(player_id) and (left > 0 or villages.has(player_id))):
			standing[player_id] = true
	for player_id in standing:
		_contenders[player_id] = true
	if _contenders.size() > 1 and standing.size() <= 1:
		set_physics_process(false)
		EventBus.match_ended.emit(standing.keys()[0] if standing else DRAW)
