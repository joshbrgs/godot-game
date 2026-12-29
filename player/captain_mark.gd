class_name CaptainMark
extends Node3D
## Shows from above which squad is one's own: a gold crest over its leader and a broken ring on the ground.

const CREST := preload("res://art/icons/symbols/captain.svg")
const COLOR := Color("ffcf5a")
const DASHES := 6
## Turns of the ring in a second.
const TURN := 0.06

var _controller: PlayerController
var _crest := Sprite3D.new()
var _ring := MeshInstance3D.new()
var _shown_for := 0


func setup(controller: PlayerController) -> void:
	_controller = controller
	_crest.texture = CREST
	_crest.pixel_size = 0.028
	_crest.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_crest.no_depth_test = true
	_crest.render_priority = 12
	_crest.shaded = false
	add_child(_crest)
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.albedo_color = COLOR
	_ring.material_override = look
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	hide()


func _process(delta: float) -> void:
	var unit := _controller.captain.own()
	visible = unit != null and unit.visible and not _controller.captain.is_active()
	if not visible:
		return
	if _shown_for != unit.entity_id:
		_shown_for = unit.entity_id
		_ring.mesh = _dashes(unit.data.radius + 0.75)
	global_position = unit.get_global_transform_interpolated().origin
	_crest.position.y = unit.eye_height() + 2.3
	_ring.position.y = 0.14
	_ring.rotation.y = fmod(_ring.rotation.y + TAU * TURN * delta, TAU)


static func _dashes(radius: float) -> Mesh:
	const STEPS := 6
	const WIDTH := 0.16
	var points := PackedVector3Array()
	for dash in DASHES:
		for step in STEPS:
			var corners: Array[Vector3] = []
			for part: float in [step, step + 1]:
				var way := Vector3.FORWARD.rotated(Vector3.UP, -TAU * (dash + part / STEPS * 0.62) / DASHES)
				corners.append(way * radius)
				corners.append(way * (radius + WIDTH))
			points.append_array([corners[0], corners[1], corners[3], corners[0], corners[3], corners[2]])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
