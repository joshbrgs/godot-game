class_name GatherCommand
extends Command
## Sends workers to gather a kind of resource, starting near a point.

var unit_ids: PackedInt32Array
var kind: ResourceSite.Kind
var near: Vector3
var queued: bool


func _init(p_player_id: int, p_unit_ids: PackedInt32Array, p_kind: ResourceSite.Kind,
		p_near: Vector3, p_queued := false) -> void:
	super(p_player_id)
	unit_ids = p_unit_ids
	kind = p_kind
	near = p_near
	queued = p_queued


func execute(game: Match) -> void:
	if kind == ResourceSite.Kind.ESSENCE:
		return # Only shrines can draw it.
	for unit in own_units(game, unit_ids):
		if unit.data.can_gather():
			unit.issue_order(UnitOrder.gather(kind, near), queued)
