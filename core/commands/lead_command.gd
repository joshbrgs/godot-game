class_name LeadCommand
extends Command
## Take over one of our units in person, or let it go again.

var unit_id: int
var takes: bool
## Without the rest of the squad; see [PartySystem].
var alone: bool


func _init(p_player_id: int, p_unit_id: int, p_takes: bool, p_alone := false) -> void:
	super(p_player_id)
	unit_id = p_unit_id
	takes = p_takes
	alone = p_alone


func execute(game: Match) -> void:
	for unit in own_units(game, PackedInt32Array([unit_id])):
		if takes and unit.data.can_be_led():
			if alone and not game.outlaw.is_outlaw(unit) and unit.data.soldiers > 1:
				game.parties.step_out(unit)
				unit.on_their_own = true # Also the last one of a squad.
			unit.follow_captain()
		elif not takes and unit.led():
			unit.clear_orders()
