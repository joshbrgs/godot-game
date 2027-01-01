class_name Battle
extends RefCounted
## One fight, from the first who falls until nobody fights any more. See [BattleSystem].

var position := Vector3.ZERO
var began := 0.0
## Match time at which somebody last fell.
var last := 0.0
## Who fell, by player and the name of what they were.
var losses: Dictionary[int, Dictionary] = {}
## Those who had a part in it, fallen or not.
var sides: Dictionary[int, bool] = {}
## Whose it is once it is decided, as long as somebody who leads in person still looks around there.
var victor := -1


func fallen_of(player_id: int) -> int:
	var total := 0
	for kind: String in losses.get(player_id, {}):
		total += losses[player_id][kind]
	return total


func all_fallen() -> int:
	var total := 0
	for player_id in losses:
		total += fallen_of(player_id)
	return total
