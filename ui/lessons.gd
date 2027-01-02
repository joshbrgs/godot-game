class_name Lessons
extends PanelContainer
## The basics, one thing at a time, for whoever starts a new match. Each is ticked off once it was done. They don't come
## back after the last one, unless asked for in the settings.

const DONE_TIME := 1.6
## Nothing goes away sooner, even if it was done long ago: one should be able to read it.
const LEAST_TIME := 3.5
## Whatever was done by then was done before it came up, and is left out.
const BEFORE := 0.1
const LAST_TIME := 16.0

## What to do, with the mouse and keyboard, and with a gamepad; and the method that tells whether it was done.
const STEPS: Array[Array] = [
	["Look around with the mouse", "Look around with the right stick", &"_has_looked"],
	["Walk with W A S D. Hold or tap Shift to sprint", "Walk with the left stick. Press it to sprint", &"_has_walked"],
	["Hold the left button to draw back, let go to strike. Right raises your shield", "Hold RT to draw back, let go to strike. LT raises your shield", &"_has_struck"],
	["Enter: rise above the map, and lead everyone", "Back: rise above the map, and lead everyone", &"_is_above"],
	["Drag the map with the left button, or W A S D. Zoom with the wheel, turn with Q and E", "Move and turn with the sticks", &"_has_moved"],
	["Click a wagon, then the Keep below", "Point at a wagon and press A. Then Y, and pick the Keep", &"_is_placing"],
	["Click open ground. The three wagons drive there and become the keep: they are used up", "Press A on open ground. The three wagons drive there and become the keep: they are used up", &"_has_keep"],
	["Meanwhile: click your worker, then right-click a tree for wood", "Meanwhile: A on your worker, then X on a tree for wood", &"_has_worked"],
	["When the keep stands, click it and train another worker", "When the keep stands, A on it and train another worker", &"_has_trained"],
	["Click your worker and build a mill (B) near the keep. It only works while workers are there, so they stay; three at most", "A on your worker, Y, and build a mill near the keep. It only works while workers are there, so they stay; three at most", &"_has_staffed"],
	["Houses bring people and a barracks brings soldiers. Be home before dark.\nThe buttons at the top right are your captain, army, court and upgrades. Enter leads a squad in person; every key is under Controls in the menu (Esc)",
		"Houses bring people and a barracks brings soldiers. Be home before dark.\nPress the right stick for upgrades, with LT for your army. LT + Y leads a squad in person; every button is under Controls in the menu (Start)", &"_has_read"],
]
## For a [WandererSystem] start, and what is left to learn once one sees everything from above.
const ALONE: Array[Array] = [
	STEPS[0], STEPS[1], STEPS[2],
	["Walk up to a tree and hold E to chop wood. Where there is ore in the ground, the same button digs for it", "Walk up to a tree and hold X to chop wood. Where there is ore in the ground, the same button digs for it", &"_has_goods"],
	["Follow the house on the compass to the hamlet, and take a notice from the board at the tavern (O)", "Follow the house on the compass to the hamlet, and take a notice from the board at the tavern (press the right stick)", &"_has_notice"],
	["Talk to people with E: the merchant buys what you carry, and the innkeeper knows who would go with you. Evenings are cold: pitch a camp by looking down, or sleep at the inn",
		"Talk to people with X: the merchant buys what you carry, and the innkeeper knows who would go with you. Evenings are cold: pitch a camp by looking down, or sleep at the inn", &"_has_read"],
]
const FROM_ABOVE: Array[Array] = [STEPS[3], STEPS[4], STEPS[7], STEPS[8], STEPS[9], STEPS[10]]
## Instead of the mill, for those who eat no bread.
const HUNT: Array[String] = ["Click your worker and build a hunting lodge (B) by the woods near the keep. Your people live on meat, and on whoever falls in battle",
	"A on your worker, Y, and build a hunting lodge by the woods near the keep. Your people live on meat, and on whoever falls in battle"]

var _game: Match
var _controller: PlayerController
var _step := 0
var _steps: Array[Array] = STEPS
## Whether it was done since it came up.
var _met := false
var _done_for := 0.0
var _time := 0.0
var _turned := 0.0
var _gone := 0.0
var _drew := false
var _last_look := Vector2.ZERO
var _last_place := Vector3.INF
var _text := Label.new()
var _hint := Label.new()


func setup(game: Match, controller: PlayerController, steps: Array[Array] = STEPS) -> void:
	_steps = steps
	_game = game
	_controller = controller
	position = Vector2(24, 96)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lines := VBoxContainer.new()
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lines)
	_text.custom_minimum_size.x = 330
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.add_theme_font_size_override(&"font_size", 13)
	_hint.modulate = Color(1, 1, 1, 0.5)
	lines.add_child(_text)
	lines.add_child(_hint)
	_last_look = Vector2(controller.captain.yaw, controller.captain.pitch)


func step() -> int:
	return _step


func _process(delta: float) -> void:
	if Settings.lessons == 0 or Input.is_physical_key_pressed(KEY_BACKSPACE) and not _controller.menu_open:
		_finish()
		return
	visible = not _controller.menu_open and _controller.captain.mode != Captain.Mode.FALLEN
	if not visible:
		return
	_time += delta
	_watch()
	_met = _met or _done_for <= 0.0 and call(_steps[_step][2])
	if _done_for > 0.0:
		_done_for -= delta
		if _done_for <= 0.0:
			_step += 1
			_forget()
	elif _met and _time < BEFORE and _step < _steps.size() - 1: # Nothing to learn there.
		_step += 1
		_forget()
	elif _met and _time > LEAST_TIME:
		if _step == _steps.size() - 1:
			_finish()
			return
		_done_for = DONE_TIME
		Audio.play(&"select")
	if _step < _steps.size():
		var words: Array = HUNT if _steps[_step][2] == &"_has_staffed" and _game.appetite.eats_meat(Match.LOCAL_PLAYER) else _steps[_step]
		_text.text = words[1 if _controller.using_gamepad else 0]
		_text.modulate = Color("9fd49a") if _done_for > 0.0 else Color.WHITE
		_hint.text = "%d of %d%s" % [_step + 1, _steps.size(), "" if _controller.using_gamepad else "   Backspace: no more of this"]
	reset_size()


func _finish() -> void:
	if Settings.lessons and (_steps != ALONE or _step < _steps.size() - 1):
		Settings.change(&"lessons", 0)
	queue_free()


func _watch() -> void:
	var captain := _controller.captain
	var look := Vector2(captain.yaw, captain.pitch)
	_turned += absf(angle_difference(look.x, _last_look.x)) + absf(look.y - _last_look.y)
	_last_look = look
	var place := _controller.rig.position
	if _last_place != Vector3.INF:
		_gone += minf(_last_place.distance_to(place), 3.0)
	_last_place = place
	_drew = _drew or captain.drawn > 0.6


func _forget() -> void:
	_met = false
	_time = 0.0
	_turned = 0.0
	_gone = 0.0
	_drew = false


func _is_above() -> bool:
	return not _controller.captain.is_active()


func _has_goods() -> bool:
	return _game.wanderer.stock(Account.Kind.WOOD) + _game.wanderer.stock(Account.Kind.ORE) >= 3.0


func _has_notice() -> bool:
	return not _game.quests.taken(Match.LOCAL_PLAYER).is_empty()


func _has_looked() -> bool:
	return _turned > 1.2 or _is_above()


func _has_walked() -> bool:
	return _gone > 7.0 or _is_above()


func _has_struck() -> bool:
	return _drew and _controller.captain.drawn == 0.0 or _is_above()


func _has_moved() -> bool:
	return _gone > 14.0


func _is_placing() -> bool:
	return _controller.ghost.is_active() and _controller.ghost.data.is_base or _has_keep()


func _has_keep() -> bool:
	return _game.entities.all_buildings().any(func(b: Building) -> bool: return b.owner_id == Match.LOCAL_PLAYER and b.data.is_base)


func _has_worked() -> bool:
	return _game.entities.units_of(Match.LOCAL_PLAYER).any(func(u: Unit) -> bool:
		return u.data.can_build() and u.order != null and u.order.state in [&"Gather", &"Build"])


func _has_trained() -> bool:
	return _game.entities.all_buildings().any(func(b: Building) -> bool:
		return b.owner_id == Match.LOCAL_PLAYER and b.is_complete() and not b.producer.queue().is_empty())


func _has_staffed() -> bool:
	if _game.appetite.eats_meat(Match.LOCAL_PLAYER):
		return _game.entities.all_buildings().any(func(b: Building) -> bool: return b.owner_id == Match.LOCAL_PLAYER and b.data.id == &"lodge")
	return _game.entities.all_buildings().any(func(b: Building) -> bool:
		return b.owner_id == Match.LOCAL_PLAYER and b.data.takes_helpers and _game.economy.hands_at(b.entity_id) > 0.0)


func _has_read() -> bool:
	return _time > LAST_TIME
