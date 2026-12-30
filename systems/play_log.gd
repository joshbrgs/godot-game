class_name PlayLog
extends Node
## Writes down what happens in a match and when, for finding out where it drags, confuses or goes wrong. One text
## file to read, and one table with a line per minute. They stay on this computer; nothing is ever sent anywhere.

const FOLDER := "user://play_logs"
## Seconds between looking at what has no signal of its own, and between lines in the table.
const LOOK := 1.0
const LINE := 60.0
## A fight is over after so many seconds without a blow. Shorter ones than the second number aren't worth a line.
const QUIET := 12.0
const SKIRMISH := 4.0
## Seconds without any input that are worth mentioning.
const IDLE := 45.0
const MARKED := "Marked in the play log"
const COLUMNS := "minutes,day,gold,wood,ore,food,population,population_cap,workers,squads,soldiers,keeps,buildings,enemy_keeps,minutes_in_person,captain_level,average_fps,lowest_fps"

## What was written so far, for tests.
var lines := PackedStringArray()

var _game: Match
var _controller: PlayerController
var _text: FileAccess
var _table: FileAccess
var _is_on := false
var _asked := false
var _until_look := LOOK
var _until_line := 0.0
var _seen: Dictionary[String, int] = {}
var _keeps := -1
var _mode := Captain.Mode.AWAY
## Real seconds, without breaks.
var _played := 0.0
var _in_person := 0.0
var _untouched := 0.0
var _fight_began := -1.0
var _last_blow := 0.0
var _fight_lost := 0
var _fight_felled := 0
var _lost := 0
var _felled := 0
var _falls := 0
var _fights := 0
var _marks := 0
var _last_foe := ""
var _frames := 0
var _frame_time := 0.0
var _longest_frame := 0.0


func setup(game: Match) -> void:
	_game = game
	_controller = game.get_node("PlayerController")
	process_mode = Node.PROCESS_MODE_ALWAYS


## Where they are, for opening it.
static func folder() -> String:
	return ProjectSettings.globalize_path(FOLDER)


func is_on() -> bool:
	return _is_on


## Starts writing. Without a [param path], only to [member lines].
func begin(path := "") -> void:
	if path:
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		_text = FileAccess.open(path + ".txt", FileAccess.WRITE)
		_table = FileAccess.open(path + ".csv", FileAccess.WRITE)
		if _table:
			_table.store_line(COLUMNS)
	_is_on = true
	_keeps = _count_keeps(Match.LOCAL_PLAYER)
	var faction := _game.faction_of(Match.LOCAL_PLAYER)
	note("%s: %s, %d players, as %s" % ["Goes on" if _game.time_played > 5.0 else "Begins", _game.describe(), _game.founder_count(), faction.display_name if faction else "nobody in particular"])
	_connect_signals()


func _connect_signals() -> void:
	get_window().window_input.connect(_on_input)
	var is_own := func(player_id: int) -> bool: return player_id == Match.LOCAL_PLAYER
	_game.combat.harmed.connect(_on_harmed)
	_game.combat.captain_struck.connect(func(captain: Unit, from: Unit, _share: float, _warded: bool) -> void:
		if is_own.call(captain.owner_id):
			_last_foe = from.data.display_name if from else "something")
	_game.mounts.thrown.connect(func(captain: Unit) -> void:
		if is_own.call(captain.owner_id):
			note("Thrown from a dead horse"))
	_game.entities.building_added.connect(func(building: Building) -> void:
		if is_own.call(building.owner_id) and not building.is_complete():
			building.completed.connect(func() -> void: first("Built the first %s" % building.data.display_name)))
	_game.entities.unit_added.connect(func(unit: Unit) -> void:
		if is_own.call(unit.owner_id):
			first("Got the first %s" % unit.data.display_name))
	_game.entities.unit_lost.connect(func(unit: Unit) -> void:
		if is_own.call(unit.owner_id):
			note("Lost a whole unit: %s" % unit.data.display_name))
	_game.entities.building_lost.connect(func(building: Building) -> void:
		if is_own.call(building.owner_id):
			note("Lost a building: %s" % building.data.display_name))
	_game.lords.breached.connect(func(keep: Building) -> void:
		note("%s keep is breached" % ("Their own" if is_own.call(keep.owner_id) else "Another ruler's")))
	_game.characters.rose.connect(func(player_id: int) -> void:
		if is_own.call(player_id):
			note("Captain reached level %d" % _game.characters.of(player_id).level))
	_game.tomes.read.connect(func(player_id: int, spell: Ability) -> void:
		if is_own.call(player_id):
			note("Read a tome: %s" % spell.display_name))
	_game.outlaw.began.connect(note.bind("THE LAST ONE OUT: no keep left, alone and hunted"))
	_game.outlaw.returned.connect(func(_keep: Building) -> void: note("Back in a keep after %.1f days alone" % _game.outlaw.days_lasted))
	_game.outlaw.died.connect(func() -> void: note("Died alone after %.1f days, last struck by %s" % [_game.outlaw.days_lasted, _last_foe if _last_foe else "nobody"]))
	_game.day_night.night_fell.connect(note.bind("Night falls"))
	_game.day_night.day_broke.connect(note.bind("Morning"))
	EventBus.notice.connect(_on_notice)
	EventBus.match_ended.connect(_on_match_ended)


func note(text: String) -> void:
	if not _is_on:
		return
	var line := "%s  %-14s %s" % [_clock(_played), _game.day_night.describe(), text]
	lines.append(line)
	if _text:
		_text.store_line(line)
		_text.flush() # So that it is there after a crash, too.


## Only the first time.
func first(text: String) -> void:
	if not _seen.has(text):
		_seen[text] = 1
		note(text)


## For the player: something about right now was worth remembering.
func mark() -> void:
	_marks += 1
	var where := "above the map"
	var captain := _controller.captain
	if captain.unit():
		var at := captain.unit().global_position
		var foes := _game.combat.units_near(at, 25.0).filter(func(u: Unit) -> bool: return _game.diplomacy.are_enemies(u.owner_id, Match.LOCAL_PLAYER)).size()
		where = "in person as %s, %d%% health, %d enemy units near" % [captain.unit().data.display_name, roundi(captain.unit().health.fraction() * 100), foes]
	note("*** MARK %d *** %s%s" % [_marks, where, ", in a fight" if _fight_began >= 0.0 else ""])


## Straight from the window, since whoever is in person keeps all input to himself.
func _on_input(event: InputEvent) -> void:
	if event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) < 0.3:
		return
	if _untouched >= IDLE:
		note("Nothing pressed for %d seconds" % roundi(_untouched))
	_untouched = 0.0
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.keycode == KEY_F9:
		mark()
		EventBus.notice.emit(Match.LOCAL_PLAYER, MARKED)


func _process(delta: float) -> void:
	if not _asked:
		_asked = true
		# Not for matches that run inside something else, such as tests.
		if Settings.play_log > 0 and get_tree().current_scene == _game:
			begin("%s/%s" % [FOLDER, Time.get_datetime_string_from_system().replace("T", "_").replace(":", "-")])
	if not _is_on or get_tree().paused:
		return
	_played += delta
	_untouched += delta
	_frames += 1
	_frame_time += delta
	_longest_frame = maxf(_longest_frame, delta)
	if _controller.captain.unit():
		_in_person += delta
	if _fight_began >= 0.0 and _played - _last_blow > QUIET:
		_end_fight()
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look = LOOK
		_look()
	_until_line -= delta
	if _until_line <= 0.0:
		_until_line = LINE
		_write_line()


func _look() -> void:
	var keeps := _count_keeps(Match.LOCAL_PLAYER)
	if keeps != _keeps:
		note("Keeps: %d, before %d" % [keeps, _keeps])
		_keeps = keeps
	var mode := _controller.captain.mode
	if mode != _mode:
		if mode == Captain.Mode.LEADING:
			note("In person, as %s" % _controller.captain.unit().data.display_name if _controller.captain.unit() else "In person")
		elif mode == Captain.Mode.FALLEN:
			_falls += 1
			note("The captain fell, last struck by %s" % (_last_foe if _last_foe else "nobody"))
		else:
			note("Back above the map")
		_mode = mode


func _on_harmed(attacker: Unit, target: Health, felled: int) -> void:
	var own_hurt := target.owner_id == Match.LOCAL_PLAYER
	if not own_hurt and (attacker == null or attacker.owner_id != Match.LOCAL_PLAYER):
		return
	if _fight_began < 0.0:
		_fight_began = _played
		_fight_lost = 0
		_fight_felled = 0
	_last_blow = _played
	if own_hurt:
		_lost += felled
		_fight_lost += felled
	else:
		_felled += felled
		_fight_felled += felled


func _end_fight() -> void:
	var took := _last_blow - _fight_began
	_fight_began = -1.0
	if took >= SKIRMISH or _fight_lost + _fight_felled > 0:
		_fights += 1
		note("%s of %d seconds is over: %d soldiers lost, %d felled" % ["First fight" if _fights == 1 else "A fight", roundi(took), _fight_lost, _fight_felled])


## What the game told the player. The same thing again and again means that something isn't clear.
func _on_notice(player_id: int, text: String) -> void:
	if player_id != Match.LOCAL_PLAYER or text == MARKED:
		return
	var times: int = _seen.get("told " + text, 0) + 1
	_seen["told " + text] = times
	if times in [1, 3, 10, 30, 100]:
		note("Told: \"%s\"%s" % [text, "" if times == 1 else ", for the %d%s time" % [times, "rd" if times == 3 else "th"]])


func _on_match_ended(winner: int) -> void:
	note("The match is over: %s" % ("won" if winner == Match.LOCAL_PLAYER else "a draw" if winner == VictorySystem.DRAW else "lost"))


func _write_line() -> void:
	var account := _game.economy.account(Match.LOCAL_PLAYER)
	var units := _game.entities.units_of(Match.LOCAL_PLAYER)
	var fighters := units.filter(func(u: Unit) -> bool: return u.data.can_be_led())
	var soldiers := 0
	for unit: Unit in fighters:
		soldiers += unit.squad.alive
	var enemy_keeps := 0
	for player_id in range(1, _game.player_count):
		enemy_keeps += _count_keeps(player_id)
	var values: Array = ["%.1f" % (_played / 60.0), _game.day_night.day(), roundi(account.gold), roundi(account.wood), roundi(account.ore), roundi(account.food),
			_game.economy.population(Match.LOCAL_PLAYER), _game.economy.population_cap(Match.LOCAL_PLAYER), _game.economy.worker_count(Match.LOCAL_PLAYER),
			fighters.size(), soldiers, _count_keeps(Match.LOCAL_PLAYER),
			_game.entities.all_buildings().filter(func(b: Building) -> bool: return b.owner_id == Match.LOCAL_PLAYER).size(), enemy_keeps,
			"%.1f" % (_in_person / 60.0), _game.characters.of(Match.LOCAL_PLAYER).level,
			roundi(_frames / maxf(_frame_time, 0.001)), roundi(1.0 / maxf(_longest_frame, 0.001))]
	_frames = 0
	_frame_time = 0.0
	_longest_frame = 0.0
	if _table:
		_table.store_line(",".join(values.map(func(v: Variant) -> String: return str(v))))
		_table.flush()


func _count_keeps(player_id: int) -> int:
	return _game.entities.all_buildings().filter(func(b: Building) -> bool: return b.owner_id == player_id and b.data.is_base).size()


func _exit_tree() -> void:
	if not _is_on:
		return
	if _fight_began >= 0.0:
		_end_fight()
	note("Left after %s, %s of it in person. %d fights, %d soldiers lost, %d felled, fell %d times as captain, %d marks" % [
			_clock(_played), _clock(_in_person), _fights, _lost, _felled, _falls, _marks])
	_is_on = false
	get_window().window_input.disconnect(_on_input)


func _clock(seconds: float) -> String:
	return "%02d:%02d:%02d" % [int(seconds) / 3600, int(seconds) / 60 % 60, int(seconds) % 60]
