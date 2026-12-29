class_name LeadCommand
extends Command
## Take over one of our units in person, or let it go again.

var unit_id: int
var takes: bool


func _init(p_player_id: int, p_unit_id: int, p_takes: bool) -> void:
	super(p_player_id)
	unit_id = p_unit_id
	takes = p_takes


func execute(game: Match) -> void:
	for unit in own_units(game, PackedInt32Array([unit_id])):
		if takes and unit.data.can_be_led():
			unit.follow_captain()
		elif not takes and unit.led():
			unit.clear_orders()
