class_name RallyCommand
extends Command

var building_id: int
var target: Vector3


func _init(p_player_id: int, p_building_id: int, p_target: Vector3) -> void:
	super(p_player_id)
	building_id = p_building_id
	target = p_target


func execute(game: Match) -> void:
	var building := game.entities.get_building(building_id)
	if building and building.owner_id == player_id:
		if building.data.is_aviary:
			var reason := game.ravens.send(building, target)
			if reason:
				EventBus.notice.emit(player_id, reason)
			return
		building.producer.set_rally(game.navigation.closest_point(target))
