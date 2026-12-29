class_name VillageLife
extends MultiMeshInstance3D
## People walking around in villages. Only for looks: what counts is [member Building.residents].
## They stay in at night, and run home when something hurts their house.

const MAX_WALKERS := 48
## Villagers for each one who is out and about.
const PER_WALKER := 2.0
const SPEED := 1.7
const RUN := 4.0
## How far from home they go.
const RADIUS := 26.0
const INTERVAL := 20
const SCALE := 0.68


class Walker:
	var home: Building
	var path: PackedVector3Array
	var next := 1
	var at: Vector3
	var before: Vector3
	var yaw := 0.0
	var wait := 0.0
	var returning := false


var _game: Match
var _walkers: Array[Walker] = []
var _random := RandomNumberGenerator.new()


func setup(game: Match) -> void:
	_game = game
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = preload("res://art/models/units/villager.res")
	multimesh.instance_count = MAX_WALKERS
	multimesh.visible_instance_count = 0
	custom_aabb = AABB(Vector3(-1, -0.1, -1) * game.terrain.size / 2.0, Vector3(1, 0.1, 1) * game.terrain.size)
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/model.gdshader")
	material_override = material
	set_instance_shader_parameter(&"walking", 0.8)


func walkers() -> int:
	return _walkers.size()


func _physics_process(delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL == 0:
		_send_someone_out()
	for walker: Walker in _walkers.duplicate():
		walker.before = walker.at
		if not is_instance_valid(walker.home) or not walker.home.is_in_view():
			_walkers.erase(walker)
			continue
		var afraid := _game.time_played - walker.home.last_hurt < SettlementSystem.FEAR
		if (afraid or _is_late()) and not walker.returning:
			_walk(walker, _door(walker.home))
			walker.returning = true
		if walker.next < walker.path.size():
			_step(walker, delta * (RUN if afraid else SPEED))
		elif walker.returning:
			_walkers.erase(walker)
		else:
			walker.wait -= delta
			if walker.wait <= 0.0:
				walker.returning = true
				_walk(walker, _door(walker.home))


func _process(_delta: float) -> void:
	var share := Engine.get_physics_interpolation_fraction()
	multimesh.visible_instance_count = _walkers.size()
	for i in _walkers.size():
		var walker := _walkers[i]
		multimesh.set_instance_transform(i, Transform3D(
				Basis(Vector3.UP, walker.yaw).scaled(Vector3.ONE * SCALE), walker.before.lerp(walker.at, share)))


func _is_late() -> bool:
	return _game.day_night.darkness() > 0.5


func _send_someone_out() -> void:
	if _walkers.size() >= MAX_WALKERS or _is_late():
		return
	var out: Dictionary[Building, int] = {}
	for walker in _walkers:
		out[walker.home] = out.get(walker.home, 0) + 1
	var homes := _game.entities.all_buildings().filter(func(b: Building) -> bool:
		return (b.villagers() > 0 and b.is_in_view() and out.get(b, 0) < ceili(b.villagers() / PER_WALKER)
				and _game.time_played - b.last_hurt > SettlementSystem.FEAR))
	if homes.is_empty():
		return
	var walker := Walker.new()
	walker.home = homes[_random.randi() % homes.size()]
	walker.at = _door(walker.home)
	walker.before = walker.at
	walker.wait = _random.randf_range(2.0, 9.0)
	_walk(walker, _errand(walker.home))
	_walkers.append(walker)


## The door of another building nearby, or somewhere around the house.
func _errand(home: Building) -> Vector3:
	var near := _game.entities.all_buildings().filter(func(b: Building) -> bool:
		return (b != home and b.owner_id == home.owner_id and b.is_complete() and not b.data.is_line()
				and b.distance_to(home.global_position) < RADIUS))
	if near and _random.randf() < 0.75:
		return _door(near[_random.randi() % near.size()])
	return home.global_position + Vector3.BACK.rotated(Vector3.UP, _random.randf() * TAU) * _random.randf_range(4.0, 9.0)


func _door(building: Building) -> Vector3:
	return building.approach_point(building.global_position + Vector3(0, 0, 20), 0.6)


func _walk(walker: Walker, to: Vector3) -> void:
	walker.path = _game.navigation.find_path(walker.at, to, walker.home.owner_id)
	walker.next = 1


func _step(walker: Walker, distance: float) -> void:
	var goal := walker.path[walker.next]
	var offset := Vector2(goal.x - walker.at.x, goal.z - walker.at.z)
	if offset.length() <= distance:
		walker.next += 1
		return
	var step := offset.normalized() * distance
	walker.yaw = lerp_angle(walker.yaw, atan2(-step.x, -step.y), 0.3)
	var at := walker.at + Vector3(step.x, 0, step.y)
	walker.at = Vector3(at.x, _game.terrain.height_at(at.x, at.z), at.z)
