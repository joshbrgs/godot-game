class_name ResearchCommand
extends Command

var technology_id: StringName


func _init(p_player_id: int, p_technology_id: StringName) -> void:
	super(p_player_id)
	technology_id = p_technology_id


func execute(game: Match) -> void:
	var technology := game.research.get_technology(technology_id)
	if technology == null:
		return
	match game.research.status(player_id, technology):
		ResearchSystem.Status.LOCKED:
			EventBus.notice.emit(player_id, "Needs %s first" % game.research.missing(player_id, technology))
		ResearchSystem.Status.BUSY:
			EventBus.notice.emit(player_id, "Already researching something in this tree")
		ResearchSystem.Status.AVAILABLE:
			if game.economy.try_spend(player_id, technology.cost):
				game.research.start(player_id, technology)
