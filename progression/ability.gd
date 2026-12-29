class_name Ability
extends Resource
## Something units can be told to do every now and then, once a [Technology] has taught them. All of it is a change
## to how they fight that lasts a while, so new ones need only a file.

enum Formation { RING, LINE, WEDGE }

@export var id: StringName
@export var display_name: String
@export_multiline var description := ""
@export var icon: Texture2D
@export var sound: StringName
## Ids of the units that learn it. Each unit has room for one.
@export var units: Array[StringName] = []
## Seconds it lasts, and from its start until it can be used again.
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
## A run-up doesn't help against them.
@export var braces := false
