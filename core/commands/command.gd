class_name Command
extends RefCounted
## A player's intent. Human input and AI both act on the match only through these.
## Commands hold ids and plain values, never node references, so that they can be
## recorded or sent over a network later.

var player_id: int


func _init(p_player_id: int) -> void:
	player_id = p_player_id


## Runs on the simulation tick. Must validate everything: state may have changed
## since the command was submitted.
func execute(_game: Match) -> void:
	pass


## The issuing player's living units among [param ids]. Lords take no orders.
func own_units(game: Match, ids: PackedInt32Array) -> Array[Unit]:
	var result: Array[Unit] = []
	for id in ids:
		var unit := game.entities.get_unit(id)
		if unit and unit.owner_id == player_id and not unit.data.is_lord:
			result.append(unit)
	return result
