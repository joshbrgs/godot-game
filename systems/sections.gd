class_name Sections
extends RefCounted
## The eight numbered parts of an army, as on a battlefield: everyone who fights belongs to one, by what they are until told
## otherwise, and each stands in a shape of its own. Orders are for whole sections; see [SectionCommand], and [SectionCards],
## which shows them.

const COUNT := 8
const NUMERALS: PackedStringArray = ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII"]
## Where everyone starts.
const USUAL: Dictionary[ArmyFormation.Kind, int] = {
	ArmyFormation.Kind.FOOT: 1, ArmyFormation.Kind.SHIELDS: 1, ArmyFormation.Kind.RANGED: 2, ArmyFormation.Kind.HORSE: 3, ArmyFormation.Kind.SIEGE: 4,
}

## By player and section, as [enum ArmyFormation.Shape]; a line for those that aren't there.
var _shapes: Dictionary[Vector2i, int] = {}


static func of(unit: Unit) -> int:
	return unit.section if unit.section > 0 else USUAL[ArmyFormation.kind_of(unit.data)]


## Whether that one marches with an army at all.
static func marches(unit: Unit) -> bool:
	return (not unit.data.can_build() and not unit.data.is_caravan and not unit.data.is_boat and not unit.data.is_lord and not unit.data.is_ladder()
			and unit.led() == null and not unit.health.is_dead())


func shape_of(player_id: int, section: int) -> ArmyFormation.Shape:
	return _shapes.get(Vector2i(player_id, section), ArmyFormation.Shape.LINE) as ArmyFormation.Shape


func set_shape(player_id: int, section: int, shape: ArmyFormation.Shape) -> void:
	_shapes[Vector2i(player_id, section)] = shape


## Those units by their section.
static func sort(units: Array[Unit]) -> Dictionary[int, Array]:
	var sorted: Dictionary[int, Array] = {}
	for unit in units:
		var section := of(unit)
		if not sorted.has(section):
			sorted[section] = []
		sorted[section].append(unit)
	return sorted


func save_state() -> Dictionary:
	return _shapes


func load_state(state: Dictionary) -> void:
	_shapes.assign(state)
