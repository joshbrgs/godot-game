class_name FaceMood
extends RefCounted
## What somebody's face shows: how they feel, blinking, and talking. The faces of art/blender/storybook_folk.py have shapes
## for it, which this mixes. [RiggedSquad] says how each of them feels; here feelings only pass from one into the other.

enum Feeling { CALM, CONTENT, GLAD, INTENT, ANGRY, AFRAID, HURT, SAD, ASLEEP, DEAD }

const SHAPES: Array[StringName] = [&"blink", &"wide", &"angry", &"sad", &"joy", &"open", &"smile", &"frown"]
## How much of each shape a feeling is; what isn't named is none.
const FACES: Dictionary[Feeling, Dictionary] = {
	Feeling.CALM: {},
	Feeling.CONTENT: {smile = 0.65},
	Feeling.GLAD: {joy = 0.85, smile = 1.0, open = 0.45},
	Feeling.INTENT: {angry = 0.35, frown = 0.25},
	Feeling.ANGRY: {angry = 1.0, frown = 0.9},
	Feeling.AFRAID: {wide = 0.7, sad = 0.75, open = 0.4, frown = 0.5},
	Feeling.HURT: {blink = 0.75, sad = 0.5, open = 0.7, frown = 0.6},
	Feeling.SAD: {sad = 1.0, blink = 0.25, frown = 0.9},
	Feeling.ASLEEP: {blink = 1.0, open = 0.15},
	Feeling.DEAD: {blink = 1.0, sad = 0.3, open = 0.35},
}
## How fast shapes come and go, each second: most ease, pain and fright jump.
const EASE := 7.0
const START := 22.0
const SUDDEN: Array[Feeling] = [Feeling.HURT, Feeling.AFRAID]
## Seconds between blinks, and for one.
const BLINKS := Vector2(1.6, 5.5)
const BLINK := 0.16
## Now and then something goes through somebody's mind who has nothing to do: how often, how long, and what it can be.
const MUSING := Vector2(5.0, 16.0)
const MUSES := Vector2(1.5, 4.0)
const MUSINGS: Array[Feeling] = [Feeling.CONTENT, Feeling.CONTENT, Feeling.INTENT, Feeling.SAD, Feeling.GLAD]
## Syllables each second while they talk.
const CHATTER := 5.5

var feeling := Feeling.CALM
## Seconds they go on shouting, and talking.
var shouts := 0.0
var talks := 0.0
## How much of each shape there is now, in the order of [constant SHAPES].
var shares := PackedFloat32Array()
var _blink_in := 1.0
var _muse_in := 4.0
var _musing := Feeling.CALM
var _muse_left := 0.0
var _time := 0.0
## For looks alone, so that faces don't draw from the numbers the match itself uses.
var _random := RandomNumberGenerator.new()


func _init(seed_number := 0) -> void:
	_random.seed = hash(seed_number)
	shares.resize(SHAPES.size())
	_blink_in = _random.randf_range(0.0, BLINKS.y)
	_muse_in = _random.randf_range(0.0, MUSING.y)
	_time = _random.randf() * 10.0


func update(delta: float) -> void:
	_time += delta
	shouts = maxf(shouts - delta, 0.0)
	talks = maxf(talks - delta, 0.0)
	_muse(delta)
	var shown := _musing if feeling == Feeling.CALM and _muse_left > 0.0 else feeling
	var face: Dictionary = FACES[shown]
	var pace := (START if shown in SUDDEN or shouts > 0.0 else EASE) * delta
	for i in SHAPES.size():
		var wanted: float = face.get(SHAPES[i], 0.0)
		if SHAPES[i] == &"open":
			if shouts > 0.0:
				wanted = 1.0
			elif talks > 0.0:
				wanted = maxf(wanted, 0.15 + 0.6 * absf(sin(_time * CHATTER) * sin(_time * CHATTER * 0.37 + 1.0)))
		shares[i] = lerpf(shares[i], wanted, minf(pace, 1.0))
	_blink(delta)


## How much of a shape there is now.
func share(shape: StringName) -> float:
	return shares[SHAPES.find(shape)]


## At once, without passing through anything in between.
func settle() -> void:
	for i in SHAPES.size():
		shares[i] = (FACES[feeling] as Dictionary).get(SHAPES[i], 0.0)


## Puts it on a face and a mouth: whichever shapes each of [param parts] has.
func show_on(parts: Array) -> void:
	for part: MeshInstance3D in parts:
		for i in SHAPES.size():
			var index := part.find_blend_shape_by_name(SHAPES[i])
			if index >= 0:
				part.set_blend_shape_value(index, shares[i])


func _blink(delta: float) -> void:
	if feeling in [Feeling.ASLEEP, Feeling.DEAD]:
		return
	_blink_in -= delta
	if _blink_in <= -BLINK:
		_blink_in = _random.randf_range(BLINKS.x, BLINKS.y)
	elif _blink_in <= 0.0:
		shares[0] = 1.0


func _muse(delta: float) -> void:
	_muse_left -= delta
	_muse_in -= delta
	if _muse_in <= 0.0:
		_muse_in = _random.randf_range(MUSING.x, MUSING.y)
		_muse_left = _random.randf_range(MUSES.x, MUSES.y)
		_musing = MUSINGS[_random.randi() % MUSINGS.size()]
