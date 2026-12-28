class_name RankBadge
extends MeshInstance3D
## Chevrons above an experienced squad, one per rank.

var _squad: Squad


func setup(squad: Squad, height: float) -> void:
	_squad = squad
	position.y = height
	squad.promoted.connect(_refresh)
	_refresh()


func _refresh() -> void:
	visible = _squad.rank > 0
	set_instance_shader_parameter(&"rank", float(_squad.rank))
