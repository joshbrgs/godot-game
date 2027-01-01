class_name Delve
extends RefCounted
## A door in the rock: an abandoned mine, or a forgotten temple. Or that of the castle in the [DarkLands]. What is behind it follows from [member secret], and is only
## there while somebody is inside; see [DelveSystem].

enum Kind { MINE, TEMPLE, CASTLE }

const ROOMS: Array[StringName] = [&"lost_mine", &"temple", &"dread"]
const HARDNESS: PackedStringArray = ["hard", "deadly", "hopeless for most"]
const NAMES: Array[Array] = [
	["Hollow Shaft", "Widow's Gallery", "Blackvein", "The Long Dark", "Ninefathom", "Old Copperdeep", "The Silent Cut", "Webdeep"],
	["Temple of the Last Candle", "Moonless Halls", "The Drowned Choir", "House of Ash", "Temple of the Third Oath", "Vault of Quiet Kings",
		"The Red Chapel", "Stair of Bones"],
	["Castle Morvane", "Nachtfell", "Castle Ostrava", "Vargholt", "Castle Sanguine", "Rabenstein", "The Crooked Crown"],
]
const MOST := 3

var kind := Kind.MINE
## Before the door, on the ground, and which way that looks: an angle about y, 0 being -z.
var position := Vector3.ZERO
var facing := 0.0
var secret := 0
## From 1 to [constant MOST].
var level := 1
## How often something new has moved in.
var refills := 0

## Chambers, by index: those with nobody left, with an empty chest, with a burning fire, and where they noticed someone.
var cleared: Array[int] = []
var opened: Array[int] = []
var lit: Array[int] = []
var awake: Array[int] = []
## Clutches of eggs and webs, by index.
var hatched: Array[int] = []
var torn: Array[int] = []
## Ids of who is in each chamber, while anybody is there to see them.
var guards: Dictionary[int, PackedInt32Array] = {}
var is_peopled := false
## When the last chamber was cleared.
var emptied := INF
## Players who found the door.
var known: Array[int] = []

var model: Node3D

var _layout: DelveLayout


func title() -> String:
	return NAMES[kind][posmod(secret, NAMES[kind].size())]


func room_kind() -> StringName:
	return ROOMS[kind]


func layout() -> DelveLayout:
	if _layout == null:
		_layout = DelveLayout.new(secret, kind == Kind.MINE)
	return _layout


## Something new, for a chamber or whatever else; the same for the same [param what] until it is refilled.
func random(what: int) -> RandomNumberGenerator:
	var made := RandomNumberGenerator.new()
	made.seed = hash([secret, refills, what])
	return made


## The door is shut behind the last one out. Whoever still lives will be back in place.
func forget_guards() -> void:
	guards.clear()
	awake.clear()
	is_peopled = false


func refill() -> void:
	refills += 1
	level = mini(level + 1, MOST)
	for each: Array in [cleared, opened, lit, awake, hatched, torn]:
		each.clear()
	guards.clear()
	is_peopled = false
	emptied = INF


func save_state() -> Dictionary:
	return {kind = kind, position = position, facing = facing, secret = secret, level = level, refills = refills, cleared = cleared, opened = opened,
		lit = lit, awake = awake, hatched = hatched, torn = torn, guards = guards, is_peopled = is_peopled, emptied = emptied, known = known}


static func from_state(state: Dictionary) -> Delve:
	var delve := Delve.new()
	for key: String in ["kind", "position", "facing", "secret", "level", "refills", "is_peopled", "emptied"]:
		delve.set(key, state[key])
	delve.cleared.assign(state.cleared)
	delve.opened.assign(state.opened)
	delve.lit.assign(state.lit)
	delve.awake.assign(state.awake)
	delve.hatched.assign(state.hatched)
	delve.torn.assign(state.torn)
	delve.guards.assign(state.guards)
	delve.known.assign(state.known)
	return delve
