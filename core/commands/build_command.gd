class_name BuildCommand
extends Command
## Reserves a site and sends the given units to construct it.

var unit_ids: PackedInt32Array
var building_id: StringName
var cell: Vector2i
var turns: int
var queued: bool


func _init(p_player_id: int, p_unit_ids: PackedInt32Array, p_building_id: StringName,
		p_cell: Vector2i, p_turns := 0, p_queued := false) -> void:
	super(p_player_id)
	unit_ids = p_unit_ids
	building_id = p_building_id
	cell = p_cell
	turns = p_turns
	queued = p_queued


func execute(game: Match) -> void:
	var builders := own_units(game, unit_ids).filter(func(u: Unit) -> bool: return u.data.can_build())
	var data := game.get_building_data(building_id)
	if builders.is_empty() or data == null:
		return
	var result := game.placement.check(data, cell, turns, player_id)
	if result != PlacementSystem.Result.OK:
		EventBus.notice.emit(player_id, PlacementSystem.describe(result))
		return
	if not game.economy.try_spend(player_id, data.cost):
		return
	var building := game.entities.spawn_building(data, player_id, cell, turns)
	for unit: Unit in builders:
		unit.issue_order(UnitOrder.build(building.entity_id), queued)
