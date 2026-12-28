class_name TechEffect
extends Resource

enum Stat {
	DAMAGE, REACH, HEALTH, SPEED, GATHER_WOOD, GATHER_GOLD, CARRY, BUILD_SPEED, INCOME,
	TRAIN_SPEED, BUILD_RADIUS,
}

@export var stat: Stat
## Share of the basic value: 0.15 is 15% more. Effects on the same stat add up.
@export var amount := 0.1
## Ids of the units or buildings that benefit. Ignored unless the technology is shared.
@export var applies_to: Array[StringName] = []
