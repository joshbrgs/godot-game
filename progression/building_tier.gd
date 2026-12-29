class_name BuildingTier
extends Resource
## One upgrade of a building. Bonuses add up over the tiers reached.

@export var display_name: String
@export var icon: Texture2D
@export var cost: Cost
@export var time := 20.0
## Tier the player's best keep must have reached.
@export var base_tier := 1
## Units this unlocks at the building.
@export var trains: Array[UnitData] = []
@export var housing := 0
## Raises how many workers the player can have.
@export var worker_slots := 0
## Added to [member BuildingData.build_radius].
@export var build_radius := 0.0
## Shares of the basic value: 0.5 is 50% more.
@export var health_bonus := 0.0
@export var income_bonus := 0.0
## Only siege weapons do full damage to it from here on.
@export var stone := false
