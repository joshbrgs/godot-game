class_name GarrisonCommand
extends Command
## Sends units into a building. Those that don't fit into a section of wall man the ones next to it.

const WALL_SPREAD := 40.0

var unit_ids: PackedInt32Array
var building_id: int
var queued: bool


func _init(p_player_id: int, p_unit_ids: PackedInt32Array, p_building_id: int, p_queued := false) -> void:
	super(p_player_id)
	unit_ids = p_unit_ids
	building_id = p_building_id
	queued = p_queued


func execute(game: Match) -> void:
	var building := game.entities.get_building(building_id)
	if building == null or building.owner_id != player_id or building.breached:
		return
	var units := own_units(game, unit_ids).filter(func(u: Unit) -> bool: return Garrison.may_enter(u.data))
	if building.needs_lord():
		# The most experienced one rules; the others stay outside.
		units = units.filter(func(u: Unit) -> bool: return u.data.attack != null)
		units.sort_custom(func(a: Unit, b: Unit) -> bool: return a.squad.experience > b.squad.experience)
		if units:
			units[0].issue_order(UnitOrder.garrison(building_id), queued)
		return
	if units.is_empty():
		return
	var room: Array[Building] = [building]
	if building.data.is_wall:
		var from := building.global_position
		room = game.entities.all_buildings().filter(func(b: Building) -> bool:
			return b.data.is_wall and b.owner_id == player_id and b.distance_to(from) < WALL_SPREAD)
		room.sort_custom(func(a: Building, b: Building) -> bool: return a.distance_to(from) < b.distance_to(from))
	var next := 0
	for place in room:
		if not place.is_complete():
			continue
		for i in place.garrison.capacity() - place.garrison.size():
			if next < units.size():
				units[next].issue_order(UnitOrder.garrison(place.entity_id), queued)
				next += 1
	if next == 0:
		EventBus.notice.emit(player_id, "%s is full" % building.title())
