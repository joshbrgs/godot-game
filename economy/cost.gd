class_name Cost
extends Resource

@export var gold := 0
@export var wood := 0
@export var essence := 0


## A rough single number, for comparing prices.
func total() -> int:
	return gold + wood + essence


func describe() -> String:
	var parts := PackedStringArray()
	if gold > 0:
		parts.append("%d gold" % gold)
	if wood > 0:
		parts.append("%d wood" % wood)
	if essence > 0:
		parts.append("%d essence" % essence)
	return ", ".join(parts) if parts else "free"
