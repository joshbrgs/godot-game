class_name ControlsPage
extends VBoxContainer
## Lists every control, for the mouse and keyboard next to the gamepad.

signal closed

## What it does, mouse and keyboard, gamepad.
const CONTROLS: Array[Array] = [
	["Select", "Click. Shift and drag for a box", "A, hold to paint"],
	["Move, attack, gather, work, repair", "Right-click", "X"],
	["Man a wall or building, make a lord", "Right-click it", "X on it"],
	["Board a boat / land", "Right-click the boat / the shore", "X on it"],
	["Attack-move: fight on the way", "F", "RT"],
	["Patrol to the pointer", "P", "LT + D-pad up"],
	["Stance of units / open or bar a gate", "V", "D-pad up"],
	["Abilities; again for the next spell", "G", "LT + D-pad down"],
	["Sneak", "C", "LT + B"],
	["Ladder at an enemy wall, trap on a road or in woods, or powder", "J, or the button", "LT + LB"],
	["Lead in person / let go", "Enter", "LT + Y / Back"],
	["Stop / cancel training / send garrison out", "X", "D-pad down"],
	["Add to selection / queue orders", "Hold Shift", "Hold LT"],
	["Build, train or upgrade", "The buttons, or B and [ ]", "Y, D-pad left and right"],
	["Turn a building, before or after", "R", "D-pad up"],
	["Move a building; it is put up again", "Shift+R or the button", "LT + D-pad up"],
	["Draw a wall, road or earthwork; R for height", "Hold and drag", "Hold A and move"],
	["All of one kind / a whole wall", "Double-click", "A twice"],
	["Whole army / everyone on screen", "Tab / Space", "LB / RB"],
	["Sleep until morning", "Z or the button", "LT + Back"],
	["Idle worker", ". or the button", "-"],
	["Control groups", "Ctrl+0-9 sets, 0-9 selects", "-"],
	["Upgrades", "T", "Press right stick"],
	["Army, armoury and wagons", "I", "LT + press right stick"],
	["Captain: level, stats and skills", "L", "LB from the army"],
	["Court: lords, feasts and truces", "K", "RB from the army"],
	["Explain what is selected", "N, or click its panel", "LT + press left stick"],
	["Go to a keep", "H, or the minimap", "Press left stick"],
	["Demolish", "Delete", "Back"],
	["Camera", "Drag the map or WASD, Q and E, wheel", "Sticks"],
	["Menu", "Esc or F10", "Start"],
	["In person: strike, or draw and loose", "Hold and let go of left", "RT"],
	["In person: raise shield or weapon, or left hand", "Right-click", "LT"],
	["In person: side of a blow or block", "Flick the mouse", "Flick the right stick"],
	["In person: run / sneak / ability", "Shift / C / G", "Press left stick / B / Y"],
	["In person: other weapon, or a beast no more", "Q", "D-pad right"],
	["In person: door, gate, horse; hold to chop, dig", "E", "X"],
	["In person: follow / hold / charge", "1 / 2 / 3", "D-pad left / down / up"],
]

var _back: Button


func _ready() -> void:
	var heading := Label.new()
	heading.text = "Controls"
	heading.theme_type_variation = &"Heading"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(heading)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override(&"h_separation", 34)
	grid.add_theme_constant_override(&"v_separation", 1)
	add_child(grid)
	for title: String in ["", "Mouse and keyboard", "Gamepad (Xbox names)"]:
		_add(grid, title, &"Name")
	for line in CONTROLS:
		_add(grid, line[0], &"Quiet")
		_add(grid, line[1], &"")
		_add(grid, line[2], &"")
	_back = Button.new()
	_back.text = "Back"
	_back.custom_minimum_size.y = 42
	_back.pressed.connect(closed.emit)
	add_child(_back)


func open() -> void:
	show()
	_back.grab_focus()


func _add(grid: GridContainer, text: String, variation: StringName) -> void:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	if variation != &"Name":
		label.add_theme_font_size_override(&"font_size", 15)
	grid.add_child(label)
