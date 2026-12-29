class_name AbilityCommand
extends Command
## Units that know this ability, and are ready, use it.

var unit_ids: PackedInt32Array
var ability: StringName
## Where, for those that are aimed. Without one, at the nearest enemy.
var point: Vector3


func _init(p_player_id: int, p_unit_ids: PackedInt32Array, p_ability: StringName, p_point := Vector3.INF) -> void:
	super(p_player_id)
	unit_ids = p_unit_ids
	ability = p_ability
	point = p_point


func execute(game: Match) -> void:
	for unit in own_units(game, unit_ids):
		var known := unit.known_ability(ability)
		if known and unit.can_use(known):
			unit.use_ability(known, point)
