class_name BuildingData
extends Resource

@export var id: StringName
@export var display_name: String
@export_multiline var description := ""
@export var icon: Texture2D
@export var scene: PackedScene
## Footprint in build-grid cells before rotation.
@export var size := Vector2i(2, 2)
## How tall it is for aiming, in metres.
@export var height := 4.0
## How it looks at each tier. Made by tools/build_models.gd.
@export var models: Array[Mesh] = []
## For walls: how a section with a gate looks at each tier.
@export var gate_models: Array[Mesh] = []
@export var cost: Cost
## Units that can be trained here.
@export var trains: Array[UnitData] = []
## A player who has none of these left loses.
@export var is_base := false
## Other buildings may be placed this close to it once it is finished, in metres. Only
## [member is_rural] ones if it isn't a base.
@export var build_radius := 0.0
## Can be placed far from any keep.
@export var stands_alone := false
## A section of wall: drawn in lines, and only attacked when in the way.
@export var is_wall := false
## A stretch of road: drawn in lines too, and handed to [RoadSystem] once it is finished.
@export var is_road := false
## Can't be destroyed; belongs to whoever drives the others away. See [CaptureSystem].
@export var capturable := false
## Whether workers can bring resources here.
@export var is_drop_off := false
## Most villagers who live here. They move in over time; see [SettlementSystem].
@export var villagers := 0
## Can stand near a village hall too, not only near a keep.
@export var is_rural := false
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
## How many units can man it. Two more for each tier, if it is more than one.
@export var garrison := 0
## Leave empty for buildings that cannot fight.
@export var attack: AttackData
## Largest ground height difference allowed under the footprint, in metres.
@export var max_unevenness := 1.0


## Tiers without a model of their own look like the one before.
func model(tier: int, gate := false) -> Mesh:
	var choices := gate_models if gate else models
	return choices[clampi(tier, 1, choices.size()) - 1]


## Whether it is drawn in lines.
func is_line() -> bool:
	return is_wall or is_road


func rotated_size(turns: int) -> Vector2i:
	return size if turns % 2 == 0 else Vector2i(size.y, size.x)
