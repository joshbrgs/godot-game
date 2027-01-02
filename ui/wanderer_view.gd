class_name WandererView
extends Control
## What somebody on their way up needs to see besides the [Compass]: who they are by now, what they have, and what comes next.
## Part of the first person view; see [WandererSystem].

const INK := Color(0.95, 0.9, 0.75)
const NEXT := Color("ffcf5a")
const WIDTH := 400.0

var game: Match
var controller: PlayerController


func _init(p_game: Match, p_controller: PlayerController) -> void:
	game = p_game
	controller = p_controller
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(_delta: float) -> void:
	visible = game.wanderer.active and controller.captain.unit() != null
	if visible:
		queue_redraw()


func _draw() -> void:
	var wanderer := game.wanderer
	var who := wanderer.unit()
	if who == null:
		return
	var font := get_theme_font(&"font", &"Label")
	var account := game.economy.account(Match.LOCAL_PLAYER)
	var has := "Gold %d" % account.gold
	for kind: Account.Kind in [Account.Kind.WOOD, Account.Kind.ORE, Account.Kind.FOOD]:
		if wanderer.stock(kind) >= 1.0:
			has += "    %s %d" % [str(Account.NAMES[kind]).capitalize(), wanderer.stock(kind)]
	var lines: Array[Array] = [
		["%s, day %d" % [WandererSystem.TITLES[wanderer.stage], game.day_night.day()], INK, 20],
		["Name  %d    Followers  %d" % [wanderer.fame, wanderer.followers()], INK, 16],
		[has, INK, 16],
	]
	var y := 36.0
	for line in lines:
		draw_string_outline(font, Vector2(20, y), line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, line[2], 6, Color(0, 0, 0, 0.8))
		draw_string(font, Vector2(20, y), line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, line[2], line[1])
		y += 23.0
	draw_multiline_string_outline(font, Vector2(20, y), wanderer.goal(), HORIZONTAL_ALIGNMENT_LEFT, WIDTH, 16, 3, 6, Color(0, 0, 0, 0.8))
	draw_multiline_string(font, Vector2(20, y), wanderer.goal(), HORIZONTAL_ALIGNMENT_LEFT, WIDTH, 16, 3, NEXT)
