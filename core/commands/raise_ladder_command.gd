class_name RaiseLadderCommand
extends Command
## One of these squads, the closest, puts up a ladder at an enemy wall. A captain who stands in front of it does so at once.

const REACH := 3.0
## How long a captain has his hands full.
const BUSY := 1.5

var unit_ids: PackedInt32Array
var wall_id: int


func _init(p_player_id: int, p_unit_ids: PackedInt32Array, p_wall_id: int) -> void:
	super(p_player_id)
	unit_ids = p_unit_ids
	wall_id = p_wall_id


## The nearest enemy wall that a player knows of and has no ladder at yet, or null. None either if there is a ladder within
## [param spacing] of [param point] already.
static func wall_near(game: Match, player_id: int, point: Vector3, reach: float, spacing := 0.0) -> Building:
	if spacing > 0.0 and game.entities.units_of(player_id).any(func(u: Unit) -> bool:
			return u.data.is_ladder() and u.global_position.distance_to(point) < spacing):
		return null
	var best: Building = null
	for building in game.placement.buildings_around(point, reach):
		if (building.data.is_wall and building.is_complete() and game.diplomacy.are_enemies(player_id, building.owner_id)
				and building.distance_to(point) <= reach and game.fog.is_known(player_id, building.health) and not has_ladder(game, player_id, building)):
			best = building
			reach = building.distance_to(point)
	return best


static func has_ladder(game: Match, player_id: int, wall: Building) -> bool:
	return game.entities.units_of(player_id).any(func(u: Unit) -> bool:
		return u.order != null and u.order.target_id == wall.entity_id and (u.order.state == &"Raise" or (u.order.state == &"Dock" and u.data.is_ladder())))


func execute(game: Match) -> void:
	var wall := game.entities.get_building(wall_id)
	if wall == null or not wall.data.is_wall or not wall.is_complete() or not game.diplomacy.are_enemies(player_id, wall.owner_id) \
			or not game.fog.is_known(player_id, wall.health) or has_ladder(game, player_id, wall):
		return
	var best: Unit = null
	for unit in own_units(game, unit_ids):
		if unit.can_raise_ladder() and (best == null or wall.distance_to(unit.global_position) < wall.distance_to(best.global_position)):
			best = unit
	if best == null:
		return
	if best.led() == null:
		best.issue_order(UnitOrder.raise_ladder(wall_id))
	elif wall.distance_to(best.global_position) <= REACH and best.raise_ladder(wall):
		best.attacker.cooldown_left = maxf(best.attacker.cooldown_left, BUSY)
