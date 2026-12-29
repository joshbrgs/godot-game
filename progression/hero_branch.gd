class_name HeroBranch
extends Resource
## Skills that build on each other: each needs the one before.

@export var display_name: String
@export var skills: Array[HeroSkill] = []
