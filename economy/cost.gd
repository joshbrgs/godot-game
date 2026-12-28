class_name Cost
extends Resource

@export var gold := 0
@export var essence := 0


func describe() -> String:
	var parts := PackedStringArray()
	if gold > 0:
		parts.append("%d gold" % gold)
	if essence > 0:
		parts.append("%d essence" % essence)
	return ", ".join(parts) if parts else "free"
