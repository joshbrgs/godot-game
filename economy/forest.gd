class_name Forest
extends Node3D
## Every tree on the map. A tree takes up one build cell but doesn't block movement.
## Trees are plain data, because there can be thousands. They are drawn and searched in
## square blocks, so that the size of the map hardly matters.

## A tree that the local player sees came down: what it looked like, where it stood, and which way it falls.
signal felled(mesh: Mesh, stands: Transform3D, away: Vector3)

const WOOD_PER_TREE := 120.0
const DENSITY := 0.55
## Of the large woods, on maps up to this size. Those on larger ones are thinner, to start quicker.
const WOODS_DENSITY := 0.48
const FULL_SIZE := 768.0
## Trees keep this far from ore, to leave room for a mine.
const SITE_CLEARANCE := 6.0
const MAX_UNEVENNESS := 1.6
## Room for so many more of a kind is made at once.
const SPARE := 16
## Side of a block, in cells.
const BLOCK := 16
const LIT := Color.WHITE
const DIMMED := Color(0.62, 0.62, 0.62)
## Models of the storybook look (see [StorybookModels]), each in three: as here up close, with "_far" further away, and
## with "_above" a smaller one for the view from above.
const MODELS: Dictionary[Kind, String] = {
	Kind.PINE: "tree_snowy",
	Kind.SPRUCE: "tree_spruce",
	Kind.BIRCH: "tree_birch",
	Kind.OAK: "tree_oak",
	Kind.DEAD: "tree_dead",
	Kind.PLUM: "tree_plum",
	Kind.WILLOW: "tree_willow",
	Kind.STILT: "tree_stilt",
}
## Above this only pines grow, with snow on them.
const TREE_LINE := 2.4
## One in so many is dead.
const DEAD_TREES := 23
const MATERIAL := preload("res://art/tree.tres")

## How far away they change, for each choice of [member Settings.woods].
const CLOSE_BY: Array[float] = [0.0, 48.0, 80.0]
const TALLEST := 16.0
## How far a tree may stand from the middle of its cell, so that they aren't in rows.
const ASTRAY := 0.55
## How far from a building they stand.
const ELBOW_ROOM := 0.9

## Blocks further than this from the camera aren't drawn, which only matters in first person.
const VISIBLE_RANGE := 260.0

## Which models are drawn; the tall ones only in first person.
enum Model { SIMPLE, NEAR, FAR }
enum Look { HIDDEN, DIMMED, LIT }
## Only for looks: the wood is the same.
enum Kind { PINE, SPRUCE, BIRCH, OAK, DEAD, PLUM, WILLOW, STILT }


class Block:
	## One for each kind that grows there.
	var trees: Dictionary[Kind, MultiMesh] = {}
	## Every tree that is still drawn, with its index in the multimesh of its kind.
	var indices: Dictionary[Vector2i, int] = {}
	var middle := Vector2.ZERO
	var model := Model.SIMPLE
	## Drawn for somebody who is there, whatever the player knows.
	var revealed := false


## x and z are the middle of a grove, y is its radius.
@export var groves := PackedVector3Array()

## How thick they grow at each point of the terrain; see [MapPlan]. May be empty.
var woods := PackedFloat32Array()

var _game: Match
var _wood: Dictionary[Vector2i, float] = {}
## Every cell that had a tree at first.
var _planted: Array[Vector2i] = []
## Those that came up later.
var _sprouted: Dictionary[Vector2i, bool] = {}
## Which unit is chopping a tree. One each, so that they don't stand in each other.
var _claims: Dictionary[Vector2i, int] = {}
## Trees as drawn. Felled ones stay until the local player sees that they are gone.
var _looks: Dictionary[Vector2i, Look] = {}
var _blocks: Dictionary[Vector2i, Block] = {}
## Decided once, even if the ground moves later on.
var _kinds: Dictionary[Vector2i, Kind] = {}
## Blocks that were in view at the last refresh.
var _in_view: Dictionary[Vector2i, bool] = {}
var _is_drawn := false
var _mixture := FastNoiseLite.new()


func setup(game: Match) -> void:
	_game = game
	var random := RandomNumberGenerator.new()
	random.seed = 1
	game.terrain.pretend_untouched(true)
	for grove in groves:
		_plant(grove, random)
	if woods:
		_plant_woods(random)
	_planted.assign(_wood.keys())
	_mixture.seed = 9
	_mixture.frequency = 0.035
	var counts: Dictionary[Vector2i, Dictionary] = {}
	for cell in _wood:
		var key := _block_of(cell)
		if not _blocks.has(key):
			_blocks[key] = Block.new()
			counts[key] = {}
		var kind := kind_of(cell)
		_kinds[cell] = kind
		_blocks[key].indices[cell] = counts[key].get(kind, 0)
		counts[key][kind] = _blocks[key].indices[cell] + 1
		_looks[cell] = Look.HIDDEN
	game.terrain.pretend_untouched(false)
	for key in _blocks:
		var block := _blocks[key]
		# From the full-size trees, since hidden ones have no size.
		var area := AABB(position_of(block.indices.keys()[0]), Vector3.ZERO)
		for cell in block.indices:
			area = area.expand(position_of(cell))
		block.middle = Vector2(area.get_center().x, area.get_center().z)
		for kind: Kind in counts[key]:
			_add_trees(block, kind, counts[key][kind], area.grow(5.0).expand(area.end + Vector3.UP * TALLEST))
		for cell in block.indices:
			_draw_tree(cell, Look.HIDDEN)


func _add_trees(block: Block, kind: Kind, count_of_them: int, area: AABB) -> void:
	var trees := MultiMesh.new()
	trees.transform_format = MultiMesh.TRANSFORM_3D
	trees.use_colors = true
	trees.mesh = model_of(kind)
	trees.instance_count = count_of_them
	block.trees[kind] = trees
	var visual := MultiMeshInstance3D.new()
	visual.multimesh = trees
	visual.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	visual.custom_aabb = area
	visual.visibility_range_end = VISIBLE_RANGE
	add_child(visual)


## Tall trees for somebody who stands at [param eyes]. Call it again now and then as they walk.
func show_in_person(eyes: Vector3) -> void:
	var near := CLOSE_BY[Settings.woods]
	for block: Block in _blocks.values():
		var away := block.middle.distance_to(Vector2(eyes.x, eyes.z)) - BLOCK
		if away < VISIBLE_RANGE + BLOCK:
			_reveal(block, true)
		# Not back and forth at the same place.
		var limit := near + (4.0 if block.model == Model.NEAR else 0.0)
		_change_model(block, Model.SIMPLE if near == 0.0 else Model.NEAR if away < limit else Model.FAR)


func show_from_above() -> void:
	for block: Block in _blocks.values():
		_change_model(block, Model.SIMPLE)
		_reveal(block, false)


## The ground there has moved.
func settle(cells: Rect2i) -> void:
	for y in range(cells.position.y, cells.end.y):
		for x in range(cells.position.x, cells.end.x):
			if _looks.has(Vector2i(x, y)):
				_draw_tree(Vector2i(x, y), _looks[Vector2i(x, y)])


## Woods that nobody has been to can be seen from afar by somebody who stands there, and in the same light as others.
## From above they stay hidden.
func _reveal(block: Block, value: bool) -> void:
	if block.revealed == value:
		return
	block.revealed = value
	for cell in block.indices:
		_draw_tree(cell, _looks[cell])


func _change_model(block: Block, model: Model) -> void:
	if block.model == model:
		return
	block.model = model
	for kind in block.trees:
		block.trees[kind].mesh = model_of(kind, model)


static func model_of(kind: Kind, model := Model.SIMPLE) -> Mesh:
	var mesh := StorybookModels.mesh(MODELS[kind] + ["_above", "", "_far"][model])
	mesh.surface_set_material(0, MATERIAL)
	return mesh


## The same every time. Groves are mostly of one kind, with others at the edges.
func kind_of(cell: Vector2i) -> Kind:
	if _kinds.has(cell):
		return _kinds[cell]
	var luck := posmod(cell.x * 31 + cell.y * 57 + cell.x * cell.y, 101)
	var swampy := position_of(cell)
	if _game.terrain.is_swamp(swampy.x, swampy.z):
		return Kind.DEAD if luck % 7 == 0 else Kind.STILT if luck % 5 < 3 else Kind.WILLOW
	if luck % DEAD_TREES == 0:
		return Kind.DEAD
	if position_of(cell).y > TREE_LINE + luck / 101.0:
		return Kind.PINE
	var part := _mixture.get_noise_2d(cell.x, cell.y) + (luck / 101.0 - 0.5) * 0.22
	return Kind.BIRCH if part > 0.25 else Kind.PLUM if part < -0.36 else Kind.OAK if part < -0.14 else Kind.SPRUCE


func trees_near(at: Vector3, radius: float) -> int:
	var count := 0
	var reach := ceili(radius / PlacementSystem.CELL)
	var middle := Vector2i((Vector2(at.x, at.z) / PlacementSystem.CELL).floor())
	for y in range(-reach, reach + 1):
		for x in range(-reach, reach + 1):
			count += int(has_tree(middle + Vector2i(x, y)))
	return count


func has_tree(cell: Vector2i) -> bool:
	return _wood.has(cell)


func count() -> int:
	return _wood.size()


## How many trees are left around a spot on the ground plane.
func count_near(point: Vector2, radius: float) -> int:
	var total := 0
	for key in _blocks_in(Rect2(point, Vector2.ZERO).grow(radius)):
		for cell in _blocks[key].indices:
			total += int(_wood.has(cell) and ((Vector2(cell) + Vector2.ONE * 0.5) * PlacementSystem.CELL).distance_to(point) < radius)
	return total


func position_of(cell: Vector2i) -> Vector3:
	var center := (Vector2(cell) + Vector2.ONE * 0.5) * PlacementSystem.CELL
	return Vector3(center.x, _game.terrain.height_at(center.x, center.y), center.y)


## The nearest tree that the player has discovered, as a cell, or null.
## With [param for_unit], trees claimed by other units don't count.
func nearest(player_id: int, point: Vector3, radius: float, for_unit := 0,
		skipped: Dictionary[Vector2i, bool] = {}) -> Variant:
	var best: Variant = null
	var best_distance := radius
	var from := Vector2(point.x, point.z)
	for key in _blocks_in(Rect2(from, Vector2.ZERO).grow(radius)):
		for cell in _blocks[key].indices:
			var center := (Vector2(cell) + Vector2.ONE * 0.5) * PlacementSystem.CELL
			var distance := center.distance_to(from)
			if distance >= best_distance or skipped.has(cell) or not _wood.has(cell):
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


## Returns how much wood was cut, by whoever claimed it or stands at [param from]. The tree is gone once nothing is left.
func chop(cell: Vector2i, amount: float, from := Vector3.INF) -> float:
	var cut := minf(amount, _wood.get(cell, 0.0))
	if cut > 0.0:
		_wood[cell] -= cut
		if _wood[cell] <= 0.001:
			var by := _game.entities.get_unit(_claims.get(cell, 0))
			_wood.erase(cell)
			_claims.erase(cell)
			_come_down(cell, position_of(cell) - from if from != Vector3.INF else position_of(cell) - by.global_position if by else Vector3.ZERO)
	return cut


## Knocks down whatever grows there. Nobody gets the wood.
## A young tree with so much wood comes up there. False if none can.
func grow(cell: Vector2i, wood: float) -> bool:
	if _wood.has(cell) or not _can_grow(cell):
		return false
	_wood[cell] = wood
	_sprouted[cell] = true
	if not _looks.has(cell): # Or one stands there that nobody has seen fall.
		_make_room(cell)
	if _is_drawn:
		_refresh_block(_blocks[_block_of(cell)])
	return true


func _make_room(cell: Vector2i) -> void:
	var key := _block_of(cell)
	if not _blocks.has(key):
		_blocks[key] = Block.new()
		_blocks[key].middle = (Vector2(key) + Vector2.ONE * 0.5) * BLOCK * PlacementSystem.CELL
	var block := _blocks[key]
	var kind := kind_of(cell)
	_kinds[cell] = kind
	if not block.trees.has(kind):
		var side := BLOCK * PlacementSystem.CELL
		var area := AABB(Vector3(key.x * side, position_of(cell).y - TALLEST, key.y * side), Vector3(side, TALLEST * 3.0, side))
		_add_trees(block, kind, 0, area.grow(5.0))
		block.trees[kind].mesh = model_of(kind, block.model)
	var trees := block.trees[kind]
	var taken: Dictionary[int, bool] = {}
	for other in block.indices:
		if _kinds[other] == kind:
			taken[block.indices[other]] = true
	var free := 0
	while taken.has(free):
		free += 1
	_looks[cell] = Look.HIDDEN
	block.indices[cell] = free
	if free < trees.instance_count:
		_draw_tree(cell, Look.HIDDEN)
		return
	# This forgets where all of them are.
	trees.instance_count = free + SPARE
	for i in range(free, trees.instance_count):
		trees.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	for other in block.indices:
		if _kinds[other] == kind:
			_draw_tree(other, _looks[other])


## Makes room for a building there: trees on it and right beside it are gone, without falling on anybody or leaving any wood.
func clear(cells: Rect2i) -> void:
	var room := _game.placement.cells_to_world(cells).grow(ELBOW_ROOM)
	var wider := cells.grow(1)
	for y in range(wider.position.y, wider.end.y):
		for x in range(wider.position.x, wider.end.x):
			var cell := Vector2i(x, y)
			if not _looks.has(cell):
				continue
			var stands := _place_of(cell, 1.0).origin
			if not room.has_point(Vector2(stands.x, stands.z)):
				continue
			_wood.erase(cell)
			_claims.erase(cell)
			if _game.fog.can_see(Match.LOCAL_PLAYER, position_of(cell)):
				_draw_tree(cell, Look.HIDDEN)
				_looks.erase(cell)
				_blocks[_block_of(cell)].indices.erase(cell)


func blast(at: Vector3, radius: float) -> void:
	var reach := ceili(radius / PlacementSystem.CELL)
	var middle := Vector2i((Vector2(at.x, at.z) / PlacementSystem.CELL).floor())
	for y in range(-reach, reach + 1):
		for x in range(-reach, reach + 1):
			var cell := middle + Vector2i(x, y)
			var away := position_of(cell) - at if _wood.has(cell) else Vector3.INF
			if away != Vector3.INF and Vector2(away.x, away.z).length() <= radius:
				_wood.erase(cell)
				_claims.erase(cell)
				_come_down(cell, away)


## On whoever is below. No longer drawn where it stood, if anybody sees it; otherwise it stays until somebody does.
func _come_down(cell: Vector2i, away: Vector3) -> void:
	away = (away * Vector3(1, 0, 1)).normalized()
	if away == Vector3.ZERO:
		away = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	var stands := _place_of(cell, _size_of(cell))
	_game.collapses.fell(stands.origin, _blocks[_block_of(cell)].trees[kind_of(cell)].mesh.get_aabb().end.y * _size_of(cell), away)
	if _looks.get(cell, Look.HIDDEN) == Look.HIDDEN or not _game.fog.can_see(Match.LOCAL_PLAYER, position_of(cell)):
		return
	var block := _blocks[_block_of(cell)]
	_draw_tree(cell, Look.HIDDEN)
	_looks.erase(cell)
	block.indices.erase(cell)
	felled.emit(block.trees[kind_of(cell)].mesh, stands, away)


## Matches the trees to what the local player knows. Called by [FogSystem] with the areas
## in view; nothing changes elsewhere.
func refresh(viewed: Array[Rect2]) -> void:
	var now: Dictionary[Vector2i, bool] = {}
	for area in viewed:
		for key in _blocks_in(area):
			now[key] = true
	var everything := viewed.is_empty() or not _is_drawn
	for key: Vector2i in (_blocks.keys() if everything else now.merged(_in_view).keys()):
		_refresh_block(_blocks[key])
	_in_view = now
	_is_drawn = true


## The same trees are planted every time, so this is about what was cut since.
func save_state() -> Dictionary:
	var remembered: Array[Vector2i] = []
	for cell in _looks:
		if not _wood.has(cell) and _looks[cell] != Look.HIDDEN:
			remembered.append(cell)
	var cut: Dictionary[Vector2i, float] = {}
	for cell in _planted:
		var left: float = _wood.get(cell, 0.0)
		if left < WOOD_PER_TREE:
			cut[cell] = left
	var sprouted: Dictionary[Vector2i, float] = {}
	for cell in _sprouted:
		if _wood.has(cell):
			sprouted[cell] = _wood[cell]
	return {cut = cut, remembered = remembered, sprouted = sprouted}


func load_state(state: Dictionary) -> void:
	for cell: Vector2i in state.cut:
		_wood[cell] = state.cut[cell]
		if state.cut[cell] <= 0.0:
			_wood.erase(cell)
	# Felled trees stay drawn while the local player hasn't noticed.
	var kept: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in state.remembered:
		kept[cell] = true
	for cell: Vector2i in _looks.keys():
		if not _wood.has(cell) and not kept.has(cell):
			_looks.erase(cell)
			_blocks[_block_of(cell)].indices.erase(cell)
	for cell: Vector2i in state.get("sprouted", {}):
		grow(cell, state.sprouted[cell])


func _refresh_block(block: Block) -> void:
	for cell: Vector2i in block.indices.keys():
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
			block.indices.erase(cell)


func _block_of(cell: Vector2i) -> Vector2i:
	return Vector2i((Vector2(cell) / BLOCK).floor())


## Those that have trees.
func _blocks_in(area: Rect2) -> Array[Vector2i]:
	var side := BLOCK * PlacementSystem.CELL
	var from := Vector2i((area.position / side).floor())
	var to := Vector2i((area.end / side).floor())
	var result: Array[Vector2i] = []
	for y in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			if _blocks.has(Vector2i(x, y)):
				result.append(Vector2i(x, y))
	return result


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


func _plant_woods(random: RandomNumberGenerator) -> void:
	var half := int(_game.terrain.size / PlacementSystem.CELL) / 2
	var row := int(_game.terrain.size / Terrain.SPACING) + 1
	var density := WOODS_DENSITY * minf(FULL_SIZE / _game.terrain.size, 1.0)
	for y in range(-half, half):
		for x in range(-half, half):
			var point := Vector2i(((Vector2(x, y) + Vector2.ONE * 0.5) * PlacementSystem.CELL + Vector2.ONE * _game.terrain.size / 2.0) / Terrain.SPACING)
			var chosen := random.randf() < density * woods[point.y * row + point.x]
			if chosen and _can_grow(Vector2i(x, y)):
				_wood[Vector2i(x, y)] = WOOD_PER_TREE


func _can_grow(cell: Vector2i) -> bool:
	var area := _game.placement.cells_to_world(Rect2i(cell, Vector2i.ONE))
	if not _game.terrain.bounds().encloses(area.grow(2.0)):
		return false
	var heights := _game.terrain.height_range(area)
	if heights.y - heights.x > MAX_UNEVENNESS or heights.x < (Terrain.WADING_LEVEL if _game.terrain.is_swamp(area.get_center().x, area.get_center().y) else Terrain.WATER_LEVEL):
		return false
	if _game.terrain.is_mountain(cell) or _game.terrain.is_brook(cell):
		return false
	return not _game.economy.is_near_deposit(area.get_center(), SITE_CLEARANCE)


func _draw_tree(cell: Vector2i, look: Look) -> void:
	var block := _blocks[_block_of(cell)]
	var index := block.indices[cell]
	var trees := block.trees[kind_of(cell)]
	trees.set_instance_transform(index, _place_of(cell, 0.0 if look == Look.HIDDEN and not (block.revealed and _wood.has(cell)) else _size_of(cell)))
	trees.set_instance_color(index, LIT if look == Look.LIT or block.revealed else DIMMED)


## Varied by cell, so that a tree always looks the same.
func _size_of(cell: Vector2i) -> float:
	return 0.8 + 0.4 * (posmod(cell.x * 7 + cell.y * 13, 10) / 10.0)


func _place_of(cell: Vector2i, size: float) -> Transform3D:
	var tree_basis := Basis(Vector3.UP, cell.x * 1.7 + cell.y * 2.9).scaled(Vector3.ONE * size)
	var astray := Vector2(sin(cell.x * 12.9 + cell.y * 78.2), cos(cell.x * 39.3 + cell.y * 11.1)) * ASTRAY
	var at := position_of(cell)
	at = Vector3(at.x + astray.x, _game.terrain.height_at(at.x + astray.x, at.z + astray.y), at.z + astray.y)
	return Transform3D(tree_basis, at)
