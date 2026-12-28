class_name Building
extends StaticBody3D
## A placed building. It reserves its cells immediately, but only blocks movement
## once a builder starts work, so distant sites can't be used as instant walls.

signal construction_started
signal completed

## Gap between footprint edge and visible walls.
const MARGIN := 0.2
const FOUNDATION_DEPTH := 3.0
## Share of full health a site has before any work is done; the rest comes with progress.
const SITE_HEALTH := 0.1

var data: BuildingData
var entity_id: int
var owner_id: int
## Occupied cells of the build grid.
var cells: Rect2i
## Footprint on the world XZ plane.
var footprint: Rect2

var _work := 0.0
var _target_id := 0
var _in_view := true
var _entities: Entities

@onready var health: Health = $Health
@onready var attacker: Attacker = $Attacker
@onready var producer: Producer = $Producer
@onready var selectable: Selectable = $Selectable
@onready var _body: MeshInstance3D = $Body
@onready var _foundation: MeshInstance3D = $Foundation
@onready var _shape: CollisionShape3D = $CollisionShape3D


## Call after adding to the tree.
func setup(game: Match, p_data: BuildingData, p_entity_id: int, p_owner_id: int, p_cells: Rect2i) -> void:
	data = p_data
	entity_id = p_entity_id
	owner_id = p_owner_id
	cells = p_cells
	footprint = game.placement.cells_to_world(cells)
	var center := footprint.get_center()
	global_position = Vector3(center.x, game.terrain.height_range(footprint).y, center.y)

	var size := Vector3(footprint.size.x - MARGIN * 2, data.height, footprint.size.y - MARGIN * 2)
	var walls := BoxMesh.new()
	walls.size = size
	_body.mesh = walls
	_body.material_override = game.get_player_material(owner_id)
	# Hides the gap to the ground on uneven terrain.
	var base := BoxMesh.new()
	base.size = Vector3(footprint.size.x, FOUNDATION_DEPTH, footprint.size.y)
	_foundation.mesh = base
	_foundation.position.y = 0.1 - FOUNDATION_DEPTH / 2
	var box := BoxShape3D.new()
	box.size = size
	_shape.shape = box
	_shape.position.y = data.height / 2
	selectable.setup(self, entity_id, owner_id, data.id, footprint.size.length() / 2)
	health.setup(self, entity_id, owner_id, data.max_health, AttackData.Armor.BUILDING, 0.0, data.height / 2)
	health.current = data.max_health * SITE_HEALTH
	attacker.setup(game.combat, self, entity_id, owner_id, data.attack, 0.0, data.height)
	($HealthBar as HealthBar).setup(health, selectable, data.height + 0.8, footprint.size.x)
	_entities = game.entities
	producer.setup(game, self)
	set_physics_process(false) # Until it is complete and can shoot.
	_update_body()


func _physics_process(_delta: float) -> void:
	var target := _entities.get_health(_target_id)
	if target and attacker.in_range(target):
		attacker.strike(target)
	elif attacker.may_search():
		target = attacker.find_target(attacker.attack.reach)
		_target_id = target.entity_id if target else 0


func is_started() -> bool:
	return _work > 0.0


func is_complete() -> bool:
	return _work >= data.build_time


func progress() -> float:
	return clampf(_work / data.build_time, 0.0, 1.0)


func add_work(seconds: float) -> void:
	if is_complete():
		return
	var was_started := is_started()
	_work += seconds
	health.heal(seconds / data.build_time * data.max_health * (1.0 - SITE_HEALTH))
	_update_body()
	if not was_started:
		construction_started.emit()
	if is_complete():
		set_physics_process(data.attack != null)
		completed.emit()


## False while the local player only remembers this building: it then keeps looking the
## way it did when last seen.
func is_in_view() -> bool:
	return _in_view


func set_in_view(in_view: bool) -> void:
	if in_view and not _in_view:
		_in_view = true
		_update_body()
	_in_view = in_view
	($HealthBar as Node3D).position.y = data.height + 0.8 if in_view else -100.0


## A copy of how it looks now, without any behaviour.
func create_ghost() -> Node3D:
	var ghost := Node3D.new()
	for part: MeshInstance3D in [_body, _foundation]:
		var copy := MeshInstance3D.new()
		copy.mesh = part.mesh
		copy.material_override = part.material_override
		copy.transform = part.transform
		ghost.add_child(copy)
	return ghost


## Distance from the footprint edge; zero inside.
func distance_to(point: Vector3) -> float:
	var flat := Vector2(point.x, point.z)
	return flat.distance_to(flat.clamp(footprint.position, footprint.end))


## The spot nearest to [param from] that is [param gap] metres outside the footprint.
func approach_point(from: Vector3, gap: float) -> Vector3:
	var area := footprint.grow(gap)
	var point := Vector2(from.x, from.z)
	if area.has_point(point):
		var to_left := point.x - area.position.x
		var to_right := area.end.x - point.x
		var to_top := point.y - area.position.y
		var to_bottom := area.end.y - point.y
		var nearest := minf(minf(to_left, to_right), minf(to_top, to_bottom))
		if nearest == to_left:
			point.x = area.position.x
		elif nearest == to_right:
			point.x = area.end.x
		elif nearest == to_top:
			point.y = area.position.y
		else:
			point.y = area.end.y
	else:
		point = point.clamp(area.position, area.end)
	return Vector3(point.x, from.y, point.y)


func _update_body() -> void:
	if not _in_view:
		return
	var amount := maxf(progress(), 0.05)
	_body.scale.y = amount
	_body.position.y = data.height * amount / 2
