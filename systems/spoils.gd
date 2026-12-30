class_name Spoils
extends RefCounted
## A heap of what is left on a battlefield, for whoever gets there first. See [SpoilsSystem].

## The same as what a wagon carries; see [CargoSystem].
var haul := {}
var arrows := 0
var position := Vector3.ZERO
## Match time at which something was last added.
var since := 0.0
## Players who have seen it, and remember where it is.
var known: Dictionary[int, bool] = {}
## Null until it is shown.
var model: Node3D


func is_empty() -> bool:
	return arrows == 0 and CargoSystem.describe(haul).is_empty()


## For the screen, e.g. "40 gold, Kite Shields, 12 arrows".
func describe() -> String:
	var text := CargoSystem.describe(haul)
	if arrows > 0:
		text += "%s%d arrows" % [", " if text else "", arrows]
	return text


func save_state() -> Dictionary:
	return {haul = haul, arrows = arrows, position = position, since = since, known = known.keys()}


static func from_state(state: Dictionary) -> Spoils:
	var heap := Spoils.new()
	heap.haul = state.haul
	heap.arrows = state.arrows
	heap.position = state.position
	heap.since = state.since
	for player_id: int in state.known:
		heap.known[player_id] = true
	return heap
