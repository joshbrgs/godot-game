class_name ResearchSystem
extends Node
## Every technology there is, and which shared ones each player has. The work itself, and
## whatever only concerns a single building, is up to that building's [Upgrader].

enum Status { DONE, ACTIVE, AVAILABLE, BUSY, LOCKED }


class PlayerResearch:
	var done: Dictionary[StringName, bool] = {}
	## Total bonus by stat, then by unit or building id.
	var bonuses: Dictionary[TechEffect.Stat, Dictionary] = {}
	## What units know, by their id.
	var abilities: Dictionary[StringName, Ability] = {}


@export var technologies: Array[Technology] = []

var _game: Match
var _players: Array[PlayerResearch] = []


func setup(game: Match, player_count: int) -> void:
	_game = game
	for i in player_count:
		_players.append(PlayerResearch.new())
		var faction := game.faction_of(i)
		if faction:
			_add_effects(_players[i], faction.effects)


## Teaches [param to] whatever [param from] knows.
func inherit(from: int, to: int) -> void:
	_add_effects(_players[to], _game.faction_of(to).effects if _game.faction_of(to) else ([] as Array[TechEffect]))
	for id in _players[from].done:
		_gain(to, get_technology(id))


func get_technology(id: StringName) -> Technology:
	for technology in technologies:
		if technology.id == id:
			return technology
	return null


## The tree of one kind of building, as a player sees it. Without a player, everything any faction has.
func tree(building_id: StringName, player_id := -1) -> Array[Technology]:
	return technologies.filter(func(t: Technology) -> bool:
		return t.building == building_id and (player_id < 0 or is_open_to(player_id, t)))


## Whether that player's faction has it at all.
func is_open_to(player_id: int, technology: Technology) -> bool:
	var faction := _game.faction_of(player_id)
	return technology.faction.is_empty() or (faction != null and faction.id == technology.faction)


func is_done(building: Building, technology: Technology) -> bool:
	return building.upgrader.has(technology) or _players[building.owner_id].done.has(technology.id)


func status(building: Building, technology: Technology) -> Status:
	if is_done(building, technology):
		return Status.DONE
	if building.upgrader.project == technology:
		return Status.ACTIVE
	if missing(building, technology) != "":
		return Status.LOCKED
	return Status.BUSY if building.upgrader.is_working() or _is_worked_on(building.owner_id, technology) else Status.AVAILABLE


## Names what has to come first, or is empty.
func missing(building: Building, technology: Technology) -> String:
	if not is_open_to(building.owner_id, technology):
		return "another faction"
	if building.upgrader.tier < technology.tier:
		return building.data.upgrades[technology.tier - 2].display_name
	for id in technology.requires:
		if not is_done(building, get_technology(id)):
			return get_technology(id).display_name
	return ""


## What to multiply a basic value by.
func multiplier(player_id: int, stat: TechEffect.Stat, id: StringName) -> float:
	return 1.0 + bonus(player_id, stat, id)


func bonus(player_id: int, stat: TechEffect.Stat, id: StringName) -> float:
	var by_id: Dictionary = _players[player_id].bonuses.get(stat, {})
	return by_id.get(id, 0.0)


## What a kind of unit has learned, or null.
func ability_of(player_id: int, unit: UnitData) -> Ability:
	var known := _players[player_id].abilities
	return known.get(unit.id, known.get(unit.line()))


## What a kind of building can train beyond the usual, thanks to what that player knows.
func taught_units(player_id: int, building_id: StringName) -> Array[UnitData]:
	var units: Array[UnitData] = []
	for technology in technologies:
		if technology.trains and technology.building == building_id and _players[player_id].done.has(technology.id):
			units.append(technology.trains)
	return units


## Everything there is to learn.
func abilities() -> Array[Ability]:
	var found: Array[Ability] = []
	for technology in technologies:
		if technology.ability:
			found.append(technology.ability)
	return found


## Gives a player a shared technology.
func complete(player_id: int, technology: Technology) -> void:
	_gain(player_id, technology)
	for unit in _game.entities.all_units():
		if unit.owner_id == player_id:
			unit.refresh_stats()
	for building in _game.entities.all_buildings():
		if building.owner_id == player_id:
			building.refresh_stats()
			building.producer.refresh()
	_game.economy.refresh_income()


func save_state() -> Array:
	return _players.map(func(player: PlayerResearch) -> Array: return player.done.keys())


## Call before there are any units or buildings, because their stats depend on it.
func load_state(states: Array) -> void:
	for player_id in states.size():
		for id: StringName in states[player_id]:
			_gain(player_id, get_technology(id))


func _gain(player_id: int, technology: Technology) -> void:
	var player := _players[player_id]
	player.done[technology.id] = true
	if technology.ability:
		for id in technology.ability.units:
			player.abilities[id] = technology.ability
	_add_effects(player, technology.effects, 1.0 + craft(player_id, technology))


## How much more that player gets out of it than others, as a share.
func craft(player_id: int, technology: Technology) -> float:
	var faction := _game.faction_of(player_id)
	return faction.smithcraft if faction and technology.building == &"smithy" else 0.0


func _add_effects(player: PlayerResearch, effects: Array[TechEffect], share := 1.0) -> void:
	for effect in effects:
		var by_id: Dictionary = player.bonuses.get_or_add(effect.stat, {})
		for id in effect.applies_to:
			by_id[id] = by_id.get(id, 0.0) + effect.amount * share


## Shared ones are only paid for once, however many buildings could do it.
func _is_worked_on(player_id: int, technology: Technology) -> bool:
	return technology.shared and _game.entities.all_buildings().any(func(b: Building) -> bool:
		return b.owner_id == player_id and b.upgrader.project == technology)
