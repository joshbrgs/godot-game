class_name CampData
extends Resource
## A place held by neutrals: something worth taking, and who has to be beaten for it.

@export var building: BuildingData
## Spawned in turns until there are enough.
@export var guards: Array[UnitData] = []
## Joins them at the strongest camps.
@export var leader: UnitData


## [param level] is 1 near the players' starts and up to 3 far away.
func force(level: int) -> Array[UnitData]:
	var units: Array[UnitData] = []
	for i in 1 + 2 * level:
		units.append(guards[i % guards.size()])
	if level >= 3 and leader:
		units.append(leader)
	return units
