class_name Terrain
extends Node3D
## The ground as a square heightfield centred on the origin, plus the water on it.
## Drawn in blocks so that only what is on screen costs anything.

## Matches the build grid so that every cell is one quad.
const SPACING := 2
## Quads along the side of a drawn block.
const BLOCK := 32
const WATER_LEVEL := -0.45
## Ground lower than this is under deep water, which can't be walked through.
const WADING_LEVEL := -1.0
## Metres past the edge where rooms begin, with a level floor. See [InteriorSystem].
const ROOMS := 600.0
## How far the sea goes on around the map, where nobody can go.
const OPEN_SEA := 520.0
## How high the planks of a bridge are.
const DECK_LEVEL := -0.1

enum Ground { GRASS, ROAD, ROCK, SNOW, SAND, DEEP, CLAY, BEACH, SWAMP }

const COLORS: Dictionary[Ground, Color] = {
	Ground.GRASS: Color("62953f"),
	Ground.ROAD: Color("a87f62"),
	Ground.ROCK: Color("6f6d86"),
	Ground.SNOW: Color("dfe6f5"),
	Ground.SAND: Color("c9ac86"),
	Ground.DEEP: Color("2f5566"),
	Ground.CLAY: Color("c9825a"),
	Ground.BEACH: Color("dcc49a"),
	Ground.SWAMP: Color("4c5a34"),
}
const PAVED_COLOR := Color("9a968c")
## Between these heights grass gives way to snow.
const SNOW_FROM := 7.4
const SNOW_LINE := 9.4

@export var size := 128
@export var noise_seed := 7
@export var hill_height := 7.0

## Whoever is on something this much higher in first person is on a mountain, where nobody can walk.
const MOUNTAIN := 0.3
## Of the part that is only shown in first person. From here on up there is snow.
const SNOWCAP := 19.0

## Both are darkened by [FogSystem].
var material := ShaderMaterial.new()
var water_material := ShaderMaterial.new()

var _quads: int
var _heights := PackedFloat32Array()
var _roads := PackedFloat32Array()
## What mountains have on top of that in first person. Empty without any.
var _rises := PackedFloat32Array()
var _highest := 0.0
## Heights that people have changed, by index.
var _reshaped: Dictionary[int, float] = {}
## How high it was there before.
var _natural: Dictionary[int, float] = {}
## Drawn blocks, and those that don't look like the ground any more.
var _drawn: Array[MeshInstance3D] = []
var _stale: Dictionary[int, bool] = {}
var _woods := PackedFloat32Array()
## How much of it is clay, and where a brook runs. Empty without any; see [LandForms].
var _clay := PackedFloat32Array()
var _wet := PackedFloat32Array()
## And how much is a beach; see [Coast].
var _beach := PackedFloat32Array()
## And how much is a bog; see [Swamps].
var _mire := PackedFloat32Array()
var _mire_texture: ImageTexture
var _clay_texture: ImageTexture
var _dirt_texture: ImageTexture
var _land: ImageTexture
var _land_image: Image
var _has_water := false
## Cells where one walks on top of something: a bridge or a rampart. How high its corners are, in the
## order of [method corners_of].
var _decks: Dictionary[Vector2i, PackedFloat32Array] = {}
## One pixel for each cell that the local player knows to be paved.
var _paved: Image
var _paved_texture: ImageTexture
var _blight_texture: ImageTexture
## What else asked what the land is like.
var _described: Array[ShaderMaterial] = []


## Without a plan, makes the small valley that sandboxes and tests use.
## [param reshaped] is what [method save_state] returned.
func setup(plan: MapPlan = null, reshaped: Dictionary = {}) -> void:
	if plan:
		size = plan.size
		_heights = plan.heights.duplicate()
		_roads = plan.roads
		_woods = plan.woods
		if plan.mountains or plan.coast or (plan.forms and plan.forms.canyons):
			_rises = plan.rises
		if plan.forms or plan.coast:
			_clay = plan.clay
			_wet = plan.wet
			_beach = plan.beach
		if plan.swamps and plan.swamps.all:
			_mire = plan.mire
	_quads = size / SPACING
	if plan == null:
		_generate_valley()
	for at: int in reshaped:
		_natural[at] = _heights[at]
		_heights[at] = reshaped[at]
		_reshaped[at] = reshaped[at]
	_highest = Array(_heights).max()
	material.shader = preload("res://shaders/terrain.gdshader")
	_prepare_ground()
	_prepare_roads()
	water_material.shader = preload("res://shaders/water.gdshader")
	_has_water = Array(_heights).min() < WATER_LEVEL
	_add_blocks()
	if _has_water:
		_add_water()
	if plan and plan.falls:
		_add_brooks(plan)


## Where the ground is soft, wet or not, and slows everybody who is on foot or has wheels.
func is_swamp(x: float, z: float) -> bool:
	if _mire.is_empty() or is_indoors(x):
		return false
	var corner := Vector2i(clampi(roundi((x + size / 2.0) / SPACING), 0, _quads), clampi(roundi((z + size / 2.0) / SPACING), 0, _quads))
	return _mire[corner.y * (_quads + 1) + corner.x] > 0.5


func bounds() -> Rect2:
	return Rect2(-size / 2.0, -size / 2.0, size, size)


## Where one can walk or land: the ground, or what is built over it.
func height_at(x: float, z: float) -> float:
	if is_indoors(x):
		return 0.0
	if _decks:
		var cell := Vector2i(floori(x / SPACING), floori(z / SPACING))
		if _decks.has(cell):
			var at := _decks[cell]
			return _blend(at[0], at[1], at[2], at[3], x / SPACING - cell.x, z / SPACING - cell.y)
	return ground_height_at(x, z)


## How far east the rooms inside buildings are.
func rooms_from() -> float:
	return size / 2.0 + ROOMS


func is_indoors(x: float) -> bool:
	return x > size / 2.0 + ROOMS


func set_deck(cell: Vector2i, corners: PackedFloat32Array) -> void:
	_decks[cell] = corners


func is_deck(point: Vector2) -> bool:
	return _decks.has(Vector2i((point / SPACING).floor()))


func clear_deck(cell: Vector2i) -> void:
	_decks.erase(cell)


## Height of the ground at a cell's corners: at its position, then on along x, z, and back.
func corners_of(cell: Vector2i) -> PackedFloat32Array:
	var at := cell + Vector2i.ONE * (_quads / 2)
	return [_vertex(at.x, at.y).y, _vertex(at.x + 1, at.y).y, _vertex(at.x + 1, at.y + 1).y, _vertex(at.x, at.y + 1).y]


func ground_height_at(x: float, z: float) -> float:
	var gx := clampf((x + size / 2.0) / SPACING, 0.0, _quads)
	var gz := clampf((z + size / 2.0) / SPACING, 0.0, _quads)
	var ix := mini(int(gx), _quads - 1)
	var iz := mini(int(gz), _quads - 1)
	var fx := gx - ix
	var fz := gz - iz
	var at := iz * (_quads + 1) + ix
	return _blend(_heights[at], _heights[at + 1], _heights[at + _quads + 2], _heights[at + _quads + 1], fx, fz)


## Same diagonal as get_faces(), so units stand exactly on the visible surface.
static func _blend(h00: float, h10: float, h11: float, h01: float, fx: float, fz: float) -> float:
	if fx >= fz:
		return h00 + fx * (h10 - h00) + fz * (h11 - h10)
	return h00 + fz * (h01 - h00) + fx * (h11 - h01)


## Whether a cell is part of a mountain, where nobody can walk or build.
func is_mountain(cell: Vector2i) -> bool:
	return _rises and _is_steep(cell.x + _quads / 2, cell.y + _quads / 2)


## Whether a brook runs through a cell, where nobody can build.
func is_brook(cell: Vector2i) -> bool:
	if _wet.is_empty() or not Rect2i(-_quads / 2, -_quads / 2, _quads, _quads).has_point(cell):
		return false
	var at := (cell.y + _quads / 2) * (_quads + 1) + cell.x + _quads / 2
	return maxf(maxf(_wet[at], _wet[at + 1]), maxf(_wet[at + _quads + 1], _wet[at + _quads + 2])) > 0.0


func _is_steep(ix: int, iz: int) -> bool:
	if ix < 0 or iz < 0 or ix >= _quads or iz >= _quads:
		return false
	var at := iz * (_quads + 1) + ix
	return maxf(maxf(_rises[at], _rises[at + 1]), maxf(_rises[at + _quads + 1], _rises[at + _quads + 2])) > MOUNTAIN


## The same as it looks in first person, mountains in full.
func full_height_at(x: float, z: float) -> float:
	var corner := Vector2i(((Vector2(x, z) + Vector2.ONE * size / 2.0) / SPACING).round()).clampi(0, _quads)
	return ground_height_at(x, z) + (_rises[corner.y * (_quads + 1) + corner.x] if _rises else 0.0)


## Lowest (x) and highest (y) ground in a grid-aligned area.
func height_range(area: Rect2) -> Vector2:
	var result := Vector2(INF, -INF)
	var quads := _quads_in(area)
	for iz in range(quads.position.y, quads.end.y + 1):
		for ix in range(quads.position.x, quads.end.x + 1):
			var height := _vertex(ix, iz).y
			result = Vector2(minf(result.x, height), maxf(result.y, height))
	return result


## How strong the map's own road is there, from 0 to 1.
func dirt_at(cell: Vector2i) -> float:
	if _roads.is_empty():
		return 0.0
	var at := (cell.y + _quads / 2) * (_quads + 1) + cell.x + _quads / 2
	return (_roads[at] + _roads[at + 1] + _roads[at + _quads + 1] + _roads[at + _quads + 2]) / 4.0


func show_paved(cell: Vector2i, paved: bool) -> void:
	var at := cell + Vector2i.ONE * (_quads / 2)
	_paved.set_pixel(at.x, at.y, Color.WHITE if paved else Color.BLACK)
	_paved_texture.update(_paved)


## Whether the map ends in sea and mountains.
func has_coast() -> bool:
	return not _beach.is_empty()


func has_water() -> bool:
	return _has_water


func is_water(x: float, z: float) -> bool:
	return _has_water and height_at(x, z) < WATER_LEVEL


## Where a ray meets the ground, or null.
func intersect_ray(from: Vector3, direction: Vector3) -> Variant:
	if direction.y >= -0.01:
		return null
	# Nothing is higher than the highest hill, so start there.
	var start := maxf((from.y - _highest - 4.0) / -direction.y, 0.0)
	var last := start
	var step := 1.0
	for i in 400:
		var at := from + direction * (last + step)
		if at.y <= height_at(at.x, at.z):
			for j in 10: # Close in on the surface.
				step *= 0.5
				var middle := from + direction * (last + step)
				if middle.y > height_at(middle.x, middle.z):
					last += step
			var hit := from + direction * last
			return hit if bounds().has_point(Vector2(hit.x, hit.z)) else null
		last += step
	return null


## Triangles of all quads touching [param area]. Safe to call from threads.
func get_faces(area: Rect2, walkable_only := false) -> PackedVector3Array:
	var faces := PackedVector3Array()
	var quads := _quads_in(area)
	for iz in range(quads.position.y, quads.end.y):
		for ix in range(quads.position.x, quads.end.x):
			var a := _vertex(ix, iz)
			var b := _vertex(ix + 1, iz)
			var c := _vertex(ix + 1, iz + 1)
			var d := _vertex(ix, iz + 1)
			if _decks:
				var deck: PackedFloat32Array = _decks.get(Vector2i(ix, iz) - Vector2i.ONE * (_quads / 2), PackedFloat32Array())
				if deck:
					a.y = deck[0]
					b.y = deck[1]
					c.y = deck[2]
					d.y = deck[3]
			if walkable_only and _rises and _is_steep(ix, iz):
				continue
			if walkable_only and minf(minf(a.y, b.y), minf(c.y, d.y)) < WADING_LEVEL:
				continue
			faces.append_array([a, b, c, a, c, d])
	return faces


## What is there, going by its colour.
func ground_at(x: float, z: float) -> Ground:
	var height := height_at(x, z)
	if height < WADING_LEVEL:
		return Ground.DEEP
	if is_swamp(x, z):
		return Ground.SWAMP
	if height < WATER_LEVEL + 0.05:
		return Ground.SAND
	var quad := _quads_in(Rect2(x, z, 0.01, 0.01)).position
	if _normal(quad.x, quad.y).y < 0.88 or (_rises and _is_steep(quad.x, quad.y)):
		return Ground.ROCK
	if _roads and _roads[quad.y * (_quads + 1) + quad.x] > 0.35:
		return Ground.ROAD
	if _wet and is_brook(quad - Vector2i.ONE * (_quads / 2)):
		return Ground.SAND
	if _clay and _clay[quad.y * (_quads + 1) + quad.x] > 0.5:
		return Ground.CLAY
	if _beach and _beach[quad.y * (_quads + 1) + quad.x] > 0.5:
		return Ground.BEACH
	return Ground.SNOW if height > (SNOW_FROM + SNOW_LINE) / 2.0 else Ground.GRASS


## The colour of the ground there, for example for a minimap.
func color_at(x: float, z: float) -> Color:
	if is_swamp(x, z):
		return Color("44603a") if is_water(x, z) else COLORS[Ground.SWAMP]
	if is_water(x, z):
		return Color("35607f") if height_at(x, z) < WADING_LEVEL else Color("6f93a0")
	var quad := _quads_in(Rect2(x, z, 0.01, 0.01)).position
	if _paved.get_pixel(quad.x, quad.y).r > 0.5:
		return PAVED_COLOR
	var color := _tint(quad.x, quad.y, _normal(quad.x, quad.y))
	return color.lerp(COLORS[Ground.ROAD], _roads[quad.y * (_quads + 1) + quad.x]) if _roads else color


func _quads_in(area: Rect2) -> Rect2i:
	var offset := Vector2.ONE * size / 2.0
	var from := Vector2i(((area.position + offset) / SPACING).floor())
	var to := Vector2i(((area.end + offset) / SPACING).ceil())
	return Rect2i(from, to - from).intersection(Rect2i(0, 0, _quads, _quads))


func _vertex(ix: int, iz: int) -> Vector3:
	return Vector3(ix * SPACING - size / 2.0, _heights[iz * (_quads + 1) + ix], iz * SPACING - size / 2.0)


func _normal(ix: int, iz: int) -> Vector3:
	var a := _vertex(ix, iz)
	return (_vertex(ix + 1, iz + 1) - a).cross(_vertex(ix + 1, iz) - a).normalized()


func _tint(ix: int, iz: int, normal: Vector3) -> Color:
	var height := _vertex(ix, iz).y
	if height < WADING_LEVEL:
		return COLORS[Ground.DEEP]
	if height < WATER_LEVEL + 0.05:
		return COLORS[Ground.SAND]
	if _wet and _wet[iz * (_quads + 1) + ix] > 0.0:
		return Color("6f93a0")
	if _clay and _clay[iz * (_quads + 1) + ix] > 0.5:
		return COLORS[Ground.CLAY].darkened(0.25 if normal.y < 0.88 else 0.0)
	if _rises and _is_steep(ix, iz):
		return COLORS[Ground.ROCK].lerp(COLORS[Ground.SNOW], smoothstep(SNOWCAP * 0.7, SNOWCAP * 1.3, _rises[iz * (_quads + 1) + ix]))
	if normal.y < 0.88:
		return COLORS[Ground.ROCK]
	if _beach and _beach[iz * (_quads + 1) + ix] > 0.5:
		return COLORS[Ground.BEACH]
	return COLORS[Ground.GRASS].lerp(COLORS[Ground.SNOW], smoothstep(SNOW_FROM, SNOW_LINE, height))


## The shader decides what grows where, by height and slope, the way [method _tint] does for the minimap.
func _prepare_ground() -> void:
	for kind: String in ["grass", "rock", "snow", "sand", "deep"]:
		material.set_shader_parameter(kind + "_color", COLORS[Ground[kind.to_upper()]])
	material.set_shader_parameter(&"snow_from", SNOW_FROM)
	material.set_shader_parameter(&"snow_line", SNOW_LINE)
	material.set_shader_parameter(&"mountains", not _rises.is_empty())
	material.set_shader_parameter(&"snowcap", SNOWCAP)
	material.set_shader_parameter(&"water_level", WATER_LEVEL)
	material.set_shader_parameter(&"wading_level", WADING_LEVEL)
	material.set_shader_parameter(&"ground", Settings.ground_texture())
	Settings.detail_changed.connect(func() -> void: material.set_shader_parameter(&"ground", Settings.ground_texture()))
	Settings.changed.connect(_apply_settings)
	_apply_settings()


func _apply_settings() -> void:
	material.set_shader_parameter(&"textured", Settings.photographs > 0)


## Roads are drawn by the shader from two small pictures, so building one needs no new meshes.
func _prepare_roads() -> void:
	material.set_shader_parameter(&"cells", float(_quads))
	material.set_shader_parameter(&"cell_size", float(SPACING))
	_paved = Image.create_empty(_quads, _quads, false, Image.FORMAT_L8)
	_paved_texture = ImageTexture.create_from_image(_paved)
	material.set_shader_parameter(&"paved", _paved_texture)
	if _roads:
		var dirt := Image.create_from_data(_quads + 1, _quads + 1, false, Image.FORMAT_RF, _roads.to_byte_array())
		dirt.convert(Image.FORMAT_L8)
		_dirt_texture = ImageTexture.create_from_image(dirt)
		material.set_shader_parameter(&"dirt", _dirt_texture)
	if _woods:
		material.set_shader_parameter(&"wooded", _wooded())
	if _mire:
		var bog := Image.create_from_data(_quads + 1, _quads + 1, false, Image.FORMAT_RF, _mire.to_byte_array())
		bog.convert(Image.FORMAT_L8)
		_mire_texture = ImageTexture.create_from_image(bog)
		material.set_shader_parameter(&"mire", _mire_texture)
	if _clay:
		var both := PackedByteArray()
		both.resize(_clay.size() * 3)
		for i in _clay.size():
			if _clay[i] + _wet[i] + _beach[i] > 0.0:
				both[i * 3] = int(_clay[i] * 255.0)
				both[i * 3 + 1] = int(_wet[i] * 255.0)
				both[i * 3 + 2] = int(_beach[i] * 255.0)
		_clay_texture = ImageTexture.create_from_image(Image.create_from_data(_quads + 1, _quads + 1, false, Image.FORMAT_RGB8, both))
		material.set_shader_parameter(&"clay", _clay_texture)


## How thick trees grow, one pixel for each corner of a cell.
func _wooded() -> ImageTexture:
	var image := Image.create_from_data(_quads + 1, _quads + 1, false, Image.FORMAT_RF, _woods.to_byte_array())
	image.convert(Image.FORMAT_L8)
	return ImageTexture.create_from_image(image)


## Where the grass has died; see [Blight].
func show_blight(picture: ImageTexture) -> void:
	_blight_texture = picture
	for plants in _described:
		plants.set_shader_parameter(&"blighted", picture)
	for each: ShaderMaterial in [material, preload("res://art/scenery.tres"), preload("res://art/stones.tres"), preload("res://art/crops.tres")]:
		each.set_shader_parameter(&"blighted", picture)
		each.set_shader_parameter(&"cells", float(_quads))
		each.set_shader_parameter(&"cell_size", float(SPACING))


## Tells a material that includes growing.gdshaderinc what the land is like.
func describe_to(plants: ShaderMaterial) -> void:
	if plants not in _described:
		_described.append(plants)
	if _land == null:
		var land := PackedFloat32Array()
		land.resize(_heights.size() * 2)
		for i in _heights.size():
			land[i * 2] = _heights[i]
			land[i * 2 + 1] = _rises[i] if _rises else 0.0
		_land_image = Image.create_from_data(_quads + 1, _quads + 1, false, Image.FORMAT_RGF, land.to_byte_array())
		_land = ImageTexture.create_from_image(_land_image)
	plants.set_shader_parameter(&"land", _land)
	for picture: Array in [[&"wooded", material.get_shader_parameter(&"wooded")], [&"dirt", _dirt_texture], [&"paved", _paved_texture], [&"blighted", _blight_texture], [&"clay", _clay_texture]]:
		if picture[1]:
			plants.set_shader_parameter(picture[0], picture[1])
	plants.set_shader_parameter(&"cells", float(_quads))
	plants.set_shader_parameter(&"cell_size", float(SPACING))
	plants.set_shader_parameter(&"water_level", WATER_LEVEL)
	plants.set_shader_parameter(&"snow_from", SNOW_FROM)


func _add_blocks() -> void:
	var across := ceili(float(_quads) / BLOCK)
	var arrays: Array[Array] = []
	arrays.resize(across * across)
	# Threads fill the vertex data; making meshes from it is quick.
	var task := WorkerThreadPool.add_group_task(
			func(i: int) -> void: arrays[i] = _build_block(Vector2i(i % across, i / across)), arrays.size())
	WorkerThreadPool.wait_for_group_task_completion(task)
	for block in arrays:
		var visual := MeshInstance3D.new()
		_dress(visual, block)
		add_child(visual)
		_drawn.append(visual)


func _dress(visual: MeshInstance3D, block: Array) -> void:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, block)
	mesh.surface_set_material(0, material)
	visual.mesh = mesh
	if _rises:
		visual.custom_aabb = mesh.get_aabb().expand(mesh.get_aabb().position + Vector3.UP * (_highest / MapPlan.REAL_SHARE + 5.0))


## Height of the ground at a corner of the grid.
func corner_height(corner: Vector2i) -> float:
	return _heights[_index_of(corner)]


func has_corner(corner: Vector2i) -> bool:
	var at := corner + Vector2i.ONE * (_quads / 2)
	return at.x > 0 and at.y > 0 and at.x < _quads and at.y < _quads


func _index_of(corner: Vector2i) -> int:
	return (corner.y + _quads / 2) * (_quads + 1) + corner.x + _quads / 2


## Moves the ground at corners of the grid. See [Earthworks], which knows what else that changes.
func reshape(heights: Dictionary[Vector2i, float]) -> void:
	var across := ceili(float(_quads) / BLOCK)
	for corner in heights:
		var index := _index_of(corner)
		if not _natural.has(index):
			_natural[index] = _heights[index]
		_heights[index] = heights[corner]
		_reshaped[index] = heights[corner]
		_highest = maxf(_highest, heights[corner])
		var at := corner + Vector2i.ONE * (_quads / 2)
		if _land:
			_land_image.set_pixel(at.x, at.y, Color(heights[corner], _rises[index] if _rises else 0.0, 0.0))
		# Its slope also shows at the corners next to it.
		for x in [at.x - 2, at.x + 1]:
			for z in [at.y - 2, at.y + 1]:
				_stale[clampi(z / BLOCK, 0, across - 1) * across + clampi(x / BLOCK, 0, across - 1)] = true
	_redraw.call_deferred()


func _redraw() -> void:
	var across := ceili(float(_quads) / BLOCK)
	for i in _stale:
		_dress(_drawn[i], _build_block(Vector2i(i % across, i / across)))
	if _stale and _land:
		_land.update(_land_image)
	_stale.clear()


## For a moment, the ground is as it was before anybody moved it: what grew there when the match began depends on that.
func pretend_untouched(value: bool) -> void:
	for index in _natural:
		_heights[index] = _natural[index] if value else _reshaped[index]


func save_state() -> Dictionary:
	return _reshaped.duplicate()


func _build_block(block: Vector2i) -> Array:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	# How much higher it is in first person, and its normal then.
	var rises := PackedVector2Array()
	var slopes := PackedVector2Array()
	var indices := PackedInt32Array()
	var from := block * BLOCK
	var to := (from + Vector2i.ONE * BLOCK).min(Vector2i.ONE * _quads)
	var wide := to.x - from.x + 1
	for iz in range(from.y, to.y + 1):
		for ix in range(from.x, to.x + 1):
			vertices.append(_vertex(ix, iz))
			normals.append(_smooth_normal(ix, iz))
			if _rises:
				var up := _smooth_normal(ix, iz, true)
				rises.append(Vector2(_rises[iz * (_quads + 1) + ix], 0))
				slopes.append(Vector2(up.x, up.z))
	for iz in to.y - from.y:
		for ix in to.x - from.x:
			var a := iz * wide + ix
			indices.append_array([a, a + 1, a + wide + 1, a, a + wide + 1, a + wide])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	if _rises:
		arrays[Mesh.ARRAY_TEX_UV] = rises
		arrays[Mesh.ARRAY_TEX_UV2] = slopes
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays


## From the corners on all four sides.
func _smooth_normal(ix: int, iz: int, in_full := false) -> Vector3:
	var west := _vertex(maxi(ix - 1, 0), iz)
	var east := _vertex(mini(ix + 1, _quads), iz)
	var north := _vertex(ix, maxi(iz - 1, 0))
	var south := _vertex(ix, mini(iz + 1, _quads))
	if in_full:
		west.y += _rises[iz * (_quads + 1) + maxi(ix - 1, 0)]
		east.y += _rises[iz * (_quads + 1) + mini(ix + 1, _quads)]
		north.y += _rises[maxi(iz - 1, 0) * (_quads + 1) + ix]
		south.y += _rises[mini(iz + 1, _quads) * (_quads + 1) + ix]
	return (south - north).cross(east - west).normalized()


## One sheet for the whole map and the sea beyond it; the land hides most of it.
func _add_water() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * (size + (OPEN_SEA * 2.0 if _beach else 0.0))
	plane.material = water_material
	var visual := MeshInstance3D.new()
	visual.name = "Water"
	var heights := Image.create_from_data(_quads + 1, _quads + 1, false, Image.FORMAT_RF, _heights.to_byte_array())
	heights.convert(Image.FORMAT_RH)
	water_material.set_shader_parameter(&"heights", ImageTexture.create_from_image(heights))
	water_material.set_shader_parameter(&"cells", float(_quads))
	water_material.set_shader_parameter(&"cell_size", float(SPACING))
	water_material.set_shader_parameter(&"water_level", WATER_LEVEL)
	if _mire_texture:
		water_material.set_shader_parameter(&"mire", _mire_texture)
	visual.mesh = plane
	visual.position.y = WATER_LEVEL
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visual)


## The water on plateaus, and where it falls from them.
func _add_brooks(plan: MapPlan) -> void:
	for lip in plan.falls:
		var level := lip.origin.y
		var sheet := SurfaceTool.new()
		sheet.begin(Mesh.PRIMITIVE_TRIANGLES)
		sheet.set_normal(Vector3.UP)
		var back := Vector2(lip.origin.x, lip.origin.z)
		var middle := Vector2i((back / SPACING).floor())
		for z in range(-16, 17):
			for x in range(-16, 17):
				var cell := middle + Vector2i(x, z)
				if not is_brook(cell) or corners_of(cell)[0] < 1.0:
					continue
				# Nothing beyond the edge, where it falls.
				var from := Vector2(cell) * SPACING
				var ahead := lip.basis.inverse() * Vector3(from.x + SPACING / 2.0 - back.x, 0, from.y + SPACING / 2.0 - back.y)
				if ahead.z > 0.8:
					continue
				for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
					sheet.add_vertex(Vector3(from.x + corner.x * SPACING, level, from.y + corner.y * SPACING))
		var brook := MeshInstance3D.new()
		brook.name = "Brook"
		brook.mesh = sheet.commit()
		var water := water_material.duplicate() as ShaderMaterial
		water.set_shader_parameter(&"water_level", level)
		brook.material_override = water
		brook.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(brook)
		var fall := Waterfall.new()
		fall.setup(level - WATER_LEVEL, LandForms.BROOK_HALF_WIDTH * 2.0)
		add_child(fall)
		fall.transform = lip


func _generate_valley() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = noise_seed
	noise.frequency = 0.018
	_heights.resize((_quads + 1) * (_quads + 1))
	for iz in _quads + 1:
		for ix in _quads + 1:
			var x := ix * SPACING - size / 2.0
			var z := iz * SPACING - size / 2.0
			var hill := smoothstep(0.1, 0.4, noise.get_noise_2d(x, z)) * hill_height
			var bumps := noise.get_noise_2d(x * 4.0, z * 4.0) * 0.4
			# Keep the starting area in the middle flat.
			var open := smoothstep(16.0, 30.0, Vector2(x, z).length())
			_heights[iz * (_quads + 1) + ix] = (hill + bumps) * open
