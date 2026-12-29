class_name CaptainView
extends Control
## What one sees over the world in first person: aim, health, arrows, and who to be next.

const TINT := Color(0.95, 0.9, 0.7)
const HURT := Color("d8574a")
const MARK_TIME := 0.25
const FLASH_TIME := 0.35

var game: Match
var captain: Captain
var controller: PlayerController

var _mark_left := 0.0
var _mark_color := Color.WHITE
var _flash_left := 0.0
var _last_health := 0.0

@onready var _status: Label = $Status
@onready var _keys: Label = $Keys
@onready var _hidden: Label = $Hidden
@onready var _use: Label = $Use
@onready var _fallen: PanelContainer = $Fallen
@onready var _next: Label = $Fallen/Lines/Next
@onready var _hint: Label = $Fallen/Lines/Hint


## Call once the match is ready.
func setup(p_game: Match, p_controller: PlayerController) -> void:
	game = p_game
	controller = p_controller
	captain = controller.captain
	game.combat.captain_hit.connect(func(unit: Unit, _target: Health, to_the_head: bool) -> void:
		if unit == captain.unit() or unit == captain.engine():
			_mark_left = MARK_TIME
			_mark_color = Color("ffcf5a") if to_the_head else Color.WHITE)
	game.combat.parried.connect(func(unit: Unit) -> void:
		if unit == captain.unit():
			_mark_left = MARK_TIME
			_mark_color = Color("8fd6ff"))


func _process(delta: float) -> void:
	visible = captain != null and captain.is_active()
	if not visible:
		return
	_mark_left -= delta
	_flash_left -= delta
	var unit := captain.unit()
	_fallen.visible = captain.mode == Captain.Mode.FALLEN
	_status.visible = unit != null
	_keys.visible = unit != null
	_hidden.visible = unit != null and unit.sneaking
	_use.visible = unit != null
	if unit:
		if unit.health.current < _last_health - 0.01:
			_flash_left = FLASH_TIME
		_last_health = unit.health.current
		var parts := PackedStringArray(["%s, %s" % [unit.squad.rank_name(), unit.data.display_name], "%d of %d" % [unit.squad.alive, unit.squad.size]])
		var led := captain.led()
		if led:
			var kind := led.attack_in_hand().kind if led.attack_in_hand() else unit.data.attack.kind
			if led.is_serving():
				var engine := captain.engine()
				parts = PackedStringArray([engine.data.display_name if engine else led.post().title()])
				parts.append("Loading" if led.ready_in() > 0.0 else "Ready")
				if engine:
					parts.append("%d%%" % roundi(engine.health.fraction() * 100))
			elif unit.relic and unit.relic.kind == kind:
				parts.append(unit.relic.name)
			else:
				parts.append(String(led.weapon()).capitalize())
			if captain.weapon() == &"bow":
				parts.append("%d arrows" % unit.arrows)
			if unit.squad.skill(kind) > 0:
				parts.append("%s %d" % [Squad.CRAFTS[kind], unit.squad.skill(kind)])
		if unit.mood != Unit.Mood.STEADY:
			parts.append(Unit.MOOD_NAMES[unit.mood])
		_status.text = "    ".join(parts)
		_keys.text = ("Left: follow   Down: hold   Up: charge   Right: other weapon   B: sneak   Y: ability   Back: let go" if controller.using_gamepad
				else "1 follow   2 hold   3 charge   Q other weapon   C sneak   G ability   Enter: let go")
		if led and led.is_serving():
			_keys.text = "Hold and let go: loose   Move: push it   Back: let go" if controller.using_gamepad else "Hold and let go: loose   W and S: push it   Enter: let go"
			if captain.engine() == null:
				_keys.text = _keys.text.replace("   Move: push it", "").replace("   W and S: push it", "")
		var hand := captain.at_hand()
		_use.visible = not hand.is_empty()
		if hand:
			_use.text = "%s: %s" % ["X" if controller.using_gamepad else "E", hand[0]]
		if unit.sneaking:
			var seen := _watchers(unit) > 0
			_hidden.text = "Seen" if seen else "Hidden"
			_hidden.modulate = HURT if seen else Color("9fd49a")
	elif _fallen.visible:
		_next.text = captain.describe_heir()
		_hint.text = "D-pad: someone else    A: be this one    B: back above the map" if controller.using_gamepad else "A and D: someone else    Enter: be this one    Esc: back above the map"
	queue_redraw()


## How many of those nearby see through it.
func _watchers(unit: Unit) -> int:
	var count := 0
	for player_id in game.player_count + 1:
		if player_id != unit.owner_id and game.combat.is_noticed(unit, player_id):
			count += 1
	return count


func _draw() -> void:
	var unit := captain.unit() if captain else null
	if unit == null:
		return
	var center := size / 2.0
	if _flash_left > 0.0:
		var strength := _flash_left / FLASH_TIME * 0.5
		for i in 6:
			draw_rect(Rect2(Vector2.ZERO, size).grow(-i * 9.0), Color(HURT, strength * (1.0 - i / 6.0)), false, 9.0)
	# The aim closes in as the weapon is drawn.
	var gap := lerpf(9.0, 4.0, captain.drawn)
	for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		draw_line(center + way * gap, center + way * (gap + 7.0), Color.BLACK, 4.0)
		draw_line(center + way * gap, center + way * (gap + 7.0), TINT, 2.0)
	if captain.drawn > 0.0:
		draw_arc(center, 22.0, -PI / 2, -PI / 2 + TAU * captain.drawn, 32, TINT, 3.0, true)
	if _mark_left > 0.0:
		for way: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(center + way * 9.0, center + way * 17.0, _mark_color, 3.0)
	var bar := Rect2(center.x - 150.0, size.y - 84.0, 300.0, 10.0)
	draw_rect(bar.grow(2.0), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * unit.health.fraction(), bar.size.y)),
			PictureTile.HURT.lerp(PictureTile.HEALTHY, smoothstep(0.25, 0.75, unit.health.fraction())))
