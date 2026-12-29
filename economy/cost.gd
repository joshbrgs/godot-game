class_name Cost
extends Resource

@export var gold := 0
@export var wood := 0
@export var essence := 0


## A rough single number, for comparing prices.
func total() -> int:
	return gold + wood + essence


## The price of [param count] of these.
func describe(count := 1) -> String:
	var parts := PackedStringArray()
	if gold > 0:
		parts.append("%d gold" % (gold * count))
	if wood > 0:
		parts.append("%d wood" % (wood * count))
	if essence > 0:
		parts.append("%d essence" % (essence * count))
	return ", ".join(parts) if parts else "free"
