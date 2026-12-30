class_name LootTable
extends Resource
## What there is to find somewhere, made up in the inspector: what is always there, and a few rolls among weighted
## entries, which can be other tables. What it gives is a haul like a wagon's, with arrows in it as well; see
## [CargoSystem]. An entry that has nothing left to give, like a weapon with a name when all of them were found, makes
## way for the others.

## Always given, each once.
@export var always: Array[LootEntry] = []
## One of them for each roll, as likely as its weight.
@export var entries: Array[LootEntry] = []
@export var rolls := 1


## A haul. [param taken] holds the names of what may only be found once.
func roll(random: RandomNumberGenerator, scale := 1.0, taken := {}) -> Dictionary:
	var haul := {}
	roll_into(haul, LootRoll.new(random, scale, taken))
	return haul


## False if nothing in it had anything left to give.
func roll_into(into: Dictionary, with: LootRoll) -> bool:
	var gave := false
	for entry in always:
		gave = entry.roll(into, with) or gave
	for i in rolls:
		var left := entries.duplicate()
		while not left.is_empty():
			var entry := _pick(left, with.random)
			if entry.roll(into, with):
				gave = true
				break
			left.erase(entry)
	return gave


static func _pick(from: Array, random: RandomNumberGenerator) -> LootEntry:
	var total := 0.0
	for entry: LootEntry in from:
		total += entry.weight
	var at := random.randf() * total
	for entry: LootEntry in from:
		at -= entry.weight
		if at < 0.0:
			return entry
	return from[-1]
