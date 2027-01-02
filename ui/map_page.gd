class_name MapPage
extends BookPage
## The whole map, large, with everything one knows of. A click puts a waypoint there for the compass, or takes it away.

const WIDE := 490.0
const LIST_WIDTH := 400.0
const KINDS: Dictionary[Landmarks.Kind, String] = {
	Landmarks.Kind.KEEP: "Your keep", Landmarks.Kind.VILLAGE: "Your village", Landmarks.Kind.INN: "Inn", Landmarks.Kind.ENEMY: "Enemy keep", Landmarks.Kind.LAIR: "Lair",
	Landmarks.Kind.DEPTHS: "Mine or temple", Landmarks.Kind.DIG: "Dig or other find", Landmarks.Kind.QUEST: "Promised work", Landmarks.Kind.WAYPOINT: "Waypoint",
}


## The small map's picture, drawn large, with names and signs.
class Chart:
	extends Minimap

	func _gui_input(event: InputEvent) -> void:
		var button := event as InputEventMouseButton
		if button and button.pressed and button.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			game.landmarks.toggle(_world_at(button.position))
			accept_event()

	func _draw_dots() -> void:
		super()
		var font := get_theme_font(&"font", &"Label")
		for mark in game.landmarks.all():
			Landmarks.draw(_dots, mark.kind, _map_at(mark.at), 7.0, Landmarks.COLORS[mark.kind])
			if mark.kind in [Landmarks.Kind.KEEP, Landmarks.Kind.VILLAGE, Landmarks.Kind.WAYPOINT]:
				var wide := font.get_string_size(mark.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
				var at := (_map_at(mark.at) + Vector2(-wide / 2.0, 22)).clamp(Vector2(4, 14), size - Vector2(wide + 4.0, 4))
				_dots.draw_string_outline(font, at, mark.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 5, Color(0, 0, 0, 0.8))
				_dots.draw_string(font, at, mark.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Landmarks.COLORS[mark.kind])

	## In person, an arrow for where one looks.
	func _draw_view() -> void:
		var own := controller.captain.unit()
		if own == null:
			super()
			return
		var at := _map_at(game.interiors.outside(own.global_position))
		var arrow := PackedVector2Array()
		for point: Vector2 in [Vector2(0, -11), Vector2(7, 8), Vector2(0, 4), Vector2(-7, 8)]:
			arrow.append(at + point.rotated(-controller.captain.yaw))
		_dots.draw_colored_polygon(arrow, Color.WHITE)
		_dots.draw_polyline(arrow + PackedVector2Array([arrow[0]]), Color.BLACK, 1.5, true)


class Sign:
	extends Control
	var kind: Landmarks.Kind

	func _draw() -> void:
		Landmarks.draw(self, kind, size / 2.0, 7.0, Landmarks.COLORS[kind])


var _chart := Chart.new()
var _list: VBoxContainer
var _made_for := []


func _init() -> void:
	title = "Map"
	action = &"map"
	action_in_person = &"map"


func _ready() -> void:
	super()
	_chart.custom_minimum_size = Vector2(WIDE, WIDE)
	_chart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_chart.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_chart.mouse_default_cursor_shape = Control.CURSOR_CROSS
	var look := ShaderMaterial.new()
	look.shader = preload("res://shaders/minimap.gdshader")
	_chart.material = look
	var dots := Control.new()
	dots.name = "Dots"
	dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dots.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_chart.add_child(dots)
	_columns.add_child(_chart)
	var side := _column(_columns, "Waypoints", LIST_WIDTH)
	_label(side, "Click the map to put one down for your compass, or to take it away. In person, X marks what you look at.", &"Quiet")
	_list = VBoxContainer.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(_list)
	var legend := GridContainer.new()
	legend.columns = 2
	legend.add_theme_constant_override(&"h_separation", 26)
	side.add_child(legend)
	for kind in KINDS:
		var row := HBoxContainer.new()
		row.custom_minimum_size.x = LIST_WIDTH / 2.0 - 20.0
		var sign_of := Sign.new()
		sign_of.kind = kind
		sign_of.custom_minimum_size = Vector2(24, 24)
		row.add_child(sign_of)
		_label(row, KINDS[kind], &"Quiet").size_flags_horizontal = Control.SIZE_EXPAND_FILL
		legend.add_child(row)


## [param small] has the picture already.
func share(small: Minimap) -> void:
	_chart.borrow(small)


## One's own keeps, villages and what one has promised, to send the compass there without pointing at the map.
func _refresh() -> void:
	var offered := game.landmarks.all().filter(func(mark: Landmarks.Mark) -> bool:
		return mark.kind in [Landmarks.Kind.WAYPOINT, Landmarks.Kind.QUEST, Landmarks.Kind.LAIR, Landmarks.Kind.ENEMY]).slice(-7)
	var made_for := offered.map(func(mark: Landmarks.Mark) -> Array: return [mark.kind, mark.at, mark.name])
	if made_for == _made_for:
		return
	_made_for = made_for
	var held := get_viewport().gui_get_focus_owner()
	var index := held.get_index() if held and held.get_parent() == _list else -1
	_clear(_list)
	for mark: Landmarks.Mark in offered:
		var row := _row(_list, null, ("Take away: %s" if mark.kind == Landmarks.Kind.WAYPOINT else "Mark: %s") % mark.name)
		row.add_theme_color_override(&"font_color", Landmarks.COLORS[mark.kind])
		row.pressed.connect(func() -> void: game.landmarks.toggle(mark.at))
	if index >= 0 and _list.get_child_count() > 0:
		(_list.get_child(mini(index, _list.get_child_count() - 1)) as Button).grab_focus()
