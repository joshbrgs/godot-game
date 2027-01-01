class_name Relics
extends RefCounted
## Every weapon with a name there is; see [ItemData]. New ones go in data/relics and in this list.

const ALL: Array[ItemData] = [
	preload("res://data/relics/frostbrand.tres"),
	preload("res://data/relics/grave_oath.tres"),
	preload("res://data/relics/widows_tooth.tres"),
	preload("res://data/relics/sorrowfell.tres"),
	preload("res://data/relics/kingsbane.tres"),
	preload("res://data/relics/old_mercy.tres"),
	preload("res://data/relics/emberwake.tres"),
	preload("res://data/relics/wolfsong.tres"),
	preload("res://data/relics/longwinter.tres"),
	preload("res://data/relics/the_quiet_word.tres"),
	preload("res://data/relics/ravensight.tres"),
	preload("res://data/relics/hartstring.tres"),
	preload("res://data/relics/dusk_caller.tres"),
	preload("res://data/relics/winterbite.tres"),
	preload("res://data/relics/long_vigil.tres"),
	preload("res://data/relics/swiftsorrow.tres"),
	preload("res://data/relics/hearthcleaver.tres"),
	preload("res://data/relics/barrowlight.tres"),
	preload("res://data/relics/hillbreaker.tres"),
]

## Good weapons that soldiers leave behind, at least one for each kind of attack.
const COMMON: Array[ItemData] = [
	preload("res://data/relics/common/tempered_sword.tres"),
	preload("res://data/relics/common/bearded_axe.tres"),
	preload("res://data/relics/common/hunting_bow.tres"),
	preload("res://data/relics/common/runed_staff.tres"),
	preload("res://data/relics/common/iron_maul.tres"),
]

## What every weapon with a name did before they were made of parts, for one that isn't in the list: how much harder it
## hit, and how much on top of that against what comes out at night.
const PLAIN_BONUS := 0.3
const PLAIN_BANE := 1.5

static var _plain: ItemData


static func get_item(id: StringName) -> ItemData:
	for each in ALL + COMMON:
		if each.id == id:
			return each
	return null


static func is_common(weapon: Dictionary) -> bool:
	var found := get_item(weapon.get("item", &""))
	return found != null and found.is_common


## What that weapon is made of. Found by its name if it comes from a match saved before there were parts.
static func of(weapon: Dictionary) -> ItemData:
	var found := get_item(weapon.get("item", &""))
	if found:
		return found
	for each in ALL:
		if each.display_name == weapon.get("name", ""):
			return each
	return plain(weapon.get("kind", AttackData.Kind.BLADE))


static func plain(kind: AttackData.Kind) -> ItemData:
	if _plain == null:
		_plain = ItemData.new()
		var keen := KeenPart.new()
		keen.bonus = PLAIN_BONUS
		var bane := BanePart.new()
		bane.factor = PLAIN_BANE
		_plain.parts.assign([keen, bane])
	var copy := _plain.duplicate() as ItemData
	copy.kind = kind
	return copy


## Weapons with a name that nobody has found yet, of that kind.
static func unfound(kind: AttackData.Kind, taken: Dictionary) -> Array[ItemData]:
	return ALL.filter(func(each: ItemData) -> bool: return each.kind == kind and not taken.has(each.display_name))
