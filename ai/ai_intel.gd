class_name AiIntel
extends RefCounted
## What the AI knows about its enemies: only what its own units and buildings have seen.
## Enemy units are remembered where they were last spotted, until the memory gets stale.
## Neutrals stay where they are, so those are remembered for good.

const MEMORY := 90.0


class UnitSighting:
	var data: UnitData
	var position: Vector3
	var strength: float
	var is_neutral: bool
	var time: float


var _ai: AiPlayer
var _units: Dictionary[int, UnitSighting] = {}


func _init(ai: AiPlayer) -> void:
	_ai = ai


func update() -> void:
	for unit in visible_units():
		var sighting := UnitSighting.new()
		sighting.data = unit.data
		sighting.position = unit.global_position
		sighting.strength = AiPlayer.strength([unit])
		sighting.time = _ai.time
		sighting.is_neutral = unit.owner_id == _ai.game.neutral
		_units[unit.entity_id] = sighting
	for id: int in _units.keys():
		var sighting := _units[id]
		var gone := _ai.game.entities.get_unit(id) == null
		# We are looking at the spot and it isn't there any more.
		var moved := sighting.time < _ai.time and _ai.game.fog.can_see(_ai.player_id, sighting.position)
		if gone or moved or (_ai.time - sighting.time > MEMORY and not sighting.is_neutral):
			_units.erase(id)


func save_state() -> Dictionary:
	var states := {}
	for id in _units:
		var sighting := _units[id]
		states[id] = [sighting.data.id, sighting.position, sighting.strength, sighting.time, sighting.is_neutral]
	return states


func load_state(states: Dictionary) -> void:
	for id: int in states:
		var sighting := UnitSighting.new()
		sighting.data = _ai.game.get_unit_data(states[id][0])
		sighting.position = states[id][1]
		sighting.strength = states[id][2]
		sighting.time = states[id][3]
		sighting.is_neutral = states[id][4]
		_units[id] = sighting


func visible_units() -> Array[Unit]:
	return _ai.game.entities.awake_units().filter(func(u: Unit) -> bool:
		return u.owner_id != _ai.player_id and _ai.game.fog.can_see(_ai.player_id, u.global_position))


func remembered_units() -> Array[UnitSighting]:
	return _units.values()


## Of the other players, not of neutrals.
func strength() -> float:
	var total := 0.0
	for sighting: UnitSighting in _units.values():
		if not sighting.is_neutral:
			total += sighting.strength
	return total


func strength_near(point: Vector3, radius: float) -> float:
	var total := 0.0
	for sighting: UnitSighting in _units.values():
		if AiPlayer.flat_distance(sighting.position, point) <= radius:
			total += sighting.strength
	return total


func buildings() -> Array[BuildingSighting]:
	return _ai.game.fog.known_buildings(_ai.player_id)


## Where to expect the enemy's base: a keep we have seen, or null.
func enemy_home() -> BuildingSighting:
	for building in buildings():
		if building.data.is_base:
			return building
	return null
