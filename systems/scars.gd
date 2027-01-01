class_name Scars
extends Node3D
## What artillery does to the world for a while: craters where stones and powder come down, holes in the masonry they hit with
## the stones in a heap below, and soldiers who are thrown off their feet. Holes are closed as the building is repaired.
## Apart from those who have to get up again, only for looks; the harm is done by [CombatSystem].

const CRATER := preload("res://art/models/nature/crater.res")
const SCAR := preload("res://art/models/nature/scar.res")
const HEAP := preload("res://art/models/nature/rubble_heap.res")
## How many craters there are at most, how long they stay, and how long they take to fill up, in seconds.
const MOST_CRATERS := 60
const STAYS := 420.0
const FILLS := 40.0
## Of the radius of the blast. And how close to the ground it has to be.
const WIDTH := 0.42
const LOW := 1.3
## How far from a blast people are still thrown, as a share of its radius.
const THROWS := 1.15
## Holes in a section of wall that is nearly down, in anything larger, and from what share of its health on a heap lies below.
const MOST_HOLES := 3
const MORE_HOLES := 8
const HEAPS_BELOW := 0.75
const INTERVAL := 15


class Crater:
	var at := Transform3D.IDENTITY
	var width := 1.0
	var since := 0.0


class Damage:
	var holes: Array[MeshInstance3D] = []
	var heap: MeshInstance3D


var craters: Array[Crater] = []

var _game: Match
var _drawn := MultiMeshInstance3D.new()
var _damage: Dictionary[int, Damage] = {}
## To find where on a model something hits, by mesh.
var _shapes: Dictionary[Mesh, TriangleMesh] = {}


func setup(game: Match) -> void:
	_game = game
	_drawn.multimesh = MultiMesh.new()
	_drawn.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_drawn.multimesh.mesh = CRATER
	_drawn.multimesh.instance_count = MOST_CRATERS
	_drawn.multimesh.visible_instance_count = 0
	_drawn.material_override = game.get_player_material(game.neutral)
	_drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var size := game.terrain.size
	_drawn.custom_aabb = AABB(Vector3(-size / 2.0, -10, -size / 2.0), Vector3(size, 60, size))
	add_child(_drawn)
	game.combat.blasted.connect(_on_blasted)
	game.combat.harmed.connect(_on_harmed)
	game.entities.building_lost.connect(func(building: Building) -> void: _damage.erase(building.entity_id))


func holes_in(building: Building) -> int:
	return _damage[building.entity_id].holes.size() if _damage.has(building.entity_id) else 0


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0:
		return
	if craters:
		craters = craters.filter(func(c: Crater) -> bool: 
				return _game.time_played - c.since < STAYS + FILLS and _game.placement.building_id_at(c.at.origin) == 0)
		_draw_craters()
	for id: int in _damage.keys():
		var building := _game.entities.get_building(id)
		if building == null:
			_damage.erase(id)
			continue
		var damage := _damage[id]
		while damage.holes.size() > _holes_for(building):
			(damage.holes.pop_back() as Node3D).queue_free()
		if damage.heap and building.health.fraction() > HEAPS_BELOW:
			damage.heap.queue_free()
			damage.heap = null
		if damage.holes.is_empty() and damage.heap == null:
			_damage.erase(id)


func _on_blasted(at: Vector3, radius: float, owner_id: int) -> void:
	if _game.terrain.is_indoors(at.x):
		return
	for unit in _game.combat.units_near(at, radius * THROWS + 3.0):
		if _game.combat.are_enemies(unit.owner_id, owner_id) and absf(unit.global_position.y - at.y) < radius:
			unit.squad.blast(at, radius * THROWS)
	var ground := _game.terrain.ground_height_at(at.x, at.z)
	if at.y - ground > LOW or ground < Terrain.WATER_LEVEL + 0.1 or _game.placement.building_id_at(at) != 0 or _game.terrain.is_deck(Vector2(at.x, at.z)):
		return
	dig(at, radius * WIDTH)


## A hole in the ground so many metres from its middle to its rim.
func dig(at: Vector3, width: float) -> void:
	for crater in craters: # One on top of the other only makes it larger.
		if crater.at.origin.distance_to(Vector3(at.x, crater.at.origin.y, at.z)) < width * 0.8:
			crater.since = _game.time_played
			crater.width = minf(crater.width * 1.12, width * 1.5)
			_draw_craters()
			return
	var terrain := _game.terrain
	var crater := Crater.new()
	var slope := Vector3(terrain.ground_height_at(at.x - width, at.z) - terrain.ground_height_at(at.x + width, at.z), width * 2.0,
			terrain.ground_height_at(at.x, at.z - width) - terrain.ground_height_at(at.x, at.z + width)).normalized()
	var turn := Basis(Vector3.UP, randf() * TAU)
	crater.at = Transform3D(Basis(Quaternion(Vector3.UP, slope)) * turn, Vector3(at.x, terrain.ground_height_at(at.x, at.z) - 0.02, at.z))
	crater.width = width
	crater.since = _game.time_played
	craters.append(crater)
	if craters.size() > MOST_CRATERS:
		craters.pop_front()
	var from := Vector2i(((Vector2(at.x, at.z) - Vector2.ONE * width * 0.8) / Terrain.SPACING).floor())
	var to := Vector2i(((Vector2(at.x, at.z) + Vector2.ONE * width * 0.8) / Terrain.SPACING).ceil())
	_game.scenery.clear(Rect2i(from, to - from))
	_draw_craters()


func _draw_craters() -> void:
	_drawn.multimesh.visible_instance_count = craters.size()
	for i in craters.size():
		var crater := craters[i]
		var left := 1.0 - clampf((_game.time_played - crater.since - STAYS) / FILLS, 0.0, 1.0)
		_drawn.multimesh.set_instance_transform(i, Transform3D(crater.at.basis * Basis.from_scale(Vector3(crater.width, crater.width * 0.75 * left, crater.width)), crater.at.origin))


static func _holes_for(building: Building) -> int:
	var most := MOST_HOLES if building.data.is_line() or building.data.is_rampart() else MORE_HOLES
	return ceili((1.0 - building.health.fraction()) * most - 0.05)


## Stones and rams knock pieces out of masonry, on the side they come from.
func _on_harmed(attacker: Unit, target: Health, _felled: int) -> void:
	var building := target.entity as Building
	if building == null or attacker == null or target.is_dead() or not building.is_complete() or attacker.attacker.attack == null:
		return
	if attacker.attacker.attack.kind != AttackData.Kind.CRUSHING or not (target.armor == AttackData.Armor.STONE or building.data.is_rampart() or building.data.is_base):
		return
	if holes_in(building) < _holes_for(building):
		_knock(building, attacker.global_position, attacker.attacker.attack.projectile_speed > 0.0)


func _knock(building: Building, from: Vector3, from_afar: bool) -> void:
	var middle := building.global_position
	var high := building.data.height
	for attempt in 6:
		var aim := middle + Vector3(randf_range(-0.4, 0.4) * building.footprint.size.x, 0, randf_range(-0.4, 0.4) * building.footprint.size.y)
		aim.y += high * randf_range(0.3, 0.8) if from_afar else randf_range(0.5, 1.1)
		var start := aim + ((from - aim) * Vector3(1, 0, 1)).normalized() * (building.footprint.size.length() + 2.0)
		var hit := _meet(building, start, aim)
		if hit.is_empty() or absf((hit.normal as Vector3).y) > 0.5:
			continue
		if not _damage.has(building.entity_id):
			_damage[building.entity_id] = Damage.new()
		var damage := _damage[building.entity_id]
		var out: Vector3 = ((hit.normal as Vector3) * Vector3(1, 0, 1)).normalized()
		var size := randf_range(0.55, 0.95)
		# The models look along -z.
		damage.holes.append(_put(building, SCAR, Transform3D(Basis.looking_at(out).rotated(out, randf() * TAU).scaled(Vector3.ONE * size), hit.position)))
		if damage.heap == null and building.health.fraction() < HEAPS_BELOW:
			var foot: Vector3 = hit.position + out * 0.45
			foot.y = _game.terrain.ground_height_at(foot.x, foot.z) - 0.05
			damage.heap = _put(building, HEAP, Transform3D(Basis.looking_at(out).scaled(Vector3.ONE * randf_range(0.9, 1.25)), foot))
		return


func _put(building: Building, mesh: Mesh, where: Transform3D) -> MeshInstance3D:
	var made := MeshInstance3D.new()
	made.mesh = mesh
	made.material_override = _game.get_player_material(building.owner_id)
	building.add_child(made)
	made.global_transform = where
	return made


## Where a line meets what that building looks like: {position, normal}, or nothing.
func _meet(building: Building, from: Vector3, to: Vector3) -> Dictionary:
	var best := {}
	for part in building.visible_parts():
		if not _shapes.has(part.mesh):
			_shapes[part.mesh] = part.mesh.generate_triangle_mesh()
		if _shapes[part.mesh] == null:
			continue
		var back := part.global_transform.affine_inverse()
		var start := back * from
		var hit := _shapes[part.mesh].intersect_segment(start, back * to)
		if hit.is_empty():
			continue
		var at: Vector3 = part.global_transform * (hit.position as Vector3)
		if best.is_empty() or at.distance_to(from) < (best.position as Vector3).distance_to(from):
			best = {position = at, normal = (part.global_basis * (hit.normal as Vector3)).normalized()}
	return best
