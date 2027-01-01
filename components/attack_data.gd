class_name AttackData
extends Resource

enum Armor { INFANTRY, CAVALRY, RANGED, BUILDING, HEAVY, STONE }
## Units can be armoured against each of these but the last.
enum Kind { BLADE, ARROW, MAGIC, CRUSHING }

## Stone walls take only this share of what other buildings would, except from siege weapons.
const STONE_FACTOR := 0.35

@export var damage := 10.0
@export var kind := Kind.BLADE
## Seconds between attacks.
@export var cooldown := 1.0
## Gap to the target's edge, in metres.
@export var reach := 0.8
## Metres per second. Zero means a melee hit that lands at once.
@export var projectile_speed := 0.0
## Shot from a crossbow: bolts rather than arrows, always with all its force, and slow to load.
@export var is_crossbow := false
## Goes for buildings and ignores units.
@export var siege := false
## Projectiles also hurt enemies this close to where they land, for half the damage.
@export var splash := 0.0
## Share of the damage done to units that heals the attacker.
@export var drain := 0.0
## Seconds that whoever it hits is slowed down for, as if caught in webs.
@export var ensnares := 0.0
@export var projectile_scale := 1.0
## Poured on units at the foot of the wall, and on nothing else.
@export var pours := false
## Used up with each shot. Without it there is none.
@export var wood := 0.0
## Names of sounds in art/sounds. The first is only for what flies.
@export var launch_sound := &"bow"
@export var hit_sound := &"blade"
## Damage multiplier per armor type; anything missing counts as 1.
@export var multipliers: Dictionary[Armor, float] = {}


func damage_against(armor: Armor) -> float:
	if armor == Armor.STONE:
		return damage * multipliers.get(Armor.BUILDING, 1.0) * (1.0 if siege else STONE_FACTOR)
	return damage * multipliers.get(armor, 1.0)
