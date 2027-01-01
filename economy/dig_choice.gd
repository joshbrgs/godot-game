class_name DigChoice
extends Resource
## Something the owner of a dig camp can decide. Shown like anything else that a building offers.

const ICONS := "res://art/icons/%s"
## Name, what it means, icon, gold, wood, food.
const ALL: Dictionary[StringName, Array] = {
	&"stop": ["Stop digging", "Everyone puts down their shovels. What was found stays at the camp, and they can go on later.", "hold", 0, 0, 0],
	&"dig": ["Dig on", "Deeper down there is more to find, and more that would rather not be found.", "hammer", 0, 0, 0],
	&"break_camp": ["Break camp", "Loads all that was found onto both wagons. It is yours once they reach one of your keeps, so give them an escort.", "units/ox_wagon.png", 0, 0, 0],
	&"open": ["Break the seal", "Go in as you are. Whatever is in there comes out. The dead can't stand the sun, so noon is better than midnight.", "attack", 0, 0, 0],
	&"fire": ["Burn it out", "Fill the chamber with burning pitch first. Bones don't like that. Someone who can turn into mist only gets angry.", "fire", 0, 150, 0],
	&"silver": ["Silver and chains", "Silver on every blade and across the door. It wounds a vampire and holds it here. The other dead don't care.", "ward", 250, 0, 0],
	&"free": ["Free the prisoner", "Strike off the chains and see who that is.", "heal", 0, 0, 0],
	&"leave": ["Leave them chained", "Somebody had a reason. Dig around them.", "hold", 0, 0, 0],
	&"give": ["Accept the trade", "Bring the food down and leave it in the dark. She teaches you something in return.", "food", 0, 0, 200],
	&"take": ["Take the gold", "It is only a ghost. Those who lie around her are not.", "gold", 0, 0, 0],
}

static var _made: Dictionary[StringName, DigChoice] = {}

var id: StringName
var display_name: String
var description: String
var icon: Texture2D
## Null if it is free.
var cost: Cost


## The same one every time, so that they can be compared.
static func of(kind: StringName) -> DigChoice:
	if not _made.has(kind):
		var choice := DigChoice.new()
		choice.id = kind
		choice.display_name = ALL[kind][0]
		choice.description = ALL[kind][1]
		choice.icon = load(ICONS % (ALL[kind][2] if "/" in ALL[kind][2] else "symbols/%s.svg" % ALL[kind][2]))
		if ALL[kind][3] + ALL[kind][4] + ALL[kind][5] > 0:
			choice.cost = Cost.new()
			choice.cost.gold = ALL[kind][3]
			choice.cost.wood = ALL[kind][4]
			choice.cost.food = ALL[kind][5]
		_made[kind] = choice
	return _made[kind]


static func forget_all() -> void:
	_made.clear()
