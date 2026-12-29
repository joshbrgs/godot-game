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


static func random() -> String:
	return "%s %s" % [FIRST[randi() % FIRST.size()], BYNAMES[randi() % BYNAMES.size()]]
