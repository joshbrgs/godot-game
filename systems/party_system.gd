class_name PartySystem
extends Node
## Captains who go on alone. Whoever is led in person steps out of their squad, which carries on without them like any
## other: it follows when called, and can be led by somebody else. Once nobody plays them, they walk back and fall in.

## This close they fall in again.
const FALLS_IN := 4.5
const INTERVAL := 9
## How far ahead of the others somebody steps.
const STEP := 1.6

var _game: Match


func setup(game: Match) -> void:
	_game = game


## The others of a captain's squad, or null.
func comrades_of(captain: Unit) -> Unit:
	return _game.entities.get_unit(captain.comrades_id) if captain.on_their_own else null


## Whether the captain of that squad is out in person and so close by. What lies around is theirs to go through first.
func is_with_captain(others: Unit, reach: float) -> bool:
	for captain in _game.combat.units_near(others.global_position, reach):
		if captain.on_their_own and captain.led() and captain.comrades_id == others.entity_id:
			return true
	return false


## The first soldier of [param unit] goes on alone, under the same id. The rest go on with what they were doing, under a
## new one. Returns them, or null if there is nobody else.
func step_out(unit: Unit) -> Unit:
	if unit.on_their_own or unit.squad.alive < 2 or unit.data.is_machine():
		return null
	var squad := unit.squad
	squad.introduce(_game.faction_of(unit.owner_id))
	var at := unit.global_position
	var each := unit.health.maximum / squad.alive
	var state := unit.save_state().duplicate(true)
	state.alive = squad.alive - 1
	state.maximum = each * state.alive
	state.health = clampf(unit.health.current - each, each * (state.alive - 1) + 0.01, each * state.alive)
	state.names = squad.names.slice(1) + PackedStringArray([squad.names[0]])
	state.merits = squad.merits.slice(1) + PackedFloat32Array([squad.merits[0]])
	state.merits[0] = 1.0 # Somebody has to take the lead.
	state.mounts = clampi(unit.mounts - int(unit.riders() > 0 or unit.mounts == squad.alive), 0, state.alive)
	state.relic = {}
	state.vigour = 1.0
	state.shields = [unit.shield_wear, 0.0, unit.shields_broken, false]
	state.id = _game.entities.take_id()
	var others := _game.entities.restore_unit(state)
	others.global_position = at
	others.reset_physics_interpolation()
	others.resume_orders(state)
	# And now the one.
	var left := unit.vigour
	unit.on_their_own = true
	unit.comrades_id = others.entity_id
	unit.set_haul({})
	unit.vigour = 1.0
	unit.mounts = unit.mounts - state.mounts
	_resize(unit, 1, left)
	if not _game.terrain.is_indoors(at.x) and not _game.combat.is_on_wall(at):
		var ahead := _game.navigation.closest_point(at - unit.global_basis.z * (unit.data.radius + STEP))
		if ahead.distance_to(at) < unit.data.radius + STEP * 2.0:
			unit.global_position = ahead
			unit.reset_physics_interpolation()
	return others


## One squad again, under the captain's id.
func fall_in(captain: Unit) -> void:
	var others := comrades_of(captain)
	if others == null or captain.led() or others.led():
		return
	var squad := captain.squad
	var from: Array[Vector3] = [captain.global_position]
	for i in others.squad.alive:
		from.append(others.squad.stands_at(i))
	squad.introduce(_game.faction_of(captain.owner_id))
	others.squad.introduce(_game.faction_of(captain.owner_id))
	squad.names = PackedStringArray([squad.names[0]]) + others.squad.names.slice(0, squad.size - 1)
	squad.merits = PackedFloat32Array([squad.merits[0]]) + others.squad.merits.slice(0, squad.size - 1)
	squad.experience = maxf(squad.experience, others.squad.experience)
	for kind in others.squad.skills:
		squad.skills[kind] = maxf(squad.skills.get(kind, 0.0), others.squad.skills[kind])
	var alive := mini(1 + others.squad.alive, squad.size)
	var share := (captain.health.fraction() + others.health.fraction() * others.squad.alive) / alive
	var state := others.save_state()
	SpoilsSystem.merge(captain.haul, others.haul)
	captain.set_haul(captain.haul)
	captain.on_their_own = false
	captain.comrades_id = 0
	captain.mounts = mini(captain.mounts + others.mounts, alive)
	captain.shield_wear = others.shield_wear
	captain.shields_broken = others.shields_broken
	captain.stance = others.stance
	_game.entities.remove(others.entity_id)
	_resize(captain, alive, clampf(share, float(alive - 1) / alive + 0.001, 1.0))
	squad.gather_from(from)
	captain.clear_orders()
	captain.resume_orders(state)


## So many of them from now on, with that share of their health. Nobody falls.
func _resize(unit: Unit, alive: int, share: float) -> void:
	unit.health.restore(unit.health.maximum)
	unit.squad.restore(alive, unit.squad.experience, unit.squad.skills)
	unit.refresh_stats()
	unit.show_mounts()
	unit.health.restore(unit.health.maximum * share)


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0:
		return
	for unit in _game.entities.units_of(Match.LOCAL_PLAYER):
		if not unit.on_their_own or unit.led():
			continue
		var others := comrades_of(unit)
		if others == null or not (unit.is_idle() or (unit.order and unit.order.state == &"Follow" and unit.order.target_id == others.entity_id)):
			continue # They have something else to do, such as pushing an engine.
		if ((others.global_position - unit.global_position) * Vector3(1, 0, 1)).length() <= FALLS_IN + unit.data.radius:
			fall_in(unit)
		elif unit.is_idle() and not others.led():
			unit.issue_order(UnitOrder.follow(others.entity_id))
