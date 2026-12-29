class_name Scenery
extends Node3D
## Grass and stones that make the ground less bare. Only for looks: nothing else knows about it.

const TUFT := preload("res://art/models/nature/tuft.res")
const ROCK := preload("res://art/models/nature/rock.res")
const MATERIAL := preload("res://art/scenery.tres")
## Side of a block that is drawn at once, in cells.
const BLOCK := 24
## Share of the cells that have something.
const TUFTS := 0.2
const ROCKS := 0.025
## Blocks further than this from the camera aren't drawn.
const VISIBLE_RANGE := 130.0

## Where each one is drawn, by the cell it stands in.
var _places: Dictionary[Vector2i, Array] = {}


func setup(terrain: Terrain) -> void:
	visible = Settings.scenery > 0
	Settings.changed.connect(func() -> void: visible = Settings.scenery > 0)
	var half := terrain.size / Terrain.SPACING / 2
	var random := RandomNumberGenerator.new()
	random.seed = 5
	for z in range(-half, half, BLOCK):
		for x in range(-half, half, BLOCK):
			var tufts: Dictionary[Vector2i, Transform3D] = {}
			var rocks: Dictionary[Vector2i, Transform3D] = {}
			for cell_z in range(z, mini(z + BLOCK, half)):
				for cell_x in range(x, mini(x + BLOCK, half)):
					var luck := random.randf()
					if luck > TUFTS + ROCKS:
						continue
					var at := (Vector2(cell_x, cell_z) + Vector2(random.randf(), random.randf())) * Terrain.SPACING
					var ground := terrain.ground_at(at.x, at.y)
					if luck < TUFTS and ground == Terrain.Ground.GRASS:
						tufts[Vector2i(cell_x, cell_z)] = _place(terrain, at, random.randf_range(0.8, 1.6), random)
					elif luck >= TUFTS and ground not in [Terrain.Ground.ROAD, Terrain.Ground.DEEP]:
						rocks[Vector2i(cell_x, cell_z)] = _place(terrain, at, random.randf_range(0.5, 1.7), random)
			_draw(TUFT, tufts)
			_draw(ROCK, rocks)


## Makes room for a building.
func clear(cells: Rect2i) -> void:
	for y in range(cells.position.y, cells.end.y):
		for x in range(cells.position.x, cells.end.x):
			var place: Array = _places.get(Vector2i(x, y), [])
			if place:
				(place[0] as MultiMesh).set_instance_transform(place[1], Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3.DOWN * 50.0))
				_places.erase(Vector2i(x, y))


func _place(terrain: Terrain, at: Vector2, size: float, random: RandomNumberGenerator) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3.ONE * size),
			Vector3(at.x, terrain.height_at(at.x, at.y), at.y))


func _draw(mesh: Mesh, items: Dictionary[Vector2i, Transform3D]) -> void:
	if items.is_empty():
		return
	var all := MultiMesh.new()
	all.transform_format = MultiMesh.TRANSFORM_3D
	all.mesh = mesh
	all.instance_count = items.size()
	var middle := Vector3.ZERO
	for cell in items:
		middle += items[cell].origin / items.size()
	var index := 0
	for cell in items:
		all.set_instance_transform(index, items[cell].translated(-middle))
		_places[cell] = [all, index]
		index += 1
	var visual := MultiMeshInstance3D.new()
	visual.multimesh = all
	visual.material_override = MATERIAL
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	visual.visibility_range_end = VISIBLE_RANGE
	# So that hiding one later doesn't change what is culled.
	visual.custom_aabb = all.get_aabb().grow(1.0)
	visual.position = middle
	add_child(visual)
