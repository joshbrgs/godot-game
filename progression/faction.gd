class_name Faction
extends Resource
## What makes one people different from the others. Everything here changes or replaces something standard, so
## whatever a faction doesn't mention works the same for everyone.

@export var id: StringName
@export var display_name: String
## Who they are, and what they are good and bad at.
@export_multiline var description := ""

## Its own units, each by the id of the standard one it trains instead.
@export var units: Dictionary[StringName, UnitData] = {}
## In force from the beginning, like a shared [Technology].
@export var effects: Array[TechEffect] = []
## Gold that every villager pays per second, even far from any market; see [EconomySystem].
@export var tax := 0.0
## Gold they start with beyond what everybody has.
@export var treasury := 0
## How much cheaper horses are for them, as a share. Their computer players build an army around cavalry, too.
@export var horse_trade := 0.0
## Share of the price that destroying a building brings in.
@export var plunder := 0.0
## How much more they find on those they defeat and in keeps they take, as a share.
@export var looting := 0.0
## How much more their boats catch, as a share.
@export var fishing := 0.0
## Whoever comes ashore from a boat of theirs is this much quicker and hits this much harder for a while, as a share; see
## [method Unit.storm_ashore].
@export var landfall := 0.0
## Their axes split shields.
@export var splits_shields := false
## Whether they can catch a [Curse].
@export var is_human := false

## Lives on hunting and on the dead rather than on wheat; see [AppetiteSystem].
@export var eats_meat := false
## Nights in the open cost them nothing; see [RestSystem].
@export var never_sleeps := false
## Goes over walls without a ladder; see [ClimbSystem].
@export var climbs_walls := false
## The grass dies around their keeps; see [Blight].
@export var blights_land := false
## Thinks well of effigies and of whoever is feared, and little of mercy; see [method CourtSystem.judge].
@export var is_cruel := false
## How many more fit into each home, as a share. Their army may be larger by half as much.
@export var brood := 0.0
## How much more they get out of what a smithy can learn, as a share. If any, their smiths also make armour a tier
## earlier, and cheaper; see [CargoSystem].
@export var smithcraft := 0.0
## Rest does them good anywhere, and among trees twice as much; see [RecoverySystem].
@export var mends_alone := false
## Hard to see when they sneak, and quick; their traps are cheaper and worse to walk into, and they notice those of others.
@export var woodcraft := false
## The woods close in around their keeps; see [ElderGroves].
@export var grows_woods := false
## Begins at a bay of the sea, with a boathouse and a boat that are there already.
@export var by_the_water := false
## Sets powder charges at buildings, and buries kegs instead of digging pits; see [PowderSystem].
@export var has_powder := false
## How much gold comes out of their mines with the ore, as a share of it; see [EconomySystem].
@export var veins := 0.0
## What they call a keep, if anything else.
@export var keep_name := ""
## Ids of buildings that they have no use for.
@export var never_builds: Array[StringName] = []

## Standard models and icons, and what it has instead.
@export var models: Dictionary[Mesh, Mesh] = {}
@export var icons: Dictionary[Texture2D, Texture2D] = {}
## What its wood, stone and thatch look like, to multiply with the usual colours.
@export var wood := Color.WHITE
@export var stone := Color.WHITE
@export var thatch := Color.WHITE
## Of whoever has no colours of their own, and of a captain's hands.
@export var skin := Color("c99a78")

## For making up the names of its people.
@export var first_names := PackedStringArray()
@export var bynames := PackedStringArray()
## Names of standard units in descriptions, and of its own to put there. The longer of two alike comes first.
@export var words: Dictionary[String, String] = {}


## What it trains instead of a standard unit.
func own(unit: UnitData) -> UnitData:
	return units.get(unit.id, unit)


func model(standard: Mesh) -> Mesh:
	return models.get(standard, standard)


func icon(standard: Texture2D) -> Texture2D:
	return icons.get(standard, standard)


func wording(text: String) -> String:
	# In two steps, or "Riders" would become "Stag Riders" and then "Stag Stag Riders".
	var standard := words.keys()
	for i in standard.size():
		text = text.replace(standard[i], "{%d}" % i)
	for i in standard.size():
		text = text.replace("{%d}" % i, words[standard[i]])
	return text
