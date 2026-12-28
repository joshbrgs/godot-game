class_name BuildingSighting
extends RefCounted
## What a player remembers of an enemy building. It may be out of date.

var entity_id: int
var owner_id: int
var data: BuildingData
var position: Vector3
var footprint: Rect2


static func of(building: Building) -> BuildingSighting:
	var sighting := BuildingSighting.new()
	sighting.entity_id = building.entity_id
	sighting.owner_id = building.owner_id
	sighting.data = building.data
	sighting.position = building.global_position
	sighting.footprint = building.footprint
	return sighting


## Distance from the footprint edge; zero inside.
func distance_to(point: Vector3) -> float:
	var flat := Vector2(point.x, point.z)
	return flat.distance_to(flat.clamp(footprint.position, footprint.end))


func save_state() -> Array:
	return [entity_id, owner_id, data.id, position, footprint]


static func from_state(state: Array, game: Match) -> BuildingSighting:
	var sighting := BuildingSighting.new()
	sighting.entity_id = state[0]
	sighting.owner_id = state[1]
	sighting.data = game.get_building_data(state[2])
	sighting.position = state[3]
	sighting.footprint = state[4]
	return sighting
