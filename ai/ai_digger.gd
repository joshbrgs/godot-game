class_name AiDigger
extends RefCounted
## Digs for treasure once the kingdom can spare two caravans, and decides what a person would, going by what the
## diggers read down there.

## So many units keep watch, and so many once there is a door to open.
const GUARDS := 2
const MOST_GUARDS := 6
## Guards worth this much make it dare to open a door behind which something moves.
const BRAVE := 290.0
## Hours of the day at which the sun is on its side for long enough.
const MORNING := 7.0
const AFTERNOON := 15.0
## Seconds it waits for enough guards before it goes home with what it has.
const PATIENCE := 1200.0
const NEXT_TO_IT := 9.0
## Every so often a dig gets the next two caravans, before any new village or keep: the seconds between those times,
## and how long it saves up for one.
const PAUSE := 900.0
const TURN := 360.0

var _ai: AiPlayer
## Unit ids.
var _guards: Array[int] = []
var _gives_up_at := 0.0
var _next_dig := 0.0


func _init(ai: AiPlayer) -> void:
	_ai = ai


func save_state() -> Dictionary:
	return {guards = _guards, gives_up_at = _gives_up_at, next_dig = _next_dig}


func load_state(state: Dictionary) -> void:
	_guards.assign(state.get("guards", []))
	_gives_up_at = state.get("gives_up_at", 0.0)
	_next_dig = state.get("next_dig", 0.0)


## Whether other plans for caravans have to wait for this one.
func is_due() -> bool:
	if camp() or _ai.time > _next_dig + TURN:
		_next_dig = _ai.time + PAUSE
	return _ai.time >= _next_dig


func camp() -> Building:
	for building in _ai.buildings():
		if building.data.is_dig:
			return building
	return null


## A cell next to a site it knows, on its own side of the map, or null.
func find_place(data: BuildingData, avoided: Callable) -> Variant:
	var game := _ai.game
	var home := _ai.home().global_position
	var enemy := _ai.intel.enemy_home()
	var known := game.digs.sites.filter(func(s: DigSite) -> bool:
		return (s.model != null and s.phase != DigSite.Phase.DONE and game.fog.is_explored(_ai.player_id, s.position)
				and game.entities.get_building(s.camp_id) == null and game.water.is_same_land(home, s.position)
				and not avoided.call(s.position) and not _ai.economy.is_dangerous(s.position)
				and (enemy == null or enemy.distance_to(s.position) > AiPlayer.flat_distance(home, s.position))))
	known.sort_custom(func(a: DigSite, b: DigSite) -> bool:
		return AiPlayer.flat_distance(home, a.position) < AiPlayer.flat_distance(home, b.position))
	for site: DigSite in known.slice(0, 2):
		for i in 12:
			var at := site.position + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 12.0) * NEXT_TO_IT
			var cell := game.placement.cells_at(data, at, 0).position
			if game.placement.check(data, cell, 0, _ai.player_id) == PlacementSystem.Result.OK:
				return cell
	return null


## Posts guards and decides what to do next. Returns the units that it leaves for others.
func think(reserve: Array[Unit]) -> Array[Unit]:
	var dig := camp()
	if dig == null:
		_guards.clear()
		return reserve
	_guards = _guards.filter(func(id: int) -> bool: return _ai.game.entities.get_unit(id) != null)
	var site := _ai.game.digs.site_of(dig) if dig.is_complete() else null
	var wanted := MOST_GUARDS if site and site.phase == DigSite.Phase.SEALED else GUARDS
	for unit in reserve:
		if _guards.size() >= wanted:
			break
		if unit.data.attack and not unit.data.is_machine() and unit.entity_id not in _guards:
			_guards.append(unit.entity_id)
	var posted: Array[Unit] = []
	for id in _guards:
		var unit := _ai.game.entities.get_unit(id)
		posted.append(unit)
		if unit.is_idle() and dig.distance_to(unit.global_position) > NEXT_TO_IT:
			_ai.submit(MoveCommand.new(_ai.player_id, PackedInt32Array([id]), dig.approach_point(unit.global_position, 2.0), false, true))
	if dig.is_complete():
		_decide(dig, posted.filter(func(u: Unit) -> bool: return dig.distance_to(u.global_position) < DigSystem.FIGHT_RADIUS))
	return reserve.filter(func(u: Unit) -> bool: return u.entity_id not in _guards)


func _decide(dig: Building, guards: Array[Unit]) -> void:
	var site := _ai.game.digs.site_of(dig)
	if site == null or _ai.game.digs.is_dangerous(site):
		return
	match site.phase:
		DigSite.Phase.STOPPED: _choose(dig, &"dig")
		DigSite.Phase.PRISONER: _choose(dig, &"leave")
		DigSite.Phase.OFFERING:
			if _ai.account().food > 350.0:
				_choose(dig, &"give")
		DigSite.Phase.DONE: _choose(dig, &"break_camp")
		DigSite.Phase.SEALED:
			if _gives_up_at == 0.0:
				_gives_up_at = _ai.time + PATIENCE
			var hour := _ai.game.day_night.hour()
			if AiPlayer.strength(guards) >= BRAVE and hour > MORNING and hour < AFTERNOON:
				# Soot or silver: the diggers wrote down what they saw.
				var way: StringName = &"silver" if site.clue.contains("silver") else &"fire"
				_choose(dig, way if _ai.account().can_afford(DigChoice.of(way).cost) else &"open")
				_gives_up_at = 0.0
			elif _ai.time > _gives_up_at:
				_choose(dig, &"break_camp")
				_gives_up_at = 0.0


func _choose(dig: Building, choice: StringName) -> void:
	_ai.submit(DigCommand.new(_ai.player_id, dig.entity_id, choice))
