class_name BuildCommand
extends Command
## Reserves a site and sends the given units to construct it. Where a new settlement takes caravans, those nearest to
## it go there too, and it costs nothing else. Given nobody, it is paid for and left to free workers; see [FreeHands].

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
	var builders := own_units(game, unit_ids)
	var data := game.get_building_data(building_id)
	if data == null or not game.builds(data, player_id):
		return
	if game.economy.base_tier(player_id) < data.base_tier:
		EventBus.notice.emit(player_id, "Needs a %s first" % game.economy.base_tier_name(data.base_tier))
		return
	builders = builders.filter(func(u: Unit) -> bool: return u.data.can_place(data))
	var for_anyone := unit_ids.is_empty()
	if builders.is_empty() and not for_anyone:
		return
	var result := game.placement.check(data, cell, turns, player_id)
	if result != PlacementSystem.Result.OK:
		EventBus.notice.emit(player_id, PlacementSystem.describe(result))
		return
	var needed := game.placement.caravans_needed(data, Rect2i(cell, data.rotated_size(turns)), player_id)
	if needed > 0:
		_found(game, data, builders, needed)
		return
	builders = builders.filter(func(u: Unit) -> bool: return not u.data.is_caravan)
	if builders.is_empty() and not for_anyone:
		EventBus.notice.emit(player_id, "This close to a keep, it takes a worker")
		return
	if not game.economy.try_spend(player_id, data.cost):
		return
	var building := game.entities.spawn_building(data, player_id, cell, turns)
	for unit: Unit in builders:
		unit.issue_order(UnitOrder.build(building.entity_id), queued)
	if for_anyone:
		FreeHands.send(game)


func _found(game: Match, data: BuildingData, builders: Array[Unit], needed: int) -> void:
	var middle := game.placement.cells_to_world(Rect2i(cell, data.rotated_size(turns))).get_center()
	var at := Vector3(middle.x, 0, middle.y)
	var wagons := game.placement.free_caravans(player_id, data)
	if wagons.size() < needed:
		EventBus.notice.emit(player_id, "A %s takes %d caravan%s here, and you have %d to spare" % [data.display_name, needed, "" if needed == 1 else "s", wagons.size()])
		return
	# Those that were picked first, then whichever are closest.
	wagons.sort_custom(func(a: Unit, b: Unit) -> bool:
		if (a in builders) != (b in builders):
			return a in builders
		return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
	var building := game.entities.spawn_building(data, player_id, cell, turns)
	building.found(needed)
	for wagon: Unit in wagons.slice(0, needed):
		wagon.issue_order(UnitOrder.build(building.entity_id))
	for unit in builders:
		if unit.data.can_build():
			unit.issue_order(UnitOrder.build(building.entity_id), queued)
