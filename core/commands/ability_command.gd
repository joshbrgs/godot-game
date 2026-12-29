class_name AbilityCommand
extends Command
## Units that know this ability, and are ready, use it.

var unit_ids: PackedInt32Array
var ability: StringName


func _init(p_player_id: int, p_unit_ids: PackedInt32Array, p_ability: StringName) -> void:
	super(p_player_id)
	unit_ids = p_unit_ids
	ability = p_ability


func execute(game: Match) -> void:
	for unit in own_units(game, unit_ids):
		if unit.ability and unit.ability.id == ability and unit.can_use_ability():
			unit.use_ability()
