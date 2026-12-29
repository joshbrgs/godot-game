class_name BoardCommand
extends Command
## Units get into a boat, which comes to meet them on the shore.

var unit_ids: PackedInt32Array
var boat_id: int


func _init(p_player_id: int, p_unit_ids: PackedInt32Array, p_boat_id: int) -> void:
	super(p_player_id)
	unit_ids = p_unit_ids
	boat_id = p_boat_id


func execute(game: Match) -> void:
	var boat := game.entities.get_unit(boat_id)
	if boat == null or boat.owner_id != player_id or boat.data.carries == 0:
		return
	var units := own_units(game, unit_ids).filter(func(u: Unit) -> bool: return not u.data.is_boat)
	if units.is_empty():
		return
	var center := Vector3.ZERO
	for unit in units:
		center += unit.global_position / units.size()
	units.sort_custom(func(a: Unit, b: Unit) -> bool:
		return a.global_position.distance_squared_to(center) < b.global_position.distance_squared_to(center))
	var meeting := game.water.closest(center, game.water.body_at(boat.global_position))
	var room := boat.data.carries - boat.passengers.size()
	if units.size() > room:
		EventBus.notice.emit(player_id, "Only %d more fit into the %s" % [room, boat.data.display_name])
	if room == 0:
		return
	boat.issue_order(UnitOrder.move(meeting))
	for unit in units.slice(0, room):
		unit.issue_order(UnitOrder.board(boat_id, meeting))
