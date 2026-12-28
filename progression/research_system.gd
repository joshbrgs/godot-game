class_name ResearchSystem
extends Node
## What each player has researched, is researching, and gains from it.
## Each tree works on one technology at a time.

enum Status { DONE, ACTIVE, AVAILABLE, BUSY, LOCKED }


class Progress:
	var technology: Technology
	var elapsed := 0.0


class PlayerResearch:
	var done: Dictionary[StringName, bool] = {}
	var active: Dictionary[Technology.Branch, Progress] = {}
	## Total bonus by stat, then by unit or building id.
	var bonuses: Dictionary[TechEffect.Stat, Dictionary] = {}


@export var technologies: Array[Technology] = []

var _game: Match
var _players: Array[PlayerResearch] = []


func setup(game: Match, player_count: int) -> void:
	_game = game
	for i in player_count:
		_players.append(PlayerResearch.new())


func get_technology(id: StringName) -> Technology:
	for technology in technologies:
		if technology.id == id:
			return technology
	return null


## Its row in the tree, starting at 0.
func depth(technology: Technology) -> int:
	var deepest := 0
	for id in technology.requires:
		deepest = maxi(deepest, depth(get_technology(id)) + 1)
	return deepest


func status(player_id: int, technology: Technology) -> Status:
	var player := _players[player_id]
	if player.done.has(technology.id):
		return Status.DONE
	var active: Progress = player.active.get(technology.branch)
	if active and active.technology == technology:
		return Status.ACTIVE
	if missing(player_id, technology) != "":
		return Status.LOCKED
	return Status.BUSY if active else Status.AVAILABLE


## Names what has to come first, or is empty.
func missing(player_id: int, technology: Technology) -> String:
	for id in technology.requires:
		if not _players[player_id].done.has(id):
			return get_technology(id).display_name
	if _game.economy.base_tier(player_id) < technology.base_tier:
		return _game.economy.base_tier_name(technology.base_tier)
	return ""


## From 0 to 1.
func progress(player_id: int, tree: Technology.Branch) -> float:
	var active: Progress = _players[player_id].active.get(tree)
	return active.elapsed / active.technology.time if active else 0.0


## The cost must have been paid already.
func start(player_id: int, technology: Technology) -> void:
	var active := Progress.new()
	active.technology = technology
	_players[player_id].active[technology.branch] = active


## What to multiply a basic value by.
func multiplier(player_id: int, stat: TechEffect.Stat, id: StringName) -> float:
	var by_id: Dictionary = _players[player_id].bonuses.get(stat, {})
	return 1.0 + by_id.get(id, 0.0)


func complete(player_id: int, technology: Technology) -> void:
	var player := _players[player_id]
	player.active.erase(technology.branch)
	player.done[technology.id] = true
	for effect in technology.effects:
		var by_id: Dictionary = player.bonuses.get_or_add(effect.stat, {})
		for id in effect.applies_to:
			by_id[id] = by_id.get(id, 0.0) + effect.amount
	for unit in _game.entities.all_units():
		if unit.owner_id == player_id:
			unit.refresh_stats()
	for building in _game.entities.all_buildings():
		if building.owner_id == player_id:
			building.refresh_stats()
	_game.economy.refresh_income()
	EventBus.notice.emit(player_id, "%s researched" % technology.display_name)


func _physics_process(delta: float) -> void:
	for player_id in _players.size():
		for active: Progress in _players[player_id].active.values():
			active.elapsed += delta
			if active.elapsed >= active.technology.time:
				complete(player_id, active.technology)
