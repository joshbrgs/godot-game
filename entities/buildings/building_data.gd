class_name BuildingData
extends Resource

@export var id: StringName
@export var display_name: String
@export var scene: PackedScene
## Footprint in build-grid cells before rotation.
@export var size := Vector2i(2, 2)
@export var height := 4.0
@export var cost: Cost
## Units that can be trained here.
@export var trains: Array[UnitData] = []
## A player who has none of these left loses.
@export var is_base := false
## Other buildings may be placed this close to it once it is finished, in metres.
@export var build_radius := 0.0
## Can be placed far from any keep.
@export var stands_alone := false
## A section of wall: drawn in lines, and only attacked when in the way.
@export var is_wall := false
## Can't be destroyed; belongs to whoever drives the others away. See [CaptureSystem].
@export var capturable := false
## Whether workers can bring resources here.
@export var is_drop_off := false
## Population room it adds when finished.
@export var housing := 0
## What it can be upgraded to, in order.
@export var upgrades: Array[BuildingTier] = []
@export var income_kind := ResourceSite.Kind.GOLD
## Per second on open ground; see [EconomySystem] for sites and crowding.
@export var income := 0.0
## Seconds of work for one builder with a build power of 1.
@export var build_time := 10.0
@export var max_health := 500.0
## How far it clears the fog of war.
@export var vision := 14.0
## Leave empty for buildings that cannot fight.
@export var attack: AttackData
## Largest ground height difference allowed under the footprint, in metres.
@export var max_unevenness := 1.0


func rotated_size(turns: int) -> Vector2i:
	return size if turns % 2 == 0 else Vector2i(size.y, size.x)
