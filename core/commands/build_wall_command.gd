class_name BuildWallCommand
extends Command
## Reserves sections of wall, road or bridge along a line, wherever there is room and money for them, and
## sends the given units to construct them.

var unit_ids: PackedInt32Array
var building_id: StringName
var from: Vector2i
var to: Vector2i
var queued: bool
## For an earthwork: how much higher than where the line begins.
var lift: float


func _init(p_player_id: int, p_unit_ids: PackedInt32Array, p_building_id: StringName,
		p_from: Vector2i, p_to: Vector2i, p_queued := false, p_lift := 0.0) -> void:
	super(p_player_id)
	unit_ids = p_unit_ids
	building_id = p_building_id
	from = p_from
	to = p_to
	queued = p_queued
	lift = p_lift


func execute(game: Match) -> void:
	var builders := own_units(game, unit_ids).filter(func(u: Unit) -> bool: return u.data.can_build())
	var data := game.get_building_data(building_id)
	# Given nobody, the sections are left to free workers; see [FreeHands].
	if (builders.is_empty() and not unit_ids.is_empty()) or data == null or not data.is_line():
		return
	var sites: Array[int] = []
	var problem := PlacementSystem.Result.OK
	var height := game.earthworks.height_from(from, lift) if data.is_earthwork else 0.0
	for cell in PlacementSystem.sections(data, from, to):
		var result := game.placement.check(data, cell, 0, player_id)
		if result != PlacementSystem.Result.OK:
			problem = result
			continue
		if data.is_earthwork and not game.earthworks.can_shape(Rect2i(cell, data.size), height):
			continue
		if not game.economy.try_spend(player_id, data.cost):
			break
		var site := game.entities.spawn_building(data, player_id, cell, 0)
		site.earth_to = height
		sites.append(site.entity_id)
	if sites.is_empty() and problem != PlacementSystem.Result.OK:
		EventBus.notice.emit(player_id, PlacementSystem.describe(problem))
	if builders.is_empty():
		FreeHands.send(game)
		return
	if data.is_bridge:
		_build_from_the_bank(game, builders, sites)
		return
	# Everyone goes along the whole line, but starts at a different part of it.
	for i in builders.size():
		var start := sites.size() * i / builders.size()
		for j in sites.size():
			builders[i].issue_order(UnitOrder.build(sites[(start + j) % sites.size()]), queued or j > 0)


## Later sections can only be reached over earlier ones, so everyone begins on their own side.
func _build_from_the_bank(game: Match, builders: Array[Unit], sites: Array[int]) -> void:
	if sites.is_empty():
		return
	var first := game.entities.get_building(sites[0])
	var last := game.entities.get_building(sites[-1])
	for builder in builders:
		var order := sites.duplicate()
		if last.distance_to(builder.global_position) < first.distance_to(builder.global_position):
			order.reverse()
		for j in order.size():
			builder.issue_order(UnitOrder.build(order[j]), queued or j > 0)
