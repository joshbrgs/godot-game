class_name AttackCommand
extends Command

var unit_ids: PackedInt32Array
var target_id: int
var queued: bool


func _init(p_player_id: int, p_unit_ids: PackedInt32Array, p_target_id: int, p_queued := false) -> void:
	super(p_player_id)
	unit_ids = p_unit_ids
	target_id = p_target_id
	queued = p_queued


func execute(game: Match) -> void:
	var target := game.entities.get_health(target_id)
	if target == null or target.owner_id == player_id or not game.fog.is_known(player_id, target):
		return
	if not game.diplomacy.are_enemies(player_id, target.owner_id):
		EventBus.notice.emit(player_id, "There is a truce with %s. Break it first, at the Court (K)" % game.diplomacy.name_of(target.owner_id))
		return
	var building := target.entity as Building
	for unit in own_units(game, unit_ids):
		if building and (building.data.capturable or building.breached):
			# Nothing to attack but its guards or its lord: go and stand next to it.
			var beside := game.navigation.closest_point(building.approach_point(unit.global_position, unit.data.radius + 1.0))
			unit.issue_order(UnitOrder.attack_move(beside) if unit.data.attack else UnitOrder.move(beside), queued)
		elif building and building.data.is_wall and unit.data.scales_walls:
			unit.issue_order(UnitOrder.dock(target_id), queued)
		elif unit.data.attack:
			unit.issue_order(UnitOrder.attack(target_id), queued)
