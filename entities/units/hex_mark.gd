class_name HexMark
extends Node3D
## Shards in the colour of a [Hex] that circle a squad for as long as it is cursed. Only for looks.

const SHARDS := 7
const HEIGHT := 1.3
const TURNS := 1.6

var _shards := MultiMeshInstance3D.new()
var _time := 0.0
var _reach := 1.0


func _init() -> void:
	var shard := PrismMesh.new()
	shard.size = Vector3(0.17, 0.55, 0.06)
	_shards.multimesh = MultiMesh.new()
	_shards.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_shards.multimesh.mesh = shard
	_shards.multimesh.instance_count = SHARDS
	_shards.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shards.custom_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 5, 8))
	add_child(_shards)


func show_hex(hex: Hex, radius: float) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(hex.color, 0.85)
	_shards.material_override = material
	_reach = radius + 0.55
	_process(0.0)


func _process(delta: float) -> void:
	_time += delta
	for i in SHARDS:
		var turn := _time * TURNS + TAU * i / SHARDS
		var at := Vector3(_reach, HEIGHT + 0.35 * sin(_time * 2.3 + i * 1.9), 0).rotated(Vector3.UP, turn)
		_shards.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, turn).rotated(Vector3.UP, 0.4), at))
