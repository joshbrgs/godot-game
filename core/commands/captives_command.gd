class_name CaptivesCommand
extends Command
## Decides what becomes of prisoners, or answers what somebody asks for one's own.

enum Act { RANSOM, SWAY, FREE, EXECUTE, PAY, REFUSE }

var captives_id: int
var act: Act


func _init(p_player_id: int, p_captives_id: int, p_act: Act) -> void:
	super(p_player_id)
	captives_id = p_captives_id
	act = p_act


func execute(game: Match) -> void:
	var captives := game.prison.find(captives_id)
	if captives == null or (captives.owner_id if act in [Act.PAY, Act.REFUSE] else captives.captor) != player_id:
		return
	match act:
		Act.RANSOM: game.prison.ransom(captives)
		Act.SWAY: game.prison.sway(captives)
		Act.FREE: game.prison.release(captives)
		Act.EXECUTE: game.prison.execute(captives)
		Act.PAY: game.prison.answer(captives, true)
		Act.REFUSE: game.prison.answer(captives, false)
