class_name SectionCards
extends Control
## The eight sections of the army at both edges of the view, as a card each with its number, what it is made of, how many soldiers
## are left and how they stand; and a pennant over each of them in the field. Empty ones aren't shown. A click picks a section. In
## person they only show with the captain's orders. See [Sections].

const WIDTH := 148.0
const TOP := 50.0
const MARGIN := 12.0
const ICONS: Dictionary[ArmyFormation.Kind, Texture2D] = {
	ArmyFormation.Kind.FOOT: preload("res://art/icons/symbols/sword.svg"), ArmyFormation.Kind.SHIELDS: preload("res://art/icons/symbols/shield.svg"),
	ArmyFormation.Kind.RANGED: preload("res://art/icons/symbols/bow.svg"), ArmyFormation.Kind.HORSE: preload("res://art/icons/symbols/horse.svg"),
	ArmyFormation.Kind.SIEGE: preload("res://art/icons/symbols/hammer.svg"),
}
const CHOSEN := Color("ffd27a")
const PENNANT := Color(0.16, 0.2, 0.34, 0.92)
const HEALTHY := Color("7fc25a")
const HURT := Color("d8574a")
## Counted so often, in seconds.
const EVERY := 0.25


## One section and what the card says of it.
class Card:
	var button := Button.new()
	var icon := TextureRect.new()
	var count := Label.new()
	var shape := Label.new()
	var bar := ColorRect.new()
	var units: Array[Unit] = []
	var picked := false


var _game: Match
var _controller: PlayerController
var _cards: Array[Card] = []
var _sides: Array[VBoxContainer] = []
var _wait := 0.0


func _ready() -> void:
	set_process(false)


func setup(game: Match, controller: PlayerController) -> void:
	_game = game
	_controller = controller
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in 2:
		var column := VBoxContainer.new()
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_theme_constant_override(&"separation", 4)
		column.anchor_left = side
		column.anchor_right = side
		column.offset_left = MARGIN if side == 0 else -MARGIN - WIDTH
		column.offset_right = MARGIN + WIDTH if side == 0 else -MARGIN
		column.offset_top = TOP
		add_child(column)
		_sides.append(column)
	for number in range(1, Sections.COUNT + 1):
		_cards.append(_card(number))
	set_process(true)


func _card(number: int) -> Card:
	var card := Card.new()
	card.button.custom_minimum_size = Vector2(WIDTH, 50)
	card.button.focus_mode = Control.FOCUS_NONE
	card.button.tooltip_text = "Section %s: %d picks it, Shift adds it, Ctrl+%d puts the selected in it" % [Sections.NUMERALS[number], number, number]
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.07, 0.075, 0.09, 0.82)
	back.set_corner_radius_all(6)
	back.set_border_width_all(1)
	back.border_color = Color(1, 1, 1, 0.14)
	var lit := back.duplicate() as StyleBoxFlat
	lit.bg_color = Color(0.16, 0.15, 0.14, 0.9)
	for state: StringName in [&"normal", &"pressed"]:
		card.button.add_theme_stylebox_override(state, back)
	card.button.add_theme_stylebox_override(&"hover", lit)
	card.button.pressed.connect(func() -> void: _controller.select_section(number))
	_sides[0 if number <= 4 else 1].add_child(card.button)
	var numeral := _label(Vector2(10, 9), Vector2(34, 30), 20)
	numeral.text = Sections.NUMERALS[number]
	card.icon.position = Vector2(46, 8)
	card.icon.size = Vector2(20, 20)
	card.icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	card.icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	card.count = _label(Vector2(72, 6), Vector2(70, 22), 16)
	card.shape = _label(Vector2(46, 25), Vector2(96, 18), 12)
	card.shape.modulate.a = 0.75
	card.bar.position = Vector2(4, 45)
	for part: Control in [numeral, card.icon, card.count, card.shape, card.bar]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.button.add_child(part)
	return card


func _label(at: Vector2, area: Vector2, font_size: int) -> Label:
	var label := Label.new()
	label.position = at
	label.size = area
	label.add_theme_font_size_override(&"font_size", font_size)
	return label


func _process(delta: float) -> void:
	var captain := _controller.captain
	var ordering := captain.is_active() and captain.orders != null and captain.orders.open
	visible = (not captain.is_active() or ordering) and not _controller.menu_open
	if not visible:
		return
	_sides[1].visible = not _controller.build_open
	_wait -= delta
	if _wait <= 0.0:
		_wait = EVERY
		_count(ordering)
	for i in _cards.size():
		var card := _cards[i]
		if card.button.visible:
			card.picked = _is_picked(i + 1, ordering)
			(card.button.get_theme_stylebox(&"normal") as StyleBoxFlat).border_color = CHOSEN if card.picked else Color(1, 1, 1, 0.14)
	queue_redraw()


func _is_picked(number: int, ordering: bool) -> bool:
	if ordering:
		return _controller.captain.orders.section in [0, number]
	return _cards[number - 1].units.any(func(u: Variant) -> bool: return is_instance_valid(u) and (u as Unit).selectable in _controller.selection.items())


func _count(ordering: bool) -> void:
	var sorted := Sections.sort(_controller.captain.orders.hearers(0) if ordering else _controller.army())
	for number in range(1, Sections.COUNT + 1):
		var card := _cards[number - 1]
		card.units.assign(sorted.get(number, []))
		card.button.visible = not card.units.is_empty()
		if card.units.is_empty():
			continue
		var alive := 0
		var full := 0
		var health := 0.0
		var kinds: Dictionary[ArmyFormation.Kind, int] = {}
		for unit in card.units:
			alive += unit.squad.alive
			full += unit.squad.size
			health += unit.health.fraction() / card.units.size()
			var kind := ArmyFormation.kind_of(unit.data)
			kinds[kind] = kinds.get(kind, 0) + unit.squad.alive
		var most := kinds.keys()[0] as ArmyFormation.Kind
		for kind in kinds:
			if kinds[kind] > kinds[most]:
				most = kind
		card.icon.texture = ICONS[most]
		card.count.text = "%d/%d" % [alive, full]
		card.shape.text = ArmyFormation.NAMES[_game.sections.shape_of(Match.LOCAL_PLAYER, number)]
		if card.units.any(func(u: Unit) -> bool: return u.nerve.routing):
			card.shape.text = "Fleeing!"
		elif card.units.any(func(u: Unit) -> bool: return u.nerve.is_wavering()):
			card.shape.text = "Wavering"
		card.bar.size = Vector2((WIDTH - 8.0) * health, 2.5)
		card.bar.color = HURT.lerp(HEALTHY, health)


## The pennants in the field.
func _draw() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var font := get_theme_default_font()
	var taken: Array[Vector2] = []
	for i in _cards.size():
		var middle := Vector3.ZERO
		var count := 0
		for unit: Variant in _cards[i].units:
			if is_instance_valid(unit):
				middle += (unit as Unit).global_position
				count += 1
		if count == 0:
			continue
		middle = middle / count + Vector3.UP * 3.6
		if camera.is_position_behind(middle):
			continue
		var at := camera.unproject_position(middle).round()
		if not get_viewport_rect().grow(40.0).has_point(at):
			continue
		while taken.any(func(other: Vector2) -> bool: return absf(other.x - at.x) < 30.0 and absf(other.y - at.y) < 26.0):
			at.x += 30.0
		taken.append(at)
		var text := Sections.NUMERALS[i + 1]
		var wide := maxf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 12.0, 24.0)
		var flag := PackedVector2Array([at + Vector2(-wide / 2.0, -30), at + Vector2(wide / 2.0, -30), at + Vector2(wide / 2.0, -10), at, at + Vector2(-wide / 2.0, -10)])
		draw_colored_polygon(flag, PENNANT)
		flag.append(flag[0])
		draw_polyline(flag, CHOSEN if _cards[i].picked else Color(1, 1, 1, 0.5), 1.5, true)
		draw_string(font, at + Vector2(-font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x / 2.0, -14), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("f3e9d2"))
