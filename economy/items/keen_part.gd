class_name KeenPart
extends ItemPart
## It simply hits harder.

@export var bonus := 0.3


func damage() -> float:
	return bonus


func describe() -> String:
	return "+%d%% damage" % roundi(bonus * 100)
