class_name Slumber
extends Node
## Puts neutrals to sleep while no player's unit or building is anywhere near them. A huge map has
## over a thousand guards, and most of them never meet anyone.

const INTERVAL := 20
## Players' units wake everyone in the same square of this size and in those around it. Must be
## longer than anything can see or shoot.
const SQUARE := 40.0

var _game: Match


func setup(game: Match) -> void:
	_game = game


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0:
		return
	var busy: Dictionary[Vector2i, bool] = {}
	for player_id in _game.player_count:
		for unit in _game.entities.units_of(player_id):
			_mark(busy, unit.global_position)
	for building in _game.entities.all_buildings():
		if building.owner_id != _game.neutral:
			_mark(busy, building.global_position)
	for unit in _game.entities.units_of(_game.neutral):
		_game.entities.set_asleep(unit, not busy.has(_square_of(unit.global_position))
				and unit.is_idle() and not unit.mover.is_moving())


func _mark(busy: Dictionary[Vector2i, bool], point: Vector3) -> void:
	var middle := _square_of(point)
	for y in range(-1, 2):
		for x in range(-1, 2):
			busy[middle + Vector2i(x, y)] = true


func _square_of(point: Vector3) -> Vector2i:
	return Vector2i((Vector2(point.x, point.z) / SQUARE).floor())
