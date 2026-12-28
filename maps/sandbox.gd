extends Match
## The valley map. Either a sandbox with ready-made armies and a passive enemy camp, used
## for tinkering and tests, or a skirmish with equal starts (see skirmish.tscn).
## F2 sends an enemy wave in the sandbox; F3 or Start restarts.

## Players know the land this close to their first keep: two gold veins and a ley line each.
const HOME_RADIUS := 42.0
const CAMP := Vector3(-12, 0, -40)

@export var skirmish := false
@export var worker: UnitData
@export var soldier: UnitData
@export var archer: UnitData
@export var rider: UnitData


func _ready() -> void:
	super()
	if skirmish:
		_start_base(0, Vector3(0, 0, 22), Vector3.FORWARD)
		_start_base(1, Vector3(-24, 0, -44), Vector3.BACK)
	else:
		_start_sandbox()
	fog.update_all()


func _start_base(owner_id: int, keep: Vector3, front: Vector3) -> void:
	fog.explore(owner_id, keep, HOME_RADIUS)
	_place_finished(&"keep", owner_id, keep)
	_spawn_row(worker, owner_id, keep + front * 6.0, 4)
	_spawn_row(soldier, owner_id, keep + front * 9.0, 3)
	_spawn_row(archer, owner_id, keep + front * 8.0 + Vector3(9, 0, 0), 2)


func _start_sandbox() -> void:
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
	if event.is_action_pressed(&"restart"):
		get_tree().reload_current_scene()
	elif event.is_action_pressed(&"sandbox_wave") and not skirmish:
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
