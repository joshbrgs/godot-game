class_name Ability
extends Resource
## Something units can be told to do every now and then, once a [Technology] or an ancient tome has taught them. It
## changes how they fight for a while, or is a spell that works at once, or both. New ones need only a file.

enum Formation { RING, LINE, WEDGE, TRAIL, BESIDE }

@export var id: StringName
@export var display_name: String
@export_multiline var description := ""
@export var icon: Texture2D
@export var sound: StringName
## Ids of the units that learn it. Each kind has room for one from a [Technology], and for any number from tomes.
@export var units: Array[StringName] = []
## Seconds it lasts, or zero for a spell that is over at once, and from its start until it can be used again.
@export var duration := 10.0
@export var cooldown := 40.0
@export var formation := Formation.RING

## Added to what their armour averts.
@export var armor: Dictionary[AttackData.Kind, float] = {}
@export var speed := 1.0
## How much more often they strike.
@export var rate := 1.0
## The first blow after a run-up is this much harder, and ends it.
@export var impact := 1.0
## Their arrows also hurt enemies this close to the target, for half the damage.
@export var splash := 0.0
## A blow with that [member impact] also hits everybody this close to whoever it meets, half as hard.
@export var tramples := 0.0
## Enemies neither see nor target them, until they strike or get hurt. The first blow needs no run-up then.
@export var hides := false
## A run-up doesn't help against them.
@export var braces := false
## Turns werewolves into beasts, or back; see [Curse].
@export var changes := false

@export_group("Spell")
## Magicka that it takes a captain to cast it by hand, and how many seconds to gather it; see [method LedState.strike].
@export var effort := 0.0
@export var gather := 0.8
## How far away it can be aimed. Zero for around the caster.
@export var reach := 0.0
@export var radius := 0.0
@export var color := Color("ffd97a")
## How it looks as it flies and lands. See [SpellEffects].
@export_enum("Glow", "Fire", "Lightning", "Frost") var look := 0
## What hits enemies there: all at once within [member radius], or in shots that fly there and spread over it.
## Shots only hurt with their own [member AttackData.splash], for half the damage.
@export var strike: AttackData
@export var shots := 1
## Share of their full health that friends within [member radius] get back, the caster included.
@export var heal := 0.0
## Who comes to help.
@export var summons: UnitData
@export var summon_count := 0
## The caster turns up there, before anything else happens.
@export var leaps := false
## Laid on all enemies it hits.
@export var hex: Hex


func is_aimed() -> bool:
	return reach > 0.0


func is_spell() -> bool:
	return strike != null or heal > 0.0 or summons != null or leaps or hex != null
