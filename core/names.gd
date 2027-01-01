class_name Names
extends RefCounted
## Makes up names for people of note.

const FIRST: PackedStringArray = [
	"Hrodgar", "Sigrun", "Ulfar", "Astrid", "Torvald", "Ylva", "Brannoch", "Eydis", "Kjell", "Ragna",
	"Osric", "Thyra", "Halvard", "Ingrith", "Varek", "Solveig", "Dagmar", "Eirik", "Runa", "Aldric",
]
const BYNAMES: PackedStringArray = [
	"Stonehand", "the Grey", "Wolfsbane", "Ironbrow", "the Quiet", "Frostmantle", "Oathkeeper", "Ravenmark",
	"the Unbowed", "Hearthward", "Longstride", "Emberheart", "the Stern", "Deepwell", "Thornshield",
]


static func random(faction: Faction = null) -> String:
	var first := faction.first_names if faction and faction.first_names else FIRST
	var bynames := faction.bynames if faction and faction.bynames else BYNAMES
	return "%s %s" % [first[randi() % first.size()], bynames[randi() % bynames.size()]]


## The same one for the same [param number].
static func of(number: int, faction: Faction = null) -> String:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(number)
	var first := faction.first_names if faction and faction.first_names else FIRST
	var bynames := faction.bynames if faction and faction.bynames else BYNAMES
	return "%s %s" % [first[dice.randi() % first.size()], bynames[dice.randi() % bynames.size()]]
