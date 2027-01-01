extends MatchTest
## Looking over the captain's shoulder: the camera, where one aims, and what one's body does.


func start_match() -> void:
	await super()
	await _clear()
	Settings.over_shoulder = 1


func end_match() -> void:
	Settings.over_shoulder = 1
	await super()


func _become(id: StringName, at := Vector3(0, 0, 10)) -> Unit:
	var unit := game.entities.spawn_unit(load("res://data/units/%s.tres" % id) as UnitData, 0, at)
	unit.stance = Unit.Stance.HOLD
	await _ticks(2)
	controller.captain.take_over(unit)
	unit.squad.rig().forced = true
	await _ticks(30)
	return controller.captain.unit()


## Until they put up the weapon that they have just taken in hand.
func _at_ease() -> void:
	await _ticks(roundi(Captain.READY * Engine.physics_ticks_per_second) + 30)


func test_one_sees_oneself_from_behind() -> void:
	var unit := await _become(&"soldier")
	var captain := controller.captain
	var back := captain.camera.global_position - captain.global_position
	_check(back.z > 1.5 and back.x > 0.2, "the camera is behind the right shoulder: %v" % back)
	_check(not unit.squad.is_first_hidden(), "one's body is there")
	_check(captain._hand.layers == Captain.UNSEEN_LAYER, "and no hands hang in the air")
	Settings.change(&"over_shoulder", 0)
	await _ticks(4)
	_check(captain.camera.position.length() < 0.01 and unit.squad.is_first_hidden() and captain._hand.layers == 1, "or one looks through their eyes")
	Settings.change(&"over_shoulder", 1)
	await _ticks(25)
	captain.let_go()
	await _ticks(3)
	_check(not unit.squad.is_first_hidden() and unit.squad.rig().led_pose().amount == 0.0, "and lets go of them as they were")


func test_nothing_gets_between_the_camera_and_the_captain() -> void:
	await _become(&"soldier")
	var captain := controller.captain
	captain.yaw = 0.0
	captain.pitch = 0.9 # Looking up, so that the camera would be in the ground.
	await _ticks(20)
	var at := captain.camera.global_position
	_check(at.y > game.terrain.height_at(at.x, at.z) + 0.1, "above the ground: %.2f" % (at.y - game.terrain.height_at(at.x, at.z)))
	captain.pitch = 0.0
	await _ticks(20)
	var free := captain._boom
	var wall := game.entities.spawn_building(load("res://data/buildings/wall.tres") as BuildingData, 0, Vector2i(((Vector2(captain._place.x, captain._place.z) + Vector2(0, 2.4)) / PlacementSystem.CELL).floor()), 0)
	await _ticks(8)
	_check(captain._boom < free - 0.5 and not captain._is_in_the_way(captain.camera.global_position), "in front of a wall at one's back: %.2f of %.2f" % [captain._boom, free])
	game.entities.remove(wall.entity_id)
	await _ticks(40)
	_check(captain._boom > free - 0.1, "and back again")


func test_one_aims_at_what_is_in_the_middle_of_the_view() -> void:
	var unit := await _become(&"archer")
	var captain := controller.captain
	var enemy := game.entities.spawn_unit(load("res://data/units/troll.tres") as UnitData, 1, unit.global_position + Vector3(0, 0, -12))
	enemy.stance = Unit.Stance.HOLD
	await _ticks(2)
	var chest := enemy.global_position + Vector3.UP * 1.1
	for i in 12: # The camera moves along as it turns.
		var way := (chest - captain.camera.global_position).normalized()
		captain.yaw = atan2(-way.x, -way.z)
		captain.pitch = asin(way.y)
		await _ticks(2)
	var aimed := Basis.from_euler(Vector3(captain._aim.y, captain._aim.x, 0)) * Vector3.FORWARD
	var eyes := unit.led().muzzle()
	var nearest := Geometry3D.get_closest_point_to_segment(chest, eyes, eyes + aimed * 30.0)
	_check(nearest.distance_to(chest) < 0.45, "from their eyes to where the camera looks, %.2f m off" % nearest.distance_to(chest))
	var straight := Basis.from_euler(Vector3(captain.pitch, captain.yaw, 0)) * Vector3.FORWARD
	_check(aimed.angle_to(straight) > 0.02, "which is not the same way: %.3f" % aimed.angle_to(straight))


func test_ones_body_does_what_ones_hands_do() -> void:
	var unit := await _become(&"soldier")
	var captain := controller.captain
	var rig := unit.squad.rig()
	await _at_ease()
	_check(rig.led_pose().amount == 0.0, "at ease while nothing happens")
	Input.action_press(&"captain_strike")
	await _ticks(25)
	_check(rig.led_pose().amount > 0.95, "ready once one draws")
	var skeleton := rig.first().find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var wanted := rig.led_pose().hands[false].origin
	var shoulder := skeleton.get_bone_global_rest(skeleton.find_bone(&"upperarm_r")).origin
	_check(wanted.y > shoulder.y - 0.15 and wanted.x < 0.0, "the weapon drawn back, high on the right: %v" % wanted)
	Input.action_release(&"captain_strike")
	await _ticks(30)
	Input.action_press(&"captain_guard")
	await _ticks(20)
	_check(rig.shield_lift(0) > 0.9, "the shield up")
	Input.action_release(&"captain_guard")
	await _ticks(roundi(Captain.READY * Engine.physics_ticks_per_second) + 20)
	_check(rig.led_pose().amount < 0.05 and rig.shield_lift(0) < 0.1, "and down again after a while")


func test_one_turns_where_one_goes() -> void:
	var unit := await _become(&"soldier")
	var captain := controller.captain
	captain.yaw = 0.0
	await _at_ease()
	Input.action_press(&"cam_down")
	await _ticks(25)
	Input.action_release(&"cam_down")
	_check(absf(angle_difference(captain._facing, PI)) < 0.5, "towards the camera, %.2f" % captain._facing)
	_check(absf(angle_difference(unit.rotation.y, 0.0)) < 0.4, "though to the game they still face ahead")
	await _ticks(20)
	var before := captain._facing
	captain.yaw = 1.2
	await _ticks(20)
	_check(absf(angle_difference(captain._facing, before)) < 0.01, "and one can look around them while they stand")


func test_the_camera_stays_inside() -> void:
	var layout := Interior.SIZES[Interior.INN] / 2.0
	var room := Interior.new()
	room.kind = Interior.INN
	add_child(room)
	_check(room.has_room(Vector3(0, 1.5, 0), 0.2), "there is room in the middle")
	_check(not room.has_room(Vector3(layout.x, 1.5, 0), 0.2) and not room.has_room(Vector3(0, 4, 0), 0.2), "but not in the walls or the roof")
	room.queue_free()
