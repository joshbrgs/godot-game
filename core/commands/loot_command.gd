class_name LootCommand
extends Command
## Pick up what lies at the feet of a captain; see [SpoilsSystem].

const REACH := 4.0

var unit_id: int


func _init(p_player_id: int, p_unit_id: int) -> void:
	super(p_player_id)
	unit_id = p_unit_id


func execute(game: Match) -> void:
	for unit in own_units(game, PackedInt32Array([unit_id])):
		var heap := game.spoils.heap_near(unit.global_position, REACH)
		if heap and game.spoils.has_use(unit, heap):
			game.spoils.take(unit, heap)
