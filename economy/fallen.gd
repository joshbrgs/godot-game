class_name Fallen
extends RefCounted
## Someone of rank who died in the field, and whose body still lies there. See [BurialSystem].

var name := ""
var rank := 0
## The unit they led, and whose they were.
var type := &""
var owner_id := 0
var position := Vector3.ZERO
## Match time of their death, or of when they were last moved.
var since := 0.0
var yaw := 0.0
## What is seen of them, if they don't lie where they fell any more. Null on a wagon.
var model: Node3D
## Otherwise, what [SpoilsSystem] shows of them.
var remains: Spoils


## Whether the local player sees them there.
func is_seen() -> bool:
	var shown := model if model else remains.model if remains else null
	return shown != null and (shown.visible or (remains != null and is_instance_valid(remains.falling)))


## For example "Captain Aulus Varro".
func title() -> String:
	return title_of(save_state())


## Same for one that is kept as plain data, on a wagon or in a grave.
static func title_of(state: Dictionary) -> String:
	return "%s %s" % [Squad.RANKS[state.rank] if state.type else "Lord", state.name]


func save_state() -> Dictionary:
	return {name = name, rank = rank, type = type, owner = owner_id, position = position, since = since, yaw = yaw}


static func from_state(state: Dictionary) -> Fallen:
	var fallen := Fallen.new()
	fallen.name = state.name
	fallen.rank = state.rank
	fallen.type = state.type
	fallen.owner_id = state.owner
	fallen.position = state.position
	fallen.since = state.since
	fallen.yaw = state.get("yaw", 0.0)
	return fallen
