class_name Scenery
extends Node3D
## Grass, flowers and stones that make the ground less bare. Only for looks: nothing else knows about it.

const MATERIAL := preload("res://art/scenery.tres")
## Side of a block that is drawn at once, in cells.
const BLOCK := 24
## What grows on each kind of ground, and on which share of its cells.
const PLANTS: Dictionary[Terrain.Ground, Dictionary] = {
	Terrain.Ground.GRASS: {&"tuft": 0.3, &"fern": 0.03, &"bush": 0.018, &"daisies": 0.03, &"poppies": 0.015, &"bluebells": 0.02, &"rock": 0.02, &"mushrooms": 0.008, &"red_mushrooms": 0.005},
	Terrain.Ground.SNOW: {&"dry_grass": 0.05, &"rock": 0.02},
	Terrain.Ground.SAND: {&"reeds": 0.24, &"rock": 0.03},
	Terrain.Ground.ROCK: {&"dry_grass": 0.03, &"rock": 0.025},
	Terrain.Ground.BEACH: {&"dry_grass": 0.03, &"rock": 0.02},
	Terrain.Ground.SWAMP: {&"lilies": 0.085, &"reeds": 0.05, &"fern": 0.01, &"mushrooms": 0.01, &"red_mushrooms": 0.006},
	Terrain.Ground.CLAY: {&"dry_grass": 0.07, &"rock": 0.03},
}
## These keep together: only where the noise for them is high, and then so much more often.
const IN_PATCHES: Array[StringName] = [&"fern", &"daisies", &"poppies", &"bluebells", &"reeds", &"mushrooms", &"red_mushrooms"]
const PATCH := 0.13
const CROWDED := 3.5
## The largest maps get less of everything, to start and draw quicker.
const FULL_SIZE := 1024.0
## Blocks further than this from the camera aren't drawn.
const VISIBLE_RANGE := 130.0
## How far from a building nothing grows.
const ELBOW_ROOM := 0.7

## The model of each; see [StorybookModels].
const MODELS: Dictionary[StringName, String] = {&"tuft": "tuft", &"fern": "small_fern", &"bush": "small_bush", &"daisies": "daisies", &"poppies": "poppies",
	&"bluebells": "bluebells", &"rock": "small_rock", &"dry_grass": "dry_grass", &"reeds": "reeds", &"lilies": "lilies", &"mushrooms": "small_mushrooms", &"red_mushrooms": "small_mushrooms_red"}
## These don't bend in the wind.
const STIFF: Array[StringName] = [&"rock", &"mushrooms", &"red_mushrooms", &"bush", &"lilies"]
const STONES := preload("res://art/stones.tres")

## Which ground has been built on, one pixel for each cell. For [Undergrowth].
var bare: Image
var bare_texture: ImageTexture

var _half := 0
var _in_person := false
## Each kind of plant in each block.
var _drawn: Array[MultiMeshInstance3D] = []
var _kinds: Array[StringName] = []
## Where each one is drawn, by the cell it stands in.
var _places: Dictionary[Vector2i, Array] = {}


func setup(terrain: Terrain) -> void:
	visible = Settings.scenery > 0
	Settings.changed.connect(func() -> void: visible = Settings.scenery > 0)
	var half := terrain.size / Terrain.SPACING / 2
	_half = half
	bare = Image.create_empty(half * 2, half * 2, false, Image.FORMAT_L8)
	bare_texture = ImageTexture.create_from_image(bare)
	var random := RandomNumberGenerator.new()
	random.seed = 5
	var patches := FastNoiseLite.new()
	patches.frequency = 0.045
	var density := minf(FULL_SIZE / terrain.size, 1.0)
	for z in range(-half, half, BLOCK):
		for x in range(-half, half, BLOCK):
			var found: Dictionary[StringName, Dictionary] = {}
			for cell_z in range(z, mini(z + BLOCK, half)):
				for cell_x in range(x, mini(x + BLOCK, half)):
					var luck := random.randf() / density
					var at := (Vector2(cell_x, cell_z) + Vector2(random.randf(), random.randf())) * Terrain.SPACING
					if luck > 0.75:
						continue
					var plants: Dictionary = PLANTS.get(terrain.ground_at(at.x, at.y), {})
					for i in plants.size():
						var kind: StringName = plants.keys()[i]
						var share: float = plants[kind]
						if kind in IN_PATCHES:
							# Each kind has patches of its own.
							share *= CROWDED if patches.get_noise_3d(cell_x, cell_z, i * 90.0) > PATCH else 0.0
						luck -= share
						if luck < 0.0:
							if kind == &"lilies" and not terrain.is_water(at.x, at.y):
								break
							if not found.has(kind):
								found[kind] = {}
							found[kind][Vector2i(cell_x, cell_z)] = _place(terrain, at, random.randf_range(0.7, 1.5), random)
							if kind == &"lilies":
								found[kind][Vector2i(cell_x, cell_z)].origin.y = Terrain.WATER_LEVEL + 0.01
							break
			for kind in found:
				_draw(kind, found[kind])


## Makes room for a building, and with [param around] also just outside it, or stones would stick out of its walls.
func clear(cells: Rect2i, around := false) -> void:
	bare.fill_rect(Rect2i(cells.position + Vector2i.ONE * _half, cells.size), Color.WHITE)
	bare_texture.update(bare)
	var room := Rect2(cells.position * Terrain.SPACING, cells.size * Terrain.SPACING).grow(ELBOW_ROOM)
	var wider := cells.grow(1) if around else cells
	for y in range(wider.position.y, wider.end.y):
		for x in range(wider.position.x, wider.end.x):
			var place: Array = _places.get(Vector2i(x, y), [])
			if place and room.has_point(place[2]):
				(place[0] as MultiMesh).set_instance_transform(place[1], Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3.DOWN * 50.0))
				_places.erase(Vector2i(x, y))


## Full plants instead of the simple ones, or back again.
func show_in_person(value: bool) -> void:
	value = value and Settings.woods > 0
	if value == _in_person:
		return
	_in_person = value
	for i in _drawn.size():
		_dress(_drawn[i], _kinds[i])


## [Undergrowth] has the grass in person.
func _dress(visual: MultiMeshInstance3D, kind: StringName) -> void:
	visual.visible = not _in_person or kind != &"tuft"


func _place(terrain: Terrain, at: Vector2, size: float, random: RandomNumberGenerator) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3.ONE * size),
			Vector3(at.x, terrain.height_at(at.x, at.y), at.y))


func _draw(kind: StringName, items: Dictionary) -> void:
	var all := MultiMesh.new()
	all.transform_format = MultiMesh.TRANSFORM_3D
	all.mesh = StorybookModels.mesh(MODELS[kind])
	all.instance_count = items.size()
	var middle := Vector3.ZERO
	for cell: Vector2i in items:
		middle += items[cell].origin / items.size()
	var index := 0
	for cell: Vector2i in items:
		all.set_instance_transform(index, items[cell].translated(-middle))
		_places[cell] = [all, index, Vector2(items[cell].origin.x, items[cell].origin.z)]
		index += 1
	var visual := MultiMeshInstance3D.new()
	visual.multimesh = all
	visual.material_override = STONES if kind in STIFF else MATERIAL
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	visual.visibility_range_end = VISIBLE_RANGE
	# So that hiding one later doesn't change what is culled.
	visual.custom_aabb = all.get_aabb().grow(1.0)
	visual.position = middle
	add_child(visual)
	_drawn.append(visual)
	_kinds.append(kind)
	_dress(visual, kind)
