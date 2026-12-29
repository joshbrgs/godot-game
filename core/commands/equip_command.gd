class_name EquipCommand
extends Command
## Hands a weapon, armour or shields from the armoury to a unit, or with an empty name puts back what it has in a slot.

var unit_id: int
var item_name: String
var slot: GearData.Slot


func _init(p_player_id: int, p_unit_id: int, p_item_name := "", p_slot := GearData.Slot.WEAPON) -> void:
	super(p_player_id)
	unit_id = p_unit_id
	item_name = p_item_name
	slot = p_slot


func execute(game: Match) -> void:
	for unit in own_units(game, PackedInt32Array([unit_id])):
		game.cargo.equip(unit, item_name, slot)
