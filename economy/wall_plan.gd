class_name WallPlan
extends Resource
## Something to order for the walls around a keep or village. Shown like anything else that it offers; see [TownWalls].

## Name, what it means, icon.
const ALL: Dictionary[StringName, Array] = {
	&"ring": ["Wall it in", "A palisade all the way around, with a gate on each side. It goes around what you have built, and needs none where there is water or a cliff. Workers put it up as wood comes in: 6 for a section, 40 for a gate. Then nobody gets in without ladders, rams or siege engines.", "res://art/icons/buildings/wall_1.png"],
	&"outer": ["Outer wall", "A second ring further out, with room for more houses in between. Whoever gets over it still has the first one before them.", "res://art/icons/buildings/palisade_gate_1.png"],
	&"stone": ["Walls of stone", "Turns every section of it to stone, a few at a time, for 12 gold each. Only siege engines do real harm to those.", "res://art/icons/buildings/wall_2.png"],
	&"fortify": ["Fortify the walls", "Makes every section higher and stronger still, a few at a time, for 25 gold each. Needs a Stronghold.", "res://art/icons/buildings/wall_3.png"],
	&"pause": ["Put the wall on hold", "Nothing more is spent on it until you say so.", "res://art/icons/symbols/stop.svg"],
	&"resume": ["Go on with the wall", "Workers close what is open.", "res://art/icons/symbols/hammer.svg"],
}

static var _made: Dictionary[StringName, WallPlan] = {}

var id: StringName
var display_name: String
var description: String
var icon: Texture2D
## Paid for section by section.
var cost: Cost


## The same one every time, so that they can be compared.
static func of(kind: StringName) -> WallPlan:
	if not _made.has(kind):
		var plan := WallPlan.new()
		plan.id = kind
		plan.display_name = ALL[kind][0]
		plan.description = ALL[kind][1]
		plan.icon = load(ALL[kind][2])
		_made[kind] = plan
	return _made[kind]


static func forget_all() -> void:
	_made.clear()
