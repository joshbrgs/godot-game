class_name ResearchCommand
extends Command
## Starts a technology from a building's upgrade tree.

var building_id: int
var technology_id: StringName


func _init(p_player_id: int, p_building_id: int, p_technology_id: StringName) -> void:
	super(p_player_id)
	building_id = p_building_id
	technology_id = p_technology_id


func execute(game: Match) -> void:
	var building := game.entities.get_building(building_id)
	var technology := game.research.get_technology(technology_id)
	if (building == null or technology == null or building.owner_id != player_id
			or not building.is_complete() or building.breached or technology.building != building.data.id):
		return
	match game.research.status(building, technology):
		ResearchSystem.Status.LOCKED:
			EventBus.notice.emit(player_id, "Needs %s first" % game.research.missing(building, technology))
		ResearchSystem.Status.BUSY:
			EventBus.notice.emit(player_id, "Already being worked on")
		ResearchSystem.Status.AVAILABLE:
			if game.economy.try_spend(player_id, technology.cost):
				building.upgrader.start(technology)
