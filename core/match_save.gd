class_name MatchSave
extends RefCounted
## Matches on disk. Every system packs its own state into plain values with save_state() and
## takes it back with load_state(); see [method Match.save_state] for the order.
##
## A file holds a short header, so that listing saves is quick, and then the state. Neither can
## contain objects or scripts, so opening somebody else's save is safe.
## Arrows in the air are the one thing that is lost.

## Raise this whenever older saves can no longer be loaded.
const VERSION := 14
## What Godot puts at the end of a compressed file.
const ENDING := "GCPF"
const FOLDER := "user://saves"
const EXTENSION := ".save"

## What the next match continues from; empty for a new one. See [method Match.take_saved].
static var pending := {}


## Each match has one save made by hand and one made automatically.
static func write(game: Match, automatic: bool) -> Error:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var path := path_for(game, automatic)
	var settings := MatchSettings.current
	var header := {
		version = VERSION,
		scene = game.scene_file_path,
		settings = settings.save_state(),
		description = game.describe(),
		saved_at = Time.get_unix_time_from_system(),
		played = game.time_played,
		automatic = automatic,
	}
	# Written next to the old save first, so that a crash or full disk never costs it.
	var file := FileAccess.open_compressed(path + ".tmp", FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if file == null:
		return FileAccess.get_open_error()
	file.store_var(header)
	file.store_var(game.save_state())
	var error := file.get_error()
	file.close()
	if error == OK:
		error = DirAccess.rename_absolute(path + ".tmp", path)
	return error


static func path_for(game: Match, automatic: bool) -> String:
	return FOLDER.path_join(game.save_name + ("-auto" if automatic else "") + EXTENSION)


## Headers of all saves that can be loaded, newest first, each with its path added.
static func list() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for file_name in DirAccess.get_files_at(FOLDER) if DirAccess.dir_exists_absolute(FOLDER) else PackedStringArray():
		if file_name.ends_with(EXTENSION):
			var path := FOLDER.path_join(file_name)
			var file := _open(path)
			var header := _read_header(file)
			if header:
				header.path = path
				found.append(header)
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.saved_at > b.saved_at)
	return found


## Prepares the next match to continue from a save. Returns the scene to change to, or an
## empty string if the file can't be used.
static func prepare(path: String) -> String:
	var file := _open(path)
	var header := _read_header(file)
	if header.is_empty():
		return ""
	var state: Variant = file.get_var()
	if state is not Dictionary or (state as Dictionary).is_empty():
		return ""
	MatchSettings.current = MatchSettings.new()
	MatchSettings.current.load_state(header.settings)
	pending = state
	return header.scene


## Null for a file that was cut short. Reading one would go on into whatever is in memory.
static func _open(path: String) -> FileAccess:
	var plain := FileAccess.open(path, FileAccess.READ)
	if plain == null or plain.get_length() < ENDING.length() * 2:
		return null
	plain.seek_end(-ENDING.length())
	if plain.get_buffer(ENDING.length()) != ENDING.to_ascii_buffer():
		return null
	return FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)


static func _read_header(file: FileAccess) -> Dictionary:
	if file == null or file.get_length() == 0:
		return {}
	var header: Variant = file.get_var()
	if header is not Dictionary or header.get("version") != VERSION or not ResourceLoader.exists(header.scene):
		return {}
	return header
