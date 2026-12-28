extends Match
## Test map: a small army against an enemy camp to the north.
## F2 sends an enemy wave, F3 restarts.

const CAMP := Vector3(-12, 0, -40)

@export var worker: UnitData
@export var soldier: UnitData
@export var archer: UnitData
@export var rider: UnitData


func _ready() -> void:
	super()
	_place_finished(&"keep", 0, Vector3(0, 0, 22))
	_spawn_row(worker, 0, Vector3(0, 0, 6), 3)
	_spawn_row(soldier, 0, Vector3(0, 0, 10), 6)
	_spawn_row(archer, 0, Vector3(0, 0, 12), 6)
	_spawn_row(rider, 0, Vector3(0, 0, 14.5), 4)

	_spawn_row(soldier, 1, CAMP + Vector3(0, 0, 5), 5)
	_spawn_row(archer, 1, CAMP + Vector3(0, 0, 3), 4)
	_spawn_row(rider, 1, CAMP + Vector3(0, 0, 7), 3)
	_place_finished(&"barracks", 1, CAMP + Vector3(0, 0, -3))
	_place_finished(&"watchtower", 1, CAMP + Vector3(7, 0, 4))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"sandbox_restart"):
		get_tree().reload_current_scene()
	elif event.is_action_pressed(&"sandbox_wave"):
		var wave := PackedInt32Array()
		for data: UnitData in [soldier, archer, rider]:
			var row := _spawn_row(data, 1, CAMP + Vector3(0, 0, 6 + wave.size() / 2.0), 4)
			wave.append_array(row)
		commands.submit(MoveCommand.new(1, wave, Vector3(0, 0, 8), false, true))


func _spawn_row(data: UnitData, owner_id: int, center: Vector3, count: int) -> PackedInt32Array:
	var ids := PackedInt32Array()
	for i in count:
		var at := center + Vector3((i - (count - 1) / 2.0) * 2.0, 0, 0)
		ids.append(entities.spawn_unit(data, owner_id, at).entity_id)
	return ids


func _place_finished(id: StringName, owner_id: int, at: Vector3) -> void:
	var data := get_building_data(id)
	var cells := placement.cells_at(data, at, 0)
	var building := entities.spawn_building(data, owner_id, cells.position, 0)
	building.add_work(data.build_time)
