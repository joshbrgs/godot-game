class_name Watch
extends Node
## Squads with a duty at home, who leave room for others in the army: the night watch of a keep or village, who walk
## around it from dusk to dawn and rest by its gate in between, and those who live in barracks, who come out when
## something near them is attacked and go back in afterwards. Any other order relieves them.

enum Kind { WATCH, SALLY }

## How many squads a keep and a village can keep on watch. One more for each tier.
const POSTS_KEEP := 3
const POSTS_VILLAGE := 2
## They look out for trouble this far from home.
const REACH := 55.0
## How long an alarm lasts after the last blow, in seconds, and how many metres of it count as one.
const ALARM := 9.0
const SPREAD := 16.0
## It is dark enough to walk from here on.
const DUSK := 0.35
## Corners of a round, and how far outside of the buildings it leads.
const CORNERS := 8
const ASIDE := 3.5
const INTERVAL := 15


class Duty:
	var kind: Kind
	var home_id: int
	## Where on the round they are.
	var corner := 0
	var resting := false
	## Gone to where the alarm was.
	var fights := false
	## The last thing they did on their own account. Without one, whatever they do now is taken for it.
	var order: UnitOrder


var _game: Match
var _duties: Dictionary[int, Duty] = {}
## By player: [where, when] for each.
var _alarms: Dictionary[int, Array] = {}


func setup(game: Match) -> void:
	_game = game
	game.combat.harmed.connect(_on_harmed)


func has(unit: Unit) -> bool:
	return _duties.has(unit.entity_id)


func duty_of(unit: Unit) -> Duty:
	return _duties.get(unit.entity_id)


static func may_serve(unit: Unit) -> bool:
	return unit.can_garrison() and unit.data.attack != null


static func posts(home: Building) -> int:
	return (POSTS_KEEP if home.data.is_base else POSTS_VILLAGE) + home.upgrader.tier - 1


## Those who walk around that one.
func watchers_of(home: Building) -> Array[Unit]:
	return _of(home, Kind.WATCH)


## Those who came out of it and will be back.
func out_of(home: Building) -> Array[Unit]:
	return _of(home, Kind.SALLY)


func _of(home: Building, kind: Kind) -> Array[Unit]:
	var found: Array[Unit] = []
	for id in _duties:
		if _duties[id].kind == kind and _duties[id].home_id == home.entity_id and _game.entities.get_unit(id):
			found.append(_game.entities.get_unit(id))
	return found


## The keep or village nearest to there, or null.
func home_near(player_id: int, at: Vector3) -> Building:
	var best: Building = null
	for center in _game.placement.centers_of(player_id, true):
		if best == null or center.distance_to(at) < best.distance_to(at):
			best = center
	return best


## Sends it on watch around the keep or village nearest to it. Returns whether there was a place for it.
func enlist(unit: Unit) -> bool:
	var home := home_near(unit.owner_id, unit.global_position)
	if home == null or not may_serve(unit) or (not has(unit) and watchers_of(home).size() >= posts(home)):
		return false
	var duty := Duty.new()
	duty.kind = Kind.WATCH
	duty.home_id = home.entity_id
	duty.corner = watchers_of(home).size() * 3 % CORNERS
	_duties[unit.entity_id] = duty
	unit.set_sneaking(false)
	unit.clear_orders()
	return true


func relieve(unit: Unit) -> void:
	if _duties.erase(unit.entity_id):
		unit.squad.carry_torch(false)


## How many of that player's people have such a duty, and so don't count towards the army.
func population(player_id: int) -> int:
	var total := 0
	for id in _duties:
		var unit := _game.entities.get_unit(id)
		if unit and unit.owner_id == player_id:
			total += unit.population()
	return total


func is_dark() -> bool:
	return _game.day_night.darkness() >= DUSK


func describe(unit: Unit) -> String:
	var duty := duty_of(unit)
	var home := _game.entities.get_building(duty.home_id) if duty else null
	if home == null:
		return ""
	if duty.kind == Kind.SALLY:
		return "Out to defend the %s" % home.title()
	return "%s the %s" % ["Defending" if duty.fights else "Resting until dusk by" if duty.resting else "On the night watch around", home.title()]


func save_state() -> Dictionary:
	var duties := {}
	for id in _duties:
		duties[id] = [_duties[id].kind, _duties[id].home_id, _duties[id].corner, _duties[id].resting]
	return duties


func load_state(state: Dictionary) -> void:
	_duties.clear()
	for id: int in state:
		var duty := Duty.new()
		duty.kind = state[id][0]
		duty.home_id = state[id][1]
		duty.corner = state[id][2]
		duty.resting = state[id][3]
		_duties[id] = duty


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0:
		return
	for player_id in _alarms:
		_alarms[player_id] = _alarms[player_id].filter(func(a: Array) -> bool: return _game.time_played - a[1] < ALARM)
	if _alarms.values().any(func(a: Array) -> bool: return not a.is_empty()):
		_turn_out()
	for id: int in _duties.keys():
		_see_to(id)


## Somebody strikes at a building, or at anyone else of theirs.
func _on_harmed(attacker: Unit, target: Health, _felled: int) -> void:
	if attacker == null or target.owner_id == _game.neutral or not _game.diplomacy.are_enemies(attacker.owner_id, target.owner_id) \
			or _game.terrain.is_indoors(attacker.global_position.x):
		return
	var at := attacker.global_position
	for alarm: Array in _alarms.get(target.owner_id, []):
		if at.distance_to(alarm[0]) < SPREAD:
			alarm[0] = at
			alarm[1] = _game.time_played
			return
	_alarms.get_or_add(target.owner_id, []).append([at, _game.time_played])


## Where the alarm closest to that building is, if there is one within reach.
func _alarm_near(home: Building) -> Vector3:
	var best := Vector3.INF
	for alarm: Array in _alarms.get(home.owner_id, []):
		var away := home.distance_to(alarm[0])
		if away <= REACH and (best == Vector3.INF or away < home.distance_to(best)) and _game.water.is_same_land(home.global_position, alarm[0]):
			best = alarm[0]
	return best


## Everybody out of the barracks.
func _turn_out() -> void:
	for home in _game.entities.all_buildings():
		if not home.data.sallies or home.garrison.size() == 0 or home.breached or _alarm_near(home) == Vector3.INF:
			continue
		var ids := home.garrison.member_ids()
		home.garrison.release()
		for id in ids:
			var duty := Duty.new()
			duty.kind = Kind.SALLY
			duty.home_id = home.entity_id
			_duties[id] = duty
		EventBus.tell(home.owner_id, "The %s turns out to fight" % home.title(), EventBus.Weight.SMALL, &"watch")


func _see_to(id: int) -> void:
	var unit := _game.entities.get_unit(id)
	var duty := _duties[id]
	var home := _game.entities.get_building(duty.home_id)
	if unit == null:
		_duties.erase(id)
		return
	if unit.nerve.routing:
		return
	if duty.order == null:
		duty.order = unit.order
	if home == null or home.owner_id != unit.owner_id or unit.led() or (unit.order != null and unit.order != duty.order):
		relieve(unit)
		return
	if duty.kind == Kind.WATCH:
		unit.squad.carry_torch(is_dark())
	var alarm := _alarm_near(home)
	if alarm != Vector3.INF:
		if not duty.fights or unit.order == null:
			duty.fights = true
			duty.resting = false
			_order(unit, duty, UnitOrder.attack_move(_game.navigation.closest_point(alarm)))
		return
	if unit.order != null and not (duty.resting and is_dark()):
		return
	duty.fights = false
	if duty.kind == Kind.SALLY:
		_order(unit, duty, UnitOrder.garrison(duty.home_id))
	elif is_dark():
		duty.resting = false
		duty.corner = (duty.corner + 1) % CORNERS
		_order(unit, duty, UnitOrder.attack_move(corner_of(home, duty.corner)))
	elif not duty.resting:
		duty.resting = true
		var place := watchers_of(home).find(unit)
		var aside := home.front().cross(Vector3.UP) * (3.0 * ceili(place / 2.0) * (1 if place % 2 else -1))
		_order(unit, duty, UnitOrder.move(_game.navigation.closest_point(home.door(3.0) + aside)))


func _order(unit: Unit, duty: Duty, order: UnitOrder) -> void:
	duty.order = order
	unit.issue_order(order)


## Just outside of what stands on that side of a settlement.
func corner_of(home: Building, corner: int) -> Vector3:
	var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * corner / CORNERS)
	var middle := home.global_position
	var far := home.footprint.size.length() / 2.0
	for building in _game.entities.all_buildings():
		if building.owner_id != home.owner_id or building.data.is_wall or building.data.is_road:
			continue
		var off := (building.global_position - middle) * Vector3(1, 0, 1)
		if off.length() <= home.build_radius() and off.normalized().dot(way) > 0.8:
			far = maxf(far, off.dot(way) + building.footprint.size.length() / 2.0)
	return _game.navigation.closest_point(middle + way * (far + ASIDE))
