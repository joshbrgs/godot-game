class_name Hex
extends Resource
## A curse that witches lay on a squad for a few seconds. Not to be mixed up with a [Curse], which stays in the blood.
## Nobody is under two at once: the newer one takes the place of the other.

## All there are, for reading a saved match.
const ALL: Dictionary[StringName, String] = {
	&"winters_grip": "res://data/hexes/winters_grip.tres",
	&"ravens_doom": "res://data/hexes/ravens_doom.tres",
	&"frostbite": "res://data/hexes/frostbite.tres",
	&"cinders": "res://data/hexes/cinders.tres",
}

@export var id: StringName
@export var display_name: String
## Less for whoever has armour against magic.
@export var seconds := 10.0
## Share of their speed that is left to them, and of how fast they strike.
@export var pace := 1.0
@export var rate := 1.0
## How much more every blow hurts, as a share.
@export var frailty := 0.0
## Share of full health that it eats per second. It never kills anybody by itself.
@export var rot := 0.0
## Wounds don't close.
@export var festers := false
@export var color := Color.WHITE


static func find(which: StringName) -> Hex:
	return load(ALL[which]) if ALL.has(which) else null
