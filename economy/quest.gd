class_name Quest
extends RefCounted
## Something that people ask for on a notice board, and what they pay. See [QuestSystem].

enum Kind { HUNT, FREE, DELVE, SUPPLY }

var id := 0
var kind := Kind.HUNT
## Whoever pinned it there, and the building that it is about or was pinned at.
var giver := ""
var board := 0
## What it is after: units by id, or a kind of goods by its name.
var what := &""
## The building to free, or the mine or temple to clear.
var target := 0
var position := Vector3.ZERO
var needed := 1
var done := 0
var gold := 0
## When it is taken down again if nobody wants it.
var until := 0.0


func has_place() -> bool:
	return kind == Kind.FREE or kind == Kind.DELVE


func save_state() -> Dictionary:
	return {
		id = id, kind = kind, giver = giver, board = board, what = what, target = target, position = position,
		needed = needed, done = done, gold = gold, until = until,
	}


static func from_state(state: Dictionary) -> Quest:
	var quest := Quest.new()
	for key: String in state:
		quest.set(key, state[key])
	return quest
