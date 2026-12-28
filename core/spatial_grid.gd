class_name SpatialGrid
extends RefCounted
## Buckets units by position, so that "who is near here?" doesn't scan every unit.

const CELL := 8.0
## Units may have moved this far since the last rebuild.
const SLACK := 1.0

var _buckets: Dictionary[Vector2i, Array] = {}


func rebuild(units: Array[Unit]) -> void:
	_buckets.clear()
	for unit in units:
		_buckets.get_or_add(_cell(unit.global_position), []).append(unit.entity_id)


## Ids of units that may be within [param radius]. Callers check the exact distance.
func query(center: Vector3, radius: float) -> PackedInt32Array:
	var reach := Vector3.ONE * (radius + SLACK)
	var from := _cell(center - reach)
	var to := _cell(center + reach)
	var result := PackedInt32Array()
	for y in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			var bucket: Array = _buckets.get(Vector2i(x, y), [])
			for id: int in bucket:
				result.append(id)
	return result


func _cell(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / CELL), floori(point.z / CELL))
