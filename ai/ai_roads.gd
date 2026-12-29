class_name AiRoads
extends RefCounted
## Links a computer player's keeps, and the markets and shrines far from them, with roads.

## Whatever is closer than this to a keep doesn't need one.
const MIN_LENGTH := 24.0
## Links longer than this cost more than they bring.
const MAX_LENGTH := 160.0
const MAX_STRETCH := 12
## Shorter gaps are left alone.
const MIN_STRETCH := 2
## Seconds before looking again once everything is linked. Looking takes a path search per link.
const REST := 20.0

var _ai: AiPlayer
var _placer: AiPlacer
var _next_look := 0.0


func _init(ai: AiPlayer, placer: AiPlacer) -> void:
	_ai = ai
	_placer = placer


## Once there is an economy worth speeding up.
func is_wanted() -> bool:
	return _ai.time >= _next_look and _ai.account().gold_income >= 6.0 and unfinished().is_empty()


## Cells in a straight line to pave next, or none.
func next_stretch() -> Array[Vector2i]:
	for link in _links():
		var path := _ai.game.navigation.find_path(link[0], link[1], _ai.player_id)
		for i in range(1, path.size()):
			var stretch := _bare_part(PlacementSystem.line(_cell_of(path[i - 1]), _cell_of(path[i])))
			if stretch.size() >= MIN_STRETCH:
				return stretch
	_next_look = _ai.time + REST
	return []


func unfinished() -> Array[Building]:
	return _ai.buildings().filter(func(b: Building) -> bool: return b.data.is_road and not b.is_complete())


## Pairs of points, the shortest first.
func _links() -> Array[PackedVector3Array]:
	var links: Array[PackedVector3Array] = []
	var keeps := _ai.game.placement.keeps_of(_ai.player_id)
	for building in _ai.buildings():
		if not building.is_complete() or not (building.data.is_base or building.data.build_radius > 0.0 or building.data.income > 0.0):
			continue
		var nearest: Building = null
		for keep in keeps:
			# Of two keeps, the later one is linked to the earlier one.
			if building.data.is_base and keep.entity_id >= building.entity_id:
				continue
			if nearest == null or keep.distance_to(building.global_position) < nearest.distance_to(building.global_position):
				nearest = keep
		if nearest:
			var from := nearest.approach_point(building.global_position, 1.0)
			var to := building.approach_point(nearest.global_position, 1.0)
			var length := AiPlayer.flat_distance(from, to)
			if length >= MIN_LENGTH and length <= MAX_LENGTH:
				links.append(PackedVector3Array([from, to]))
	links.sort_custom(func(a: PackedVector3Array, b: PackedVector3Array) -> bool:
		return a[0].distance_squared_to(a[1]) < b[0].distance_squared_to(b[1]))
	return links


## The first run of cells that can and should be paved.
func _bare_part(cells: Array[Vector2i]) -> Array[Vector2i]:
	var data := _ai.game.get_building_data(&"road")
	var part: Array[Vector2i] = []
	for cell in cells:
		var good := (_ai.game.placement.check(data, cell, 0, _ai.player_id) == PlacementSystem.Result.OK
				and not _placer.is_dangerous(Vector3(cell.x + 0.5, 0, cell.y + 0.5) * PlacementSystem.CELL))
		if good:
			part.append(cell)
		if part.size() == MAX_STRETCH or (not good and part.size() >= MIN_STRETCH):
			break
		if not good:
			part.clear()
	return part


func _cell_of(point: Vector3) -> Vector2i:
	return Vector2i((Vector2(point.x, point.z) / PlacementSystem.CELL).floor())
