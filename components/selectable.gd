class_name Selectable
extends MeshInstance3D
## Makes its parent selectable and draws the selection ring.

var entity: Node3D
var entity_id: int
var owner_id: int
## Entities sharing a type are picked up together by double-click.
var type_id: StringName


func setup(p_entity: Node3D, p_entity_id: int, p_owner_id: int, p_type_id: StringName, radius: float) -> void:
	entity = p_entity
	entity_id = p_entity_id
	owner_id = p_owner_id
	type_id = p_type_id
	var ring := TorusMesh.new()
	ring.inner_radius = radius
	ring.outer_radius = radius + 0.15
	ring.rings = 24
	ring.ring_segments = 4
	mesh = ring
	set_selected(false)


func set_selected(selected: bool) -> void:
	visible = selected
