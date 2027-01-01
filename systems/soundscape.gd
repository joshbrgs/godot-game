class_name Soundscape
extends Node
## What the local player hears of a match. Follows the other systems, which know nothing about it.

## How far around the point the camera looks at one hears people at work, in metres.
const EARSHOT := 30.0
const LISTEN_INTERVAL := 8
## Ticks between looking for water, and how far.
const WATER_INTERVAL := 15
const WATER_RADII: PackedFloat32Array = [4.0, 10.0, 18.0]
## Chance per listening that somebody at work is heard, or a creature.
const WORK_CHANCE := 0.75
const GROWL_CHANCE := 0.05
## This many units in the middle of a fight make a battle, and the music stays for so many seconds.
const BATTLE := 4
const BATTLE_LASTS := 14.0
## Otherwise a piece plays for so many seconds when the match starts, and as night falls or day breaks. Then it is quiet.
const TUNE_LASTS := 75.0

## What one hears in the dark every now and then, from somewhere out there, and where the vampires live even by day:
## seconds between two, and how far away they seem to be.
const IN_THE_DARK: Array[StringName] = [&"howl", &"shriek", &"creak", &"raven", &"howl", &"creak"]
const IN_THE_GLOOM: Array[StringName] = [&"whisper", &"creak", &"raven", &"whisper", &"shriek"]
const EERIE := Vector2(16.0, 42.0)
const EERIE_FROM := Vector2(18.0, 42.0)

const WORK_SOUNDS: Dictionary[Account.Kind, StringName] = {Account.Kind.WOOD: &"chop", Account.Kind.ORE: &"pick"}

var _game: Match
var _rig: CameraRig
## Nothing is heard of what is there when the match begins.
var _started := false
var _over := false
var _battle_until := -INF
var _tune := &""
var _tune_until := -INF
var _next_eerie := 20.0


func setup(game: Match, rig: CameraRig) -> void:
	_game = game
	_rig = rig
	game.combat.launched.connect(func(attack: AttackData, at: Vector3) -> void: _play(attack.launch_sound, at, -4.0))
	game.combat.landed.connect(_on_landed)
	game.combat.ability_used.connect(func(unit: Unit, ability: Ability) -> void: _play(ability.sound, unit.global_position))
	game.tomes.read.connect(func(player_id: int, _spell: Ability) -> void:
		if player_id == Match.LOCAL_PLAYER:
			Audio.play(&"finished"))
	game.entities.unit_added.connect(_on_unit_added)
	game.entities.unit_lost.connect(func(unit: Unit) -> void: _play(&"crash" if unit.data.is_boat else &"fall", unit.global_position))
	game.entities.building_added.connect(_on_building_added)
	game.entities.building_lost.connect(func(building: Building) -> void:
		_play(&"crash" if building.data.is_line() else &"collapse", building.global_position, 2.0))
	game.lords.breached.connect(func(keep: Building) -> void:
		_play(&"collapse", keep.global_position, 2.0)
		if keep.owner_id == Match.LOCAL_PLAYER:
			Audio.play(&"horn"))
	game.economy.paid.connect(func(player_id: int) -> void:
		if player_id == Match.LOCAL_PLAYER:
			Audio.play(&"coins", -6.0))
	game.day_night.night_fell.connect(Audio.play.bind(&"howl", -5.0))
	game.day_night.day_broke.connect(Audio.play.bind(&"bell", -3.0))
	game.alarm.raised.connect(func(_at: Vector3) -> void: Audio.play(&"horn"))
	EventBus.match_ended.connect(_on_match_ended)
	EventBus.selection_changed.connect(func(selected: Array[Selectable]) -> void:
		if selected:
			Audio.play(&"select"))


func _exit_tree() -> void:
	Audio.stop_surroundings()


func _physics_process(_delta: float) -> void:
	_started = true
	var tick := Engine.get_physics_frames()
	if tick % LISTEN_INTERVAL == 0:
		_listen()
	if tick % WATER_INTERVAL == 0:
		_update_surroundings()


func _play(sound: StringName, at: Vector3, volume_db := 0.0) -> void:
	if _started and sound and _game.fog.can_see(Match.LOCAL_PLAYER, at):
		Audio.play_at(sound, at, volume_db)


func _on_landed(attack: AttackData, _target: Health, at: Vector3) -> void:
	_play(attack.hit_sound, at, -5.0)


func _on_unit_added(unit: Unit) -> void:
	if unit.owner_id == Match.LOCAL_PLAYER:
		_play(&"place", unit.global_position, -14.0)


func _on_building_added(building: Building) -> void:
	if building.owner_id != Match.LOCAL_PLAYER:
		return
	_play(&"place", building.global_position)
	var told := func(_project: Resource = null) -> void:
		if _started:
			Audio.play(&"finished", -4.0)
	building.upgrader.upgraded.connect(told)
	if not building.data.is_line() and not building.data.is_road and not building.data.is_bridge:
		building.completed.connect(told)


func _on_match_ended(winner: int) -> void:
	_over = true
	Audio.play_music(&"")
	Audio.play(&"victory" if winner == Match.LOCAL_PLAYER else &"defeat")


## Picks one of those at work or growling nearby, and decides on the music.
func _listen() -> void:
	var workers: Array[Unit] = []
	var creatures: Array[Unit] = []
	var fighting := 0
	var involved := false
	for unit in _game.combat.units_near(_rig.position, EARSHOT):
		if not unit.visible:
			continue
		if unit.attacker.is_striking():
			fighting += 1
			involved = involved or unit.owner_id == Match.LOCAL_PLAYER
		elif unit.is_working():
			workers.append(unit)
		if unit.data in _game.night_raids.creatures:
			creatures.append(unit)
	if workers and randf() < WORK_CHANCE:
		var worker: Unit = workers.pick_random()
		var sound: StringName = &"hammer" if worker.order.state == &"Build" else WORK_SOUNDS.get(worker.order.kind, &"")
		_play(sound, worker.global_position, -9.0)
	if creatures and randf() < GROWL_CHANCE:
		_play(&"growl", (creatures.pick_random() as Unit).global_position)
	if fighting >= BATTLE and involved:
		_battle_until = _game.time_played + BATTLE_LASTS
	if not _over:
		Audio.play_music(music())
	_haunt()


## Nothing is there. Mostly.
func _haunt() -> void:
	var at := _rig.position
	if _game.time_played < _next_eerie or _game.terrain.is_indoors(at.x):
		return
	var gloom := _game.dark_lands.gloom_at(at)
	_next_eerie = _game.time_played + randf_range(EERIE.x, EERIE.y) * lerpf(1.0, 0.5, gloom)
	if gloom < 0.3 and _game.day_night.darkness() < 0.8:
		return
	var sound: StringName = (IN_THE_GLOOM if gloom > 0.3 else IN_THE_DARK).pick_random()
	var near := 5.0 if sound == &"whisper" else randf_range(EERIE_FROM.x, EERIE_FROM.y)
	Audio.play_at(sound, at + Vector3.BACK.rotated(Vector3.UP, randf() * TAU) * near, -6.0)


## What suits the moment.
func music() -> StringName:
	if _game.time_played < _battle_until:
		return &"battle"
	var tune := &"night" if _game.day_night.darkness() > 0.5 else &"day"
	if tune != _tune:
		_tune = tune
		_tune_until = _game.time_played + TUNE_LASTS
	return tune if Settings.constant_music > 0 or _game.time_played < _tune_until else &""


func _update_surroundings() -> void:
	var dark := _game.day_night.darkness()
	if _game.terrain.is_indoors(_rig.position.x):
		for outdoors: StringName in [&"day_air", &"night_air", &"dread_air", &"water"]:
			Audio.set_surroundings(outdoors, 0.0)
		Audio.set_surroundings(&"fire", 0.45)
		return
	var gloom := _game.dark_lands.gloom_at(_rig.position)
	Audio.set_surroundings(&"day_air", (1.0 - dark) * (1.0 - gloom))
	Audio.set_surroundings(&"night_air", dark * (1.0 - gloom * 0.6))
	Audio.set_surroundings(&"dread_air", gloom)
	# Fainter from high above.
	var height := clampf(_rig.camera.position.length() / 60.0, 0.0, 1.0)
	Audio.set_surroundings(&"water", _water_near(_rig.position) * lerpf(1.0, 0.25, height))
	Audio.set_surroundings(&"fire", _fire_near(_rig.position) * lerpf(1.0, 0.35, height))


## From 0 to 1, for all that burns.
func _fire_near(point: Vector3) -> float:
	var found := 0.0
	for building in _game.entities.all_buildings():
		if building.fire.visible:
			found += maxf(1.0 - building.distance_to(point) / EARSHOT, 0.0) * 0.6
	return minf(found, 1.0)


## From 0 to 1.
func _water_near(point: Vector3) -> float:
	var found := 0.0
	for radius in WATER_RADII:
		for i in 8:
			var at := Vector2(point.x, point.z) + Vector2.from_angle(TAU * i / 8) * radius
			if _game.terrain.is_water(at.x, at.y):
				found += 1.0 / (8 * WATER_RADII.size())
	return minf(found * 2.0, 1.0)
