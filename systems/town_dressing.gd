class_name TownDressing
extends Node3D
## Gardens, barrels, carts, stalls, benches, lamps and banners around the buildings of each town: the free ground around a
## keep or a village fills up as the town grows. Only for looks, like [Fields]: anybody walks through them, and they
## give way to whatever is built where they stand. Props are made in Blender (art/blender/props.py and storybook_village.py).
##
## A town is a keep or village and the finished buildings of the same owner within its build radius. Each building
## gets things that go with it beside it, more of them the bigger the town is, and the town as a whole gets fire bowls,
## a well, signposts, lamps along its roads and banners as it passes [constant GROWTH]. Where each one goes follows
## from the cell, so the same town always looks the same.

const INTERVAL := 30
## What stands beside each kind of building, in turn.
const BESIDE: Dictionary[StringName, Array] = {
	&"house": [&"garden", &"washing_line", &"fence", &"barrels", &"bench", &"garden", &"chopping_block", &"beehives", &"crates", &"log_pile", &"sacks"],
	&"tavern": [&"tavern_table", &"barrels", &"round_table", &"bench", &"crates"],
	&"wayside_tavern": [&"round_table", &"barrels", &"bench"],
	&"market": [&"stall", &"stall", &"crates", &"sacks", &"stall", &"barrels", &"cart"],
	&"mill": [&"sacks", &"fence", &"wheelbarrow", &"cart", &"sacks", &"crates"],
	&"lumber_yard": [&"log_pile", &"chopping_block", &"cart", &"wheelbarrow", &"log_pile"],
	&"barracks": [&"training_dummy", &"armour_stand", &"weapon_rack", &"arrow_barrel", &"training_dummy", &"sword_rack"],
	&"archery_range": [&"training_dummy", &"arrow_barrel", &"training_dummy", &"arrow_barrel"],
	&"smithy": [&"forge", &"anvil", &"grindstone", &"sword_rack", &"armour_stand", &"log_pile"],
	&"stable": [&"paddock", &"trough", &"hay", &"paddock", &"cart"],
	&"village": [&"well", &"garden", &"bench", &"rune_stone", &"beehives", &"cart", &"trough", &"chopping_block", &"hay", &"washing_line"],
	&"lodge": [&"drying_hides", &"log_pile", &"hay", &"drying_hides", &"barrels"],
	&"mine": [&"cart", &"wheelbarrow", &"crates", &"barrels"],
	&"shrine": [&"rune_stone", &"bench", &"fire_bowl", &"rune_stone"],
	&"boathouse": [&"fish_rack", &"barrels", &"crates", &"fish_rack", &"sacks"],
	&"keep": [&"fire_bowl", &"banner_pole", &"fire_bowl", &"banner_pole", &"armour_stand", &"crates", &"armour_stand", &"weapon_rack"],
}
## Buildings in a town for each more thing beside each of them, up to [constant MOST_BESIDE].
const PER_EXTRA := 4
const MOST_BESIDE := 4
## How many buildings a town needs for each thing that belongs to it as a whole.
const GROWTH: Dictionary[StringName, int] = {&"well": 5, &"signpost": 6, &"torch_post": 9, &"banner_pole": 12}
## Lamps stand beside a road every so many cells, once the town has them.
const TORCH_EVERY := 5
const MODELS := "res://art/models/props/%s.res"

var _game: Match
## What was last dressed: a line for each town, to tell when anything changed.
var _shown := ""
## Each prop by the cell it stands in: kind and owner.
var _props: Dictionary[Vector2i, Vector2i] = {}
## Those that look a certain way, as an angle about y.
var _facing: Dictionary[Vector2i, float] = {}
var _kinds: Array[StringName] = []
var _drawn: Array[MultiMeshInstance3D] = []


func setup(game: Match) -> void:
	_game = game
	game.entities.building_added.connect(func(_b: Building) -> void: _shown = "")
	game.entities.building_lost.connect(func(_b: Building) -> void: _shown = "")


## How many props stand now, of one kind or of all.
func count(kind := &"") -> int:
	if not kind:
		return _props.size()
	var index := _kinds.find(kind)
	return _props.values().filter(func(prop: Vector2i) -> bool: return prop.x == index).size()


## Where each prop of that kind stands.
func placed(kind: StringName) -> Array[Transform3D]:
	var all: Array[Transform3D] = []
	var index := _kinds.find(kind)
	if index < 0:
		return all
	for cell: Vector2i in _props:
		if _props[cell].x == index:
			all.append(_place(cell))
	return all


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL == 0:
		refresh()


## Dresses the towns again if any of them changed.
func refresh() -> void:
	var towns := _towns()
	var seen := ",".join(_lone_inns(towns).map(func(b: Building) -> String: return str(b.entity_id))) + "\n" + "\n".join(towns.map(func(town: Array) -> String:
		return ",".join(town.map(func(b: Building) -> String: return "%d@%s" % [b.entity_id, b.cells.position]))))
	if seen == _shown:
		return
	_shown = seen
	_props.clear()
	_facing.clear()
	for town: Array in towns:
		_dress(town)
	for inn in _lone_inns(towns):
		_put_board(inn)
	_draw()


## Each town in view: its centre first, then the rest.
func _towns() -> Array[Array]:
	var found: Array[Array] = []
	var taken: Dictionary[int, bool] = {}
	var centres := _game.entities.all_buildings().filter(func(b: Building) -> bool:
		return b.data.build_radius > 0.0 and b.is_complete() and b.is_in_view() and not b.health.is_dead())
	# Keeps before villages, so a village beside a keep belongs to the keep's town.
	centres.sort_custom(func(a: Building, b: Building) -> bool: return a.build_radius() > b.build_radius())
	for centre: Building in centres:
		if taken.has(centre.entity_id):
			continue
		var town: Array[Building] = [centre]
		taken[centre.entity_id] = true
		var middle := centre.footprint.get_center()
		for building in _game.placement.buildings_around(centre.global_position, centre.build_radius()):
			if (taken.has(building.entity_id) or building.owner_id != centre.owner_id or not building.is_complete()
					or building.data.is_line() or building.data.walkway > 0.0 or not building.is_in_view()
					or building.footprint.get_center().distance_to(middle) > centre.build_radius()):
				continue
			taken[building.entity_id] = true
			town.append(building)
		found.append(town)
	return found


func _dress(town: Array) -> void:
	var size := town.size()
	var each := clampi(1 + (size - 1) / PER_EXTRA, 1, MOST_BESIDE)
	var centre: Building = town[0]
	for building: Building in town:
		var kinds: Array = BESIDE.get(building.data.id, [&"barrels", &"crates"])
		var many := mini(each + (2 if building == centre else 0), kinds.size())
		var cells := _around(building.cells, 1)
		_shuffle(cells, building.cells.position)
		if building.data.id in QuestSystem.BOARDS or building.data.is_base:
			_put_board(building)
		var placed := 0
		for cell in cells:
			if placed >= many:
				break
			if _put(kinds[placed], building.owner_id, cell):
				placed += 1
	# Things for the town as a whole.
	var owner := centre.owner_id
	if size >= GROWTH[&"well"]:
		_put_near(&"well", owner, centre.cells, 3)
	var roads := _roads_of(centre)
	if size >= GROWTH[&"signpost"]:
		for cell in roads:
			if _road_neighbours(cell) >= 3 and not _road_neighbours_have_sign(cell):
				_put_beside_road(&"signpost", owner, cell)
	if size >= GROWTH[&"torch_post"]:
		for cell in roads:
			if posmod(cell.x * 7 + cell.y * 3, TORCH_EVERY) == 0:
				_put_beside_road(&"torch_post", owner, cell)
	if size >= GROWTH[&"banner_pole"]:
		for corner: Vector2i in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
			var cell := Vector2i(centre.cells.get_center()) + corner * (centre.cells.size / 2 + Vector2i.ONE * 2)
			_put(&"banner_pole", owner, cell)


## Puts a prop in that cell if it is free; whether it did.
func _put(kind: StringName, owner: int, cell: Vector2i) -> bool:
	if _props.has(cell) or not _game.placement.is_open_field(cell) or _game.roads.road_in(cell) != RoadSystem.Kind.NONE:
		return false
	var index := _kinds.find(kind)
	if index < 0:
		_kinds.append(kind)
		index = _kinds.size() - 1
	_props[cell] = Vector2i(index, owner)
	return true


## Taverns far from any town have a board too.
func _lone_inns(towns: Array[Array]) -> Array[Building]:
	return _game.entities.all_buildings().filter(func(b: Building) -> bool:
		return (b.data.id in QuestSystem.BOARDS and b.is_complete() and b.is_in_view() and not b.health.is_dead()
				and not towns.any(func(town: Array) -> bool: return town.has(b))))


## As close to the middle of the front as there is room, where everybody passes.
func _put_board(building: Building) -> void:
	var front := building.global_position + building.global_basis.z * (building.footprint.size.length() / 2.0 + 1.0)
	for ring: int in [1, 2]:
		var cells := _around(building.cells, ring)
		cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _distance(a, front) < _distance(b, front))
		for cell in cells:
			if _put(&"notice_board", building.owner_id, cell):
				_facing[cell] = atan2(building.global_basis.z.x, building.global_basis.z.z)
				return


static func _distance(cell: Vector2i, to: Vector3) -> float:
	return ((Vector2(cell) + Vector2.ONE * 0.5) * PlacementSystem.CELL).distance_squared_to(Vector2(to.x, to.z))


func _put_near(kind: StringName, owner: int, area: Rect2i, from: int) -> void:
	for ring in range(from, from + 3):
		var cells := _around(area, ring)
		_shuffle(cells, area.position + Vector2i(ring, 0))
		for cell in cells:
			if _put(kind, owner, cell):
				return


func _put_beside_road(kind: StringName, owner: int, road: Vector2i) -> void:
	for side: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
		if _put(kind, owner, road + side):
			return


## Road cells within the town.
func _roads_of(centre: Building) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	var reach := int(centre.build_radius() / PlacementSystem.CELL)
	var middle := Vector2i(centre.cells.get_center())
	for y in range(-reach, reach + 1):
		for x in range(-reach, reach + 1):
			var cell := middle + Vector2i(x, y)
			if Vector2(x, y).length() <= reach and _game.roads.road_in(cell) != RoadSystem.Kind.NONE:
				found.append(cell)
	return found


func _road_neighbours(cell: Vector2i) -> int:
	var count := 0
	for side: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
		if _game.roads.road_in(cell + side) != RoadSystem.Kind.NONE:
			count += 1
	return count


## So that a crossroads wider than one cell gets one signpost, not several.
func _road_neighbours_have_sign(cell: Vector2i) -> bool:
	var sign := _kinds.find(&"signpost")
	if sign < 0:
		return false
	for y in range(-3, 4):
		for x in range(-3, 4):
			if _props.get(cell + Vector2i(x, y), Vector2i(-1, 0)).x == sign:
				return true
	return false


## The ring of cells [param ring] cells out from an area.
static func _around(area: Rect2i, ring: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var outer := area.grow(ring)
	for y in range(outer.position.y, outer.end.y):
		for x in range(outer.position.x, outer.end.x):
			if x == outer.position.x or x == outer.end.x - 1 or y == outer.position.y or y == outer.end.y - 1:
				cells.append(Vector2i(x, y))
	return cells


## The same order every time for the same place.
static func _shuffle(cells: Array[Vector2i], seed_cell: Vector2i) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = hash(seed_cell)
	for i in range(cells.size() - 1, 0, -1):
		var j := random.randi_range(0, i)
		var swap := cells[i]
		cells[i] = cells[j]
		cells[j] = swap


func _draw() -> void:
	var groups: Dictionary[Vector2i, Array] = {}
	for cell: Vector2i in _props:
		var prop := _props[cell]
		if not groups.has(prop):
			groups[prop] = []
		groups[prop].append(cell)
	for i in groups.size() - _drawn.size():
		var drawn := MultiMeshInstance3D.new()
		drawn.multimesh = MultiMesh.new()
		drawn.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		add_child(drawn)
		_drawn.append(drawn)
	var keys := groups.keys()
	for i in _drawn.size():
		var drawn := _drawn[i]
		drawn.visible = i < keys.size()
		if not drawn.visible:
			drawn.multimesh.instance_count = 0
			continue
		var prop: Vector2i = keys[i]
		var cells: Array = groups[prop]
		drawn.multimesh.instance_count = 0
		drawn.multimesh.mesh = load(MODELS % _kinds[prop.x])
		drawn.material_override = _game.get_player_material(prop.y)
		drawn.multimesh.instance_count = cells.size()
		var area := AABB()
		for j in cells.size():
			var place := _place(cells[j])
			drawn.multimesh.set_instance_transform(j, place)
			# No bush or flowers growing through it; the ground stays worn once it has been used.
			_game.scenery.clear(Rect2i(cells[j], Vector2i.ONE))
			area = AABB(place.origin, Vector3.ZERO) if j == 0 else area.expand(place.origin)
		drawn.custom_aabb = AABB(area.position - Vector3(2, 0.5, 2), area.size + Vector3(4, 5, 4))


## Standing in the middle of the cell, a little off and turned some way that follows from the cell.
func _place(cell: Vector2i) -> Transform3D:
	var random := RandomNumberGenerator.new()
	random.seed = hash(cell * 31)
	var side := PlacementSystem.CELL
	var at := Vector3((cell.x + 0.5) * side + random.randf_range(-0.15, 0.15), 0, (cell.y + 0.5) * side + random.randf_range(-0.15, 0.15))
	at.y = _game.terrain.height_at(at.x, at.z)
	var turn := random.randi_range(0, 3) * PI / 2.0 + random.randf_range(-0.2, 0.2)
	return Transform3D(Basis(Vector3.UP, _facing.get(cell, turn)), at)
