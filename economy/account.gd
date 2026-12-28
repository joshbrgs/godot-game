class_name Account
extends RefCounted
## One player's resources.

var gold := 0.0
var essence := 0.0
## Per second, from finished buildings.
var gold_income := 0.0
var essence_income := 0.0


func can_afford(cost: Cost) -> bool:
	return cost == null or (gold >= cost.gold and essence >= cost.essence)


## Takes the cost if there is enough, otherwise takes nothing and returns false.
func spend(cost: Cost) -> bool:
	if not can_afford(cost):
		return false
	if cost:
		gold -= cost.gold
		essence -= cost.essence
	return true


func refund(cost: Cost, share := 1.0) -> void:
	if cost:
		gold += cost.gold * share
		essence += cost.essence * share


## What is missing for [param cost], for telling the player.
func describe_shortage(cost: Cost) -> String:
	return "Not enough gold" if gold < cost.gold else "Not enough essence"
