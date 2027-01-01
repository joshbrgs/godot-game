class_name TalkCommand
extends Command
## Somebody led in person comes up to whoever keeps a building, or has them tell the news. See [Folk].

enum Act { MEET, NEWS }

var unit_id: int
var building_id: int
var act: Act


func _init(p_player_id: int, p_unit_id: int, p_building_id: int, p_act: Act) -> void:
	super(p_player_id)
	unit_id = p_unit_id
	building_id = p_building_id
	act = p_act


func execute(game: Match) -> void:
	for unit in own_units(game, PackedInt32Array([unit_id])):
		var building := game.folk.near(unit) if unit.led() else null
		if building == null or building.entity_id != building_id:
			continue
		if act == Act.MEET:
			game.folk.meet(building)
		else:
			game.folk.tell(building, player_id)
