class_name AttackData
extends Resource

enum Armor { INFANTRY, CAVALRY, RANGED, BUILDING, HEAVY }

@export var damage := 10.0
## Seconds between attacks.
@export var cooldown := 1.0
## Gap to the target's edge, in metres.
@export var reach := 0.8
## Metres per second. Zero means a melee hit that lands at once.
@export var projectile_speed := 0.0
## Goes for buildings and ignores units.
@export var siege := false
## Damage multiplier per armor type; anything missing counts as 1.
@export var multipliers: Dictionary[Armor, float] = {}


func damage_against(armor: Armor) -> float:
	return damage * multipliers.get(armor, 1.0)
