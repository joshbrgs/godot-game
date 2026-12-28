class_name UnitData
extends Resource

@export var id: StringName
@export var display_name: String
@export var scene: PackedScene
@export var speed := 5.0
@export var radius := 0.5
## Seconds of construction contributed per second. Zero means it cannot build.
@export var build_power := 0.0


func can_build() -> bool:
	return build_power > 0.0
