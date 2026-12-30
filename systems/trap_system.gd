class_name TrapSystem
extends Node3D
## Pits with stakes that soldiers dig into roads. Whoever laid one sees it. Others only find it when they sneak close by, and
## take it apart when they sneak up to it. Any enemy who walks in is hurt and held up; wagons and horses are hit hardest.

signal sprung(at: Vector3, victim: Unit)

const INTERVAL := 3
const COST := 15.0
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
const MODEL := preload("res://art/models/nature/trap.res")


class Trap:
	var at: Vector3
	var owner_id: int
	## Who has found it.
	var known: Dictionary[int, bool] = {}
	var model: MeshInstance3D


var traps: Array[Trap] = []

var _game: Match


func setup(game: Match) -> void:
	_game = game


func count(player_id: int) -> int:
	return traps.filter(func(t: Trap) -> bool: return t.owner_id == player_id).size()


## The middle of the closest stretch of road with room for one, or null.
func spot_near(point: Vector3, reach := REACH) -> Variant:
	if _game.terrain.is_indoors(point.x):
		return null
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
			if gap >= closest or _game.placement.building_id_at(at) != 0 or traps.any(func(t: Trap) -> bool: return Vector2(t.at.x - at.x, t.at.z - at.z).length() < SPACING):
				continue
			closest = gap
			best = Vector3(at.x, _game.terrain.height_at(at.x, at.z), at.z)
	return best


static func may_lay(unit: Unit) -> bool:
	return unit.data.can_be_led() and not unit.is_changed()


## Why that player can't lay another one, or empty.
func trouble(player_id: int) -> String:
	if count(player_id) >= MOST:
		return "You can't keep track of more than %d traps" % MOST
	if _game.economy.account(player_id).wood < COST:
		return "A trap takes %d wood" % roundi(COST)
	return ""


## Only [LayState] and [LayTrapCommand] call this. Returns whether it is there now.
func lay(player_id: int, at: Vector3) -> bool:
	var reason := trouble(player_id)
	if reason:
		EventBus.notice.emit(player_id, reason)
		return false
	_game.economy.account(player_id).wood -= COST
	_add(at, player_id)
	return true


func _add(at: Vector3, player_id: int, known: Dictionary[int, bool] = {}) -> void:
	var trap := Trap.new()
	trap.at = at
	trap.owner_id = player_id
	trap.known = known
	trap.model = MeshInstance3D.new()
	trap.model.mesh = MODEL
	trap.model.material_override = _game.get_player_material(player_id)
	trap.model.rotation.y = hash(at) % 628 / 100.0
	add_child(trap.model)
	trap.model.global_position = at
	traps.append(trap)
	_show(trap)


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
			if unit.sneaking and not trap.known.has(unit.owner_id):
				trap.known[unit.owner_id] = true
				_show(trap)
				EventBus.notice.emit(unit.owner_id, "There is a trap on the road. Sneak up to it to take it apart")
			if gap > TRIGGER + unit.data.radius:
				continue
			_remove(trap)
			if unit.sneaking:
				_game.economy.account(unit.owner_id).wood += SCRAP if unit.owner_id != _game.neutral else 0.0
				EventBus.notice.emit(unit.owner_id, "The trap is harmless now")
			else:
				_spring(trap, unit)
			break


func _spring(trap: Trap, unit: Unit) -> void:
	var before := unit.health.current
	var most := unit.health.maximum
	var harm := most * BREAKS
	if unit.data.soldiers > 1 or unit.led():
		var each := most / unit.squad.alive
		harm = minf(HARM, each * CAPTAINS_LUCK) if unit.led() else minf(HARM, each) * mini(VICTIMS, unit.squad.alive)
	elif not unit.data.is_machine():
		harm = HARM * VICTIMS # Trolls are only annoyed.
	if unit.riders() > 0:
		unit.hurt_mount(INF, unit.led() != null and unit.is_riding())
	unit.squad.struck_from = trap.at
	unit.health.take_damage(harm, 0)
	unit.squad.struck_from = Vector3.INF
	if unit.led():
		_game.combat.captain_struck.emit(unit, null, (before - unit.health.current) / most, false)
	if not unit.health.is_dead():
		unit.ensnare(HOLDS, "Caught in a trap!")
	if _game.fog.can_see(Match.LOCAL_PLAYER, trap.at):
		_game.debris.burst(trap.at, 9, Debris.WOOD, Vector3(0.8, 0.1, 0.8), Vector3.UP * 0.8, 0.2)
		_game.debris.dust(trap.at, 1.0)
		Audio.play_at(&"crash", trap.at, -4.0)
	EventBus.notice.emit(trap.owner_id, "Somebody walked into your trap")
	sprung.emit(trap.at, unit)


func _remove(trap: Trap) -> void:
	traps.erase(trap)
	trap.model.queue_free()


func save_state() -> Array:
	return traps.map(func(t: Trap) -> Array: return [t.at, t.owner_id, t.known])


func load_state(saved: Array) -> void:
	for each: Array in saved:
		var known: Dictionary[int, bool] = {}
		known.assign(each[2])
		_add(each[0], each[1], known)
