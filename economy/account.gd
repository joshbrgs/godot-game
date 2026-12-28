class_name Account
extends RefCounted
## One player's resources.

var gold := 0.0
var wood := 0.0
var essence := 0.0
## Per second, from finished buildings.
var gold_income := 0.0
var essence_income := 0.0


func can_afford(cost: Cost) -> bool:
	return cost == null or (
			gold >= cost.gold and wood >= cost.wood and essence >= cost.essence)


## Takes the cost if there is enough, otherwise takes nothing and returns false.
func spend(cost: Cost) -> bool:
	if not can_afford(cost):
		return false
	if cost:
		gold -= cost.gold
		wood -= cost.wood
		essence -= cost.essence
	return true


func refund(cost: Cost, share := 1.0) -> void:
	if cost:
		gold += cost.gold * share
		wood += cost.wood * share
		essence += cost.essence * share


func add(kind: ResourceSite.Kind, amount: float) -> void:
	match kind:
		ResourceSite.Kind.GOLD: gold += amount
		ResourceSite.Kind.WOOD: wood += amount
		ResourceSite.Kind.ESSENCE: essence += amount


## What is missing for [param cost], for telling the player.
func describe_shortage(cost: Cost) -> String:
	if gold < cost.gold:
		return "Not enough gold"
	return "Not enough wood" if wood < cost.wood else "Not enough essence"
