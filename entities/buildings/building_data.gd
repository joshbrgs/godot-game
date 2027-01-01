class_name BuildingData
extends Resource

## What the yield of a place depends on.
enum Source { NOTHING, ORE, FIELDS, WOODS }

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
## How a section with a gate looks, for a wall along x: on its own, and as part of a wider gate that goes on towards -x,
## towards +x, and both ways. Four of them for each tier.
@export var gate_models: Array[Mesh] = []
## One leaf of what closes the gate at each tier.
@export var door_models: Array[Mesh] = []
@export var cost: Cost
## Units that can be trained here.
@export var trains: Array[UnitData] = []
## Tier of keep that its owner needs before it can be put up, or 0: see [method EconomySystem.base_tier].
@export var base_tier := 0
## Which others have to stand first, how many battles its owner has to have won, and whether somebody of rank has to have fallen. See [Feats].
@export var needs: Array[StringName] = []
@export var victories := 0
@export var needs_fallen := false
## Keeps ravens; see [Ravens].
@export var is_aviary := false
## A player who has none of these left loses.
@export var is_base := false
## Other buildings may be placed this close to it once it is finished, in metres. Only
## [member is_rural] ones if it isn't a base.
@export var build_radius := 0.0
## Can be placed far from any keep.
@export var stands_alone := false
## How many caravans it takes to found it. Only out of reach of a keep, unless it is one itself.
@export var caravans := 0
## A fire to sleep around, which soldiers can light. Gone in the morning.
@export var is_camp := false
## Whether squads on foot can buy horses there.
@export var sells_horses := false
## Made of a fallen enemy by soldiers, and a place for one's own. See [BurialSystem].
@export var is_effigy := false
@export var is_cemetery := false
## A camp of diggers. Never on land that a keep covers; see [DigSystem].
@export var is_dig := false
## Has beds for those who spend the night in this village.
@export var is_inn := false
## Full of books. One can walk in and read there; see [InteriorSystem].
@export var is_library := false
## Trains squads to higher ranks, and has a ring for the captain; see [Training] and [Bouts].
@export var is_proving_grounds := false
## A section of wall: drawn in lines, and only attacked when in the way.
@export var is_wall := false
## A stretch of road: drawn in lines too, and handed to [RoadSystem] once it is finished.
@export var is_road := false
## Ground that is dug away or heaped up. Drawn in lines too, and gone once it is done; see [Earthworks].
@export var is_earthwork := false
## A piece of a bridge: drawn in lines, two abreast, only over water.
@export var is_bridge := false
## A thick wall with a walkway on top, this high above the ground; or the stairs up to one.
@export var walkway := 0.0
@export var is_stairs := false
## For ramparts: how a section looks by which sides join up with another. Bit by bit: +x, -x, +z, -z.
@export var joined_models: Array[Mesh] = []
## For homes: how it looks as part of a row of two or three along x, that goes on towards -x, towards +x, and both ways.
## Three of them for each tier. And what such rows are called.
@export var row_models: Array[Mesh] = []
@export var row_names: Array[String] = []
## How deep one can walk in under its roof from the front, in metres, once it is finished.
@export var open_front := 0.0
## Can't be destroyed; belongs to whoever drives the others away. See [CaptureSystem].
@export var capturable := false
## Belongs to the vampires; see [DarkLands].
@export var is_haunt := false
## Whether workers can bring resources here.
@export var is_drop_off := false
## Has to stand at the edge of water that boats can use, and trains those.
@export var is_shore := false
## Most villagers who live here. They move in over time; see [SettlementSystem].
@export var villagers := 0
## Can stand near a village hall too, not only near a keep.
@export var is_rural := false
## Population room it adds when finished.
@export var housing := 0
## What it can be upgraded to, in order.
@export var upgrades: Array[BuildingTier] = []
@export var income_kind := Account.Kind.GOLD
## Per second in the best place; see [EconomySystem] for crowding.
@export var income := 0.0
@export var source := Source.NOTHING
## Gold per second that each villager living nearby leaves here.
@export var spending := 0.0
## Used up per second. Without supplies it stays closed.
@export var food_upkeep := 0.0
@export var wood_upkeep := 0.0
## Whether workers can lend a hand, and carry away more of what it makes.
@export var takes_helpers := false
## Trees nearby are chopped faster.
@export var speeds_chopping := false
## Seconds of work for one builder with a build power of 1.
@export var build_time := 10.0
@export var max_health := 500.0
## How far it clears the fog of war.
@export var vision := 14.0
## How many units can man it. Two more for each tier, if it is more than one.
@export var garrison := 0
## Whether they come out to fight when something nearby is attacked; see [Watch].
@export var sallies := false
## Leave empty for buildings that cannot fight.
@export var attack: AttackData
## Largest ground height difference allowed under the footprint, in metres.
@export var max_unevenness := 1.0


## Tiers without a model of their own look like the one before.
func model(tier: int, gate := false) -> Mesh:
	if gate:
		return gate_models[mini(tier - 1, gate_models.size() / 4 - 1) * 4]
	return models[clampi(tier, 1, models.size()) - 1]


## Whether what it brings in depends on where it stands.
func earns() -> bool:
	return income > 0.0 or spending > 0.0


## Whether any soldiers can put it up, all equally fast.
func is_for_soldiers() -> bool:
	return is_camp or is_effigy


## Whether one can stand guard on top.
func is_rampart() -> bool:
	return walkway > 0.0 and not is_stairs


## Whether it is drawn in lines.
func is_line() -> bool:
	return is_wall or is_road or is_bridge or is_earthwork


## Whether it can be taken down and put up elsewhere.
func can_move() -> bool:
	return not (is_base or is_line() or is_stairs or is_for_soldiers() or is_dig or capturable or caravans > 0)


func rotated_size(turns: int) -> Vector2i:
	return size if turns % 2 == 0 else Vector2i(size.y, size.x)
