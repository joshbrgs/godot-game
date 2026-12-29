class_name TechEffect
extends Resource

enum Stat {
	DAMAGE, REACH, HEALTH, SPEED, GATHER_WOOD, GATHER_ORE, CARRY, BUILD_SPEED, INCOME,
	TRAIN_SPEED, BUILD_RADIUS, BLADE_ARMOR, ARROW_ARMOR, MAGIC_ARMOR,
	# Strikes per second, how soon abilities are ready again, and how strong spells are.
	RATE, HASTE, SPELL_POWER,
}

@export var stat: Stat
## Share of the basic value: 0.15 is 15% more. For armour, the share of the damage averted. Effects on the same stat add up.
@export var amount := 0.1
## Ids of the units or buildings that benefit. Ignored unless the technology is shared.
@export var applies_to: Array[StringName] = []
