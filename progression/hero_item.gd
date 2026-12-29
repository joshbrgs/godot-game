class_name HeroItem
extends Resource
## Something for a hero to wear or carry.

enum Slot { WEAPON, ARMOUR, TRINKET }
enum Shop { KEEP, MARKET, TAVERN }

const SLOT_NAMES: PackedStringArray = ["Weapon", "Armour", "Trinket"]

@export var id: StringName
@export var display_name: String
@export_multiline var description := ""
@export var slot := Slot.WEAPON
## Ids of the hero classes that can use it. Empty for all.
@export var classes: Array[StringName] = []
@export var cost: Cost
@export var shop := Shop.KEEP
## The least tier of the building that sells it.
@export var tier := 1
@export var effects: Array[TechEffect] = []


func suits(kind: HeroClass) -> bool:
	return classes.is_empty() or kind.id in classes
