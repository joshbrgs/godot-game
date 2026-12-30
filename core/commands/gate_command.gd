class_name GateCommand
extends Command
## Opens or bars gates. See [enum Building.Gate].

var building_ids: PackedInt32Array
var gate: Building.Gate


func _init(p_player_id: int, p_building_ids: PackedInt32Array, p_gate: Building.Gate) -> void:
	super(p_player_id)
	building_ids = p_building_ids
	gate = p_gate


func execute(game: Match) -> void:
	for id in building_ids:
		var building := game.entities.get_building(id)
		if building and building.owner_id == player_id and building.is_gate():
			var sections := building.row()
			if gate == Building.Gate.BARRED and sections.any(func(b: Building) -> bool: return b.is_gateway_busy()):
				EventBus.notice.emit(player_id, "Somebody is in the gateway")
				continue
			for section in sections:
				section.set_gate(gate)
