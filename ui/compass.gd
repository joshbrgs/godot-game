class_name Compass
extends Control
## The horizon across the top of the first person view: where north is, one's own kingdom, what there is to see around, and
## one's own waypoints; see [Landmarks]. On the run it shows who may help instead; see [OutlawSystem].

const WIDTH := 560.0
const TOP := 26.0
## How much of the horizon it shows, in radians.
const SPAN := 2.8
const INK := Color(0.95, 0.9, 0.75)
const WINDS: PackedStringArray = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
## Seconds between looks at what there is.
const INTERVAL := 0.4
## Only what one looks at this straight says its name, in radians.
const NAMED := 0.16
## Those behind one wait at the edge, if they matter enough.
const WAITS: Array[Landmarks.Kind] = [Landmarks.Kind.KEEP, Landmarks.Kind.QUEST, Landmarks.Kind.WAYPOINT]

var game: Match
var controller: PlayerController

var _marks: Array[Landmarks.Mark] = []
var _wait := 0.0


func _init(p_game: Match, p_controller: PlayerController) -> void:
	game = p_game
	controller = p_controller
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	visible = controller.captain.unit() != null and not controller.menu_open
	if not visible:
		_wait = 0.0
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = INTERVAL
		_marks = game.landmarks.around(_here())
	queue_redraw()


## The one that one looks at, which says its name, or null.
func looked_at() -> Landmarks.Mark:
	var best: Landmarks.Mark = null
	var least := NAMED
	for mark in _marks:
		var off := absf(angle_difference(controller.captain.yaw, _yaw_to(mark.at)))
		# What matters more wins when they are close together.
		if off < NAMED and off - (0.05 if mark.kind in WAITS else 0.0) < least:
			least = off
			best = mark
	return best


func _here() -> Vector3:
	return game.interiors.outside(controller.captain.unit().global_position)


func _yaw_to(at: Vector3) -> float:
	var way := at - _here()
	return atan2(-way.x, -way.z)


func _draw() -> void:
	if controller.captain.unit() == null:
		return
	var font := get_theme_font(&"font", &"Label")
	var middle := size.x / 2.0
	var bar := Rect2(middle - WIDTH / 2.0, TOP - 15.0, WIDTH, 24.0)
	for i in 16: # Fades out towards both ends.
		var share := 1.0 - absf(i - 7.5) / 8.5
		draw_rect(Rect2(bar.position + Vector2(WIDTH / 16.0 * i, 0), Vector2(WIDTH / 16.0, bar.size.y)), Color(0, 0, 0, 0.42 * minf(share * 2.0, 1.0)))
	draw_line(Vector2(middle, bar.position.y - 4.0), Vector2(middle, bar.position.y + 2.0), INK, 2.0)
	for i in 24:
		var x: Variant = _place(-TAU * i / 24.0)
		if x == null:
			continue
		var fades := _fade(x)
		if i % 3 == 0:
			_write(font, Vector2(x, TOP + 3.0), WINDS[i / 3], 17 if i % 6 == 0 else 12, Color(INK, fades * (1.0 if i % 6 == 0 else 0.65)))
		else:
			draw_line(Vector2(x, TOP - 4.0), Vector2(x, TOP + 1.0), Color(INK, 0.4 * fades), 1.5)
	if game.wanderer.active and game.wanderer.unit():
		_draw_marks(font, game.wanderer.marks())
	if game.outlaw.active:
		_draw_friends(font)
		_marks = _marks.filter(func(mark: Landmarks.Mark) -> bool: return mark.kind == Landmarks.Kind.WAYPOINT)
	var named := looked_at()
	# The far ones first, so that the near ones lie on top.
	var here := _here()
	var ordered := _marks.duplicate()
	ordered.sort_custom(func(a: Landmarks.Mark, b: Landmarks.Mark) -> bool: return a.at.distance_squared_to(here) > b.at.distance_squared_to(here))
	for mark: Landmarks.Mark in ordered:
		var yaw := _yaw_to(mark.at)
		var x: Variant = _place(yaw)
		var color: Color = Landmarks.COLORS[mark.kind]
		if x == null:
			if mark.kind in WAITS:
				Landmarks.draw(self, mark.kind, Vector2(_edge(yaw), TOP + 20.0), 5.0, Color(color, 0.6))
			continue
		var away := Landmarks._flat(mark.at, here)
		Landmarks.draw(self, mark.kind, Vector2(x, TOP + 20.0), lerpf(8.5, 5.5, clampf(away / 200.0, 0.0, 1.0)), Color(color, _fade(x)))
	if named and _place(_yaw_to(named.at)) != null:
		_write(font, Vector2(_place(_yaw_to(named.at)), TOP + 47.0), "%s, %d m" % [named.name, roundi(Landmarks._flat(named.at, here) / 5.0) * 5], 15, Landmarks.COLORS[named.kind])


## On the run: old friends, one's wagon and the keep to be, and fires.
func _draw_friends(font: Font) -> void:
	var outlaw := game.outlaw
	var who := outlaw.unit()
	if who == null:
		return
	var marks: Array[Array] = []
	for friend in outlaw.known_friends():
		marks.append([friend.at, OutlawView.FRIEND, friend.name.get_slice(" ", 0)])
	if outlaw.wagon_at != Vector3.INF:
		marks.append([outlaw.wagon_at, OutlawView.PRIZE, "Wagon"])
	if outlaw.own_wagon() and outlaw.own_wagon().global_position.distance_to(who.global_position) > 12.0:
		marks.append([outlaw.own_wagon().global_position, OutlawView.PRIZE, "Your wagon"])
	if outlaw.site():
		marks.append([outlaw.site().global_position, OutlawView.PRIZE, "Your keep"])
	var fire := outlaw.fire_near(who.global_position)
	if fire:
		marks.append([fire.global_position, OutlawView.FIRE, "Fire"])
	_draw_marks(font, marks)


func _draw_marks(font: Font, marks: Array[Array]) -> void:
	for mark in marks:
		var yaw := _yaw_to(mark[0])
		var x: Variant = _place(yaw)
		var at := Vector2(x if x != null else _edge(yaw), TOP + 20.0)
		Landmarks.draw(self, Landmarks.Kind.DIG, at, 6.0, mark[1])
		if x != null:
			_write(font, at + Vector2(0, 27), "%s, %d m" % [mark[2], roundi(Landmarks._flat(mark[0], _here()) / 5.0) * 5], 14, mark[1])


## Where that direction is on it, or null.
func _place(yaw: float) -> Variant:
	var off := -angle_difference(controller.captain.yaw, yaw)
	return size.x / 2.0 + off / SPAN * WIDTH if absf(off) < SPAN / 2.0 else null


func _edge(yaw: float) -> float:
	return size.x / 2.0 + WIDTH / 2.0 * (1.0 if angle_difference(controller.captain.yaw, yaw) < 0.0 else -1.0)


func _fade(x: float) -> float:
	return clampf((WIDTH / 2.0 - absf(x - size.x / 2.0)) / 70.0, 0.25, 1.0)


func _write(font: Font, at: Vector2, text: String, height: int, color: Color) -> void:
	at.x -= font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x / 2.0
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, height, 6, Color(0, 0, 0, 0.8 * color.a))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, height, color)
