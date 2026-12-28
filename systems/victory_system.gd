class_name VictorySystem
extends Node
## A player without a finished keep is out; the last one standing wins.
## Players who never had a keep don't take part, so sandboxes don't end.

const CHECK_INTERVAL := 10
const DRAW := -1

var _game: Match
var _contenders: Dictionary[int, bool] = {}


func setup(game: Match) -> void:
	_game = game


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % CHECK_INTERVAL != 0:
		return
	var standing: Dictionary[int, bool] = {}
	for building in _game.entities.all_buildings():
		if building.data.is_base and building.is_complete():
			standing[building.owner_id] = true
			_contenders[building.owner_id] = true
	if _contenders.size() > 1 and standing.size() <= 1:
		set_physics_process(false)
		EventBus.match_ended.emit(standing.keys()[0] if standing else DRAW)
