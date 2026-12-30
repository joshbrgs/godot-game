extends MatchTest
## Doors, drains and hatches at the foot of the ramparts: only on open faces, flush with them, the same each time.


func start_match() -> void:
	await super()
	await _clear()


func _place(id: StringName, cell: Vector2i, owner_id := 0) -> Building:
	var data := game.get_building_data(id)
	_check(game.placement.check(data, cell, 0, owner_id) == PlacementSystem.Result.OK, "%s fits at %s" % [id, cell])
	var building := game.entities.spawn_building(data, owner_id, cell, 0)
	building.add_work(data.build_time)
	return building


func test_walls_have_doors_nobody_uses() -> void:
	var parts: Array[Building] = []
	for i in 8:
		parts.append(_place(&"rampart", Vector2i(-8 + i * 2, 0)))
	await _ticks(2)
	var dressing := game.wall_dressing
	dressing.refresh()
	var placed := dressing.placed()
	_check(placed.size() > 0, "a long wall has some (%d)" % placed.size())
	var line := Rect2()
	for part in parts:
		line = part.footprint if line.size == Vector2.ZERO else line.merge(part.footprint)
	for place in placed:
		var at := Vector2(place.origin.x, place.origin.z)
		var on_side := absf(absf(at.y - line.get_center().y) - line.size.y / 2.0) < 0.05 and at.x > line.position.x and at.x < line.end.x
		var on_end := absf(absf(at.x - line.get_center().x) - line.size.x / 2.0) < 0.05
		_check(on_side or on_end, "against an open face, not between sections (%s)" % at)
		var facing := place.basis * Vector3.BACK
		_check(Vector2(facing.x, facing.z).dot(at - line.get_center()) > 0.0, "and facing out")
		_check(absf(place.origin.y - game.terrain.height_at(at.x, at.y)) < 0.1, "on the ground")
	dressing._shown = ""
	dressing.refresh()
	_check(dressing.placed() == placed, "the same each time")
