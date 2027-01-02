class_name AiWarden
extends RefCounted
## Decides about prisoners, and pays for its own people.

## Seconds between two looks at them.
const EVERY := 8.0
## It pays as long as it has this many times the price, and for a lord this many.
const SPARES := 2.0
const SPARES_FOR_LORD := 1.3
## It has others join it while it has this many times what they want.
const PLENTY := 2.0
## Those whom nobody wants are let go, or killed by cruel peoples, after so long.
const TIRED := DayNight.DAY_LENGTH * 1.5

var _ai: AiPlayer
var _next := 0.0


func _init(ai: AiPlayer) -> void:
	_ai = ai


func think() -> void:
	if _ai.time < _next:
		return
	_next = _ai.time + EVERY
	var prison := _ai.game.prison
	var gold := _ai.account().gold
	for captives in prison.lost_by(_ai.player_id):
		if prison.is_asked(captives):
			var pays := gold >= prison.ransom_for(captives) * (SPARES_FOR_LORD if captives.is_lord() else SPARES)
			_decide(captives, CaptivesCommand.Act.PAY if pays else CaptivesCommand.Act.REFUSE)
	for captives in prison.of(_ai.player_id):
		if prison.sway_trouble(captives) == "" and gold >= prison.price_to_sway(captives) * PLENTY:
			_decide(captives, CaptivesCommand.Act.SWAY)
			return
		if prison.ransom_trouble(captives) == "":
			_decide(captives, CaptivesCommand.Act.RANSOM)
			return
		if _ai.game.time_played - captives.since > TIRED and not prison.is_asked(captives):
			_decide(captives, CaptivesCommand.Act.EXECUTE if _ai.game.renown.is_cruel(_ai.player_id) else CaptivesCommand.Act.FREE)
			return


func _decide(captives: Captives, act: CaptivesCommand.Act) -> void:
	_ai.submit(CaptivesCommand.new(_ai.player_id, captives.id, act))
