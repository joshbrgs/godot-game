class_name Fields
extends MultiMeshInstance3D
## Wheat around the mills that the local player has seen. Only for looks: anybody can walk through it or build on
## it. It shows how much open ground a mill has, which is what it earns by.

const WHEAT := preload("res://art/models/nature/wheat.res")
const MATERIAL := preload("res://art/scenery.tres")
## How far fields reach from a mill, in cells, at its first tier and for each one after.
const REACH := 4
const REACH_PER_TIER := 2
## Paths between them: every so many cells each way.
const ACROSS := 4
const ALONG := 5
const INTERVAL := 45

var _game: Match
## Mills as they were when last seen: middle cell and reach, by entity id.
var _mills: Dictionary[int, Vector3i] = {}
var _cells: Array[Vector2i] = []
var _dirty := true


func setup(game: Match) -> void:
	_game = game
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = WHEAT
	material_override = MATERIAL
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.entities.building_added.connect(func(_b: Building) -> void: _dirty = true)


func count() -> int:
	return _cells.size()


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL == 0:
		_look()
		if _dirty:
			_dirty = false
			_plough()


## Notices mills that were built, improved or lost, as far as the local player can see.
func _look() -> void:
	for building in _game.entities.all_buildings():
		if building.data.source != BuildingData.Source.FIELDS or not building.is_complete() or not building.is_in_view():
			continue
		var middle := building.cells.get_center()
		var mill := Vector3i(middle.x, middle.y, REACH + REACH_PER_TIER * (building.upgrader.tier - 1))
		if _mills.get(building.entity_id) != mill:
			_mills[building.entity_id] = mill
			_dirty = true
	for id: int in _mills.keys():
		var at := Vector3(_mills[id].x, 0, _mills[id].y) * PlacementSystem.CELL
		if _game.entities.get_building(id) == null and _game.fog.can_see(Match.LOCAL_PLAYER, at):
			_mills.erase(id)
			_dirty = true


func _plough() -> void:
	var cells: Dictionary[Vector2i, bool] = {}
	for mill: Vector3i in _mills.values():
		var reach := mill.z
		for y in range(-reach, reach + 1):
			for x in range(-reach, reach + 1):
				var cell := Vector2i(mill.x + x, mill.y + y)
				# Rounded, with paths, and with room to get around the mill.
				if (posmod(x, ACROSS) == 0 or posmod(y, ALONG) == 0 or maxi(absi(x), absi(y)) < 2
						or Vector2(x, y).length() > reach + 0.8 or not _game.placement.is_open_field(cell)):
					continue
				cells[cell] = true
	_cells.assign(cells.keys())
	multimesh.instance_count = _cells.size()
	var area := AABB()
	for i in _cells.size():
		var place := _lie_of(_cells[i])
		multimesh.set_instance_transform(i, place)
		area = AABB(place.origin, Vector3.ZERO) if i == 0 else area.expand(place.origin)
		_game.scenery.clear(Rect2i(_cells[i], Vector2i.ONE))
	custom_aabb = area.grow(3.0)
	visible = not _cells.is_empty()


## Follows the slope of the ground.
func _lie_of(cell: Vector2i) -> Transform3D:
	var heights := _game.terrain.corners_of(cell)
	var side := PlacementSystem.CELL
	var slope_x := (heights[1] + heights[2] - heights[0] - heights[3]) / 2.0 / side
	var slope_z := (heights[2] + heights[3] - heights[0] - heights[1]) / 2.0 / side
	return Transform3D(Basis(Vector3(1, slope_x, 0), Vector3.UP, Vector3(0, slope_z, 1)),
			Vector3((cell.x + 0.5) * side, (heights[0] + heights[1] + heights[2] + heights[3]) / 4.0, (cell.y + 0.5) * side))
