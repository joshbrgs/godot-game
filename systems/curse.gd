class_name Curse
extends RefCounted
## What a squad caught from a bite. First there is a fever, which anybody who heals can break. After a day, at night, they
## turn: vampires are strong in the dark and ordinary in the sun, where nothing heals them, and live on blood; werewolves turn into beasts. What to do
## about it is up to their owner. See [CurseSystem].

enum Kind { NONE, VAMPIRISM, LYCANTHROPY }
## What their owner wants. Nobody is treated for good before that is settled.
enum Choice { UNDECIDED, EMBRACE, CURE }

const NAMES: PackedStringArray = ["", "Vampires", "Werewolves"]
const HOURS_OF_FEVER := 24.0
## From this rank on werewolves change when they like, except at full moon: Sergeant.
const TAMED := 2
## What it makes of them: in the dark, in the sun, and as a beast.
const FEVERISH := 0.95
const NIGHT_DAMAGE := 1.3
const NIGHT_SPEED := 1.2
const SUN_SPEED := 0.9
const TOUGHER := 1.1
const DRAIN := 0.3
const BEAST_HEALTH := 1.6
const BEAST_SPEED := 1.4
const BEAST_DAMAGE := 1.35
const BEAST_COOLDOWN := 0.8

const BEAST := preload("res://art/models/units/werewolf.res")
const BEAST_SIZE := 1.25
const LOOKS: Array[Mesh] = [null, preload("res://art/models/cursed/vampire.res"), preload("res://art/models/cursed/werewolf.res")]
const MIST := preload("res://data/abilities/mist.tres")
const CHANGE := preload("res://data/abilities/change.tres")
const HOWL := preload("res://data/abilities/howl.tres")

var kind := Kind.NONE
## They turn at 1.
var fever := 0.0
var choice := Choice.UNDECIDED
## Whether they are beasts right now.
var changed := false
## Whether the sun is on them.
var in_sun := false
## How far along a cure is, and whether it has been paid for.
var treatment := 0.0
var is_paid := false

static var _claws: Dictionary[StringName, AttackData] = {}


static func of(p_kind: Kind, p_fever := 0.0) -> Curse:
	var curse := Curse.new()
	curse.kind = p_kind
	curse.fever = p_fever
	return curse


func is_turned() -> bool:
	return fever >= 1.0


func is_vampire() -> bool:
	return is_turned() and kind == Kind.VAMPIRISM


func is_werewolf() -> bool:
	return is_turned() and kind == Kind.LYCANTHROPY


func is_embraced() -> bool:
	return choice == Choice.EMBRACE


func health() -> float:
	return BEAST_HEALTH if changed else TOUGHER if is_turned() else 1.0


func damage() -> float:
	if not is_turned():
		return FEVERISH
	return 1.0 if not is_vampire() else 1.0 if in_sun else NIGHT_DAMAGE


func speed() -> float:
	if not is_turned():
		return FEVERISH
	return BEAST_SPEED if changed else 1.0 if not is_vampire() else SUN_SPEED if in_sun else NIGHT_SPEED


func abilities() -> Array[Ability]:
	var known: Array[Ability] = []
	if is_vampire():
		known.append(MIST)
	elif is_werewolf():
		if changed:
			known.append(HOWL)
		known.append(CHANGE)
	return known


## What they strike with as beasts: as fast as any, whatever they fought with before.
static func claws(data: UnitData) -> AttackData:
	if not _claws.has(data.id):
		var made := AttackData.new()
		made.cooldown = BEAST_COOLDOWN
		made.damage = data.attack.damage / data.attack.cooldown * BEAST_COOLDOWN * BEAST_DAMAGE
		made.reach = 1.0
		made.hit_sound = &"bite"
		_claws[data.id] = made
	return _claws[data.id]


## Whether their wounds close at all right now.
func can_heal() -> bool:
	return not (is_vampire() and in_sun)


## How pale they are, from 0 to 1.
func pallor() -> float:
	return 0.45 if not is_turned() else 1.0 if kind == Kind.VAMPIRISM else 0.0


func describe() -> String:
	if not is_turned():
		return "Bitten: %s in about %d hours" % [NAMES[kind].to_lower(), maxi(ceili((1.0 - fever) * HOURS_OF_FEVER), 1)]
	var state := NAMES[kind]
	if changed:
		state += ", changed"
	elif in_sun and kind == Kind.VAMPIRISM:
		state += ", no healing in the sun"
	if is_paid:
		state += ", being cured (%d%%)" % roundi(treatment * 100)
	return state


func save_state() -> Dictionary:
	return {kind = kind, fever = fever, choice = choice, changed = changed, in_sun = in_sun, treatment = treatment, is_paid = is_paid}


static func from_state(state: Dictionary) -> Curse:
	if state.is_empty():
		return null
	var curse := Curse.new()
	for key: String in state:
		curse.set(key, state[key])
	return curse
