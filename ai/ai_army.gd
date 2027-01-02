class_name AiArmy
extends RefCounted
## Runs the fighting units: gather at a rally point, defend the base, and attack in
## waves that travel together, retreating when badly outmatched.

## How far to look for walls in the way, how close to the goal a way has to lead, seconds between ladders, and how far
## from the wall the others wait.
## How far ahead it looks for whom to form up against.
const FORMS_WITHIN := 45.0
const WALLS_NEAR := 14.0
const WAY_IN := 8.0
const LADDER_EVERY := 14.0
const WAIT_BEFORE := 5.0
## Only that many walls are looked at more closely.
const MOST_CHOICES := 6
const DEFEND_RADIUS := 20.0
## An attack force this close to home turns back to help defend.
const RECALL_RADIUS := 45.0
## Length of each leg of an advance. Fast units wait at its end for slow ones.
const LEG := 16.0
const SKIRMISH_RADIUS := 20.0
## Until it may lay siege it only raids what stands further than this from a keep; see [method AiPlayer.may_besiege].
const OUTSKIRTS := 30.0
## Where keeps have stores it stays further away, or that would already be a siege.
const FAR_OUT := Sieges.AROUND + 6.0
## How far from a keep it waits for the stores to run out, and how much of them may be left when it storms.
const ENCAMPED := 42.0
const STORMS := 0.03

## Raid a camp when this much stronger than its guards.
const RAID_ODDS := 1.6
const MIN_RAID := 240.0
const RAID_TIMEOUT := 180.0

## Gold below which it sacks villages, and how big a grudge makes it do so; see [PlunderSystem].
const POOR := 250.0
const VENGEFUL := 0.5
## Archers to put into each village hall and further keep, while more than this many units are free.
const GUARDS := 2
const MIN_RESERVE := 10

## At most this many on the rampart in quiet times, and one for so many who shoot.
const MAX_WALL_GUARDS := 6
const SHOOTERS_PER_GUARD := 2
## Everyone who shoots goes up when enemies are this close to it, outside.
const WALL_RADIUS := 26.0

## Enemies this close are reason enough to use abilities. A charge has to begin between the other two.
const FIGHT_RADIUS := 17.0
const CHARGE_FROM := 6.0
const CHARGE_TO := 15.0

## The force makes camp when it is this weary at night, and goes on when it is this fresh.
const WEARY := 0.35
const FRESH := 0.05
const CAMP_SITE := 13.0
## So many go after an outlaw, if that many others stay, and this far from home at most.
const HUNTERS := 2
const HUNT_RADIUS := 260.0
## Traps on the roads around home: how many, how far from it, how often, and only with so much wood to spare.
const TRAPS := 5
const TRAPS_FROM_HOME := 34.0
const TRAP_EVERY := 50.0
const TRAP_WOOD := 220.0
## Until then, wood is better spent on homes and soldiers.
const TRAPS_AFTER := 480.0
## How often to set a powder charge, from how close, and how much ore to keep.
const BLAST_EVERY := 7.0
const BLAST_FROM := 9.0
const BLAST_RESERVE := 40.0

var under_attack := false

var _ai: AiPlayer
var _force: Dictionary[int, bool] = {}
var _target_id := 0
## When to give up on taking a camp; 0 when not out to do so.
var _raid_until := 0.0
var _waves := 0
var _next_blast := 0.0
## Who stands guard on which section of rampart.
var _guards: Dictionary[int, int] = {}
## Where the force is looking for something to attack.
var _search_goal := Vector3.INF
## Where each unit was last sent, to avoid repeating orders.
var _sent: Dictionary[int, Vector3] = {}
## Where the force is being taken by boat; INF when it isn't.
var _crossing_to := Vector3.INF
## The tome it is after; INF when it isn't.
var _tome := Vector3.INF
## Whether the force is resting at a camp.
var _camping := false


## Those who look for an outlaw; see [OutlawSystem].
var _hunters: Dictionary[int, bool] = {}
## The one they are climbing, and when they may put up the next ladder.
var _wall_id := 0
var _next_ladder := 0.0
var _next_trap := 0.0


func _init(ai: AiPlayer) -> void:
	_ai = ai


func is_attacking() -> bool:
	return not _force.is_empty() and _raid_until == 0.0


## Out with the others, and not to be called back for anything.
func is_away(unit: Unit) -> bool:
	return _force.has(unit.entity_id)


func waves_launched() -> int:
	return _waves


func think() -> void:
	if _ai.home() == null:
		return
	var soldiers := _ai.units().filter(func(u: Unit) -> bool:
		return u.data.attack != null and not _ai.game.watch.has(u) and not _ai.is_patient(u) and not (u.order and (u.order.state == &"Garrison" or (u.order.state == &"Lay" and not _force.has(u.entity_id)))))
	_ai.scout.think(soldiers)
	soldiers.append_array(_ai.units().filter(func(u: Unit) -> bool: return u.data.heal_power > 0.0 or (u.data.scales_walls and not u.data.is_ladder())))
	soldiers = soldiers.filter(func(u: Unit) -> bool: return not _ai.scout.is_scout(u))
	var force := soldiers.filter(func(u: Unit) -> bool: return _force.has(u.entity_id))
	var reserve := soldiers.filter(func(u: Unit) -> bool: return not _force.has(u.entity_id))
	_forget_dead(soldiers)
	reserve = _bring_home(reserve)
	var posts := _ai.economy.walls.posts()
	_guard_walls(reserve, posts)
	reserve = reserve.filter(func(u: Unit) -> bool: return not _guards.has(u.entity_id))

	reserve = _ai.undertaker.think(_ai.digger.think(_hunt(reserve)))

	var threat: Variant = _find_threat()
	under_attack = threat != null
	if threat != null:
		if force and _crossing_to == Vector3.INF and AiPlayer.flat_distance(_center(force), threat) < RECALL_RADIUS:
			reserve.append_array(force)
			force.clear()
			_disband()
		reserve = _man_ramparts(reserve, posts, threat)
		if _is_afloat(threat): # Blades are no use there.
			reserve = reserve.filter(func(u: Unit) -> bool: return u.attacker.reaches_boats())
		_send(reserve, threat)
	else:
		_man_buildings(reserve)
		_lay_traps(reserve)
		_gather(reserve)
		if _force.is_empty() and _is_ready_to_attack(reserve):
			_launch(reserve)
			force = reserve
		elif _force.is_empty():
			var camp := _pick_camp(reserve)
			_tome = _ai.spells.tome_for(reserve) if camp == null else Vector3.INF
			if camp or _tome != Vector3.INF:
				_raid(reserve, camp.entity_id if camp else 0)
				force = reserve
	if _crossing_to != Vector3.INF:
		_cross(force)
	elif force:
		_advance(force)
	_ai.navy.think(threat)


## Shields up in a brawl or when standing under fire, volleys into crowds, and charges with room for a run-up.
func use_abilities(units: Array[Unit]) -> void:
	var game := _ai.game
	var chosen: Dictionary[StringName, PackedInt32Array] = {}
	for unit in units:
		var ready := unit.abilities.filter(unit.can_use)
		if ready.is_empty():
			continue
		var enemies := game.combat.units_near(unit.global_position, FIGHT_RADIUS).filter(func(u: Unit) -> bool:
			return _ai.intel.is_hostile(u.owner_id) and u.data.attack != null and game.fog.can_see_unit(_ai.player_id, u))
		if enemies.is_empty():
			continue
		for ability: Ability in ready:
			if ability.is_spell():
				var spot: Variant = _ai.spells.spot_for(unit, ability, enemies)
				if spot != null:
					_ai.submit(AbilityCommand.new(_ai.player_id, PackedInt32Array([unit.entity_id]), ability.id, spot))
					break # One at a time.
			elif not unit.is_using_ability() and _is_useful(unit, ability, enemies):
				var ids: PackedInt32Array = chosen.get(ability.id, PackedInt32Array())
				ids.append(unit.entity_id)
				chosen[ability.id] = ids
				break
	for id in chosen:
		_ai.submit(AbilityCommand.new(_ai.player_id, chosen[id], id))


func _is_useful(unit: Unit, ability: Ability, enemies: Array[Unit]) -> bool:
	var nearest := enemies.reduce(func(a: Unit, b: Unit) -> Unit:
		return a if AiPlayer.flat_distance(a.global_position, unit.global_position) < AiPlayer.flat_distance(b.global_position, unit.global_position) else b) as Unit
	var distance := AiPlayer.flat_distance(nearest.global_position, unit.global_position)
	if ability.changes:
		return not unit.is_changed() and distance < CHARGE_FROM * 2.0
	if ability.hides:
		return distance > CHARGE_FROM and unit.order != null and unit.order.state != &"Move"
	if ability.impact > 1.0:
		var braced := nearest.active != null and nearest.active.braces
		return distance > CHARGE_FROM and distance < CHARGE_TO and not braced and unit.order != null and unit.order.state != &"Move"
	if ability.splash > 0.0:
		return unit.attacker.is_striking() and enemies.any(func(u: Unit) -> bool:
			return u != nearest and AiPlayer.flat_distance(u.global_position, nearest.global_position) < ability.splash)
	# Behind their shields they would hardly get anywhere.
	return unit.attacker.is_striking() or not unit.mover.is_moving() and enemies.any(func(u: Unit) -> bool:
		return u.data.attack.kind == AttackData.Kind.ARROW)


## Keeps some archers and casters on the rampart, taken out of [param reserve] as others are lost.
func _guard_walls(reserve: Array[Unit], posts: Array[Building]) -> void:
	var game := _ai.game
	for id: int in _guards.keys():
		if game.entities.get_building(_guards[id]) not in posts:
			_guards.erase(id)
	var shooters := reserve.filter(_can_man_wall)
	var wanted := mini(mini(shooters.size() / SHOOTERS_PER_GUARD, MAX_WALL_GUARDS), posts.size())
	for post in posts:
		if _guards.size() >= wanted:
			break
		if _guards.values().has(post.entity_id):
			continue
		var free := shooters.filter(func(u: Unit) -> bool: return not _guards.has(u.entity_id))
		free.sort_custom(func(a: Unit, b: Unit) -> bool:
			return AiPlayer.flat_distance(a.global_position, post.global_position) < AiPlayer.flat_distance(b.global_position, post.global_position))
		_guards[free[0].entity_id] = post.entity_id
		_go_up([free[0]], post)
	for id in _guards:
		var unit := game.entities.get_unit(id)
		var post := game.entities.get_building(_guards[id])
		if unit.is_idle() and game.combat.rampart_below(unit.global_position) != post:
			_go_up([unit], post)


## Sends those who shoot up there when enemies come near it from outside. Returns the others.
func _man_ramparts(units: Array[Unit], posts: Array[Building], threat: Vector3) -> Array[Unit]:
	var nearest: Building = null
	for post in posts:
		if nearest == null or post.distance_to(threat) < nearest.distance_to(threat):
			nearest = post
	var home := _ai.home().global_position
	if (nearest == null or nearest.distance_to(threat) > WALL_RADIUS
			or AiPlayer.flat_distance(home, threat) < AiPlayer.flat_distance(home, nearest.global_position)):
		return units
	var shooters := units.filter(_can_man_wall)
	var climbing := shooters.filter(func(u: Unit) -> bool:
		return (not _ai.game.combat.is_on_wall(u.global_position)
				and (u.is_idle() or _sent.get(u.entity_id) != nearest.global_position)))
	if climbing:
		_go_up(climbing, nearest)
	return units.filter(func(u: Unit) -> bool: return not _can_man_wall(u))


func _go_up(units: Array[Unit], post: Building) -> void:
	var ids := PackedInt32Array()
	for unit in units:
		ids.append(unit.entity_id)
		_sent[unit.entity_id] = post.global_position
	_ai.submit(MoveCommand.new(_ai.player_id, ids, post.global_position))


static func _can_man_wall(unit: Unit) -> bool:
	return unit.data.attack != null and unit.data.attack.projectile_speed > 0.0 and not unit.data.is_machine()


## A lord for each new keep, and archers for places far from the army. One at a time, taken out
## of [param reserve].
func _man_buildings(reserve: Array[Unit]) -> void:
	if _ai.units().any(func(u: Unit) -> bool: return u.order and u.order.state == &"Garrison"):
		return
	for building in _ai.buildings():
		if not _ai.game.water.is_same_land(building.global_position, reserve[0].global_position if reserve else building.global_position):
			continue
		var choices: Array[Unit] = []
		if building.needs_lord():
			choices = reserve.filter(func(u: Unit) -> bool: return u.can_garrison() and u.data.attack)
		elif (building.garrison.has_room() and building.garrison.size() < GUARDS and reserve.size() > MIN_RESERVE
				and building.data.build_radius > 0.0 and building != _ai.home()):
			choices = reserve.filter(func(u: Unit) -> bool: return u.data.attack and u.data.attack.projectile_speed > 0.0 and u.can_garrison())
		elif building.data.is_proving_grounds and building.is_complete() and building.garrison.size() == 0 and reserve.size() > MIN_RESERVE:
			choices = reserve.filter(func(u: Unit) -> bool: return u.can_garrison() and Training.can_learn(building, u.data, u.squad.experience))
		elif building.data.sallies and building.is_complete() and building.garrison.size() == 0 and building.garrison.has_room() and reserve.size() > MIN_RESERVE + 1:
			choices = reserve.filter(func(u: Unit) -> bool: return u.can_garrison() and u.data.attack and building.producer.queue().is_empty())
		elif building.data.is_base and building.is_ruled() and building.is_complete() and reserve.size() > MIN_RESERVE + 1 and _ai.game.watch.watchers_of(building).is_empty():
			_watch_over(building, reserve)
			return
		if choices:
			var at := building.global_position
			choices.sort_custom(func(a: Unit, b: Unit) -> bool:
				return AiPlayer.flat_distance(a.global_position, at) < AiPlayer.flat_distance(b.global_position, at))
			_ai.submit(GarrisonCommand.new(_ai.player_id, PackedInt32Array([choices[0].entity_id]), building.entity_id))
			reserve.erase(choices[0])
			return


## One squad that walks around it by night.
func _watch_over(home: Building, reserve: Array[Unit]) -> void:
	var able := reserve.filter(func(u: Unit) -> bool: return Watch.may_serve(u) and _ai.game.watch.home_near(_ai.player_id, u.global_position) == home)
	if able:
		_ai.submit(WatchCommand.new(_ai.player_id, PackedInt32Array([able[0].entity_id]), true))
		reserve.erase(able[0])


## On the roads and forest paths that lead home, while nobody is there.
func _lay_traps(reserve: Array[Unit]) -> void:
	var faction := _ai.game.faction_of(_ai.player_id)
	var crafty := faction != null and (faction.woodcraft or faction.has_powder)
	if _ai.time < maxf(_next_trap, TRAPS_AFTER / 2.0 if crafty else TRAPS_AFTER) or not _is_at_war() or _ai.account().wood < (TRAP_WOOD / 3.0 if crafty else TRAP_WOOD) \
			or _ai.account().ore < _ai.game.traps.cost_in_ore(_ai.player_id) * 5.0 or _ai.game.traps.count(_ai.player_id) >= (TRAPS * 2 if crafty else TRAPS):
		return
	_next_trap = _ai.time + (TRAP_EVERY / 2.0 if crafty else TRAP_EVERY)
	var able := reserve.filter(func(u: Unit) -> bool: return TrapSystem.may_lay(u))
	var way := Vector3.BACK.rotated(Vector3.UP, hash([_ai.player_id, int(_ai.time)]) % 628 / 100.0)
	var near := _ai.home().global_position + way * TRAPS_FROM_HOME
	if able.is_empty() or _ai.game.traps.spot_near(near, TrapSystem.REACH, _ai.game.powder.knows(_ai.player_id)) == null or not _ai.game.water.is_same_land(near, _ai.home().global_position):
		return
	able.sort_custom(func(a: Unit, b: Unit) -> bool: return AiPlayer.flat_distance(a.global_position, near) < AiPlayer.flat_distance(b.global_position, near))
	_ai.submit(LayTrapCommand.new(_ai.player_id, PackedInt32Array([able[0].entity_id]), near))
	reserve.erase(able[0])


func save_state() -> Dictionary:
	return {force = _force.keys(), target = _target_id, waves = _waves, goal = _search_goal, sent = _sent, raid_until = _raid_until, guards = _guards, crossing_to = _crossing_to, tome = _tome}


func load_state(state: Dictionary) -> void:
	for id: int in state.force:
		_force[id] = true
	_target_id = state.target
	_waves = state.waves
	_search_goal = state.goal
	_raid_until = state.raid_until
	_sent.assign(state.sent)
	_guards.assign(state.get("guards", {}))
	_crossing_to = state.get("crossing_to", Vector3.INF)
	_tome = state.get("tome", Vector3.INF)


func _is_ready_to_attack(reserve: Array[Unit]) -> bool:
	if _ai.time < _ai.attack_time() or not _is_at_war():
		return false
	var economy := _ai.game.economy
	if _ai.game.water.is_split() and not _ai.navy.can_cross():
		return false
	if reserve and (not _ai.may_besiege() or _off_limits()) and _pick_target(_center(reserve), AiPlayer.strength(reserve)) == null:
		return false # Nothing out there to raid.
	var population := economy.population(_ai.player_id)
	var wanted := _ai.first_attack_strength + _waves * _ai.attack_growth
	return AiPlayer.strength(reserve) >= wanted or population >= economy.limit_of(_ai.player_id) - 2


## With anybody at all.
func _is_at_war() -> bool:
	return range(_ai.game.player_count).any(func(other: int) -> bool:
		return other != _ai.player_id and _ai.intel.is_hostile(other) and _ai.game.diplomacy.is_alive(other))


func _launch(units: Array[Unit]) -> void:
	_waves += 1
	_search_goal = Vector3.INF
	_target_id = 0
	for unit in units:
		_force[unit.entity_id] = true


## Sends them to take a neutral building, or a tome.
func _raid(units: Array[Unit], camp_id: int) -> void:
	_raid_until = _ai.time + RAID_TIMEOUT
	_target_id = camp_id
	for unit in units:
		_force[unit.entity_id] = true


func _disband() -> void:
	_force.clear()
	_raid_until = 0.0
	_crossing_to = Vector3.INF
	_tome = Vector3.INF


## The nearest camp that we would surely beat, on our side of the map. Null if there is none.
func _pick_camp(reserve: Array[Unit]) -> BuildingSighting:
	var ours := AiPlayer.strength(reserve)
	if ours < MIN_RAID:
		return null
	var home := _ai.home().global_position
	var enemy := _ai.intel.enemy_home()
	var best: BuildingSighting = null
	var best_distance := INF
	for building in _ai.intel.buildings():
		var distance := building.distance_to(home)
		if not _ai.game.water.is_same_land(home, building.position):
			continue
		# Others may take a dig camp from each other, too.
		var is_free := building.owner_id == _ai.game.neutral or (building.data.is_dig and _ai.intel.is_hostile(building.owner_id))
		if (not is_free or building.data.is_haunt or distance >= best_distance
				or _ai.intel.strength_near(building.position, SKIRMISH_RADIUS) * RAID_ODDS > ours):
			continue
		if enemy == null or enemy.distance_to(building.position) > distance:
			best = building
			best_distance = distance
	return best


func _advance(force: Array[Unit]) -> void:
	var center := _center(force)
	var ours := AiPlayer.strength(force)
	var theirs := _ai.intel.strength_near(center, SKIRMISH_RADIUS)
	if theirs > ours * 2.0 and _ai.game.water.is_same_land(center, _ai.home().global_position):
		_disband()
		_send(force, _rally_point(), false)
		return

	_blast(force)
	if theirs <= 0.0 and _rest(force, center):
		return
	if _tome != Vector3.INF:
		if _ai.game.tomes.is_at(_tome) and _ai.time < _raid_until:
			_send(force, _tome if AiPlayer.flat_distance(center, _tome) < 5.0 else _next_leg(center, _tome))
		else:
			_disband()
		return
	var target := _ai.game.fog.recall_building(_ai.player_id, _target_id)
	if _raid_until > 0.0 and (target == null or _ai.time > _raid_until):
		_disband() # It is ours, or somebody else's.
		return
	if target and (not _ai.intel.is_hostile(target.owner_id) or (_raid_until == 0.0 and target.data.is_base and not _ai.may_besiege_keeps_of(target.owner_id))):
		target = null
	if _raid_until == 0.0 and not _is_at_war():
		_disband() # Peace, for now.
		return
	if theirs <= 0.0 and _sack(force, center):
		return
	if target == null:
		target = _pick_target(center, ours)
		if target == null and (not _ai.may_besiege() or _off_limits()):
			_disband()
			_send(force, _rally_point(), false)
			return
	# Without anything to attack, go and look for it.
	_target_id = target.entity_id if target else 0
	if target == null and (_search_goal == Vector3.INF or _ai.game.fog.can_see(_ai.player_id, _search_goal)):
		_search_goal = _ai.scout.next_point(center, true)
	var goal := target.position if target else _search_goal
	if target and target.data.is_base and _encamp(force, target, center):
		return
	if not _ai.game.water.is_same_land(center, goal):
		_crossing_to = goal
		_cross(force)
		return
	var first := force[0].global_position
	for unit in force:
		if AiPlayer.flat_distance(unit.global_position, goal) < AiPlayer.flat_distance(first, goal):
			first = unit.global_position
	var before_wall := _scale_walls(force, first, goal)
	if before_wall != Vector3.INF:
		_send(force, before_wall)
		return
	_send(force, _next_leg(center, goal))


## Plunders the village they stand in. Returns whether they are at it.
func _sack(force: Array[Unit], center: Vector3) -> bool:
	var plunder := _ai.game.plunder
	for building in _ai.game.placement.buildings_around(center, PlunderSystem.REACH):
		if plunder.sacker_of(building) == _ai.player_id:
			_send(force, building.approach_point(center, 3.0), false)
			return true
	var village := plunder.target_near(_ai.player_id, center)
	if village == null or not _wants_plunder(village.owner_id):
		return false
	_ai.submit(SackCommand.new(_ai.player_id, village.entity_id))
	_send(force, village.approach_point(center, 3.0), false)
	return true


## Cruel peoples always do. Others only if they are poor, or have something to pay back.
func _wants_plunder(owner_id: int) -> bool:
	return _ai.game.renown.is_cruel(_ai.player_id) or _ai.account().gold < POOR or _ai.game.diplomacy.grudge(_ai.player_id, owner_id) >= VENGEFUL


## Siege towers and ladders against the wall nearest to [param from], if there is no other way to [param goal]. Returns where to wait in
## front of it, or INF to go on: they are inside, or have to hack their way through.
func _scale_walls(force: Array[Unit], from: Vector3, goal: Vector3) -> Vector3:
	var game := _ai.game
	if force.any(game.climbs.can_climb):
		_wall_id = 0
		return Vector3.INF
	var walls := game.placement.buildings_around(from, WALLS_NEAR).filter(func(b: Building) -> bool:
		return b.data.is_wall and b.is_complete() and _ai.intel.is_hostile(b.owner_id) and game.fog.is_known(_ai.player_id, b.health))
	if walls.is_empty():
		_wall_id = 0
		return Vector3.INF
	var path := game.navigation.find_path(game.navigation.closest_point(from), goal, _ai.player_id)
	if path and AiPlayer.flat_distance(path[-1], goal) < WAY_IN:
		if _wall_id != 0:
			_wall_id = 0
			_sent.clear() # Leave that wall alone, and climb.
		return Vector3.INF
	# Once they have picked a place they stay there.
	var wall := game.entities.get_building(_wall_id)
	if wall == null or wall not in walls:
		walls = walls.filter(func(b: Building) -> bool: return game.navigation.side_to_climb(b.footprint, from, not b.data.is_rampart()) != Vector2.ZERO)
		if walls.is_empty():
			return Vector3.INF
		walls.sort_custom(func(a: Building, b: Building) -> bool: return a.distance_to(from) < b.distance_to(from))
		wall = null
		for choice: Building in walls.slice(0, MOST_CHOICES):
			if _leads_in(choice, from, goal):
				wall = choice
				break
		if wall == null:
			_wall_id = 0
			return Vector3.INF
		_wall_id = wall.entity_id
	var ids := PackedInt32Array()
	var is_coming := RaiseLadderCommand.has_ladder(game, _ai.player_id, wall)
	for unit in force:
		if unit.data.scales_walls:
			is_coming = true
			if unit.order == null or unit.order.state != &"Dock":
				_ai.submit(AttackCommand.new(_ai.player_id, PackedInt32Array([unit.entity_id]), wall.entity_id))
		elif unit.can_raise_ladder():
			ids.append(unit.entity_id)
	# A tower takes its time, and a ladder may be pushed over: they put up another one now and then.
	if ids and not RaiseLadderCommand.has_ladder(game, _ai.player_id, wall) and _ai.time >= _next_ladder and _ai.account().can_afford(game.ladder.cost):
		_next_ladder = _ai.time + LADDER_EVERY
		var carrier := ids[0]
		for id in ids:
			if wall.distance_to(game.entities.get_unit(id).global_position) < wall.distance_to(game.entities.get_unit(carrier).global_position):
				carrier = id
		_ai.submit(RaiseLadderCommand.new(_ai.player_id, PackedInt32Array([carrier]), wall.entity_id))
		_sent[carrier] = wall.approach_point(from, WAIT_BEFORE) # Not to be called back.
		is_coming = true
	return wall.approach_point(from, WAIT_BEFORE) if is_coming else Vector3.INF


## Whether there is a way on from the top of that wall, or from its other side if one can't stand on it.
func _leads_in(wall: Building, from: Vector3, goal: Vector3) -> bool:
	var start := wall.global_position
	if wall.data.is_rampart():
		start.y += wall.data.walkway
	else:
		var side := _ai.game.navigation.side_to_climb(wall.footprint, from, true)
		start -= Vector3(side.x, 0, side.y) * (wall.data.size.x + 1.0)
	var path := _ai.game.navigation.find_path(start, goal, _ai.player_id)
	return not path.is_empty() and AiPlayer.flat_distance(path[-1], goal) < WAY_IN


## Spends the night around a fire, if they are tired enough. Returns whether they do.
func _rest(force: Array[Unit], center: Vector3) -> bool:
	var weariness := force.reduce(func(total: float, u: Unit) -> float: return total + u.weariness, 0.0) as float / force.size()
	if not _ai.game.day_night.is_night() or weariness < (FRESH if _camping else WEARY) or _ai.account().food < 20.0:
		_camping = false
		return false
	var fires := _ai.buildings().filter(func(b: Building) -> bool: return b.data.is_camp and b.distance_to(center) < CAMP_SITE * 2.0)
	if fires:
		_camping = true
		_raid_until += _ai.think_interval if _raid_until > 0.0 else 0.0
		if fires[0].is_complete():
			_send(force, fires[0].approach_point(center, 2.0))
		return true
	var data := _ai.game.get_building_data(&"camp")
	if not _ai.account().can_afford(data.cost):
		return false
	var cell: Variant = _ai.economy.find_camp(data, center)
	if cell == null:
		return false
	var ids := PackedInt32Array()
	for unit in force:
		if unit.data.can_place(data):
			ids.append(unit.entity_id)
	_ai.submit(BuildCommand.new(_ai.player_id, ids.slice(0, 3), data.id, cell))
	_sent.clear()
	return true


## Everyone goes over before anyone goes on.
func _cross(force: Array[Unit]) -> void:
	if not _ai.navy.ferry(force, _crossing_to):
		_crossing_to = Vector3.INF
		_sent.clear()
	elif not _ai.navy.can_cross() and _ai.navy.aboard().is_empty():
		_crossing_to = Vector3.INF # Lost them all.
		_disband()


## Fetches those who were left on another land. Returns the others.
func _bring_home(reserve: Array[Unit]) -> Array[Unit]:
	var home := _ai.home().global_position
	var water := _ai.game.water
	if not water.is_split():
		return reserve
	var away := reserve.filter(func(u: Unit) -> bool: return not water.is_same_land(u.global_position, home))
	if away and _force.is_empty() and _ai.navy.can_cross():
		_ai.navy.ferry(away, home)
	elif _force.is_empty() and _ai.navy.aboard():
		_ai.navy.ferry([], home)
	return reserve.filter(func(u: Unit) -> bool: return u not in away)


func _is_afloat(point: Vector3) -> bool:
	return _ai.intel.visible_units().any(func(u: Unit) -> bool: return u.data.is_boat and u.global_position == point)


## Waits around a keep that can't fall yet, out of reach of those inside. Returns whether it does.
func _encamp(force: Array[Unit], target: BuildingSighting, center: Vector3) -> bool:
	var keep := _ai.game.entities.get_building(target.entity_id)
	if keep == null or _ai.game.sieges.stores(keep) <= STORMS or AiPlayer.flat_distance(center, target.position) > ENCAMPED + 14.0:
		return false
	var away := ((center - target.position) * Vector3(1, 0, 1)).normalized()
	_send(force, _ai.game.navigation.closest_point(target.position + away * ENCAMPED))
	return true


## The way to the goal, but no further than one leg ahead of the group's centre.
func _next_leg(center: Vector3, goal: Vector3) -> Vector3:
	var navigation := _ai.game.navigation
	var path := navigation.find_path(navigation.closest_point(center), goal, _ai.player_id)
	var left := LEG
	for i in range(1, path.size()):
		var length := path[i - 1].distance_to(path[i])
		if length >= left:
			return path[i - 1].lerp(path[i], left / length)
		left -= length
	return goal


## Whether it is out for that keep or something next to it, and not only on its way past.
func is_after(keep: Building) -> bool:
	if _force.is_empty() or not _ai.may_besiege_keeps_of(keep.owner_id):
		return false
	var target := _ai.game.fog.recall_building(_ai.player_id, _target_id)
	return target != null and target.distance_to(keep.global_position) <= Sieges.AROUND


## Keeps of enemies that it knows of, but may not besiege yet.
func _off_limits() -> Array[BuildingSighting]:
	return _ai.intel.buildings().filter(func(b: BuildingSighting) -> bool:
		return b.data.is_base and _ai.intel.is_hostile(b.owner_id) and not _ai.may_besiege_keeps_of(b.owner_id))


## Exposed income first; the keep once we clearly have the upper hand.
func _pick_target(from: Vector3, ours: float) -> BuildingSighting:
	# After the walls there is still the lord to beat.
	var dominant := ours > _ai.intel.strength() * 1.3 + LordSystem.WORTH
	var best: BuildingSighting = null
	var best_score := -INF
	var keeps := _off_limits()
	var outskirts := FAR_OUT if _ai.game.sieges.lasts > 0.0 else OUTSKIRTS
	for building in _ai.intel.buildings():
		if keeps.any(func(keep: BuildingSighting) -> bool: return keep.distance_to(building.position) < outskirts):
			continue
		if building.owner_id == _ai.game.neutral or not _ai.intel.is_hostile(building.owner_id) or building.data.is_line() or building.data.is_effigy or building.data.is_cemetery:
			continue
		var score := 10.0
		if building.data.is_base:
			score = 80.0 if dominant else 20.0
		elif building.data.income > 0.0:
			score = 30.0
		elif _wants_plunder(building.owner_id) and PlunderSystem.is_village(building.data) and not _ai.game.plunder.is_bare(building.entity_id):
			score = 45.0
		score -= building.distance_to(from) / 5.0
		score -= _ai.intel.strength_near(building.position, SKIRMISH_RADIUS) / 40.0
		if score > best_score:
			best = building
			best_score = score
	return best


## Sends the fastest after somebody on the run, as long as there is a trail. Returns the others.
func _hunt(reserve: Array[Unit]) -> Array[Unit]:
	var outlaw := _ai.game.outlaw
	if not outlaw.is_wanted_by(_ai.player_id) or AiPlayer.flat_distance(outlaw.trail, _ai.home().global_position) > HUNT_RADIUS:
		_hunters.clear()
		return reserve
	for id: int in _hunters.keys():
		if _ai.game.entities.get_unit(id) == null:
			_hunters.erase(id)
	var able := reserve.filter(func(u: Unit) -> bool: return u.data.can_be_led() and not _hunters.has(u.entity_id))
	able.sort_custom(func(a: Unit, b: Unit) -> bool: return a.mover.speed > b.mover.speed)
	while _hunters.size() < HUNTERS and reserve.size() - _hunters.size() > HUNTERS and able:
		_hunters[able.pop_front().entity_id] = true
	var out := reserve.filter(func(u: Unit) -> bool: return _hunters.has(u.entity_id))
	for unit in out:
		_send([unit] as Array[Unit], outlaw.where_to_look(unit.entity_id, unit.global_position))
	return reserve.filter(func(u: Unit) -> bool: return not _hunters.has(u.entity_id))


## Position of the enemies nearest to one of our buildings, or null.
func _find_threat() -> Variant:
	var best: Variant = null
	var best_distance := DEFEND_RADIUS
	var buildings := _ai.buildings()
	for enemy in _ai.intel.visible_units(true):
		if enemy.data.attack == null:
			continue
		for building in buildings:
			var distance := building.distance_to(enemy.global_position)
			if distance < best_distance:
				best = enemy.global_position
				best_distance = distance
	return best


func _gather(units: Array[Unit]) -> void:
	var rally := _rally_point()
	_send(units, rally)
	for building in _ai.buildings():
		if (building.is_complete() and building.trainable() and not building.data.is_base
				and AiPlayer.flat_distance(building.producer.rally, rally) > 3.0):
			_ai.submit(RallyCommand.new(_ai.player_id, building.entity_id, rally))


## In front of the keep, towards the enemy, or the middle of the map until we find them.
func _rally_point() -> Vector3:
	var home := _ai.home()
	var enemy := _ai.intel.enemy_home()
	var towards := enemy.position if enemy else Vector3.ZERO
	var direction := ((towards - home.global_position) * Vector3(1, 0, 1)).normalized()
	return _ai.game.navigation.closest_point(home.global_position + direction * 14.0)


## Orders units that aren't already on their way to, or at, [param point].
## One squad at a time sets powder at whatever they have reached, if its people know how.
func _blast(force: Array[Unit]) -> void:
	var game := _ai.game
	if _ai.time < _next_blast or not game.powder.knows(_ai.player_id) or _ai.account().ore < TrapSystem.CHARGE_ORE + BLAST_RESERVE:
		return
	for unit in force:
		if not TrapSystem.may_lay(unit) or (unit.order and unit.order.state == &"Lay"):
			continue
		var at: Variant = game.powder.spot_for(_ai.player_id, unit.global_position, BLAST_FROM)
		if at != null:
			_next_blast = _ai.time + BLAST_EVERY
			_ai.submit(LayTrapCommand.new(_ai.player_id, PackedInt32Array([unit.entity_id]), unit.global_position))
			return


func _send(units: Array[Unit], point: Vector3, aggressive := true) -> void:
	var ids := PackedInt32Array()
	for unit in units:
		if unit.order and unit.order.state in [&"Dock", &"Raise", &"Lay"]:
			continue # Has something better to do.
		var changed: bool = not _sent.has(unit.entity_id) or AiPlayer.flat_distance(_sent[unit.entity_id], point) > 6.0
		var strayed := unit.is_idle() and AiPlayer.flat_distance(unit.global_position, unit.spot if unit.spot != Vector3.INF else point) > 12.0
		if changed or strayed:
			ids.append(unit.entity_id)
			_sent[unit.entity_id] = point
	var marching := PackedInt32Array()
	var others := PackedInt32Array()
	for id in ids:
		(marching if Sections.marches(_ai.game.entities.get_unit(id)) else others).append(id)
	if marching: # In ranks, as anybody's army.
		_choose_shape(marching)
		var order := SectionCommand.new(_ai.player_id, marching, SectionCommand.What.GO)
		order.target = point
		order.aggressive = aggressive
		_ai.submit(order)
	if others:
		_ai.submit(MoveCommand.new(_ai.player_id, others, point, false, aggressive))


## Its foot forms up against those it sees ahead: a square against horse, loose against archers, a wedge against a line.
func _choose_shape(ids: PackedInt32Array) -> void:
	var game := _ai.game
	var foot := PackedInt32Array()
	var middle := Vector3.ZERO
	for id in ids:
		var unit := game.entities.get_unit(id)
		if Sections.of(unit) == 1:
			foot.append(id)
			middle += unit.global_position
	if foot.is_empty():
		return
	var shape := shape_against(middle / foot.size())
	if shape == game.sections.shape_of(_ai.player_id, 1):
		return
	var order := SectionCommand.new(_ai.player_id, foot, SectionCommand.What.FORM)
	order.shape = shape
	_ai.submit(order)


func shape_against(from: Vector3) -> ArmyFormation.Shape:
	var game := _ai.game
	var seen: Dictionary[ArmyFormation.Kind, int] = {}
	var all := 0
	for unit in game.combat.units_near(from, FORMS_WITHIN):
		if game.combat.are_enemies(unit.owner_id, _ai.player_id) and unit.data.attack and not unit.is_hidden() and game.fog.is_known(_ai.player_id, unit.health):
			var kind := ArmyFormation.kind_of(unit.data)
			seen[kind] = seen.get(kind, 0) + 1
			all += 1
	if all < 2:
		return ArmyFormation.Shape.LINE
	if seen.get(ArmyFormation.Kind.HORSE, 0) * 2 >= all:
		return ArmyFormation.Shape.BLOCK
	if seen.get(ArmyFormation.Kind.RANGED, 0) * 2 > all:
		return ArmyFormation.Shape.LOOSE
	return ArmyFormation.Shape.WEDGE if all >= 3 else ArmyFormation.Shape.LINE


func _forget_dead(soldiers: Array[Unit]) -> void:
	var alive: Dictionary[int, bool] = {}
	for unit in soldiers:
		alive[unit.entity_id] = true
	for id in _ai.navy.aboard():
		alive[id] = true
	for id: int in _force.keys():
		if not alive.has(id):
			_force.erase(id)
	for id: int in _sent.keys():
		if not alive.has(id):
			_sent.erase(id)
	for id: int in _guards.keys():
		if not alive.has(id):
			_guards.erase(id)


func _center(units: Array[Unit]) -> Vector3:
	var total := Vector3.ZERO
	for unit in units:
		total += unit.global_position
	return total / units.size()
