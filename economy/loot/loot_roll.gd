class_name LootRoll
extends RefCounted
## What a [LootTable] needs to know while it is rolled.

var random: RandomNumberGenerator
## Goods are multiplied by this: the level of a delve, the tier of a keep, how much a faction loots.
var scale := 1.0
## Names of what may only be found once and already was. What is found while rolling is added.
var taken: Dictionary = {}
## The [enum AttackData.Kind] of those who had it, for the weapons among it, or -1 for any.
var weapon := -1


func _init(p_random: RandomNumberGenerator, p_scale := 1.0, p_taken := {}) -> void:
	random = p_random
	scale = p_scale
	taken = p_taken
