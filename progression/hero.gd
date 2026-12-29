class_name Hero
extends RefCounted
## A player's hero, alive or not: name, experience, skills and equipment. What walks around on the map is a [Unit].

const MAX_LEVEL := 6
## Experience for the second level, and how much more each further one takes. In prices of what was beaten.
const FIRST_STEP := 600.0
const HEALTH_PER_LEVEL := 0.08
const DAMAGE_PER_LEVEL := 0.08
## What each level adds to the price of calling the hero back.
const RECALL_PER_LEVEL := 0.25

var player_id: int
var name: String
var data: UnitData
var experience := 0.0
var level := 1
var skills: Array[HeroSkill] = []
var items: Dictionary[HeroItem.Slot, HeroItem] = {}
## Whether there has been one on the map before.
var called := false
## Of the unit, while there is one.
var unit_id := 0


func kind() -> HeroClass:
	return data.hero


## Points left to spend.
func points() -> int:
	return level - skills.size()


## In total, for reaching a level.
static func experience_for(wanted: int) -> float:
	return FIRST_STEP * (wanted - 1) * wanted / 2.0


## Returns whether that made for a new level.
func learn(amount: float) -> bool:
	experience += amount
	var before := level
	while level < MAX_LEVEL and experience >= experience_for(level + 1):
		level += 1
	return level > before


func can_learn(skill: HeroSkill) -> bool:
	var first := kind().before(skill)
	return points() > 0 and skill not in skills and (first == null or first in skills)


## What skills, equipment and levels add to a basic value.
func bonus(stat: TechEffect.Stat) -> float:
	var total := 0.0
	if stat == TechEffect.Stat.HEALTH:
		total += HEALTH_PER_LEVEL * (level - 1)
	elif stat == TechEffect.Stat.DAMAGE:
		total += DAMAGE_PER_LEVEL * (level - 1)
	for skill in skills:
		total += _sum(skill.effects, stat)
	for item: HeroItem in items.values():
		total += _sum(item.effects, stat)
	return total


func abilities() -> Array[Ability]:
	var known: Array[Ability] = []
	for skill in skills:
		if skill.ability:
			known.append(skill.ability)
	return known


func aura() -> Array[TechEffect]:
	var effects := kind().aura.duplicate()
	for skill in skills:
		effects.append_array(skill.aura)
	return effects


## The first time, or later.
func price() -> Cost:
	var share := 1.0 + RECALL_PER_LEVEL * (level - 1)
	var cost := Cost.new()
	cost.gold = roundi(data.cost.gold * share)
	cost.wood = roundi(data.cost.wood * share)
	cost.ore = roundi(data.cost.ore * share)
	cost.food = roundi(data.cost.food * share)
	return cost


func save_state() -> Dictionary:
	return {
		name = name, experience = experience, level = level, called = called,
		skills = skills.map(func(s: HeroSkill) -> StringName: return s.id),
		items = items.values().map(func(i: HeroItem) -> StringName: return i.id),
	}


static func _sum(effects: Array[TechEffect], stat: TechEffect.Stat) -> float:
	var total := 0.0
	for effect in effects:
		if effect.stat == stat:
			total += effect.amount
	return total
