class_name SwiftPart
extends ItemPart
## Light in the hand: the bearer strikes more often.

@export var faster := 1.15


func rate() -> float:
	return faster


func describe() -> String:
	return "%d%% faster" % roundi((faster - 1.0) * 100)
