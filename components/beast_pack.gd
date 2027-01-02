class_name BeastPack
extends Node3D
## The beasts of a [Squad] on their bones, drawn instead of its blocks while the camera is near, as [RiggedSquad] does it for
## people. They stand wherever the squad puts each of them, and it tells every [BeastBody] what it is doing.

## Metres from the camera within which packs have bones, and those alone, who are larger.
const NEAR := 34.0
const NEAR_ALONE := 64.0
const LEAVES := 6.0

## Drawn whatever the distance; for tests and pictures.
var forced := false

var _squad: Squad
var _data: UnitData
var _model: StringName
var _material: Material
var _bodies: Array[BeastBody] = []
var _shown := false
var _hidden := false
var _last: Array[Vector3] = []
var _turned := PackedFloat32Array()
## How far whoever strikes has the weapon up; see [method raise].
var _raised := 0.0
var _raises := -1


func setup(squad: Squad, data: UnitData, material: Material) -> void:
	_squad = squad
	_data = data
	_model = BeastPack.model_of(data)
	_material = material
	_last.resize(squad.size)
	_last.fill(Vector3.INF)
	_turned.resize(squad.size)


## The bones a unit has, by the name of its model, or empty.
static func model_of(data: UnitData) -> StringName:
	var name := StringName(data.body_mesh.resource_path.get_file().get_basename()) if data.body_mesh else &""
	return name if BeastBones.has(name) else &""


func is_shown() -> bool:
	return _shown


func body(index: int) -> BeastBody:
	return _bodies[index] if index < _bodies.size() else null


func raise(value: float, index: int) -> void:
	_raised = value
	_raises = index


func flinch(index: int, strength: float, way: Vector3) -> void:
	if index >= 0 and index < _bodies.size():
		_bodies[index].flinch(strength, way)


func gesture(what: StringName, seconds: float) -> void:
	for each in _bodies:
		each.gesture(what, seconds)


func show_hidden(value: bool) -> void:
	_hidden = value
	for each in _bodies:
		each.show_hidden(value)


## One of them, as it stands right now, to fall down.
func corpse(index: int) -> Node3D:
	if not _shown or index >= _bodies.size():
		return null
	var fallen := _make(index)
	fallen.copy(_bodies[index])
	fallen.scale = _bodies[index].scale
	fallen.size = _bodies[index].size
	fallen.die()
	var holder := Node3D.new()
	holder.add_child(fallen)
	holder.set_meta(&"falls_itself", true)
	return holder


func _make(index: int) -> BeastBody:
	var made := BeastBody.new()
	made.setup(_model, _material, int(_squad.get_instance_id()) + index * 77)
	return made


func _process(delta: float) -> void:
	var wanted := _is_wanted()
	if wanted != _shown:
		_shown = wanted
		if _bodies.is_empty():
			for i in _squad.size:
				_bodies.append(_make(i))
				_bodies[i].show_hidden(_hidden)
				add_child(_bodies[i])
		visible = wanted
		_squad.show_blocks(not wanted)
	if _shown:
		for i in _bodies.size():
			_move(i, delta)


func _is_wanted() -> bool:
	if not _squad.can_be_rigged():
		return false
	if forced:
		return true
	var camera := get_viewport().get_camera_3d()
	if camera == null or not _squad.is_visible_in_tree():
		return false
	return camera.global_position.distance_to((_squad.get_parent() as Node3D).global_position) < (NEAR_ALONE if _squad.size == 1 else NEAR) + (LEAVES if _shown else 0.0)


func _move(index: int, delta: float) -> void:
	var one := _bodies[index]
	var placed := _squad.member(index)
	one.size = placed.basis.get_scale().x
	one.visible = index < _squad.alive and one.size > 0.01
	if not one.visible:
		return
	one.transform = placed
	var unit := _squad.get_parent() as Unit
	var company := _squad.company()
	var mate := company.mate(index) if company else null
	var own := _squad.one_of(index)
	one.fighting = mate.doing == Companions.Doing.FIGHT if mate else _squad.is_fighting() or unit != null and unit.attacker.warns and unit.attacker.is_striking()
	one.aloft = unit != null and unit.aloft
	var blow := _raised if index == _raises else 0.0
	if mate:
		blow = clampf(mate.blow / (Companions.WIND_UP * 0.9), 0.0, 1.0) if mate.blow >= 0.0 and mate.blow < Companions.WIND_UP else 0.0
	elif own and own.blow >= 0.0:
		blow = _squad.ranks().raised(index)
	one.winding = maxf(blow, 0.0)
	one.advance(delta)


func _physics_process(delta: float) -> void:
	if not _shown:
		return
	for i in _squad.alive:
		var at := _squad.stands_at(i)
		var facing := _squad.facing(i)
		var turn := facing.get_euler().y
		if _last[i].is_finite():
			var gone := (at - _last[i]) / delta
			gone = (facing.orthonormalized().inverse() * gone) if gone.length() < 40.0 else Vector3.ZERO
			_bodies[i].velocity = _bodies[i].velocity.lerp(gone * Vector3(1, 0, 1), 0.35)
			_bodies[i].turning = lerpf(_bodies[i].turning, clampf(angle_difference(_turned[i], turn) / delta, -6.0, 6.0), 0.3)
		_last[i] = at
		_turned[i] = turn
