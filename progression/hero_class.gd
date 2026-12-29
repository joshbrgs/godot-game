class_name HeroClass
extends Resource
## What a kind of hero can become. There are more skills than points, so every hero is a choice.

@export var id: StringName
@export var display_name: String
@export var branches: Array[HeroBranch] = []
## What units nearby gain from the beginning, and that in words.
@export var aura: Array[TechEffect] = []
@export_multiline var aura_text := ""


func skills() -> Array[HeroSkill]:
	var all: Array[HeroSkill] = []
	for branch in branches:
		all.append_array(branch.skills)
	return all


func skill(id_wanted: StringName) -> HeroSkill:
	for each in skills():
		if each.id == id_wanted:
			return each
	return null


## The one to learn first, or null.
func before(wanted: HeroSkill) -> HeroSkill:
	for branch in branches:
		var index := branch.skills.find(wanted)
		if index > 0:
			return branch.skills[index - 1]
	return null
