class_name BuyGearCommand
extends Command
## Has armour or shields made. They go straight to [member unit_id] if that one can use them and is near a keep, and
## into the armoury otherwise.

var gear_id: StringName
var unit_id: int


func _init(p_player_id: int, p_gear_id: StringName, p_unit_id := 0) -> void:
	super(p_player_id)
	gear_id = p_gear_id
	unit_id = p_unit_id


func execute(game: Match) -> void:
	var gear := CargoSystem.get_gear(gear_id)
	if gear == null or gear.is_rare():
		return
	for unit in own_units(game, PackedInt32Array([unit_id])):
		# A captain led in person orders it from the smith, face to face.
		if unit.led() and game.tradesfolk.keeper_near(unit.owner_id, unit.global_position, &"smithy") == null:
			EventBus.notice.emit(player_id, "Talk to the smith at one of your smithies")
			return
	if not game.cargo.buy(player_id, gear):
		return
	for unit in own_units(game, PackedInt32Array([unit_id])):
		if game.digs.suits(unit, gear.item()) and game.cargo.is_at_armoury(unit):
			game.cargo.equip(unit, gear.display_name)
