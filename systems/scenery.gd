class_name Scenery
extends Node3D
## Grass, flowers and stones that make the ground less bare. Only for looks: nothing else knows about it.

const MATERIAL := preload("res://art/scenery.tres")
## Side of a block that is drawn at once, in cells.
const BLOCK := 24
## What grows on each kind of ground, and on which share of its cells.
const PLANTS: Dictionary[Terrain.Ground, Dictionary] = {
	Terrain.Ground.GRASS: {&"tuft": 0.3, &"fern": 0.03, &"bush": 0.018, &"daisies": 0.03, &"poppies": 0.015, &"bluebells": 0.02, &"rock": 0.02},
	Terrain.Ground.SNOW: {&"dry_grass": 0.05, &"rock": 0.02},
	Terrain.Ground.SAND: {&"reeds": 0.24, &"rock": 0.03},
	Terrain.Ground.ROCK: {&"dry_grass": 0.03, &"rock": 0.025},
}
## These keep together: only where the noise for them is high, and then so much more often.
const IN_PATCHES: Array[StringName] = [&"fern", &"daisies", &"poppies", &"bluebells", &"reeds"]
const PATCH := 0.13
const CROWDED := 3.5
## The largest maps get less of everything, to start and draw quicker.
const FULL_SIZE := 1024.0
## Blocks further than this from the camera aren't drawn.
const VISIBLE_RANGE := 130.0

## What first person shows instead. Grass is left to [Undergrowth] there.
const TALL_MODELS: Dictionary[StringName, String] = {&"fern": "fern", &"bush": "bush", &"daisies": "daisies", &"poppies": "poppies", &"bluebells": "bluebells", &"rock": "rock"}
const BARK := preload("res://art/woods/bark_fogged.tres")
const LEAVES := preload("res://art/woods/leaves_fogged.tres")
const SCANNED := preload("res://shaders/scan.gdshader")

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
							if not found.has(kind):
								found[kind] = {}
							found[kind][Vector2i(cell_x, cell_z)] = _place(terrain, at, random.randf_range(0.7, 1.5), random)
							break
			for kind in found:
				_draw(kind, found[kind])


## Makes room for a building.
func clear(cells: Rect2i) -> void:
	bare.fill_rect(Rect2i(cells.position + Vector2i.ONE * _half, cells.size), Color.WHITE)
	bare_texture.update(bare)
	for y in range(cells.position.y, cells.end.y):
		for x in range(cells.position.x, cells.end.x):
			var place: Array = _places.get(Vector2i(x, y), [])
			if place:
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


func _dress(visual: MultiMeshInstance3D, kind: StringName) -> void:
	visual.visible = not _in_person or kind != &"tuft"
	if not _in_person or not TALL_MODELS.has(kind):
		visual.multimesh.mesh = load("res://art/models/nature/%s.res" % kind)
		visual.material_override = MATERIAL
		return
	visual.material_override = null
	visual.multimesh.mesh = _fogged(load("res://art/models/woods/%s.res" % TALL_MODELS[kind]))


## These follow the fog of war on their own, unlike trees.
func _fogged(mesh: Mesh) -> Mesh:
	for i in mesh.get_surface_count():
		if mesh.surface_get_material(i).shader == SCANNED:
			continue
		mesh.surface_set_material(i, LEAVES if mesh.surface_get_material(i).resource_path.contains("leaves") else BARK)
	return mesh


func _place(terrain: Terrain, at: Vector2, size: float, random: RandomNumberGenerator) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3.ONE * size),
			Vector3(at.x, terrain.height_at(at.x, at.y), at.y))


func _draw(kind: StringName, items: Dictionary) -> void:
	var all := MultiMesh.new()
	all.transform_format = MultiMesh.TRANSFORM_3D
	all.mesh = load("res://art/models/nature/%s.res" % kind)
	all.instance_count = items.size()
	var middle := Vector3.ZERO
	for cell: Vector2i in items:
		middle += items[cell].origin / items.size()
	var index := 0
	for cell: Vector2i in items:
		all.set_instance_transform(index, items[cell].translated(-middle))
		_places[cell] = [all, index]
		index += 1
	var visual := MultiMeshInstance3D.new()
	visual.multimesh = all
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
