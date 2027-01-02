class_name TrapSystem
extends Node3D
## Pits with stakes that soldiers dig into roads, and lines across the paths in the woods: whoever trips over one is hit by
## a log full of spikes that hangs in the trees. Whoever laid one sees it. Others only find it when they sneak close by, and
## take it apart when they sneak up to it. Any enemy who walks in is hurt and held up; wagons and horses are hit hardest.

signal sprung(at: Vector3, victim: Unit)

const INTERVAL := 3
const COST := 15.0
## The same for peoples who know the woods ([member Faction.woodcraft]). Theirs hurt more, and one more
## of a squad; and they may lay more of them.
const COST_OF_WOODCRAFT := 8.0
const MOST_OF_WOODCRAFT := 20
const WORSE := 1.5
## What powder costs instead ([member Faction.has_powder]): wood, and ore for a keg to be buried and for a charge.
const KEG_WOOD := 10.0
const KEG_ORE := 20.0
const CHARGE_ORE := 40.0
const KEG := preload("res://art/models/nature/buried_keg.res")
## What whoever takes one apart gets back.
const SCRAP := 8.0
const MOST := 12
const SPACING := 4.0
const REACH := 14.0
const TRIGGER := 1.3
const FINDS := 9.0
const HARM := 45.0
## So many soldiers of a squad fall in, and somebody in person is hurt by this much of one soldier's health.
const VICTIMS := 2
const CAPTAINS_LUCK := 0.7
## For wagons and engines, of all they can take.
const BREAKS := 0.45
const HOLDS := 4.0
const MODEL := preload("res://art/models/nature/pit_trap.res")
## A log sweeps away more of them than a pit, but holds nobody for long.
const SWEPT := 3
const STAGGERS := 1.5
const LINE := preload("res://art/models/nature/trip_line.res")
const LOG := preload("res://art/models/nature/hanging_log.res")
## The line goes from one tree to another that is so far away, and there have to be so many around.
const GAP := Vector2(1.9, 4.6)
const WOODS := 4
const WOODS_RADIUS := 6.0
## How the log hangs: how high up, on how long a rope, drawn back so far, and how long it swings.
const HOOK := 4.4
const ROPE := 3.4
const DRAWN := 1.35
const SWINGS := 2.6
## Where there is room is looked up again after so many seconds.
const REMEMBERED := 0.5


class Trap:
	var at: Vector3
	var owner_id: int
	## Who has found it.
	var known: Dictionary[int, bool] = {}
	var model: Node3D
	## Explodes; see [PowderSystem].
	var is_keg := false
	## Null for a pit.
	var log: Node3D


var traps: Array[Trap] = []

var _game: Match
var _spots: Dictionary[Array, Variant] = {}
var _spots_until := 0.0


func setup(game: Match) -> void:
	_game = game


func count(player_id: int) -> int:
	return traps.filter(func(t: Trap) -> bool: return t.owner_id == player_id).size()


## The middle of the closest stretch of road, or gap between trees in the woods, with room for one. Null if there is none.
func spot_near(point: Vector3, reach := REACH, for_keg := false) -> Variant:
	if _game.terrain.is_indoors(point.x):
		return null
	if _game.time_played >= _spots_until:
		_spots_until = _game.time_played + REMEMBERED
		_spots.clear()
	var key := [point.snappedf(0.5), reach, for_keg]
	if for_keg and not _spots.has(key):
		_spots[key] = _spot_for_keg(point, reach)
	if not _spots.has(key):
		var road: Variant = _spot_on_road(point, reach)
		var path: Variant = _spot_in_woods(point, reach)
		_spots[key] = path if road == null or (path != null and _flat(path - point) < _flat(road - point)) else road
	var spot: Variant = _spots[key]
	return spot if spot != null and not _is_taken(spot) else null


## Where that squad would lay one: at an enemy's walls or right where it stands if it has powder.
func spot_for(unit: Unit, point: Vector3, reach := REACH) -> Variant:
	var at: Variant = _game.powder.spot_for(unit.owner_id, point, reach)
	return at if at != null else spot_near(point, reach, _game.powder.knows(unit.owner_id))


func _spot_for_keg(point: Vector3, reach: float) -> Variant:
	var road: Variant = _spot_on_road(point, reach)
	if road != null:
		return road
	var at := Vector3(point.x, _game.terrain.height_at(point.x, point.z), point.z)
	return at if at.y > Terrain.WATER_LEVEL and _game.placement.building_id_at(at) == 0 and _flat(_game.navigation.closest_point(at) - at) < 0.5 else null


static func _flat(offset: Vector3) -> float:
	return Vector2(offset.x, offset.z).length()


func _is_taken(at: Vector3) -> bool:
	return traps.any(func(t: Trap) -> bool: return _flat(t.at - at) < SPACING)


## Halfway between two trees.
func _spot_in_woods(point: Vector3, reach: float) -> Variant:
	var best: Variant = null
	var closest := reach
	var middle := Vector2i((Vector2(point.x, point.z) / PlacementSystem.CELL).floor())
	var steps := ceili(reach / PlacementSystem.CELL) + 1
	for y in range(-steps, steps + 1):
		for x in range(-steps, steps + 1):
			var cell := middle + Vector2i(x, y)
			if not _game.forest.has_tree(cell):
				continue
			for other in _across_from(cell):
				var at := (_game.forest.position_of(cell) + _game.forest.position_of(other)) / 2.0
				var gap := _flat(at - point)
				if gap >= closest or _is_taken(at) or _game.placement.building_id_at(at) != 0 \
						or _game.forest.count_near(Vector2(at.x, at.z), WOODS_RADIUS) < WOODS or _flat(_game.navigation.closest_point(at) - at) > 0.4:
					continue
				closest = gap
				best = Vector3(at.x, _game.terrain.height_at(at.x, at.z), at.z)
	return best


## Trees that a line could go to from that one, each pair only once, with nothing in between.
func _across_from(cell: Vector2i) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for y in range(0, 3):
		for x in range(-2, 3):
			var other := cell + Vector2i(x, y)
			if (y == 0 and x <= 0) or not _game.forest.has_tree(other):
				continue
			var from := _game.forest.position_of(cell)
			var to := _game.forest.position_of(other)
			var length := _flat(to - from)
			if length < GAP.x or length > GAP.y:
				continue
			var between := Vector2i((Vector2(from.x + to.x, from.z + to.z) / 2.0 / PlacementSystem.CELL).floor())
			if not _game.forest.has_tree(between) or between in [cell, other]:
				found.append(other)
	return found


func _spot_on_road(point: Vector3, reach: float) -> Variant:
	var best: Variant = null
	var closest := reach
	var middle := Vector2i((Vector2(point.x, point.z) / RoadSystem.CELL).floor())
	var steps := ceili(reach / RoadSystem.CELL)
	for y in range(-steps, steps + 1):
		for x in range(-steps, steps + 1):
			var cell := middle + Vector2i(x, y)
			if _game.roads.road_in(cell) == RoadSystem.Kind.NONE:
				continue
			var at := Vector3((cell.x + 0.5) * RoadSystem.CELL, 0, (cell.y + 0.5) * RoadSystem.CELL)
			var gap := Vector2(at.x - point.x, at.z - point.z).length()
			if gap >= closest or _game.placement.building_id_at(at) != 0 or _is_taken(at):
				continue
			closest = gap
			best = Vector3(at.x, _game.terrain.height_at(at.x, at.z), at.z)
	return best


static func may_lay(unit: Unit) -> bool:
	return unit.data.can_be_led() and not unit.is_changed()


func _knows_woods(player_id: int) -> bool:
	var faction := _game.faction_of(player_id)
	return faction != null and faction.woodcraft


func cost(player_id: int) -> float:
	if _game.powder.knows(player_id):
		return KEG_WOOD
	return COST_OF_WOODCRAFT if _knows_woods(player_id) else COST


func cost_in_ore(player_id: int, is_charge := false) -> float:
	return (CHARGE_ORE if is_charge else KEG_ORE) if _game.powder.knows(player_id) else 0.0


func most(player_id: int) -> int:
	return MOST_OF_WOODCRAFT if _knows_woods(player_id) else MOST


## Why that player can't lay another one, or empty.
func trouble(player_id: int, is_charge := false) -> String:
	if not is_charge and count(player_id) >= most(player_id):
		return "You can't keep track of more than %d traps" % most(player_id)
	if _game.economy.account(player_id).wood < cost(player_id):
		return "A trap takes %d wood" % roundi(cost(player_id))
	if _game.economy.account(player_id).ore < cost_in_ore(player_id, is_charge):
		return "%s takes %d ore" % ["A charge" if is_charge else "A keg", roundi(cost_in_ore(player_id, is_charge))]
	return ""


## Only [LayState] and [LayTrapCommand] call this. Returns whether it is there now.
func lay(player_id: int, at: Vector3, unit_id := 0) -> bool:
	var is_charge := _game.powder.is_at_target(player_id, at)
	var reason := trouble(player_id, is_charge)
	if reason:
		EventBus.notice.emit(player_id, reason)
		return false
	_game.economy.account(player_id).wood -= cost(player_id)
	_game.economy.account(player_id).ore -= cost_in_ore(player_id, is_charge)
	if is_charge:
		_game.powder.light(at, player_id, unit_id)
		return true
	_add(at, player_id)
	return true


func _add(at: Vector3, player_id: int, known: Dictionary[int, bool] = {}) -> void:
	var trap := Trap.new()
	trap.at = at
	trap.owner_id = player_id
	trap.known = known
	trap.is_keg = _game.powder.knows(player_id)
	if trap.is_keg:
		trap.model = _part(KEG, player_id)
	elif _game.roads.road_in(Vector2i((Vector2(at.x, at.z) / RoadSystem.CELL).floor())) == RoadSystem.Kind.NONE and _game.forest.count_near(Vector2(at.x, at.z), WOODS_RADIUS) > 0:
		_hang(trap)
	else:
		trap.model = _part(MODEL, player_id)
		trap.model.rotation.y = hash(at) % 628 / 100.0
	add_child(trap.model)
	trap.model.global_position = at
	traps.append(trap)
	_show(trap)


func _part(mesh: Mesh, player_id: int) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = _game.get_player_material(player_id)
	return part


## A line from tree to tree, and the log above it.
func _hang(trap: Trap) -> void:
	trap.model = Node3D.new()
	var line := _part(LINE, trap.owner_id)
	trap.model.add_child(line)
	var middle := Vector2i((Vector2(trap.at.x, trap.at.z) / PlacementSystem.CELL).floor())
	for y in range(-2, 3):
		for x in range(-2, 3):
			var cell := middle + Vector2i(x, y)
			for other in _across_from(cell) if _game.forest.has_tree(cell) else ([] as Array[Vector2i]):
				var way := _game.forest.position_of(other) - _game.forest.position_of(cell)
				if _flat((_game.forest.position_of(other) + _game.forest.position_of(cell)) / 2.0 - trap.at) < 0.2:
					trap.model.rotation.y = atan2(-way.z, way.x)
					line.scale.x = _flat(way) / 2.0
	trap.log = Node3D.new()
	trap.log.position.y = HOOK
	trap.log.rotation.x = DRAWN
	var beam := _part(LOG, trap.owner_id)
	beam.position.y = -ROPE
	trap.log.add_child(beam)
	trap.model.add_child(trap.log)


func _show(trap: Trap) -> void:
	trap.model.visible = trap.owner_id == Match.LOCAL_PLAYER or trap.known.has(Match.LOCAL_PLAYER)


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0:
		return
	for trap: Trap in traps.duplicate():
		for unit in _game.combat.units_near(trap.at, FINDS):
			if unit.owner_id == trap.owner_id or unit.data.is_boat or unit.is_hidden() or not _game.diplomacy.are_enemies(unit.owner_id, trap.owner_id):
				continue
			var gap := Vector2(unit.global_position.x - trap.at.x, unit.global_position.z - trap.at.z).length()
			if (unit.sneaking or _knows_woods(unit.owner_id)) and not trap.known.has(unit.owner_id):
				trap.known[unit.owner_id] = true
				_show(trap)
				EventBus.notice.emit(unit.owner_id, "There is a trap here. Sneak up to it to take it apart")
			if trap.known.has(unit.owner_id) and _knows_woods(unit.owner_id) and not unit.sneaking:
				continue # They step over what they have seen.
			if gap > TRIGGER + unit.data.radius:
				continue
			_remove(trap, not unit.sneaking)
			if unit.sneaking:
				_game.economy.account(unit.owner_id).wood += SCRAP if unit.owner_id != _game.neutral else 0.0
				EventBus.notice.emit(unit.owner_id, "The trap is harmless now")
			else:
				_spring(trap, unit)
			break


func _spring(trap: Trap, unit: Unit) -> void:
	if trap.is_keg:
		_game.powder.explode(trap.at, trap.owner_id)
		EventBus.tell(trap.owner_id, "Somebody walked into your trap", EventBus.Weight.SMALL, &"trap")
		sprung.emit(trap.at, unit)
		return
	var before := unit.health.current
	var most := unit.health.maximum
	var worse := WORSE if _knows_woods(trap.owner_id) else 1.0
	var harm := most * minf(BREAKS * worse, 0.6)
	if unit.data.soldiers > 1 or unit.led():
		var each := most / unit.squad.alive
		harm = minf(HARM * worse, each * minf(CAPTAINS_LUCK * worse, 0.9)) if unit.led() else minf(HARM * worse, each) * mini((SWEPT if trap.log else VICTIMS) + int(_knows_woods(trap.owner_id)), unit.squad.alive)
	elif not unit.data.is_machine():
		harm = HARM * worse * VICTIMS # Trolls are only annoyed.
	if unit.riders() > 0:
		unit.hurt_mount(INF, unit.led() != null and unit.is_riding())
	unit.squad.struck_from = trap.at
	unit.health.take_damage(harm, 0)
	unit.squad.struck_from = Vector3.INF
	if unit.led():
		_game.combat.captain_struck.emit(unit, null, (before - unit.health.current) / most, false)
	if not unit.health.is_dead():
		unit.ensnare(STAGGERS if trap.log else HOLDS, "Hit by a trap!" if trap.log else "Caught in a trap!")
	if _game.fog.can_see(Match.LOCAL_PLAYER, trap.at):
		_game.debris.burst(trap.at, 9, Debris.WOOD, Vector3(0.8, 0.1, 0.8), Vector3.UP * 0.8, 0.2)
		_game.debris.dust(trap.at, 1.0)
		Audio.play_at(&"crash", trap.at, -4.0)
	EventBus.tell(trap.owner_id, "Somebody walked into your trap", EventBus.Weight.SMALL, &"trap")
	sprung.emit(trap.at, unit)


func _remove(trap: Trap, goes_off := false) -> void:
	traps.erase(trap)
	if not goes_off or trap.log == null:
		trap.model.queue_free()
		return
	trap.model.show()
	trap.model.get_child(0).hide()
	var swing := trap.model.create_tween()
	swing.tween_method(func(t: float) -> void:
		trap.log.rotation.x = DRAWN * cos(t * 4.2) * exp(-t * 0.9), 0.0, SWINGS, SWINGS)
	swing.tween_callback(trap.model.queue_free)


func save_state() -> Array:
	return traps.map(func(t: Trap) -> Array: return [t.at, t.owner_id, t.known])


func load_state(saved: Array) -> void:
	for each: Array in saved:
		var known: Dictionary[int, bool] = {}
		known.assign(each[2])
		_add(each[0], each[1], known)
