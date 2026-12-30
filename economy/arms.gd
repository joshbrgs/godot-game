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
]
## What everybody has in their pack from the start.
const STARTING: Array[StringName] = [&"dagger", &"torch"]
## What those who fight with both hands really hold.
const LARGE: Dictionary[StringName, StringName] = {&"sword": &"greatsword", &"axe": &"great_axe", &"hammer": &"maul"}


static func find(id: StringName) -> ArmData:
	for arm in ALL:
		if arm.id == id:
			return arm
	return null


## Those that a smith makes.
static func for_sale() -> Array[ArmData]:
	return ALL.filter(func(a: ArmData) -> bool: return a.cost != null)


## Whether it can be held in the left hand, next to something else.
static func fits_left(id: StringName) -> bool:
	return id in [OWN, NOTHING, SHIELD] or (find(id) != null and find(id).hands == ArmData.Hands.ONE and find(id).attack != null)


static func title(id: StringName) -> String:
	var arm := find(id)
	return arm.display_name if arm else "Shield" if id == SHIELD else "Empty"
