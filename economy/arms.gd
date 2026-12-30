class_name Arms
## Everything a captain can hold, and the names for what isn't one of them.

## Whatever the soldier brought along.
const OWN := &""
const NOTHING := &"nothing"
const SHIELD := &"shield"

const ALL: Array[ArmData] = [
	preload("res://data/arms/dagger.tres"), preload("res://data/arms/torch.tres"), preload("res://data/arms/sword.tres"),
	preload("res://data/arms/axe.tres"), preload("res://data/arms/hammer.tres"), preload("res://data/arms/greatsword.tres"),
	preload("res://data/arms/great_axe.tres"), preload("res://data/arms/maul.tres"), preload("res://data/arms/spear.tres"),
	preload("res://data/arms/bow.tres"), preload("res://data/arms/staff.tres"), preload("res://data/arms/claws.tres"),
	preload("res://data/arms/winterbite.tres"), preload("res://data/arms/long_vigil.tres"), preload("res://data/arms/swiftsorrow.tres"),
	preload("res://data/arms/hearthcleaver.tres"), preload("res://data/arms/barrowlight.tres"), preload("res://data/arms/hillbreaker.tres"),
]
## What everybody has in their pack from the start.
const STARTING: Array[StringName] = [&"dagger", &"torch"]
## What those who fight with both hands really hold.
const LARGE: Dictionary[StringName, StringName] = {&"sword": &"greatsword", &"axe": &"great_axe", &"hammer": &"maul"}

## What a captain can cast by hand: the first few need no teacher, and the others come from tomes, or from what the captain's
## own soldiers know.
const FIRST_SPELLS: Array[StringName] = [&"firebolt", &"healing_hands"]
const SPELLS: Array[Ability] = [
	preload("res://data/abilities/firebolt.tres"), preload("res://data/abilities/healing_hands.tres"), preload("res://data/abilities/fireball.tres"),
	preload("res://data/abilities/thunderbolt.tres"), preload("res://data/abilities/northern_wrath.tres"), preload("res://data/abilities/healing_spring.tres"),
	preload("res://data/abilities/blink.tres"), preload("res://data/abilities/vanish.tres"), preload("res://data/abilities/ward.tres"),
	preload("res://data/abilities/winters_grip.tres"), preload("res://data/abilities/ravens_doom.tres"),
	preload("res://data/abilities/spirit_wolves.tres"), preload("res://data/abilities/stone_guardian.tres"),
]

## Each spell as something to hold.
static var _spells: Dictionary[StringName, ArmData] = {}


static func find(id: StringName) -> ArmData:
	if _spells.is_empty():
		for spell in SPELLS:
			var hand := ArmData.new()
			hand.id = spell.id
			hand.display_name = spell.display_name
			hand.description = spell.description
			hand.way = ArmData.Way.SPELL
			hand.swing = 0.4
			hand.spell = spell
			_spells[spell.id] = hand
	if _spells.has(id):
		return _spells[id]
	for arm in ALL:
		if arm.id == id:
			return arm
	return null


## Those that a smith makes.
static func for_sale() -> Array[ArmData]:
	return ALL.filter(func(a: ArmData) -> bool: return a.cost != null)


## The great weapons with a name. Whoever bears one holds it in both hands.
static func named() -> Array[ArmData]:
	return ALL.filter(func(a: ArmData) -> bool: return a.is_named)


## One of those as what lies in an armoury. Everyone who fights with blades can bear it.
static func item(arm: ArmData) -> Dictionary:
	return {name = arm.display_name, kind = AttackData.Kind.BLADE, arm = arm.id}


## What a named weapon does, for lists; empty for those that are just better.
static func describe_item(of: Dictionary) -> String:
	var arm := find(of.get("arm", &""))
	return "%s\n%s" % [arm.description, arm.describe()] if arm else ""


## By whose model it is shown.
static func model_of(id: StringName) -> StringName:
	var arm := find(id)
	return arm.model if arm and arm.model else id


static func is_spell(id: StringName) -> bool:
	return find(id) != null and find(id).spell != null


## Those that a captain of that unit could cast. Without one, all that the player has ever been taught.
static func spells_of(game: Match, player_id: int, unit: Unit = null) -> Array[StringName]:
	var known: Array[StringName] = []
	for spell in SPELLS:
		if spell.id in FIRST_SPELLS or game.tomes.knows(player_id, spell) or (unit != null and unit.known_ability(spell.id) != null):
			known.append(spell.id)
	return known


## Whether it can be held in the left hand, next to something else.
static func fits_left(id: StringName) -> bool:
	return id in [OWN, NOTHING, SHIELD] or (find(id) != null and find(id).hands == ArmData.Hands.ONE and (find(id).attack != null or find(id).spell != null))


static func title(id: StringName) -> String:
	var arm := find(id)
	return arm.display_name if arm else "Shield" if id == SHIELD else "Empty"
