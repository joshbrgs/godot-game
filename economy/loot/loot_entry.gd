class_name LootEntry
extends Resource
## One line of a [LootTable].

enum Kind {
	## Nothing at all: makes the others less likely.
	NOTHING,
	## Gold, wood, ore or food.
	GOODS,
	ARROWS,
	## A weapon with a name; see [ItemData].
	RELIC,
	## A piece of armour or a shield; see [GearData].
	GEAR,
	## Rolls another table.
	TABLE,
	## A good weapon of the kind that there are many of, or something that a smith can make; see [member tier].
	ARMS,
}

@export var kind := Kind.GOODS
## How likely, against the other entries of the table.
@export var weight := 1.0
@export_enum("gold", "wood", "ore", "food") var goods := "gold"
## As many as between the two. Goods are scaled; see [member LootRoll.scale].
@export var amount := Vector2(1, 1)
## That very one, or if empty any that nobody found yet of [member relic_kind].
@export var relic: ItemData
@export var relic_kind := AttackData.Kind.BLADE
## That piece, or if empty any rare piece that nobody found yet. Rare pieces are only found once; others any number of times.
@export var gear: GearData
@export var table: LootTable
## The best a smith has to be to make it.
@export var tier := 1


## Adds to the haul. False if it had nothing left to give, as when every one of its kind was found.
func roll(into: Dictionary, with: LootRoll) -> bool:
	match kind:
		Kind.NOTHING:
			return true
		Kind.GOODS:
			var count := roundf(with.random.randf_range(amount.x, amount.y) * with.scale)
			if count >= 1.0:
				into[goods] = into.get(goods, 0.0) + count
			return true
		Kind.ARROWS:
			into.arrows = into.get("arrows", 0) + with.random.randi_range(int(amount.x), int(amount.y))
			return true
		Kind.RELIC:
			var choices: Array[ItemData] = []
			if relic:
				choices.append(relic)
			else:
				choices = Relics.unfound(relic_kind, with.taken)
			choices = choices.filter(func(each: ItemData) -> bool: return not with.taken.has(each.display_name))
			return choices.size() > 0 and _give(into, with, choices[with.random.randi() % choices.size()].item())
		Kind.GEAR:
			var pieces: Array[GearData] = []
			if gear:
				pieces.append(gear)
			else:
				pieces = CargoSystem.GEAR.filter(func(g: GearData) -> bool: return g.is_rare())
			pieces = pieces.filter(func(g: GearData) -> bool: return not (g.is_rare() and with.taken.has(g.display_name)))
			return pieces.size() > 0 and _give(into, with, pieces[with.random.randi() % pieces.size()].item())
		Kind.TABLE:
			return table != null and table.roll_into(into, with)
		Kind.ARMS:
			var arms: Array[Dictionary] = []
			for each in Relics.COMMON:
				if with.weapon == -1 or each.kind == with.weapon:
					arms.append(each.item())
			if arms.is_empty() or with.random.randf() < 0.5:
				for each in CargoSystem.GEAR:
					if not each.is_rare() and each.tier <= tier:
						arms.append(each.item())
			into.weapons = into.get("weapons", []) + [arms[with.random.randi() % arms.size()]]
			return true
	return false


func _give(into: Dictionary, with: LootRoll, item: Dictionary) -> bool:
	with.taken[item.name] = true
	into.weapons = into.get("weapons", []) + [item]
	return true
