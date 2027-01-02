class_name Alarm
extends Node
## Tells the local player when something of theirs is attacked where they aren't looking.

signal raised(at: Vector3)

## Seconds of peace before there is another alarm.
const QUIET := 20.0
## Whatever is this close to the middle of the view needs no alarm, in metres.
const IN_VIEW := 26.0

## Where the last one was.
var place := Vector3.ZERO
var time := -INF

var _game: Match
var _rig: CameraRig


func setup(game: Match, rig: CameraRig) -> void:
	_game = game
	_rig = rig
	game.combat.landed.connect(_on_landed)


func _on_landed(_attack: AttackData, target: Health, at: Vector3) -> void:
	if target.owner_id != Match.LOCAL_PLAYER or _is_in_view(at):
		return
	at = _game.interiors.outside(at)
	var since := _game.time_played - time
	# Goes on for as long as the fight does, but elsewhere is news.
	if since < QUIET and place.distance_to(at) < IN_VIEW * 2.0:
		time = _game.time_played
		return
	if since < QUIET / 4.0:
		return
	time = _game.time_played
	place = at
	var building := target.entity as Building
	EventBus.tell(Match.LOCAL_PLAYER, "%s under attack" % (building.title() if building else (target.entity as Unit).data.display_name), EventBus.Weight.GRAVE)
	raised.emit(at)


func _is_in_view(at: Vector3) -> bool:
	return Vector2(at.x - _rig.position.x, at.z - _rig.position.z).length() < IN_VIEW
