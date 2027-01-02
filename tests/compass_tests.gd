extends MatchTest
## The compass, waypoints, the map page and the sprint.


func test_a_sprint_outruns_a_march() -> void:
	await _clear()
	var unit := await _led(Vector3(0, 0, 0))
	var walked := await _pace(unit, false)
	await _ticks(20)
	var ran := await _pace(unit, true)
	_check(ran > walked * 1.9, "much faster than walking, %.1f to %.1f m" % [ran, walked])
	_check(unit.led().is_sprinting(), "and it says so")
	game.characters.of(0).stamina = 0.5
	for i in 40:
		_go(unit, true)
		await _ticks(1)
	_check(not unit.led().is_sprinting(), "not without breath")


func test_a_tap_keeps_one_sprinting() -> void:
	await _clear()
	await _led(Vector3(0, 0, 0))
	Input.action_press(&"cam_up")
	Input.action_press(&"captain_run")
	await _ticks(3)
	Input.action_release(&"captain_run")
	await _ticks(5)
	_check(controller.captain.sprints(), "after a tap")
	Input.action_release(&"cam_up")
	await _ticks(5)
	_check(not controller.captain.sprints(), "until one stops")


func test_waypoints_come_and_go() -> void:
	await _clear()
	var unit := await _led(Vector3(0, 0, 0))
	_check(game.landmarks.toggle(Vector3(30, 0, 0)), "one is put down")
	_check(not game.landmarks.toggle(Vector3(33, 0, 1)) and game.landmarks.waypoints.is_empty(), "and taken away close by")
	for i in Landmarks.MOST + 2:
		game.landmarks.toggle(Vector3(40, 0, -60 + i * 20))
	_check(game.landmarks.waypoints.size() == Landmarks.MOST, "only so many")
	var state := game.landmarks.save_state()
	game.landmarks.load_state([])
	game.landmarks.load_state(state)
	_check(game.landmarks.waypoints.size() == Landmarks.MOST, "they are saved")
	game.landmarks.load_state([unit.global_position + Vector3(2, 0, 2)])
	await _ticks(Landmarks.INTERVAL * 2)
	_check(game.landmarks.waypoints.is_empty(), "one that is reached is gone")
	controller.captain.yaw = 0.0
	controller.captain.pitch = -0.3
	await _ticks(3)
	await get_tree().process_frame
	_press(&"captain_waypoint")
	await _ticks(2)
	_check(game.landmarks.waypoints.size() == 1 and game.landmarks.waypoints[0].z < unit.global_position.z - 2.0, "one where one looks")
	_press(&"captain_waypoint")
	await _ticks(2)
	_check(game.landmarks.waypoints.is_empty(), "looking at it again takes it away")


func test_the_compass_knows_the_kingdom() -> void:
	await _clear()
	game._place_finished(&"keep", 0, Vector3(40, 0, 0))
	await _led(Vector3(0, 0, 0))
	var compass: Compass = game.find_children("*", "Compass", true, false)[0]
	controller.captain.yaw = -PI / 2
	compass._wait = 0.0
	await get_tree().process_frame
	await get_tree().process_frame
	_check(compass.visible, "it is there in person")
	var seen := compass.looked_at()
	_check(seen != null and seen.kind == Landmarks.Kind.KEEP and seen.at.distance_to(Vector3(40, seen.at.y, 0)) < 4.0, "one's keep is where one looks")
	controller.captain.let_go()
	await _ticks(3)
	await get_tree().process_frame
	_check(not compass.visible, "and not from above")


func _led(at: Vector3) -> Unit:
	var unit: Unit = game.entities.spawn_unit(game.get_unit_data(&"soldier"), 0, at)
	await _ticks(2)
	controller.captain.take_over(unit)
	await _ticks(6)
	return unit


func _go(unit: Unit, runs: bool) -> void:
	game.commands.submit(SteerCommand.new(0, unit.entity_id, Vector3.FORWARD, 0.0, runs, false))


func _pace(unit: Unit, runs: bool) -> float:
	var from := unit.global_position
	for i in 45:
		_go(unit, runs)
		await _ticks(1)
	return unit.global_position.distance_to(from)


func _press(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	controller.captain._control(event)
