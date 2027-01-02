class_name CaptainView
extends Control
## What one sees over the world in first person: aim, health, arrows, and who to be next.

const TINT := Color(0.95, 0.9, 0.7)
## What the edge of the view looks like for those with a curse.
const FEVER := Color("9ab05a")
## From this much of one's own health on, everything turns red.
const BADLY_HURT := 0.4
const BLOODY := Color("b01020")
const BEASTLY := Color("e09a30")
const HURT := Color("d8574a")
const EXPERIENCE := Color("c9a2ff")
## How long what was just earned is shown.
const GAIN_TIME := 2.0
const MARK_TIME := 0.25
const FLASH_TIME := 0.35
## For the bar of what one rides.
const MOUNT := Color("c79a5b")
const FELLED := Color("ff5a48")
const WARNING := Color("ffb347")
## Around the aim: from where one is about to be struck, and was.
const BEARING := 84.0
const BEARING_WIDTH := 0.32
const HURT_TIME := 0.9
## Marks around the aim for where a blow comes from or a weapon is held up: one's own, theirs, and a blow on its way.
const SIDES: Dictionary[int, Vector2] = {
	Swing.Side.RIGHT: Vector2.RIGHT, Swing.Side.LEFT: Vector2.LEFT, Swing.Side.ABOVE: Vector2.UP, Swing.Side.THRUST: Vector2.DOWN,
}
const OWN_MARK := 40.0
const THEIR_MARK := 56.0
const BLOW_MARK := 70.0
const GOLD := Color("ffd24a")
const STEEL := Color("9fd0ff")
const MAGICKA := Color("5b8dff")
const STAMINA := Color("e3c14f")
const WINDED := Color("d0573a")
## Whose guard is shown: whoever is this close, and ahead.
const FACING := 4.5
## Whoever one last struck, at the top of the view: how long it stays, how long what was just taken stays before it
## drains away, and how fast it drains, as a share of the bar each second.
const FOE_TIME := 4.0
const FOE_HOLD := 0.45
const FOE_DRAIN := 0.6
const FOE_BAR := Vector2(320.0, 9.0)
const FOE_HEALTH := Color("c8332b")
const FOE_TAKEN := Color("f2d7a0")
## How long one can read what somebody said, and how much longer for each letter.
const SPEECH_TIME := 2.2
const SPEECH_LETTER := 0.045

var game: Match
var captain: Captain
var controller: PlayerController

var _mark_left := 0.0
var _mark_color := Color.WHITE
var _flash_left := 0.0
var _mark_length := 8.0
## Of those who strike or struck: where they are, how long that is still shown, for how long in all, and in which colour.
var _bearings: Array[Array] = []
var _last_health := 0.0
## What was earned lately, and how long it is still shown.
var _gain := 0.0
var _gain_left := 0.0
var _last_earned := 0.0
## Whoever one last struck, how long that stays shown, and how much of their health the bar still shows as just taken.
var _foe: Health
var _foe_left := 0.0
var _foe_trail := 0.0
var _foe_hold := 0.0
## What one of the squad just said.
var _speech := ""
var _speech_left := 0.0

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
	_last_earned = _earned()
	game.characters.rose.connect(func(player_id: int) -> void:
		if player_id == Match.LOCAL_PLAYER:
			Audio.play(&"finished"))
	EventBus.spoke.connect(func(unit: Unit, who: int, words: String) -> void:
		if unit == captain.unit():
			_speech = "%s:  %s" % [unit.squad.names[who].get_slice(" ", 0), words]
			_speech_left = SPEECH_TIME + SPEECH_LETTER * words.length())
	game.combat.captain_hit.connect(func(unit: Unit, target: Health, to_the_head: bool) -> void:
		if unit == captain.unit() or unit == captain.engine():
			show_foe(target)
			_mark_left = MARK_TIME
			_mark_length = 8.0
			_mark_color = Color("ffcf5a") if to_the_head else Color.WHITE)
	game.combat.captain_felled.connect(func(unit: Unit, _target: Unit) -> void:
		if unit == captain.unit() or unit == captain.engine():
			_mark_left = MARK_TIME * 1.8
			_mark_length = 13.0
			if _mark_color == Color.WHITE:
				_mark_color = FELLED)
	game.combat.winding_up.connect(func(attacker: Unit, unit: Unit, seconds: float) -> void:
		if unit == captain.unit():
			_bearings.append([attacker.global_position, seconds, seconds, WARNING, attacker.attacker.side]))
	game.collapses.looming.connect(func(unit: Unit, from: Vector3, seconds: float) -> void:
		if unit == captain.unit():
			_bearings.append([from, seconds, seconds, WARNING]))
	game.combat.captain_struck.connect(func(unit: Unit, attacker: Unit, _share: float, warded: bool) -> void:
		if unit == captain.unit() and attacker and not warded:
			_bearings.append([attacker.global_position, HURT_TIME, HURT_TIME, HURT]))
	game.combat.parried.connect(func(unit: Unit) -> void:
		if unit == captain.unit():
			_mark_left = MARK_TIME
			_mark_color = Color("8fd6ff"))


## All that was ever gathered, for noticing more of it.
func _earned() -> float:
	var character := game.characters.of(Match.LOCAL_PLAYER)
	var total := character.experience
	for level in range(1, character.level):
		total += CharacterSystem.FIRST_LEVEL + CharacterSystem.HARDER * (level - 1)
	return total


func _process(delta: float) -> void:
	visible = captain != null and captain.is_active() and captain.guide == null
	if not visible:
		return
	_mark_left -= delta
	_flash_left -= delta
	_gain_left -= delta
	_speech_left -= delta
	_follow_foe(delta)
	for bearing in _bearings.duplicate():
		bearing[1] -= delta
		if bearing[1] <= 0.0:
			_bearings.erase(bearing)
	var earned := _earned()
	if earned > _last_earned + 0.5:
		_gain = earned - _last_earned + (_gain if _gain_left > 0.0 else 0.0)
		_gain_left = GAIN_TIME
	_last_earned = earned
	var unit := captain.unit()
	_fallen.visible = captain.mode == Captain.Mode.FALLEN
	_status.visible = unit != null
	_keys.visible = unit != null
	_hidden.visible = unit != null and unit.sneaking
	_use.visible = unit != null
	if unit:
		if unit.health.current + unit.vigour * unit.health.maximum < _last_health - 0.01:
			_flash_left = FLASH_TIME
		_last_health = unit.health.current + unit.vigour * unit.health.maximum
		var parts := PackedStringArray(["%s, %s" % [unit.squad.rank_name(), unit.data.display_name], "Alone" if unit.on_their_own else "%d of %d" % [unit.squad.alive, unit.squad.size]])
		var led := captain.led()
		if led:
			var kind := led.attack_in_hand().kind if led.attack_in_hand() else unit.data.attack.kind if unit.data.attack else AttackData.Kind.BLADE
			if led.is_serving():
				var engine := captain.engine() if captain.engine() else unit if unit.data.is_boat else null
				parts = PackedStringArray([engine.data.display_name if engine else led.post().title()])
				if engine == null or engine.data.attack:
					parts.append("Loading" if led.ready_in() > 0.0 else "Ready")
				if engine:
					parts.append("%d%%" % roundi(engine.health.fraction() * 100))
			elif unit.relic_helps(kind):
				parts.append(unit.relic.name)
			else:
				parts.append(Arms.title(led.weapon()))
			if led.strikes_left():
				parts.append("Left: %s" % Arms.title(led.off_hand()))
			if captain.weapon() == &"bow":
				parts.append("%d arrows" % unit.arrows)
			elif captain.weapon() == &"crossbow":
				parts.append("%d bolts%s" % [unit.bolts, ", loading" if led.ready_in() > 0.2 else ""])
			if unit.squad.skill(kind) > 0:
				parts.append("%s %d" % [Squad.CRAFTS[kind], unit.squad.skill(kind)])
		if unit.shield_fraction() > 0.0 and unit.shield_fraction() < 0.95:
			parts.append("Shield %d%%" % ceili(unit.shield_fraction() * 100.0))
		elif unit.shields_broken or unit.own_shield_broken:
			parts.append("Shield broken")
		if unit.haul:
			parts.append("Carrying " + CargoSystem.describe(unit.haul))
		if unit.curse:
			parts.append(unit.curse.describe())
		if unit.curse and unit.complaint():
			parts.append(unit.complaint())
		if unit.hex:
			parts.append("Cursed: %s" % unit.hex.display_name)
		if unit.landfall_left > 0.0:
			parts.append("Fresh off the boat")
		if unit.mood != Unit.Mood.STEADY:
			parts.append(Unit.MOOD_NAMES[unit.mood])
		var party := game.company.party_of(unit.owner_id)
		if party.size() > 1 and not game.outlaw.active and not game.wanderer.active:
			var days := game.company.provisions(party) / maxf(game.company.eats(party), 0.1)
			parts.append("Hungry!" if game.company.is_hungry(unit.owner_id) else "Food for %d day%s" % [floori(days), "" if floori(days) == 1 else "s"])
		_status.text = "    ".join(parts)
		_keys.text = ("Left: follow   Down: hold   Up: charge   Right: other weapon   Press left: sprint   B: sneak   Y: ability" if controller.using_gamepad
				else "1 follow   2 hold   3 charge   Q other weapon   Shift sprint   C sneak   G ability")
		if unit.is_changed():
			_keys.text = _keys.text.replace("other weapon", "change back").replace("ability", "howl")
		elif unit.on_their_own:
			_keys.text = _keys.text.replace("follow", "call squads").replace("hold", "they hold").replace("charge", "they charge")
		if game.outlaw.active:
			_keys.text = ("X: use, hold to chop   Look down: camp   Right: other weapon   Press left: sprint   B: sneak   Y: ability" if controller.using_gamepad
					else "E: use, hold to chop   Look down: camp   Q other weapon   Shift sprint   C sneak   G ability")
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
			if led and led.mark():
				_hidden.text = "Strike now"
				_hidden.modulate = GOLD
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
	if unit.curse:
		var tint := FEVER if not unit.curse.is_turned() else BLOODY if unit.curse.is_vampire() else BEASTLY
		var strength := 0.16 if unit.curse.changed or (unit.curse.is_vampire() and not unit.curse.in_sun) else 0.07
		for i in 10:
			draw_rect(Rect2(Vector2.ZERO, size).grow(-i * 14.0), Color(tint, strength * (1.0 - i / 10.0)), false, 14.0)
	# The aim closes in as the weapon is drawn.
	var gap := lerpf(9.0, 4.0, captain.drawn)
	for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		draw_line(center + way * gap, center + way * (gap + 7.0), Color.BLACK, 4.0)
		draw_line(center + way * gap, center + way * (gap + 7.0), TINT, 2.0)
	# A bow needs no ring: the arrow drawn back shows how far.
	if captain.drawn > 0.0 and captain.weapon() not in [&"bow", &"crossbow"]:
		draw_arc(center, 22.0, -PI / 2, -PI / 2 + TAU * captain.drawn, 32, TINT, 3.0, true)
	if captain.off_drawn() > 0.0:
		draw_arc(center, 27.0, -PI / 2, -PI / 2 - TAU * captain.off_drawn(), 32, TINT, 3.0, true)
	_draw_sides(center)
	_draw_foe(center)
	if _mark_left > 0.0:
		for way: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(center + way * 9.0, center + way * (9.0 + _mark_length), _mark_color, 3.0)
	for bearing in _bearings:
		var way := ((bearing[0] as Vector3) - unit.global_position).rotated(Vector3.UP, -captain.yaw)
		var share: float = bearing[1] / bearing[2]
		# A warning grows until the blow comes, and what is over fades.
		var strength := 1.0 - share * 0.7 if bearing[3] == WARNING else share
		var angle := atan2(way.z, way.x)
		draw_arc(center, BEARING, angle - BEARING_WIDTH, angle + BEARING_WIDTH, 12, Color(bearing[3], strength * 0.85), 3.0 + 4.0 * strength, true)
	var bar := Rect2(center.x - 150.0, size.y - 98.0, 300.0, 10.0)
	# One's own wounds in full, and what is left of the others as a thin line at the bottom.
	var alone := unit.squad.alive == 1
	var own := unit.health.fraction() if alone else unit.vigour
	draw_rect(bar.grow(2.0), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * own, bar.size.y)),
			PictureTile.HURT.lerp(PictureTile.HEALTHY, smoothstep(0.25, 0.75, own)))
	if own < BADLY_HURT:
		for i in 8:
			draw_rect(Rect2(Vector2.ZERO, size).grow(-i * 12.0), Color(BLOODY, 0.3 * (1.0 - own / BADLY_HURT) * (1.0 - i / 8.0)), false, 12.0)
	if not alone:
		var others := Rect2(bar.position + Vector2(0, 24), Vector2(bar.size.x, 4))
		draw_rect(others.grow(1.5), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(others.position, Vector2(others.size.x * unit.health.fraction(), others.size.y)), Color(TINT, 0.8))
	var row := 2 if unit.is_riding() else 1
	if _draw_stamina(Rect2(bar.position - Vector2(0, 11 * row), Vector2(bar.size.x, 5))):
		row += 1
	_draw_magicka(Rect2(bar.position - Vector2(0, 11 * row), Vector2(bar.size.x, 5)))
	_draw_ways_out()
	if _speech_left > 0.0:
		var font := get_theme_font(&"font", &"Label")
		var wide := font.get_string_size(_speech, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		_write(font, Vector2(center.x - wide / 2.0, size.y - 134.0), _speech, 19, Color(TINT, minf(_speech_left * 2.0, 1.0)))
	if unit.is_riding():
		var ridden := Rect2(bar.position - Vector2(0, 11), Vector2(bar.size.x, 5))
		draw_rect(ridden.grow(1.5), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(ridden.position, Vector2(ridden.size.x * unit.mount_fraction(), ridden.size.y)), MOUNT)
	_draw_experience(Rect2(bar.position + Vector2(0, 13), Vector2(bar.size.x, 5)))


## One's own weapon in gold, that of whoever one faces in steel, and blows on their way in orange.
func _draw_sides(center: Vector2) -> void:
	var led := captain.led()
	if led == null or led.is_serving():
		return
	if captain.drawn > 0.0 and SIDES.has(captain.side):
		_draw_chevron(center, captain.side, OWN_MARK, GOLD, 15.0)
	if captain.off_drawn() > 0.0 and SIDES.has(captain.off_side):
		_draw_chevron(center, captain.off_side, OWN_MARK, GOLD, 15.0)
	if led.is_guarding() and SIDES.has(led.guard_side()):
		_draw_bar(center, led.guard_side(), OWN_MARK, GOLD)
	var facing := _facing()
	if facing:
		_draw_bar(center, facing.attacker.ward, THEIR_MARK, STEEL)
	for bearing in _bearings:
		if bearing.size() > 4 and SIDES.has(bearing[4]):
			var nearly: float = 1.0 - bearing[1] / bearing[2]
			_draw_chevron(center, bearing[4], BLOW_MARK, Color(WARNING, 0.5 + 0.5 * nearly), 18.0 + 12.0 * nearly)


## Shows the health of that one at the top of the view for a while. Call before the blow takes its toll, so that what it
## takes shows as well.
func show_foe(target: Health) -> void:
	if target != _foe or _foe_left <= 0.0:
		_foe_trail = target.fraction()
	_foe = target
	_foe_left = FOE_TIME
	_foe_hold = FOE_HOLD


## Whose health is shown, or null.
func foe() -> Health:
	return _foe if _foe_left > 0.0 and is_instance_valid(_foe) else null


## What the bar says about them: a name for those who have one, and what they are.
static func foe_name(target: Health) -> String:
	var unit := target.entity as Unit
	if unit == null:
		return (target.entity as Building).title() if target.entity is Building else ""
	var is_named := unit.data.is_lord or (unit.data.can_be_led() and (unit.led() != null or unit.squad.alive == 1))
	if is_named and unit.squad.names:
		return "%s, %s" % [unit.squad.names[0], unit.data.display_name]
	return unit.data.display_name if unit.squad.alive == 1 else "%s (%d)" % [unit.data.display_name, unit.squad.alive]


func _follow_foe(delta: float) -> void:
	_foe_left -= delta
	if not is_instance_valid(_foe):
		_foe = null
		_foe_left = 0.0
		return
	if _foe_left <= 0.0:
		return
	var now := _foe.fraction()
	_foe_hold -= delta
	if _foe_hold <= 0.0:
		_foe_trail = maxf(_foe_trail - FOE_DRAIN * delta, now)
	_foe_trail = maxf(_foe_trail, now)
	if now <= 0.0 and _foe_left > 1.2:
		_foe_left = 1.2 # The fallen don't stay up there long.


## Their name over a bar at the top, red for what is left and pale for what was just taken. It fades out at the end.
func _draw_foe(center: Vector2) -> void:
	var target := foe()
	if target == null:
		return
	var fade := clampf(_foe_left / 0.5, 0.0, 1.0)
	var bar := Rect2(Vector2(center.x - FOE_BAR.x / 2.0, 46.0), FOE_BAR)
	draw_rect(bar.grow(3.0), Color(0, 0, 0, 0.55 * fade))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * _foe_trail, bar.size.y)), Color(FOE_TAKEN, 0.85 * fade))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * target.fraction(), bar.size.y)), Color(FOE_HEALTH, fade))
	for end: float in [bar.position.x - 6.0, bar.end.x + 6.0]:
		var tip := Vector2(end, bar.get_center().y)
		var points := PackedVector2Array([tip + Vector2(0, -7), tip + Vector2(5 * signf(end - center.x), 0), tip + Vector2(0, 7), tip + Vector2(-5 * signf(end - center.x), 0)])
		draw_colored_polygon(points, Color(GOLD, 0.8 * fade))
	var font := get_theme_font(&"font", &"Label")
	var text := foe_name(target)
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	_write(font, Vector2(center.x - wide / 2.0, bar.position.y - 8.0), text, 17, Color(TINT, fade))


## Whoever holds up a weapon right in front of one, or null.
func _facing() -> Unit:
	var best: Unit = null
	var closest := 0.6
	for other in game.combat.units_near(captain.global_position, FACING):
		if not SIDES.has(other.attacker.ward) or not other.visible:
			continue
		var way := ((other.squad.stands_at(other.attacker.warder) - captain.global_position) * Vector3(1, 0, 1)).normalized()
		var ahead := way.dot(Vector3.FORWARD.rotated(Vector3.UP, captain.yaw))
		if ahead > closest:
			closest = ahead
			best = other
	return best


## Points from that side towards the middle.
func _draw_chevron(center: Vector2, side: int, away: float, color: Color, wide: float) -> void:
	var out := SIDES[side]
	var tip := center + out * away
	var ends := PackedVector2Array([tip + out * wide * 0.7 + out.orthogonal() * wide, tip, tip + out * wide * 0.7 - out.orthogonal() * wide])
	draw_polyline(ends, Color(0, 0, 0, color.a * 0.8), 10.0, true)
	draw_polyline(ends, color, 6.0, true)


func _draw_bar(center: Vector2, side: int, away: float, color: Color) -> void:
	var out := SIDES[side]
	var ends := [center + out * away + out.orthogonal() * 22.0, center + out * away - out.orthogonal() * 22.0]
	draw_line(ends[0], ends[1], Color(0, 0, 0, 0.8), 11.0)
	draw_line(ends[0], ends[1], color, 7.0)


## Only while some of it is gone; says whether it was drawn. Out of breath, it flickers until it has come back a little.
func _draw_stamina(bar: Rect2) -> bool:
	var led := captain.led()
	var share := game.characters.stamina(Match.LOCAL_PLAYER) / game.characters.most_stamina(Match.LOCAL_PLAYER)
	if led == null or led.is_serving() or share >= 1.0:
		return false
	var winded := game.characters.is_winded(Match.LOCAL_PLAYER)
	var color := WINDED if winded and int(Time.get_ticks_msec() / 250) % 2 == 0 else STAMINA
	draw_rect(bar.grow(1.5), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * share, bar.size.y)), color)
	return true


## Only while there is a spell in hand, or some of it is gone.
func _draw_magicka(bar: Rect2) -> void:
	var led := captain.led()
	var share := game.characters.magicka(Match.LOCAL_PLAYER) / game.characters.most_magicka(Match.LOCAL_PLAYER)
	if led == null or (share >= 1.0 and not Arms.is_spell(led.weapon()) and not Arms.is_spell(led.off_hand())):
		return
	draw_rect(bar.grow(1.5), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * share, bar.size.y)), MAGICKA)


## Where everything else is, for whoever doesn't know the keys yet.
func _draw_ways_out() -> void:
	var font := get_theme_font(&"font", &"Label")
	var ways: PackedStringArray = (["Start   Menu", "Back   From above", "A   Waypoint", "Press right stick   Your things"] if controller.using_gamepad
			else ["Esc   Menu", "Enter   From above", "M   Map", "X   Waypoint", "I   Inventory", "T   Equipment", "L   Skills", "K   Court", "O   Notices"])
	if game.outlaw.active or game.wanderer.active:
		ways.remove_at(1)
	for i in ways.size():
		var wide := font.get_string_size(ways[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		_write(font, Vector2(size.x - 20.0 - wide, 30.0 + 22.0 * i), ways[i], 15, Color(TINT, 0.75))


## The way to the next level, below the health.
func _draw_experience(bar: Rect2) -> void:
	var character := game.characters.of(Match.LOCAL_PLAYER)
	draw_rect(bar.grow(1.5), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * character.experience / character.needed(), bar.size.y)), EXPERIENCE)
	var font := get_theme_font(&"font", &"Label")
	var level := str(character.level)
	var at := bar.position + Vector2(-14.0 - font.get_string_size(level, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x, 4)
	_write(font, at, level, 22, EXPERIENCE)
	var beside := Vector2(bar.end.x + 12, at.y)
	if character.stat_points + character.skill_points > 0:
		_write(font, beside, "Points to spend: %s" % ("press right stick, RB" if controller.using_gamepad else "L"), 16, BookPage.CHOSEN)
	elif _gain_left > 0.0:
		_write(font, beside, "+%d" % roundi(_gain), 18, Color(EXPERIENCE, minf(_gain_left, 1.0)))


func _write(font: Font, at: Vector2, text: String, size_wanted: int, color: Color) -> void:
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_wanted, 5, Color(0, 0, 0, 0.8 * color.a))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_wanted, color)
