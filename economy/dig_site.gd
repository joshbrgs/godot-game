class_name DigSite
extends RefCounted
## A place where something lies buried, and how far anyone has got with it. It outlasts the camps next to it: whoever
## comes later goes on where the last ones stopped.

enum Kind { BARROW, RUINS, STONES, OPEN_GROUND }
enum Phase { DIGGING, STOPPED, SEALED, PRISONER, OFFERING, DONE }
## Who sleeps at the bottom.
enum Sleeper { NOBODY, WIGHTS, KING, VAMPIRE }
enum Event { NOTHING, PRISONER, OFFERING }

const NAMES: PackedStringArray = ["Barrow", "Sunken Ruins", "Standing Stones", "Open Ground"]
const LAYERS: PackedInt32Array = [5, 5, 4, 2]
## Share of what a barrow holds.
const RICHES: PackedFloat32Array = [1.0, 1.1, 0.8, 0.35]
## How likely each [enum Sleeper] is, by kind.
const SLEEPERS: Array[Array] = [[0.15, 0.2, 0.4, 0.25], [0.15, 0.15, 0.25, 0.45], [0.2, 0.5, 0.1, 0.2], [0.75, 0.25, 0.0, 0.0]]
## How likely it is that a decision comes up on the way.
const EVENTFUL := 0.55
## What the first layer tells about the sleeper, and what the last one before the seal does. One can tell from
## the second what it can't stand.
const CLUES: Array[Array] = [
	["Potsherds and cold ash. Rats have been here, and nobody else.", "The tunnel is dry and quiet. Whoever was here left long ago."],
	["Bones, buried standing up.", "Fresh scratches on old bones, and soot on the walls. Somebody fought them with fire."],
	["Spears in rows, all pointing inwards.", "A crowned man is carved over a door that is black with soot. They tried to burn him, and it nearly worked."],
	["Nothing grows here, and the dogs won't go near.", "The door is barred from the outside, and set with silver nails."],
]
const PASSING: PackedStringArray = [
	"The floor sounds hollow.", "A wall, painted with stars that nobody knows.", "Steps, worn down in the middle.",
	"Runes. The one who can read a little of them stops reading.", "The air is cold, and moves.",
]
const SEALS: PackedStringArray = [
	"", "A door of old timber. Many feet shuffle behind it.", "A sealed door. Something behind it knocks, slowly.",
	"A stone coffin in chains. There are scratches on the inside of the lid.",
]

var kind := Kind.OPEN_GROUND
var position := Vector3.ZERO
## What is there, always the same for one seed.
var secret := 0
var sleeper := Sleeper.NOBODY
var event := Event.NOTHING
## The layer after which [member event] comes up.
var event_after := 0

var phase := Phase.DIGGING
## How many layers are dug out, and how far the next one is, from 0 to 1.
var depth := 0
var progress := 0.0
## The camp next to it, or 0.
var camp_id := 0
## Found, and still at the camp.
var gold := 0.0
var ore := 0.0
var weapons: Array[Dictionary] = []
## What the last layer told.
var clue := ""
## Whether everyone has heard of it.
var is_known := false
var is_opened := false
## Units that came out of it, and seconds for which nobody has stood up to them.
var awake: Array[int] = []
var unopposed := 0.0
## For [DigSystem].
var model: Node3D
var pit: MeshInstance3D


static func create(p_kind: Kind, at: Vector3, p_secret: int) -> DigSite:
	var site := DigSite.new()
	site.kind = p_kind
	site.position = at
	site.secret = p_secret
	var random := site.random(-1)
	site.sleeper = random.rand_weighted(PackedFloat32Array(SLEEPERS[p_kind])) as Sleeper
	if site.layers() >= 4 and random.randf() < EVENTFUL:
		site.event = Event.PRISONER if random.randf() < 0.5 else Event.OFFERING
		site.event_after = 2
	return site


func layers() -> int:
	return LAYERS[kind]


## Dice for one layer. Digging it again would find the same.
func random(layer: int) -> RandomNumberGenerator:
	var made := RandomNumberGenerator.new()
	made.seed = hash([secret, layer])
	return made


func title() -> String:
	return NAMES[kind]


## What one reads down there after so many layers.
func tale() -> String:
	if depth == 1:
		return CLUES[sleeper][0]
	if depth == layers() - 1:
		return CLUES[sleeper][1]
	return PASSING[random(depth).randi() % PASSING.size()]


func save_state() -> Dictionary:
	return {
		kind = kind, position = position, secret = secret, sleeper = sleeper, event = event, event_after = event_after,
		phase = phase, depth = depth, progress = progress, camp_id = camp_id, gold = gold, ore = ore, weapons = weapons,
		clue = clue, is_known = is_known, is_opened = is_opened, awake = awake, unopposed = unopposed,
	}


static func from_state(state: Dictionary) -> DigSite:
	var site := DigSite.new()
	for key: String in state:
		if key != "weapons" and key != "awake":
			site.set(key, state[key])
	site.weapons.assign(state.weapons)
	site.awake.assign(state.awake)
	return site
