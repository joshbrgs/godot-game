class_name ControlsPage
extends VBoxContainer
## Lists every control, for the mouse and keyboard next to the gamepad.

signal closed

## By tab: what it does, mouse and keyboard, gamepad.
const CONTROLS: Dictionary[String, Array] = {
	"Orders": [
		["Select", "Click. Shift and drag for a box", "A, hold to paint"],
		["Move, attack, gather, work, repair", "Right-click", "X"],
		["Board a boat / land", "Right-click the boat / the shore", "X on it"],
		["Attack-move: fight on the way", "F", "RT"],
		["Patrol to the pointer", "P", "LT + D-pad up"],
		["Stance of units / open or bar a gate", "V", "D-pad up"],
		["Abilities; again for the next spell", "G", "LT + D-pad down"],
		["Sneak", "C", "LT + B"],
		["Night watch around a keep or village", "U, or the button", "LT + RB"],
		["Ladder at an enemy wall, trap on a road or in woods, or powder", "J, or the button", "LT + LB"],
		["Lead in person / let go", "Enter", "LT + Y / Back"],
		["Stop / cancel training / send garrison out", "X", "D-pad down"],
		["Add to selection / queue orders", "Hold Shift", "Hold LT"],
		["All of one kind / a whole wall", "Double-click", "A twice"],
		["Whole army / everyone on screen", "Tab / Space", "LB / RB"],
		["Sections I to VIII of the army", "1-8 selects, Ctrl+1-8 puts them in it", "-"],
		["Remember any selection", "Ctrl+9 or 0 sets, 9 or 0 selects", "-"],
		["Train five at once", "Shift-click", "LT + A"],
	],
	"Building": [
		["Man a wall or building, make a lord", "Right-click it", "X on it"],
		["Build, train or upgrade", "The Build button or B, then B and [ ]", "Y, D-pad left and right"],
		["Turn a building, before or after", "R", "D-pad up"],
		["Move a building; it is put up again", "Shift+R or the button", "LT + D-pad up"],
		["Draw a wall, road or earthwork; R for height", "Hold and drag", "Hold A and move"],
		["Idle worker", ". or the button", "-"],
		["Upgrades", "T", "Press right stick"],
		["Demolish", "Delete", "Back"],
	],
	"The realm": [
		["Sleep until morning", "Z or the button", "LT + Back"],
		["Army, armoury and wagons", "I", "LT + press right stick"],
		["Captain: level, stats and skills", "L", "LT + press right stick, LB"],
		["Court: lords, feasts and truces", "K", "LT + press right stick, RB twice"],
		["Notices: what people pay for", "O", "LT + press right stick, LB twice"],
		["Map and waypoints", "M", "LT + press right stick, then LB"],
		["Explain what is selected", "N, or click its panel", "LT + press left stick"],
		["Go to a keep", "H, or the minimap", "Press left stick"],
		["Camera", "Drag the map or WASD, Q and E, wheel", "Sticks"],
		["Menu", "Esc or F10", "Start"],
		["Turn the pages of a menu", "Click a tab", "LB / RB"],
	],
	"In person": [
		["Strike, or draw and loose", "Hold and let go of left", "RT"],
		["Raise shield or weapon, or left hand", "Right-click", "LT"],
		["Side of a blow or block", "Flick the mouse", "Flick the right stick"],
		["Sprint: hold, or tap to keep going", "Shift", "Press left stick"],
		["Sneak / ability", "C / G", "B / Y"],
		["Waypoint where you look; again to remove", "X", "A"],
		["Other weapon, or a beast no more", "Q", "D-pad right"],
		["Door, gate, horse; hold to chop, dig", "E", "X"],
		["Orders to the army: whom, then what", "Tab, 1-8, then click", "LB, D-pad, then A"],
		["Your squad: follow / hold / charge", "1 / 2 / 3", "D-pad left / down / up"],
		["Inventory", "I", "Press right stick, LB"],
		["Equipment", "T", "Press right stick"],
		["Skills", "L", "Press right stick, RB"],
		["Turn the pages of a menu", "Click a tab", "LB / RB"],
		["Back to the map", "Enter", "Back"],
	],
}

var _tabs := PageTabs.new()
var _lists: Array[GridContainer] = []
var _back := Button.new()


func _ready() -> void:
	custom_minimum_size = SettingsPage.SIZE
	add_theme_constant_override(&"separation", 14)
	add_child(_tabs)
	_tabs.fill(PackedStringArray(CONTROLS.keys()))
	_tabs.turned.connect(_turn_to)
	for tab in CONTROLS:
		var grid := GridContainer.new()
		grid.columns = 3
		grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override(&"h_separation", 34)
		grid.add_theme_constant_override(&"v_separation", 5)
		add_child(grid)
		_lists.append(grid)
		for heading: String in ["", "Mouse and keyboard", "Gamepad (Xbox names)"]:
			_add(grid, heading, &"Name")
		for line: Array in CONTROLS[tab]:
			_add(grid, line[0], &"Quiet")
			_add(grid, line[1], &"")
			_add(grid, line[2], &"")
	_back.text = "Back"
	_back.custom_minimum_size.y = 42
	_back.pressed.connect(closed.emit)
	add_child(_back)
	_turn_to(0)


func open() -> void:
	show()
	_back.grab_focus()


func _turn_to(index: int) -> void:
	for i in _lists.size():
		_lists[i].visible = i == index


func _add(grid: GridContainer, text: String, variation: StringName) -> void:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override(&"font_size", 17 if variation == &"Name" else 16)
	grid.add_child(label)
