class_name PowderSystem
extends Node3D
## What peoples with gunpowder do with it ([member Faction.has_powder]): charges that a squad sets at the foot of an enemy
## building, which go off once the fuse has burnt down, and the kegs that they bury instead of digging pits, see [TrapSystem].
## A burning charge can be put out by any enemy who gets to it while nobody guards it. No powder hurts its own side.

signal exploded(at: Vector3)

const INTERVAL := 3
const FUSE := 6.0
const RADIUS := 3.8
## How close to a building a charge has to be, and a squad to set one.
const TOUCHES := 1.6
const REACH := 14.0
const SPACING := 3.0
## Whoever is this close can put it out, unless its own side is as close as that.
const SNUFFS := 2.0
const GUARDS := 4.0
const ATTACK := preload("res://data/attacks/powder.tres")
const MODEL := preload("res://art/models/nature/powder_charge.res")
const BLAST_COLORS: Array[Color] = [Color("ffb347"), Color("f07a2a"), Color("5d5046")]


class Charge:
	var at: Vector3
	var owner_id: int
	var left := FUSE
	## Whoever set it gets the credit.
	var unit_id := 0
	var model: Node3D
	var light: OmniLight3D


var charges: Array[Charge] = []

var _game: Match


func setup(game: Match) -> void:
	_game = game


func knows(player_id: int) -> bool:
	var faction := _game.faction_of(player_id)
	return faction != null and faction.has_powder


## Where a squad that stands at [param point] would set a charge against the closest enemy building. Null if there is none.
## Camps in the wild are worth more in one piece.
func spot_for(player_id: int, point: Vector3, reach := REACH) -> Variant:
	if not knows(player_id) or _game.terrain.is_indoors(point.x):
		return null
	var best: Building = null
	for building in _game.placement.buildings_around(point, reach):
		if (_is_target(building, player_id) and building.distance_to(point) <= reach
				and (best == null or building.distance_to(point) < best.distance_to(point))):
			best = building
	if best == null:
		return null
	var at := _game.navigation.closest_point(best.approach_point(point, 0.7))
	at.y = _game.terrain.height_at(at.x, at.z)
	return at if best.distance_to(at) <= TOUCHES and not _is_taken(at) else null


## Whether powder set down there would be a charge rather than a keg to be buried.
func is_at_target(player_id: int, at: Vector3) -> bool:
	return knows(player_id) and _game.placement.buildings_around(at, TOUCHES + 1.0).any(func(b: Building) -> bool:
		return _is_target(b, player_id) and b.distance_to(at) <= TOUCHES)


func _is_target(building: Building, player_id: int) -> bool:
	return (building.owner_id != _game.neutral and _game.diplomacy.are_enemies(building.owner_id, player_id) and not building.data.is_road
			and not building.data.is_earthwork and _game.fog.can_see(player_id, building.global_position))


func _is_taken(at: Vector3) -> bool:
	return charges.any(func(c: Charge) -> bool: return c.at.distance_to(at) < SPACING)


## Only [TrapSystem] calls this, once it is paid for.
func light(at: Vector3, player_id: int, unit_id := 0, left := FUSE) -> void:
	var charge := Charge.new()
	charge.at = at
	charge.owner_id = player_id
	charge.unit_id = unit_id
	charge.left = left
	var keg := MeshInstance3D.new()
	keg.mesh = MODEL
	keg.material_override = _game.get_player_material(player_id)
	charge.model = keg
	add_child(keg)
	keg.global_position = at
	charge.light = OmniLight3D.new()
	charge.light.light_color = BLAST_COLORS[0]
	charge.light.omni_range = 5.0
	charge.light.position = Vector3(0, 1.1, 0)
	keg.add_child(charge.light)
	charges.append(charge)
	_show(charge)
	if keg.visible:
		Audio.play_at(&"fuse", at, -4.0)
	for building in _game.placement.buildings_around(at, TOUCHES + 1.0):
		if _is_target(building, player_id):
			EventBus.tell(building.owner_id, "A burning powder charge! Put it out", EventBus.Weight.GRAVE)
			break


func _show(charge: Charge) -> void:
	charge.model.visible = charge.owner_id == Match.LOCAL_PLAYER or _game.fog.can_see(Match.LOCAL_PLAYER, charge.at)


func _physics_process(delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0:
		return
	for charge: Charge in charges.duplicate():
		charge.left -= delta * INTERVAL
		_show(charge)
		charge.light.light_energy = randf_range(1.0, 2.5)
		if _is_put_out(charge):
			_remove(charge)
			EventBus.tell(charge.owner_id, "They have put out your charge", EventBus.Weight.SMALL)
		elif charge.left <= 0.0:
			_remove(charge)
			explode(charge.at, charge.owner_id, charge.unit_id)


func _is_put_out(charge: Charge) -> bool:
	var foes := false
	for unit in _game.combat.units_near(charge.at, GUARDS):
		if unit.health.is_dead() or unit.data.attack == null or unit.data.is_machine():
			continue
		if unit.owner_id == charge.owner_id:
			return false
		foes = foes or (_game.diplomacy.are_enemies(unit.owner_id, charge.owner_id) and unit.owner_id != _game.neutral
				and unit.global_position.distance_to(charge.at) <= SNUFFS + unit.data.radius)
	return foes


func _remove(charge: Charge) -> void:
	charges.erase(charge)
	charge.model.queue_free()


func explode(at: Vector3, owner_id: int, unit_id := 0) -> void:
	_game.combat.explode(ATTACK, at, RADIUS, owner_id, unit_id)
	if _game.fog.can_see(Match.LOCAL_PLAYER, at) or owner_id == Match.LOCAL_PLAYER:
		_game.debris.burst(at + Vector3.UP * 0.5, 22, BLAST_COLORS, Vector3.ONE * 0.6, Vector3.UP * 3.0, 0.22)
		_game.debris.dust(at, RADIUS, 2.5)
		Audio.play_at(&"blast", at, 2.0)
		_flash(at)
	exploded.emit(at)


func _flash(at: Vector3) -> void:
	var flash := OmniLight3D.new()
	flash.light_color = BLAST_COLORS[0]
	flash.omni_range = 16.0
	flash.light_energy = 9.0
	add_child(flash)
	flash.global_position = at + Vector3.UP * 1.5
	var fades := flash.create_tween()
	fades.tween_property(flash, ^"light_energy", 0.0, 0.45)
	fades.tween_callback(flash.queue_free)


func save_state() -> Array:
	return charges.map(func(c: Charge) -> Array: return [c.at, c.owner_id, c.unit_id, c.left])


func load_state(saved: Array) -> void:
	for each: Array in saved:
		light(each[0], each[1], each[2], each[3])
