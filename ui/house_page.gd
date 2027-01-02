class_name HousePage
extends VBoxContainer
## In the start menu: the renown of the player's house, what it earned, and every realm that came before. See [House].

signal closed

const HAVE := Color("ffd97a")
const YET := Color(1, 1, 1, 0.45)

var _back: Button


func _init() -> void:
	add_theme_constant_override(&"separation", 12)


func open() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var points := House.renown()
	_line(self, House.title(points), &"Heading").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var at := House.step(points)
	_line(self, "%d renown%s. Ambitions in a match earn it, whether you win or not" % [points,
			", %d more for the next heirloom" % (House.STEPS[at + 1][0] - points) if at + 1 < House.STEPS.size() else ""], &"Quiet").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override(&"separation", 36)
	add_child(columns)
	var left := _column(columns, "Heirlooms, one for each new realm", 430.0)
	for step in House.STEPS.slice(1):
		var has: bool = points >= step[0]
		var row := VBoxContainer.new()
		row.add_theme_constant_override(&"separation", 0)
		left.add_child(row)
		_line(row, step[3] if has else "%s, with %d renown" % [step[3], step[0]], &"").add_theme_color_override(&"font_color", HAVE if has else YET)
		_line(row, step[4], &"Quiet")
	var right := _column(columns, "Realms that came before", 500.0)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = 400.0
	scroll.focus_mode = Control.FOCUS_ALL
	right.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override(&"separation", 12)
	scroll.add_child(rows)
	var realms := House.realms()
	if realms.is_empty():
		_line(rows, "None yet. This one is up to you", &"Quiet")
	for realm in realms:
		var row := VBoxContainer.new()
		row.add_theme_constant_override(&"separation", 0)
		rows.add_child(row)
		var days := int(realm.get("days", 1))
		_line(row, "%s, %s. %d renown" % [realm.get("people", "") if realm.get("people") else "A realm", "1 day" if days == 1 else "%d days" % days, int(realm.points)], &"")
		var told: Array = ([realm.leader] if realm.get("leader") else []) + Array(realm.get("deeds", [])) + ([realm.outcome] if realm.get("outcome") else [])
		_line(row, ". ".join(told) if told else "Nothing was written down", &"Quiet")
	_back = Button.new()
	_back.text = "Back"
	_back.custom_minimum_size.y = 42.0
	_back.pressed.connect(func() -> void: closed.emit())
	add_child(_back)
	_back.grab_focus()


func _column(parent: Container, heading: String, width: float) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = width
	column.add_theme_constant_override(&"separation", 9)
	parent.add_child(column)
	_line(column, heading, &"Heading").add_theme_font_size_override(&"font_size", 18)
	return column


func _line(parent: Container, text: String, kind: StringName) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = kind
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label
