class_name OutlawView
extends Control
## What somebody on the run needs to see: a compass with those who may help, what is in the pack, how much the others know,
## and what was said last. Part of the first person view; see [OutlawSystem].

const WIDTH := 460.0
const TOP := 26.0
## How much of the horizon the compass shows, in radians.
const SPAN := 2.6
const INK := Color(0.95, 0.9, 0.75)
const FRIEND := Color("9fd49a")
const PRIZE := Color("ffcf5a")
const FIRE := Color("ff9a4a")
const WINDS: PackedStringArray = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
const ALERTS: PackedStringArray = ["They have no idea where you are", "They are looking for you", "They know where you are"]
const ALERT_COLORS: Array[Color] = [Color("9fd49a"), Color("ffcf5a"), Color("ff5a48")]

var game: Match
var controller: PlayerController


func _init(p_game: Match, p_controller: PlayerController) -> void:
	game = p_game
	controller = p_controller
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(_delta: float) -> void:
	visible = game.outlaw.active and controller.captain.unit() != null
	if visible:
		queue_redraw()


## What to do next, in a few words.
func goal() -> String:
	var outlaw := game.outlaw
	var who := outlaw.unit()
	if outlaw.site():
		if outlaw.site().distance_to(who.global_position) > OutlawSystem.AT_WORK:
			return "Go back to your keep, nobody else builds it"
		return "Hold out until the keep stands: %d%%" % roundi(outlaw.site().progress() * 100.0)
	if outlaw.own_wagon():
		var short := outlaw.too_close_by(who.global_position)
		if short > 0.0:
			return "Lead the wagon further from their keeps, %d m more" % (ceili(short / 5.0) * 5)
		return "Far enough. Look down beside the wagon, and found a keep"
	if outlaw.wagon_at != Vector3.INF:
		return "Take the wagon, once nobody is looking"
	var known := outlaw.known_friends()
	if known:
		return "Find %s, %s. Or don't" % [known[-1].name, known[-1].calling] if known[-1].state == OldFriend.State.KNOWN else "Deal with %s" % known[-1].name
	return "Stay alive. Word gets around"


func _draw() -> void:
	var outlaw := game.outlaw
	var captain := controller.captain
	var who := outlaw.unit()
	if who == null:
		return
	var font := get_theme_font(&"font", &"Label")
	var middle := size.x / 2.0
	draw_rect(Rect2(middle - WIDTH / 2.0, TOP - 14.0, WIDTH, 20.0), Color(0, 0, 0, 0.35))
	draw_line(Vector2(middle, TOP - 17.0), Vector2(middle, TOP - 12.0), INK, 2.0)
	for i in WINDS.size():
		var x: Variant = _place(-TAU * i / WINDS.size())
		if x != null:
			_write(font, Vector2(x, TOP + 1.0), WINDS[i], 16 if i % 2 == 0 else 12, INK if i % 2 == 0 else Color(INK, 0.6))
	var marks: Array[Array] = []
	for friend in outlaw.known_friends():
		marks.append([friend.at, FRIEND, friend.name.get_slice(" ", 0)])
	if outlaw.wagon_at != Vector3.INF:
		marks.append([outlaw.wagon_at, PRIZE, "Wagon"])
	if outlaw.own_wagon() and outlaw.own_wagon().global_position.distance_to(who.global_position) > 12.0:
		marks.append([outlaw.own_wagon().global_position, PRIZE, "Your wagon"])
	if outlaw.site():
		marks.append([outlaw.site().global_position, PRIZE, "Your keep"])
	var fire := outlaw.fire_near(who.global_position)
	if fire:
		marks.append([fire.global_position, FIRE, "Fire"])
	for mark in marks:
		var way: Vector3 = mark[0] - game.interiors.outside(who.global_position)
		var x: Variant = _place(atan2(-way.x, -way.z))
		# Those behind one wait at the edge.
		var at := Vector2(x if x != null else middle + WIDTH / 2.0 * (1.0 if angle_difference(captain.yaw, atan2(-way.x, -way.z)) < 0.0 else -1.0), TOP + 10.0)
		draw_colored_polygon(PackedVector2Array([at + Vector2(0, -5), at + Vector2(5, 0), at + Vector2(0, 5), at + Vector2(-5, 0)]), mark[1])
		if x != null:
			_write(font, at + Vector2(0, 21), "%s, %d m" % [mark[2], roundi(way.length() / 5.0) * 5], 14, mark[1])
	var account := game.economy.account(Match.LOCAL_PLAYER)
	var lines: Array[Array] = [
		["Outlaw, day %d" % (floori(outlaw.days()) + 1), INK, 20],
		[ALERTS[outlaw.alert()], ALERT_COLORS[outlaw.alert()], 16],
		["Bounty  %d" % roundi(outlaw.bounty), INK, 16],
		["Wood %d    Food %d    Gold %d" % [account.wood, account.food, account.gold], INK, 16],
		[goal(), PRIZE, 16],
	]
	var y := 36.0
	for line in lines:
		draw_string_outline(font, Vector2(20, y), line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, line[2], 6, Color(0, 0, 0, 0.8))
		draw_string(font, Vector2(20, y), line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, line[2], line[1])
		y += 23.0
	if game.time_played < outlaw.said_until:
		y = size.y * 0.5 + 146.0 # Below what one could do.
		_write(font, Vector2(middle, y), outlaw.said_by, 18, FRIEND)
		for line in outlaw.said.split("\n"):
			y += 25.0
			_write(font, Vector2(middle, y), line, 19, Color.WHITE)


## Where on the compass that direction is, or null.
func _place(yaw: float) -> Variant:
	var off := -angle_difference(controller.captain.yaw, yaw)
	return size.x / 2.0 + off / SPAN * WIDTH if absf(off) < SPAN / 2.0 else null


func _write(font: Font, at: Vector2, text: String, height: int, color: Color) -> void:
	at.x -= font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x / 2.0
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, height, 6, Color(0, 0, 0, 0.8 * color.a))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, height, color)
