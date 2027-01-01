extends MatchTest
## What is heard, as far as that can be told without ears.


func test_every_sound_exists() -> void:
	var attacks: Array[AttackData] = []
	for folder: String in ["units", "technologies", "buildings"]:
		for file in ResourceLoader.list_directory("res://data/%s" % folder):
			attacks.append(load("res://data/%s/%s" % [folder, file]).attack)
	for attack in attacks:
		if attack:
			_check(Audio.has(attack.launch_sound) and Audio.has(attack.hit_sound),
					"%s and %s exist" % [attack.launch_sound, attack.hit_sound])
	for sound: StringName in Soundscape.WORK_SOUNDS.values() + [&"hammer", &"fall", &"collapse", &"crash", &"door", &"coins", &"howl",
			&"bell", &"horn", &"victory", &"defeat", &"select", &"order", &"place", &"finished", &"growl", &"notice", &"click", &"shriek", &"whisper", &"creak", &"raven"]:
		_check(Audio.has(sound), "%s exists" % sound)
	for piece: String in ["menu", "day", "night", "battle", "day_air", "night_air", "dread_air", "water"]:
		_check(ResourceLoader.exists(Audio.FOLDER + piece + ".ogg"), "%s exists" % piece)


func test_a_battle_is_heard() -> void:
	await _clear()
	_look_at(Vector3(0, 0, 10))
	for i in 4:
		game.entities.spawn_unit(game.soldier, 0, Vector3(i * 1.5, 0, 12))
		game.entities.spawn_unit(game.archer, 0, Vector3(i * 1.5, 0, 14))
		game.entities.spawn_unit(game.soldier, 1, Vector3(i * 1.5, 0, 6))
	Audio.asked.clear()
	await _until(func() -> bool: return Audio.asked.has(&"fall"), 60.0)
	for sound: StringName in [&"blade", &"bow", &"arrow_hit", &"fall"]:
		_check(Audio.asked.has(sound), "heard: %s" % sound)
	_check(Audio.music == &"battle", "music for a battle")
	_check(not Audio.asked.has(&"horn"), "no alarm for what one is looking at")


func test_alarm_for_what_is_out_of_view() -> void:
	await _clear()
	_look_at(Vector3(0, 0, 45))
	var victim := game.entities.spawn_unit(game.soldier, 0, Vector3(0, 0, -10))
	var near := game.entities.spawn_unit(game.soldier, 0, Vector3(0, 0, 45))
	var places: Array[Vector3] = []
	game.alarm.raised.connect(func(at: Vector3) -> void: places.append(at))
	var attack := game.soldier.attack
	game.combat.hit(attack, 0, near.health, 0.1)
	_check(places.is_empty(), "not for what is in view")
	for i in 5:
		game.combat.hit(attack, 0, victim.health, 0.1)
		await _ticks(10)
	_check(places.size() == 1, "one alarm for one attack (%d)" % places.size())
	_check(places and _flat_distance(places[0], victim.global_position) < 1.0, "it says where")
	game.time_played += Alarm.QUIET + 1.0
	game.combat.hit(attack, 0, victim.health, 0.1)
	_check(places.size() == 2, "another one after some peace")


func test_music_follows_the_hour() -> void:
	await _clear()
	await _ticks(20)
	_check(Audio.music == &"day", "by day")
	game.time_played = DayNight.DAY_LENGTH * 16.0 / 24.0
	Audio.asked.clear()
	await _ticks(20)
	_check(Audio.music == &"night", "by night")
	_check(Audio.asked.has(&"howl"), "something howls at nightfall")


func _look_at(point: Vector3) -> void:
	var rig: CameraRig = game.get_node("CameraRig")
	rig.edge_scroll = false
	rig.look_at_point(point)
