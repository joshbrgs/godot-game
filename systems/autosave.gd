class_name Autosave
extends Node
## Saves the match every few minutes and whenever the player leaves it.

const INTERVAL := 180.0

var _game: Match
var _next := INTERVAL
var _ended := false


func setup(game: Match) -> void:
	_game = game
	restart_clock()
	EventBus.match_ended.connect(_on_match_ended)


## Call when the time played was changed.
func restart_clock() -> void:
	_next = _game.time_played + INTERVAL


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save()


func _physics_process(_delta: float) -> void:
	if _game.time_played >= _next:
		save()


func is_possible() -> bool:
	# Not for matches that run inside something else, such as tests.
	return not _ended and get_tree().current_scene == _game


## The match is over, but whoever won would like to stay.
func go_on() -> void:
	_ended = false
	save()


func save() -> void:
	if not is_possible():
		return
	restart_clock()
	_game.legacy.hand_down()
	if MatchSave.write(_game, true) != OK:
		EventBus.notice.emit(Match.LOCAL_PLAYER, "Could not save the match")


func _on_match_ended(_winner: int) -> void:
	if is_possible():
		var path := MatchSave.path_for(_game, true)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	_ended = true
