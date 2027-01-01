class_name ItemData
extends Resource
## A weapon with a name, made of parts; see [ItemPart]. In a haul, an armoury or a hand it is a dictionary like
## {name = "Frostbrand", kind = AttackData.Kind.BLADE, item = &"frostbrand"}; see [method item] and [Relics].

@export var id: StringName
@export var display_name: String
@export_multiline var description := ""
## Only helps with this kind of attack, and only those who fight like that take it up.
@export var kind := AttackData.Kind.BLADE
@export var parts: Array[ItemPart] = []
## For great weapons: what a captain who bears it holds in both hands, and what that does then; see [ArmData].
@export var arm: StringName
## Well made, but there are many like it: it is found any number of times, and laid down for anything better.
@export var is_common := false


func item() -> Dictionary:
	var made := {name = display_name, kind = kind, item = id}
	if arm:
		made.arm = arm
	return made


func damage() -> float:
	var total := 0.0
	for part in parts:
		total += part.damage()
	return total


func against(striker: Unit, target: Unit) -> float:
	var factor := 1.0
	for part in parts:
		factor *= part.against(striker, target)
	return factor


func averts(of: AttackData.Kind) -> float:
	var total := 0.0
	for part in parts:
		total += part.averts(of)
	return total


func rate() -> float:
	var factor := 1.0
	for part in parts:
		factor *= part.rate()
	return factor


## E.g. "+30% damage. Half as much again against whatever the sun burns".
func describe() -> String:
	return describe_parts(parts)


static func describe_parts(of: Array[ItemPart]) -> String:
	var said := PackedStringArray()
	for part in of:
		var text := part.describe()
		if text:
			said.append(text)
	var joined := ". ".join(said)
	return joined.left(1).to_upper() + joined.substr(1)
