class_name Cost
extends Resource

@export var gold := 0
@export var wood := 0
@export var ore := 0
@export var food := 0


## A rough single number, for comparing prices.
func total() -> int:
	return gold + wood + ore + food


func scaled(share: float) -> Cost:
	var other := Cost.new()
	other.gold = roundi(gold * share)
	other.wood = roundi(wood * share)
	other.ore = roundi(ore * share)
	other.food = roundi(food * share)
	return other


func amount(kind: Account.Kind) -> int:
	return [gold, wood, ore, food][kind]


## The price of [param count] of these.
func describe(count := 1) -> String:
	var parts := PackedStringArray()
	for part: Array in [[gold, "gold"], [wood, "wood"], [ore, "ore"], [food, "food"]]:
		if part[0] > 0:
			parts.append("%d %s" % [part[0] * count, part[1]])
	return ", ".join(parts) if parts else "free"
