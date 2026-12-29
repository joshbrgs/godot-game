class_name BuildWallCommand
extends Command
## Reserves sections of wall or road along a line, wherever there is room and money for them, and
## sends the given units to construct them.

var unit_ids: PackedInt32Array
var building_id: StringName
var from: Vector2i
var to: Vector2i
var queued: bool


func _init(p_player_id: int, p_unit_ids: PackedInt32Array, p_building_id: StringName,
		p_from: Vector2i, p_to: Vector2i, p_queued := false) -> void:
	super(p_player_id)
	unit_ids = p_unit_ids
	building_id = p_building_id
	from = p_from
	to = p_to
	queued = p_queued


func execute(game: Match) -> void:
	var builders := own_units(game, unit_ids).filter(func(u: Unit) -> bool: return u.data.can_build())
	var data := game.get_building_data(building_id)
	if builders.is_empty() or data == null or not data.is_line():
		return
	var sites: Array[int] = []
	var problem := PlacementSystem.Result.OK
	for cell in PlacementSystem.line(from, to):
		var result := game.placement.check(data, cell, 0, player_id)
		if result != PlacementSystem.Result.OK:
			problem = result
			continue
		if not game.economy.try_spend(player_id, data.cost):
			break
		sites.append(game.entities.spawn_building(data, player_id, cell, 0).entity_id)
	if sites.is_empty() and problem != PlacementSystem.Result.OK:
		EventBus.notice.emit(player_id, PlacementSystem.describe(problem))
	# Everyone goes along the whole line, but starts at a different part of it.
	for i in builders.size():
		var start := sites.size() * i / builders.size()
		for j in sites.size():
			builders[i].issue_order(UnitOrder.build(sites[(start + j) % sites.size()]), queued or j > 0)
