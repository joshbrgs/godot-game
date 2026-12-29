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
## Share of the price that destroying a building brings in.
@export var plunder := 0.0
## Whether they can catch a [Curse].
@export var is_human := false

## Standard models and icons, and what it has instead.
@export var models: Dictionary[Mesh, Mesh] = {}
@export var icons: Dictionary[Texture2D, Texture2D] = {}
## What its wood, stone and thatch look like, to multiply with the usual colours.
@export var wood := Color.WHITE
@export var stone := Color.WHITE
@export var thatch := Color.WHITE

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
