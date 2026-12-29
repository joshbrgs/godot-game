class_name EquipCommand
extends Command
## Hands a weapon from the armoury to a unit, or with an empty name puts back the one that it has.

var unit_id: int
var weapon_name: String


func _init(p_player_id: int, p_unit_id: int, p_weapon_name := "") -> void:
	super(p_player_id)
	unit_id = p_unit_id
	weapon_name = p_weapon_name


func execute(game: Match) -> void:
	for unit in own_units(game, PackedInt32Array([unit_id])):
		game.cargo.equip(unit, weapon_name)
