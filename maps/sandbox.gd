extends Match
## Test map: a few units per side to play with.

@export var worker: UnitData
@export var soldier: UnitData


func _ready() -> void:
	super()
	for i in 3:
		entities.spawn_unit(worker, 0, Vector3(i * 2 - 2, 0, 6))
	for i in 12:
		entities.spawn_unit(soldier, 0, Vector3((i % 6) * 2 - 5, 0, 10 + i / 6 * 2))
	for i in 4:
		entities.spawn_unit(soldier, 1, Vector3(i * 2 - 3, 0, -14))
