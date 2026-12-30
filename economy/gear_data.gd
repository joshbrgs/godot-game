class_name GearData
extends Resource
## Armour or shields for a whole squad. In an armoury or on a wagon it is a dictionary like a weapon with a name, with
## its [member id] as gear: {name = "Mail and Helmets", gear = &"mail"}. See [CargoSystem].

enum Slot { WEAPON, ARMOR, SHIELD }

@export var id: StringName
@export var display_name: String
@export_multiline var description := ""
@export var slot := Slot.ARMOR
## Left empty for what nobody makes any more, and is only found in digs.
@export var cost: Cost
## The keep has to be this far along to make it.
@export var tier := 1
## Share of the damage of each kind that it averts, on top of what else they wear.
@export var averts: Dictionary[AttackData.Kind, float] = {}
## With one, an aimed shot to the head doesn't kill.
@export var has_helmet := false
## Of their speed.
@export var pace := 1.0
## What it adds for a captain who raises the shield; see [LedState].
@export var guard := 0.0
## For shields, how much more it takes to break them than plain ones.
@export var holds := 1.0
## Too heavy or clumsy for those who shoot or cast.
@export var only_melee := false
## Casters wear nothing with iron in it.
@export var has_iron := false
## Worn over the body of a soldier of ordinary size.
@export var mesh: Mesh
## For shields, what a captain sees of it.
@export var held_mesh: Mesh
## What else it does, for rare pieces; see [ItemPart].
@export var parts: Array[ItemPart] = []


func is_rare() -> bool:
	return cost == null


func item() -> Dictionary:
	return {name = display_name, gear = id}


## E.g. "Averts 22% of blades, 18% of arrows. Helmets. 4% slower".
func describe() -> String:
	var shares := PackedStringArray()
	var names: Dictionary[AttackData.Kind, String] = {AttackData.Kind.BLADE: "blades", AttackData.Kind.ARROW: "arrows",
			AttackData.Kind.MAGIC: "magic", AttackData.Kind.CRUSHING: "crushing blows"}
	for kind in averts:
		shares.append("%d%% of %s" % [roundi(averts[kind] * 100), names[kind]])
	var text := "Averts " + ", ".join(shares)
	if has_helmet:
		text += ". Helmets"
	if pace < 1.0:
		text += ". %d%% slower" % roundi((1.0 - pace) * 100)
	if only_melee:
		text += ". Not for archers and casters"
	var more := ItemData.describe_parts(parts)
	if more:
		text += ". " + more
	return text
