extends MatchTest

const NOT_OVER := -99

var _winner := NOT_OVER


func start_match() -> void:
	await super()
	_winner = NOT_OVER
	if not EventBus.match_ended.is_connected(_on_match_ended):
		EventBus.match_ended.connect(_on_match_ended)


func test_last_keep_decides() -> void:
	var first := _keep(1, Vector2i(-14, -20), true)
	var second := _keep(1, Vector2i(-14, -14), true)
	await _ticks(25)
	game.entities.remove(first.entity_id)
	await _ticks(25)
	_check(_winner == NOT_OVER, "a second keep keeps you in")
	second.health.take_damage(100000.0, 0)
	await _ticks(25)
	_check(_winner == 0, "losing the last one ends it (%d)" % _winner)


func test_unfinished_keep_does_not_count() -> void:
	var keep := _keep(1, Vector2i(-14, -20), true)
	await _ticks(25)
	_keep(1, Vector2i(-14, -14), false)
	game.entities.remove(keep.entity_id)
	await _ticks(25)
	_check(_winner == 0, "a building site does not save you (%d)" % _winner)


func test_sandbox_never_ends() -> void:
	await _ticks(25)
	await _clear()
	await _ticks(25)
	_check(_winner == NOT_OVER, "only one side ever had a keep")


func _on_match_ended(winner: int) -> void:
	_winner = winner


func _keep(owner_id: int, cell: Vector2i, finished: bool) -> Building:
	var data := game.get_building_data(&"keep")
	var building := game.entities.spawn_building(data, owner_id, cell, 0)
	building.add_work(data.build_time if finished else 1.0)
	return building
