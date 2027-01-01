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
## Whoever lies there, if it is a body that can be searched: the name of their mesh, what they are called, whose they
## were, how large, and which way they lie. Empty for a heap of things. See [Remains].
var who := {}
## The fight they fell in, as long as it isn't decided who gets what they had; see [BattleSystem].
var battle: Battle
## The one who is still seen falling there. Until that is over, [member model] is hidden.
var falling: Node3D


func is_body() -> bool:
	return not who.is_empty()


func is_empty() -> bool:
	return arrows == 0 and CargoSystem.describe(haul).is_empty()


## What to call it: "the fallen Archer".
func title() -> String:
	return "the fallen %s" % who.name if who else ""


## For the screen, e.g. "40 gold, Kite Shields, 12 arrows".
func describe() -> String:
	var text := CargoSystem.describe(haul)
	if arrows > 0:
		text += "%s%d arrows" % [", " if text else "", arrows]
	return text


func save_state() -> Dictionary:
	return {haul = haul, arrows = arrows, position = position, since = since, known = known.keys(), who = who}


static func from_state(state: Dictionary) -> Spoils:
	var heap := Spoils.new()
	heap.haul = state.haul
	heap.arrows = state.arrows
	heap.position = state.position
	heap.since = state.since
	heap.who = state.get("who", {})
	for player_id: int in state.known:
		heap.known[player_id] = true
	return heap
