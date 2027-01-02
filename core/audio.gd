extends Node
## Autoload. Plays the sounds in art/sounds by name; tools/build_sounds.py makes them. Those that come in
## versions, name_1 and so on, are picked at random. What a match sounds like is up to [Soundscape].

const FOLDER := "res://art/sounds/"
## Sounds in the world at the same time. When there are more, the oldest stops.
const VOICES := 24
const FLAT_VOICES := 6
## The same sound isn't started again within this many milliseconds.
const REPEAT := 55
const MUSIC_FADE := 2.5
const SILENCE := -60.0
## Distance at which sounds in the world are as loud as they were made, and at which they are gone.
const NEAR := 13.0
const FAR := 95.0
## What is heard with every click and order. Only for those who want it, and then not loud.
const CHATTER: Array[StringName] = [&"select", &"order"]
const HUSHED := 8.0

## How often each sound was asked for.
var asked: Dictionary[StringName, int] = {}
## What is playing, or fading in. Empty for silence.
var music := &""

var _streams: Dictionary[StringName, AudioStream] = {}
var _last: Dictionary[StringName, int] = {}
var _voices: Array[AudioStreamPlayer3D] = []
var _flat_voices: Array[AudioStreamPlayer] = []
var _next_voice := 0
var _next_flat := 0
var _tunes: Dictionary[StringName, AudioStreamPlayer] = {}
var _surroundings: Dictionary[StringName, AudioStreamPlayer] = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus: StringName in [&"Music", &"Effects"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	# Many blows at once would otherwise distort.
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	_load_streams()
	for i in VOICES:
		var voice := AudioStreamPlayer3D.new()
		voice.bus = &"Effects"
		voice.unit_size = NEAR
		voice.max_distance = FAR
		voice.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(voice)
		_voices.append(voice)
	for i in FLAT_VOICES:
		var voice := AudioStreamPlayer.new()
		voice.bus = &"Effects"
		add_child(voice)
		_flat_voices.append(voice)
	Settings.changed.connect(_apply_settings)
	_apply_settings()
	EventBus.notice.connect(func(player_id: int, _text: String) -> void:
		# News make a sound once they are shown; see [Notices].
		if player_id == Match.LOCAL_PLAYER and EventBus.weight == EventBus.Weight.REPLY:
			play(&"notice"))
	get_tree().node_added.connect(func(node: Node) -> void:
		if node is BaseButton:
			(node as BaseButton).pressed.connect(play.bind(&"click")))


## For the interface: as loud wherever the camera is.
func play(sound: StringName, volume_db := 0.0) -> void:
	if not _may_start(sound):
		return
	if sound in CHATTER:
		if Settings.chatter == 0:
			return
		volume_db -= HUSHED
	var voice := _flat_voices[_next_flat]
	_next_flat = (_next_flat + 1) % FLAT_VOICES
	voice.stream = _streams[sound]
	voice.volume_db = volume_db
	voice.play()


## Somewhere in the world.
func play_at(sound: StringName, at: Vector3, volume_db := 0.0) -> void:
	var ears := get_viewport().get_camera_3d()
	if ears == null or ears.global_position.distance_to(at) > FAR * 1.5 or not _may_start(sound):
		return
	var voice := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % VOICES
	voice.stream = _streams[sound]
	voice.volume_db = volume_db
	voice.global_position = at
	voice.play()


## Fades over to a piece, or to silence without one.
func play_music(piece: StringName) -> void:
	if piece == music:
		return
	music = piece
	if piece:
		_loop(_tunes, piece, &"Music")


## How loud something in the background is, from 0 to 1. Changes gradually.
func set_surroundings(sound: StringName, loudness: float) -> void:
	if loudness > 0.0 or _surroundings.has(sound):
		_loop(_surroundings, sound, &"Effects").set_meta(&"wanted", loudness)


func stop_surroundings() -> void:
	for sound in _surroundings:
		set_surroundings(sound, 0.0)


func has(sound: StringName) -> bool:
	return _streams.has(sound)


func _process(delta: float) -> void:
	for piece: StringName in _tunes:
		_fade(_tunes[piece], 1.0 if piece == music else 0.0, delta / MUSIC_FADE)
	for sound: StringName in _surroundings:
		_fade(_surroundings[sound], _surroundings[sound].get_meta(&"wanted", 0.0), delta / 2.0)


func _exit_tree() -> void:
	for player: Node in get_children():
		player.call(&"stop")


func _fade(player: AudioStreamPlayer, wanted: float, step: float) -> void:
	var now := move_toward(db_to_linear(player.volume_db) if player.volume_db > SILENCE else 0.0, wanted, step)
	# Only when it changes: with each change the engine frees what its sound thread may still be reading, two
	# frames later. That has crashed tests, whose frames are very short.
	var volume := maxf(linear_to_db(now), SILENCE)
	if not is_equal_approx(volume, player.volume_db):
		player.volume_db = volume
	if now > 0.0 and not player.playing:
		player.play()
	elif now <= 0.0 and player.playing:
		player.stop()


func _loop(players: Dictionary[StringName, AudioStreamPlayer], sound: StringName, bus: StringName) -> AudioStreamPlayer:
	if not players.has(sound):
		var player := AudioStreamPlayer.new()
		var stream: AudioStreamOggVorbis = load(FOLDER + sound + ".ogg")
		stream.loop = true
		player.stream = stream
		player.bus = bus
		player.volume_db = SILENCE
		add_child(player)
		players[sound] = player
	return players[sound]


func _may_start(sound: StringName) -> bool:
	assert(_streams.has(sound), "No such sound: %s" % sound)
	asked[sound] = asked.get(sound, 0) + 1
	var now := Time.get_ticks_msec()
	if now - _last.get(sound, -REPEAT) < REPEAT:
		return false
	_last[sound] = now
	return true


func _load_streams() -> void:
	for file in ResourceLoader.list_directory(FOLDER):
		if file.get_extension() != "wav":
			continue
		var sound := StringName(file.get_basename().rsplit("_", true, 1)[0])
		if not _streams.has(sound):
			var versions := AudioStreamRandomizer.new()
			versions.random_pitch = 1.08
			versions.random_volume_offset_db = 1.5
			_streams[sound] = versions
		(_streams[sound] as AudioStreamRandomizer).add_stream(-1, load(FOLDER + file))
	for sound: StringName in [&"horn", &"bell", &"notice", &"finished", &"victory", &"defeat", &"select"]:
		(_streams[sound] as AudioStreamRandomizer).random_pitch = 1.0


func _apply_settings() -> void:
	for each: Array in [[0, Settings.volume], [1, Settings.music], [2, Settings.effects_volume]]:
		var share := Settings.VOLUMES[each[1]]
		AudioServer.set_bus_mute(each[0], share == 0.0)
		AudioServer.set_bus_volume_linear(each[0], share)
