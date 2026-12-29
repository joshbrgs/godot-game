class_name SettlementSystem
extends Node
## Villagers move into finished homes by themselves. They spend gold at markets and taverns, and each
## one makes room for another unit in the army. They need food and firewood, and leave without. They come sooner where there is something to come for, and not at all
## to places that were attacked just now. A home that loses health loses people.

const INTERVAL := 15
## Seconds for one villager to move into a home on its own.
const MOVE_IN_TIME := 16.0
## How much sooner they come for each of these nearby.
const ATTRACTION := 0.35
const DRAWS: Array[StringName] = [&"market", &"shrine", &"tavern", &"watchtower", &"village", &"mill", &"mine"]
const NEARBY := 32.0
## Seconds after an attack before anyone dares to move in.
const FEAR := 30.0
## What one villager uses up per second.
const FOOD := 0.03
const FIREWOOD := 0.008
## Seconds for one villager to leave a home when there is nothing to eat or burn.
const MOVE_OUT_TIME := 25.0

var _game: Match


func setup(game: Match) -> void:
	_game = game


func villagers(player_id: int) -> int:
	var total := 0
	for building in _game.entities.all_buildings():
		if building.owner_id == player_id:
			total += building.villagers()
	return total


## How many times faster than usual people move in there.
func attraction(building: Building) -> float:
	var kinds: Dictionary[StringName, bool] = {}
	for other in _game.entities.all_buildings():
		if (other.owner_id == building.owner_id and other.data.id in DRAWS and other != building and other.is_complete()
				and other.distance_to(building.global_position) < NEARBY):
			kinds[other.data.id] = true
	return 1.0 + ATTRACTION * kinds.size()


func _physics_process(delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0:
		return
	var changed := false
	for building in _game.entities.all_buildings():
		if building.data.villagers == 0 or not building.is_complete():
			continue
		var before := building.villagers()
		if _game.economy.account(building.owner_id).is_short:
			building.residents = maxf(building.residents - delta * INTERVAL / MOVE_OUT_TIME, 0.0)
		elif building.residents < building.room() and _game.time_played - building.last_hurt > FEAR \
				and not _game.curses.is_dreaded(building.owner_id, building.global_position):
			building.residents += delta * INTERVAL / MOVE_IN_TIME * attraction(building)
		building.residents = minf(building.residents, building.room())
		changed = changed or building.villagers() != before
	if changed:
		_game.economy.refresh_income()
