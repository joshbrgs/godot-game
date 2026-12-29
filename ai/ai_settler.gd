class_name AiSettler
extends RefCounted
## Finds a place for the first keep, and later sends caravans out to found more.

## Metres between the rings of places it looks at, and how many of those there are.
const RING := 6.0
const RINGS := 7

var _ai: AiPlayer


func _init(ai: AiPlayer) -> void:
	_ai = ai


## Until there is a keep.
func think() -> void:
	var wagons := _ai.game.placement.free_caravans(_ai.player_id, _ai.game.get_building_data(&"keep"))
	var keep := _ai.game.get_building_data(&"keep")
	if wagons.size() < keep.caravans:
		return
	var middle := Vector3.ZERO
	for wagon in wagons:
		middle += wagon.global_position / wagons.size()
	var cell: Variant = _find_place(keep, middle)
	if cell != null:
		found(keep, cell)


func found(data: BuildingData, cell: Vector2i) -> void:
	var ids := PackedInt32Array()
	for unit in _ai.units():
		if unit.data.is_caravan:
			ids.append(unit.entity_id)
	_ai.submit(BuildCommand.new(_ai.player_id, ids, data.id, cell))


## How many a site waits for that aren't on their way.
func missing_at(site: Building) -> int:
	return site.awaits - _ai.units().filter(func(u: Unit) -> bool:
		return u.data.is_caravan and u.order and u.order.state == &"Build" and u.order.target_id == site.entity_id).size()


## Caravans that stand next to a site they were meant for, or that lost their way, are sent on.
func hurry(site: Building) -> void:
	var missing := missing_at(site)
	for wagon in _ai.game.placement.free_caravans(_ai.player_id, site.data):
		if missing <= 0:
			return
		missing -= 1
		_ai.submit(AssistBuildCommand.new(_ai.player_id, PackedInt32Array([wagon.entity_id]), site.entity_id))


func _find_place(data: BuildingData, middle: Vector3) -> Variant:
	var placement := _ai.game.placement
	for ring in RINGS:
		for i in maxi(ring * 6, 1):
			var at := middle + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / maxi(ring * 6, 1)) * ring * RING
			var cell := placement.cells_at(data, at, 0).position
			if placement.check(data, cell, 0, _ai.player_id) == PlacementSystem.Result.OK and not _ai.economy.is_dangerous(at):
				return cell
	return null
