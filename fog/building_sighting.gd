class_name BuildingSighting
extends RefCounted
## What a player remembers of an enemy building. It may be out of date.

var entity_id: int
var owner_id: int
var data: BuildingData
var position: Vector3
var footprint: Rect2


func _init(building: Building) -> void:
	entity_id = building.entity_id
	owner_id = building.owner_id
	data = building.data
	position = building.global_position
	footprint = building.footprint


## Distance from the footprint edge; zero inside.
func distance_to(point: Vector3) -> float:
	var flat := Vector2(point.x, point.z)
	return flat.distance_to(flat.clamp(footprint.position, footprint.end))
