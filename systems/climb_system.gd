class_name ClimbSystem
extends Node
## Some peoples ([member Faction.climbs_walls]) need no ladders: squads on foot whose way ends at a wall go over it,
## or up onto it if one can stand there and down on the other side. Meanwhile it is open to everybody of theirs, as with a ladder.

const INTERVAL := 6
## How far from the end of their way, and from themselves, a wall may be.
const WALL_NEAR := 6.0
const CLOSE := 16.0
## A captain starts climbing this close to one.
const ARMS_LENGTH := 2.4
## Short of the goal by this much means that something is in the way.
const SHORT := 1.5
## Seconds until a way over closes again once nobody is near it, and for which somebody trusts in one before they
## start to break the wall down instead.
const STAYS := 5.0
const TRUST := 4.0
const NEARBY := 9.0
## Share of their usual speed on the way up and down.
const PACE := 0.35


class Way:
	var wall_id := 0
	var player_id := 0
	## Ids of its passages: one over the wall, or one on each side of a rampart.
	var passages: Array[int] = []
	var at := Vector3.ZERO
	var opened := 0.0
	var used := 0.0


var ways: Array[Way] = []

var _game: Match


func setup(game: Match) -> void:
	_game = game


func can_climb(unit: Unit) -> bool:
	var faction := _game.faction_of(unit.owner_id)
	return (faction != null and faction.climbs_walls and unit.data.attack != null and not unit.data.is_machine()
			and not unit.data.is_lord and not unit.data.is_cavalry() and not unit.is_riding())


## Whether that unit should try again rather than break through: a way over was opened for it just now.
func has_way(unit: Unit) -> bool:
	return can_climb(unit) and ways.any(func(w: Way) -> bool:
		return w.player_id == unit.owner_id and _game.time_played - w.opened < TRUST and _gap(w.at, unit.global_position) < CLOSE)


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0:
		return
	for way: Way in ways.duplicate():
		if _game.entities.get_building(way.wall_id) == null or _game.time_played - way.used > STAYS:
			_close(way)
	for player_id in _game.player_count:
		var faction := _game.faction_of(player_id)
		if faction and faction.climbs_walls:
			for unit in _game.entities.units_of(player_id):
				if can_climb(unit):
					_look(unit)


func _look(unit: Unit) -> void:
	for way in ways:
		if way.player_id == unit.owner_id and _gap(way.at, unit.global_position) < NEARBY and not unit.is_idle():
			way.used = _game.time_played
	if unit.led():
		if unit.mover.steering.length() > 0.3:
			var ahead := unit.global_position + unit.mover.steering.normalized() * ARMS_LENGTH / 2.0
			_open(_wall_near(ahead, unit, ARMS_LENGTH), unit)
	elif not unit.is_idle() and unit.mover.falls_short(SHORT):
		_open(_wall_near(unit.mover.way_ends(), unit, WALL_NEAR), unit)


## The closest one to there that this unit is next to and could climb, or null.
func _wall_near(point: Vector3, unit: Unit, reach: float) -> Building:
	var best: Building = null
	var closest := reach
	for wall in _game.placement.buildings_around(point, reach):
		if not wall.data.is_wall or not wall.is_complete():
			continue
		var gap := wall.distance_to(point)
		if (gap < closest and wall.distance_to(unit.global_position) < CLOSE
				and _game.navigation.side_to_climb(wall.footprint, unit.global_position, not wall.data.is_rampart()) != Vector2.ZERO):
			best = wall
			closest = gap
	return best


func _open(wall: Building, unit: Unit) -> void:
	if wall == null or ways.any(func(w: Way) -> bool: return w.wall_id == wall.entity_id and w.player_id == unit.owner_id):
		return
	var way := Way.new()
	way.wall_id = wall.entity_id
	way.player_id = unit.owner_id
	way.at = wall.global_position
	way.opened = _game.time_played
	way.used = _game.time_played
	var sides: Array[Vector2] = [Vector2.ZERO]
	if wall.data.is_rampart():
		var near := _game.navigation.side_to_climb(wall.footprint, unit.global_position, false)
		sides = [-near, near]
	for i in sides.size():
		# Entities count upwards from one, so these are nobody's.
		var id := -(wall.entity_id * 64 + unit.owner_id * 2 + i)
		if _game.navigation.open_passage(id, wall.footprint, unit.owner_id, wall.data.height, sides[i], false, wall.footprint.size.x):
			way.passages.append(id)
		else:
			_game.navigation.close_passage(id)
	if way.passages:
		ways.append(way)


func _close(way: Way) -> void:
	for id in way.passages:
		_game.navigation.close_passage(id)
	ways.erase(way)


static func _gap(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
