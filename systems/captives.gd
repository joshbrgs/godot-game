class_name Captives
extends RefCounted
## Some soldiers of one kind, or a lord, whom somebody holds in the dungeon of their keep. See [PrisonSystem].

var id := 0
## Who holds them, and whose they were.
var captor := 0
var owner_id := 0
## What they are, as an id of [UnitData].
var kind: StringName
var count := 1
var rank := 0
## Match time at which they were taken.
var since := 0.0
## As [member Garrison.lord], if it is one. Empty for soldiers.
var lord := {}
## Until when their own ruler has to answer what is asked for them, and when they can be asked again.
var asked_until := -INF
var ask_again := -INF


func is_lord() -> bool:
	return not lord.is_empty()


func save_state() -> Array:
	return [id, captor, owner_id, kind, count, rank, since, lord, asked_until, ask_again]


static func from_state(state: Array) -> Captives:
	var captives := Captives.new()
	captives.id = state[0]
	captives.captor = state[1]
	captives.owner_id = state[2]
	captives.kind = state[3]
	captives.count = state[4]
	captives.rank = state[5]
	captives.since = state[6]
	captives.lord = state[7]
	captives.asked_until = state[8]
	captives.ask_again = state[9]
	return captives
