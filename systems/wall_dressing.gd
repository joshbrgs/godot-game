class_name WallDressing
extends Node3D
## Doors, walled-up arches, drains and cellar hatches at the foot of ramparts, as if there were stores, cellars and
## guardrooms inside the walls. Only for looks, like [TownDressing]: nobody goes through them.
##
## Each open face of a finished section of rampart, one with nothing built against it, may get one of them. Which, and
## where along the face, follows from the section's cells and the side, so the same wall always looks the same. Props
## are made in Blender (art/blender/props.py), facing +z with their backs on the wall.

const INTERVAL := 30
const KINDS: Array[StringName] = [&"wall_door", &"sealed_door", &"wall_grate", &"cellar_hatch"]
## How likely each of [constant KINDS] is, against the others.
const WEIGHTS: Array[int] = [4, 3, 2, 2]
## Out of a hundred open faces, how many get something.
const CHANCE := 24
## How far to one side of the middle of its face something stands, in metres: clear of the banner there, and of the
## next section's corner.
const ASIDE := Vector2(0.8, 1.1)
const MODELS := "res://art/models/props/%s.res"

var _game: Match
var _shown := ""
## What stands where: [kind index, owner, transform].
var _placed: Array[Array] = []
var _drawn: Array[MultiMeshInstance3D] = []


func setup(game: Match) -> void:
	_game = game
	game.entities.building_added.connect(func(_b: Building) -> void: _shown = "")
	game.entities.building_lost.connect(func(_b: Building) -> void: _shown = "")
	refresh()


## How many there are, or of that kind.
func count(kind := &"") -> int:
	if not kind:
		return _placed.size()
	var index := KINDS.find(kind)
	return _placed.filter(func(each: Array) -> bool: return each[0] == index).size()


## Where each one stands, or each of that kind.
func placed(kind := &"") -> Array[Transform3D]:
	var all: Array[Transform3D] = []
	var index := KINDS.find(kind)
	for each in _placed:
		if not kind or each[0] == index:
			all.append(each[2])
	return all


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL == 0:
		refresh()


## Dresses the walls again if any section changed.
func refresh() -> void:
	var sections := _sections()
	var seen := ",".join(sections.map(func(b: Building) -> String: return "%d@%s" % [b.entity_id, b.cells.position]))
	if seen == _shown:
		return
	_shown = seen
	_placed.clear()
	for section: Building in sections:
		_dress(section)
	_draw()


## Finished sections of rampart in view, without the gateways.
func _sections() -> Array:
	return _game.entities.all_buildings().filter(func(b: Building) -> bool:
		return b.data.is_rampart() and b.is_complete() and b.is_in_view() and not b.health.is_dead() and not b.is_gate())


func _dress(section: Building) -> void:
	var cells := section.cells
	var centre := section.footprint.get_center()
	var half := section.footprint.size / 2.0
	# +x, -x, +z, -z, as in Building._joints().
	var outs: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]
	for i in 4:
		var out := outs[i]
		if not _is_open(cells, out):
			continue
		var random := RandomNumberGenerator.new()
		random.seed = hash(cells.position * 17 + out * 5 + Vector2i(i, 3))
		if random.randi_range(0, 99) >= CHANCE:
			continue
		var kind := _pick(random)
		var along := Vector2(absf(out.y), absf(out.x))
		var at := centre + Vector2(out) * Vector2(half.x, half.y) + along * random.randf_range(ASIDE.x, ASIDE.y) * (1.0 if random.randf() < 0.5 else -1.0)
		var ground := _game.terrain.height_at(at.x, at.y)
		var place := Transform3D(Basis(Vector3.UP, atan2(out.x, out.y)), Vector3(at.x, ground - 0.04, at.y))
		_placed.append([kind, section.owner_id, place])


## Whether nothing is built against that side of the cells.
func _is_open(cells: Rect2i, out: Vector2i) -> bool:
	var first: Vector2i
	var step: Vector2i
	match out:
		Vector2i.RIGHT: first = Vector2i(cells.end.x, cells.position.y); step = Vector2i.DOWN
		Vector2i.LEFT: first = Vector2i(cells.position.x - 1, cells.position.y); step = Vector2i.DOWN
		Vector2i.DOWN: first = Vector2i(cells.position.x, cells.end.y); step = Vector2i.RIGHT
		_: first = Vector2i(cells.position.x, cells.position.y - 1); step = Vector2i.RIGHT
	var length := cells.size.y if step == Vector2i.DOWN else cells.size.x
	for k in length:
		if _game.placement.building_id_in(first + step * k) != 0:
			return false
	return true


func _pick(random: RandomNumberGenerator) -> int:
	var total := 0
	for weight in WEIGHTS:
		total += weight
	var roll := random.randi_range(0, total - 1)
	for i in WEIGHTS.size():
		roll -= WEIGHTS[i]
		if roll < 0:
			return i
	return 0


func _draw() -> void:
	var groups: Dictionary[Vector2i, Array] = {}
	for each in _placed:
		var key := Vector2i(each[0], each[1])
		if not groups.has(key):
			groups[key] = []
		groups[key].append(each[2])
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
		drawn.multimesh.instance_count = 0
		if not drawn.visible:
			continue
		var key: Vector2i = keys[i]
		var places: Array = groups[key]
		drawn.multimesh.mesh = load(MODELS % KINDS[key.x])
		drawn.material_override = _game.get_player_material(key.y)
		drawn.multimesh.instance_count = places.size()
		var area := AABB()
		for j in places.size():
			var place: Transform3D = places[j]
			drawn.multimesh.set_instance_transform(j, place)
			area = AABB(place.origin, Vector3.ZERO) if j == 0 else area.expand(place.origin)
		drawn.custom_aabb = AABB(area.position - Vector3(2, 0.5, 2), area.size + Vector3(4, 4, 4))
