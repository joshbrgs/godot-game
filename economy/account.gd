class_name Account
extends RefCounted
## One player's resources.

enum Kind { GOLD, WOOD, ORE, FOOD }

const COLORS: Dictionary[Kind, Color] = {
	Kind.GOLD: Color("f2c230"),
	Kind.WOOD: Color("8a5a30"),
	Kind.ORE: Color("7f8f9c"),
	Kind.FOOD: Color("dcb04a"),
}
const NAMES: Dictionary[Kind, String] = {
	Kind.GOLD: "gold", Kind.WOOD: "wood", Kind.ORE: "ore", Kind.FOOD: "food",
}
## Seconds without food or firewood before people notice, and how much of both ends it.
const PATIENCE := 20.0
const RELIEF := 10.0

var gold := 0.0
## How often something was paid for. Only counts from the last loading on.
var spent := 0
var wood := 0.0
var ore := 0.0
var food := 0.0
## Per second, from finished buildings.
var gold_income := 0.0
var ore_income := 0.0
var food_income := 0.0
## What villages and taverns use up per second.
var food_upkeep := 0.0
var wood_upkeep := 0.0
## Out of food or firewood for a while: taverns close, and villagers move away.
var is_short := false

var _lacking := 0.0


func can_afford(cost: Cost) -> bool:
	return cost == null or (
			gold >= cost.gold and wood >= cost.wood and ore >= cost.ore and food >= cost.food)


func amount(kind: Kind) -> float:
	return [gold, wood, ore, food][kind]


## Takes the cost if there is enough, otherwise takes nothing and returns false.
func spend(cost: Cost) -> bool:
	if not can_afford(cost):
		return false
	refund(cost, -1.0)
	spent += 1
	return true


func refund(cost: Cost, share := 1.0) -> void:
	if cost:
		gold += cost.gold * share
		wood += cost.wood * share
		ore += cost.ore * share
		food += cost.food * share


func add(kind: Kind, amount: float) -> void:
	match kind:
		Kind.GOLD: gold += amount
		Kind.WOOD: wood += amount
		Kind.ORE: ore += amount
		Kind.FOOD: food += amount


func stock(kind: Kind) -> float:
	return [gold, wood, ore, food][kind]


## Earns and uses up [param delta] seconds' worth. Returns whether [member is_short] changed.
func advance(delta: float) -> bool:
	gold += gold_income * delta
	ore += ore_income * delta
	food += (food_income - food_upkeep) * delta
	wood -= wood_upkeep * delta
	var lacks := food < 0.0 or wood < 0.0
	food = maxf(food, 0.0)
	wood = maxf(wood, 0.0)
	_lacking = _lacking + delta if lacks else 0.0
	var before := is_short
	if _lacking > PATIENCE:
		is_short = true
	elif is_short and food >= RELIEF and wood >= RELIEF:
		is_short = false
	return before != is_short


## What is missing for [param cost], for telling the player.
func describe_shortage(cost: Cost) -> String:
	if gold < cost.gold:
		return "Not enough gold"
	if wood < cost.wood:
		return "Not enough wood"
	return "Not enough ore: build a mine" if ore < cost.ore else "Not enough food: build a mill or a hunting lodge"
