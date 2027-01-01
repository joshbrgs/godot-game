class_name UnitData
extends Resource

const SWORD: AttackData = preload("res://data/sidearms/sword.tres")
const BOW: AttackData = preload("res://data/sidearms/bow.tres")

@export var id: StringName
@export var display_name: String
## Id of the standard unit it counts as for upgrades and abilities. Empty for standard ones.
@export var stands_for: StringName
@export_multiline var description := ""
@export var icon: Texture2D
@export var scene: PackedScene
@export var cost: Cost
@export var train_time := 8.0
@export var population := 1
@export var speed := 5.0
@export var radius := 0.5
## One soldier, standing on the ground and facing -z. Made by tools/build_models.gd.
@export var body_mesh: Mesh
## A body with bones (a glTF scene with a Skeleton3D and an AnimationPlayer) drawn instead of [member body_mesh]
## up close. See [RiggedSquad]. Null for blocks only.
@export var rig: PackedScene
## How that body looks besides the team colour: its clothes, a shield of art/models/weapons by name instead of the
## round one (which it then carries even without [member has_shield]), and a second weapon in the left hand.
@export var rig_cloth := Color(0.42, 0.37, 0.3)
@export var rig_shield := &""
@export var rig_off_hand := &""
## How they are built, next to a grown man of their height: broader (x and z) for their height (y), and the size of their
## head. Dwarves are short and broad, orcs tall and broad, goblins small and big-headed.
@export var rig_build := Vector3.ONE
## Metres from the ground to the top of their head, before [member soldier_scale], and without what they wear on it.
@export var rig_height := 1.7
@export var rig_head := 1.0
## The body of [Outfits] they have when they were given no armour, or "" for plain clothes; and whose cut of helmet they
## wear, if not their folk's ([member rig_folk]).
@export var rig_outfit := &""
@export var rig_style := &""
## Who they are, for their skin, hair and beards: human, elf, dwarf, orc or goblin; see [Features]. A hair style that
## all of them wear instead of one of their own ("" for that), whether they never have beards, and whether they go
## without a shirt.
@export var rig_folk := &"human"
@export var rig_hair := &""
@export var rig_beardless := false
@export var rig_bare := false
## A helmet of art/models/storybook/folk by name instead of the one of their folk, for kinds with one of their own.
@export var rig_helmet := &""
## Whether they are a spirit (wights): pale light that floats and fades below the knees; see shaders/spirit.gdshader.
@export var rig_spirit := false
## Whether their feet don't touch the ground, and how far they bend forward, in radians.
@export var rig_floats := false
@export var rig_stoop := 0.0
## What their body holds instead of [member weapon], for the look only: a troll's club, or "none" for bare hands.
## "none" for [member rig_helmet] leaves the head bare whatever they wear, and crowned ones wear a circlet.
@export var rig_weapon := &""
@export var rig_crowned := false
## What all of them wear on their heads, from art/models/storybook/folk: "hood", "cap", "hat_straw" or "hat_witch".
@export var rig_headwear := &""
## How many make up the unit. Price, health and damage are for all of them together.
@export var soldiers := 1
@export var soldier_scale := 1.0
@export var max_health := 100.0
@export var armor := AttackData.Armor.INFANTRY
## Share of the damage of each kind that it averts. Less than zero hurts more.
@export var averts: Dictionary[AttackData.Kind, float] = {}
## Never runs, however it goes: the dead, and what was conjured. See [Nerve].
@export var fearless := false
## The lord of a breached keep. Takes no orders. Made by [LordSystem].
@export var is_lord := false
## Seconds until it is gone again, for what was summoned. Zero for everyone else.
@export var lifetime := 0.0
## What a captain of theirs holds in first person. See art/models/hands.
@export var weapon := &"sword"
@export var has_shield := false
## What a captain fights with after changing weapons, and how it looks. Left empty, those who shoot carry a sword, and
## everyone else a bow.
@export var sidearm: AttackData
@export var sidearm_weapon := &""
## What they ride, without the rider, for those who always do.
@export var steed: Mesh
## What those riders look like once they have lost it.
@export var foot_mesh: Mesh
## A siege engine that a squad can push and aim by hand; see [ManCommand].
@export var is_crewed := false
## Without one, an aimed shot to the head kills; see [CombatSystem].
@export var has_helmet := false
## Swings its weapon with both, and has none left for a shield.
@export var needs_both_hands := false
## How much higher the shoulders are than those of a man on foot, and how much broader, for what it wears.
@export var gear_lift := 0.0
@export var gear_bulk := 1.0
## Leave empty for units that cannot fight.
@export var attack: AttackData
## How far it notices enemies, in metres.
@export var sight := 11.0
## How far it clears the fog of war. Must be more than [member sight].
@export var vision := 15.0
## Swamps don't slow it; see [Swamps].
@export var wades := false
## Can't stand the sun; see [NightRaids].
@export var burns_in_daylight := false
## Animals: nothing to take from them. See [SpoilsSystem].
@export var has_nothing := false
## Food that somebody finds on it once it is dead.
@export var meat := 0
## What neutrals leave behind besides their purse, when they fall; see [SpoilsSystem].
@export var loot: LootTable
## What its bite may pass on, and whether its death lifts that from others; see [CurseSystem].
@export var carries_curse := Curse.Kind.NONE
@export var is_elder := false
## Can stand against an enemy wall and let others climb over it.
@export var scales_walls := false
## Those of its side close by take less from arrows: see [constant CombatSystem.BEHIND_TOWER].
@export var shelters := false
## Stays on the water; see [WaterSystem].
@export var is_boat := false
## Units it can take aboard.
@export var carries := 0
## Food per second at a shoal. Zero means it can't fish.
@export var fish_rate := 0.0
## Health given back per second to one hurt unit within [member heal_reach]. Zero means it can't heal.
@export var heal_power := 0.0
@export var heal_reach := 0.0
## What it can do without being taught.
@export var knows: Array[Ability] = []
## Seconds of construction contributed per second. Zero means it cannot build.
## Carries all that a new settlement needs. See [member BuildingData.caravans].
@export var is_caravan := false
@export var build_power := 0.0

## Resources gathered per second, and carried at once. Zero means it cannot gather.
@export var gather_rate := 0.0
@export var carry_capacity := 10.0


func line() -> StringName:
	return stands_for if stands_for else id


func can_gather() -> bool:
	return gather_rate > 0.0


## Siege engines and boats have no wounds to tend.
## Put up at a wall, and never moves; see [RaiseLadderCommand].
func is_ladder() -> bool:
	return scales_walls and speed <= 0.0


func is_machine() -> bool:
	return is_boat or is_caravan or scales_walls or shelters or (attack != null and attack.siege)


## Made for sieges, and too large to be mended in passing. Not ladders.
func is_engine() -> bool:
	return is_machine() and not is_boat and not is_caravan and not is_ladder()


func can_sneak() -> bool:
	return not is_machine() and not is_lord and armor != AttackData.Armor.CAVALRY


## In person: any soldier, on foot or not.
func can_be_led() -> bool:
	return not is_machine() and not is_lord and attack != null


## How tall one of them stands before [member soldier_scale], without the spear or the plume that sticks out above.
func stature() -> float:
	return rig_height if rig else minf(body_mesh.get_aabb().end.y, Squad.TALLEST)


func is_cavalry() -> bool:
	return armor == AttackData.Armor.CAVALRY


## Squads of soldiers can buy horses. Trolls can't.
func can_have_horses() -> bool:
	return can_be_led() and not is_cavalry() and soldiers > 1


func second_attack() -> AttackData:
	if sidearm:
		return sidearm
	return SWORD if attack.projectile_speed > 0.0 else BOW


func second_weapon() -> StringName:
	if sidearm_weapon:
		return sidearm_weapon
	return &"sword" if attack.projectile_speed > 0.0 else &"bow"


func can_build() -> bool:
	return build_power > 0.0


## Whether it can put up that. Soldiers make their own camps, and caravans found settlements.
func can_place(building: BuildingData) -> bool:
	return can_build() or (building.is_for_soldiers() and attack != null and not is_machine()) or (is_caravan and building.caravans > 0)
