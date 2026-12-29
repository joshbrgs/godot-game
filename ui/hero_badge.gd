class_name HeroBadge
extends Button
## The player's hero in a corner of the screen: a click selects them and looks there.

const SIZE := Vector2(208, 58)
const PICTURE := 50.0
const GOLD_COLOR := Color("ffd97a")

var game: Match
var controller: PlayerController

var _name := Label.new()
var _state := Label.new()


func setup(p_game: Match, p_controller: PlayerController) -> void:
	game = p_game
	controller = p_controller
	custom_minimum_size = SIZE
	size = SIZE
	theme_type_variation = &"Tile"
	focus_mode = Control.FOCUS_NONE
	pressed.connect(controller.select_hero)
	for label: Label in [_name, _state]:
		label.position.x = PICTURE + 10
		label.size.x = SIZE.x - PICTURE - 16
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_size_override(&"font_size", 15)
		add_child(label)
	_name.position.y = 3
	_state.position.y = 34
	_state.theme_type_variation = &"Quiet"
	_state.add_theme_font_size_override(&"font_size", 14)
	hide()


func _process(_delta: float) -> void:
	var hero := game.heroes.of(Match.LOCAL_PLAYER) if game else null
	visible = hero != null and hero.called
	if not visible:
		return
	var unit := game.heroes.unit_of(Match.LOCAL_PLAYER)
	_name.text = hero.name
	_state.text = "Level %d" % hero.level
	if hero.points() > 0:
		_state.text += ", %d to learn" % hero.points()
	if unit == null:
		_state.text = "On the way" if game.heroes.is_on_the_way(Match.LOCAL_PLAYER) else "Fallen: call them back"
	_state.self_modulate = GOLD_COLOR if hero.points() > 0 and unit else Color.WHITE
	tooltip_text = "%s, %s (J)\n%s" % [hero.name, hero.kind().display_name,
			"Select them, then T for skills and equipment" if unit else "Select a keep to call them back"]
	queue_redraw()


func _draw() -> void:
	var hero := game.heroes.of(Match.LOCAL_PLAYER) if game else null
	if hero == null:
		return
	var unit := game.heroes.unit_of(Match.LOCAL_PLAYER)
	draw_texture_rect(hero.data.icon, Rect2(4, 4, PICTURE, PICTURE), false, Color.WHITE if unit else Color(0.5, 0.5, 0.55, 0.6))
	if unit:
		var bar := Rect2(PICTURE + 10, 27, SIZE.x - PICTURE - 20, 6)
		draw_rect(bar, Color(0, 0, 0, 0.5))
		bar.size.x *= unit.health.fraction()
		draw_rect(bar, PictureTile.HURT.lerp(PictureTile.HEALTHY, smoothstep(0.25, 0.75, unit.health.fraction())))
