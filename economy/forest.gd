class_name Forest
extends MultiMeshInstance3D
## Every tree on the map. A tree takes up one build cell but doesn't block movement.
## Trees are plain data drawn as one multimesh, because there are hundreds of them.

const WOOD_PER_TREE := 120.0
const DENSITY := 0.55
## Trees keep this far from resource sites, to leave room for a building.
const SITE_CLEARANCE := 6.0
const MAX_UNEVENNESS := 1.6
const LIT := Color.WHITE
const DIMMED := Color(0.4, 0.4, 0.4)

enum Look { HIDDEN, DIMMED, LIT }

## x and z are the middle of a grove, y is its radius.
@export var groves := PackedVector3Array()

var _game: Match
var _wood: Dictionary[Vector2i, float] = {}
## Which unit is chopping a tree. One each, so that they don't stand in each other.
var _claims: Dictionary[Vector2i, int] = {}
## Trees as drawn. Felled ones stay until the local player sees that they are gone.
var _looks: Dictionary[Vector2i, Look] = {}
var _indices: Dictionary[Vector2i, int] = {}


func setup(game: Match) -> void:
	_game = game
	var random := RandomNumberGenerator.new()
	random.seed = 1
	for grove in groves:
		_plant(grove, random)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = _tree_mesh()
	multimesh.instance_count = _wood.size()
	for cell in _wood:
		var index := _indices.size()
		_indices[cell] = index
		_looks[cell] = Look.HIDDEN
		_draw_tree(cell, Look.HIDDEN)


func has_tree(cell: Vector2i) -> bool:
	return _wood.has(cell)


func count() -> int:
	return _wood.size()


func position_of(cell: Vector2i) -> Vector3:
	var center := (Vector2(cell) + Vector2.ONE * 0.5) * PlacementSystem.CELL
	return Vector3(center.x, _game.terrain.height_at(center.x, center.y), center.y)


## The nearest tree that the player has discovered, as a cell, or null.
## With [param for_unit], trees claimed by other units don't count.
func nearest(player_id: int, point: Vector3, radius: float, for_unit := 0,
		skipped: Dictionary[Vector2i, bool] = {}) -> Variant:
	var best: Variant = null
	var best_distance := radius
	for cell in _wood:
		var center := (Vector2(cell) + Vector2.ONE * 0.5) * PlacementSystem.CELL
		var distance := center.distance_to(Vector2(point.x, point.z))
		if distance >= best_distance or skipped.has(cell):
			continue
		if for_unit != 0 and _is_claimed(cell, for_unit):
			continue
		if _game.fog.is_explored(player_id, Vector3(center.x, 0, center.y)):
			best = cell
			best_distance = distance
	return best


func claim(cell: Vector2i, unit_id: int) -> void:
	_claims[cell] = unit_id


func release(cell: Vector2i, unit_id: int) -> void:
	if _claims.get(cell, 0) == unit_id:
		_claims.erase(cell)


## Returns how much wood was cut. The tree is gone once nothing is left.
func chop(cell: Vector2i, amount: float) -> float:
	var cut := minf(amount, _wood.get(cell, 0.0))
	if cut > 0.0:
		_wood[cell] -= cut
		if _wood[cell] <= 0.001:
			_wood.erase(cell)
			_claims.erase(cell)
	return cut


## Matches the trees to what the local player knows. Called by [FogSystem].
func refresh() -> void:
	for cell: Vector2i in _looks.keys():
		var center := (Vector2(cell) + Vector2.ONE * 0.5) * PlacementSystem.CELL
		var at := Vector3(center.x, 0, center.y)
		var look := _looks[cell]
		if _game.fog.can_see(Match.LOCAL_PLAYER, at):
			look = Look.LIT if _wood.has(cell) else Look.HIDDEN
		elif look == Look.LIT or _game.fog.is_explored(Match.LOCAL_PLAYER, at):
			look = Look.DIMMED
		if look != _looks[cell]:
			_draw_tree(cell, look)
		_looks[cell] = look
		if not _wood.has(cell) and look == Look.HIDDEN:
			_looks.erase(cell)


func _is_claimed(cell: Vector2i, by_other_than: int) -> bool:
	var claimant: int = _claims.get(cell, 0)
	return claimant != 0 and claimant != by_other_than and _game.entities.get_unit(claimant) != null


func _plant(grove: Vector3, random: RandomNumberGenerator) -> void:
	var middle := Vector2(grove.x, grove.z) / PlacementSystem.CELL
	var radius := grove.y / PlacementSystem.CELL
	for y in range(floori(middle.y - radius), ceili(middle.y + radius)):
		for x in range(floori(middle.x - radius), ceili(middle.x + radius)):
			var cell := Vector2i(x, y)
			var chosen := random.randf() < DENSITY
			if chosen and middle.distance_to(Vector2(cell) + Vector2.ONE * 0.5) <= radius and _can_grow(cell):
				_wood[cell] = WOOD_PER_TREE


func _can_grow(cell: Vector2i) -> bool:
	var area := _game.placement.cells_to_world(Rect2i(cell, Vector2i.ONE))
	if not _game.terrain.bounds().encloses(area.grow(2.0)):
		return false
	var heights := _game.terrain.height_range(area)
	if heights.y - heights.x > MAX_UNEVENNESS:
		return false
	for site in _game.economy.sites():
		if area.get_center().distance_to(Vector2(site.position.x, site.position.z)) < SITE_CLEARANCE:
			return false
	return true


func _draw_tree(cell: Vector2i, look: Look) -> void:
	var index := _indices[cell]
	# Varied by cell, so that a tree always looks the same.
	var size := 0.0 if look == Look.HIDDEN else 0.8 + 0.4 * (posmod(cell.x * 7 + cell.y * 13, 10) / 10.0)
	var tree_basis := Basis(Vector3.UP, cell.x * 1.7 + cell.y * 2.9).scaled(Vector3.ONE * size)
	multimesh.set_instance_transform(index, Transform3D(tree_basis, position_of(cell)))
	multimesh.set_instance_color(index, LIT if look == Look.LIT else DIMMED)


## Placeholder look: a cone on a trunk.
func _tree_mesh() -> ArrayMesh:
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.18
	trunk.bottom_radius = 0.25
	trunk.height = 1.0
	trunk.radial_segments = 5
	trunk.rings = 0
	var crown := CylinderMesh.new()
	crown.top_radius = 0.0
	crown.bottom_radius = 1.0
	crown.height = 2.8
	crown.radial_segments = 7
	crown.rings = 0
	var tree := ArrayMesh.new()
	_add_part(tree, trunk, 0.5, Color("6b4a2f"))
	_add_part(tree, crown, 2.2, Color("2f6b3a"))
	return tree


func _add_part(tree: ArrayMesh, part: Mesh, height: float, color: Color) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.vertex_color_use_as_albedo = true
	var surface := SurfaceTool.new()
	surface.append_from(part, 0, Transform3D(Basis.IDENTITY, Vector3.UP * height))
	surface.set_material(material)
	surface.commit(tree)
