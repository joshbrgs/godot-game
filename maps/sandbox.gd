extends Match
## The valley map. Either a sandbox with ready-made armies and a passive enemy camp, used
## for tinkering and tests, or a skirmish with equal starts (see skirmish.tscn).
## F2 sends an enemy wave in the sandbox.

const CAMP := Vector3(-12, 0, -40)

@export var skirmish := false
## Adds siege engines to the sandbox (siege_sandbox.tscn), for looking at them and their models.
@export var siege := false


func _ready() -> void:
	super()
	if _load_pending():
		return
	if skirmish:
		_start_journey(0, Vector3(0, 0, 22), Vector3.FORWARD)
		_start_journey(1, Vector3(-24, 0, -44), Vector3.BACK)
	else:
		_start_sandbox()
	fog.update_all()


func _choose_factions() -> Array[StringName]:
	return MatchSettings.current.draw_factions(player_count) if skirmish else super()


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
	if siege:
		_spawn_row(get_unit_data(&"ram"), 0, Vector3(9, 0, 12), 2)
		_spawn_row(get_unit_data(&"catapult"), 0, Vector3(9, 0, 16), 1)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"sandbox_wave") and not skirmish:
		var wave := PackedInt32Array()
		for data: UnitData in [soldier, archer, rider]:
			var row := _spawn_row(data, 1, CAMP + Vector3(0, 0, 6 + wave.size() / 2.0), 4)
			wave.append_array(row)
		commands.submit(MoveCommand.new(1, wave, Vector3(0, 0, 8), false, true))
