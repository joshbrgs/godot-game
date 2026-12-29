class_name HeroSkill
extends Resource
## One step in the skill tree of a [HeroClass].

@export var id: StringName
@export var display_name: String
@export_multiline var description := ""
## What the hero can do from then on, if anything.
@export var ability: Ability
## For the hero alone. [member TechEffect.applies_to] is ignored.
@export var effects: Array[TechEffect] = []
## For units of the hero's army nearby. Without ids, for all of them.
@export var aura: Array[TechEffect] = []
