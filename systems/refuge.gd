class_name Refuge
extends Node
## Workers can't fight. When somebody who can comes too close, they drop what they are doing, run to the nearest tavern,
## home or keep and stay in there until it is quiet again. Whoever is caught on the way is caught. Those who were told to
## walk somewhere do so whatever is there.

const INTERVAL := 15
## How close danger may come, and how far away it has to be before they come out again, in metres.
const ALARM := 11.0
const QUIET := 17.0
## How far they run at most, and how long they don't take fright again after having been inside, in seconds.
const FURTHEST := 90.0
const NOTICE := 30.0

var _game: Match
## When each player was last told.
var _told: Dictionary[int, float] = {}


func setup(game: Match) -> void:
	_game = game


func _physics_process(_delta: float) -> void:
	var tick := Engine.get_physics_frames()
	for player_id in _game.player_count:
		for unit in _game.entities.units_of(player_id):
			if (tick + unit.entity_id) % INTERVAL == 0 and is_timid(unit) and threat_to(player_id, unit.global_position, ALARM):
				send(unit)


## Workers at work, or waiting for some.
func is_timid(unit: Unit) -> bool:
	return (unit.data.can_build() and not unit.data.is_caravan and unit.data.attack == null and not unit.health.is_dead()
			and unit.led() == null and (unit.order == null or unit.order.state in [&"Gather", &"Build"]))


## The closest one that means them harm, or null.
func threat_to(player_id: int, at: Vector3, radius: float) -> Unit:
	var closest: Unit = null
	for other in _game.combat.units_near(at, radius):
		if (other.data.attack == null or other.data.attack.siege or not _game.combat.are_enemies(other.owner_id, player_id) or other.health.is_dead()
				or other.is_hidden() or other.nerve.routing or other.data.is_boat or not _game.combat.is_noticed(other, player_id) or _is_tame(other)):
			continue
		if closest == null or other.global_position.distance_squared_to(at) < closest.global_position.distance_squared_to(at):
			closest = other
	return closest


## Runs to the best door. False if there is none that isn't behind the danger.
func send(unit: Unit) -> bool:
	var danger := threat_to(unit.owner_id, unit.global_position, ALARM)
	var door := shelter_for(unit, danger)
	if door == null:
		return false
	unit.take_shelter(door)
	if unit.owner_id == Match.LOCAL_PLAYER and _told.get(unit.owner_id, -INF) + NOTICE < _game.time_played:
		EventBus.tell(unit.owner_id, "Workers run from %s" % (danger.data.display_name if danger else "danger"), EventBus.Weight.NEWS, &"refuge")
		_told[unit.owner_id] = _game.time_played
	return true


func shelter_for(unit: Unit, danger: Unit) -> Building:
	var here := unit.global_position
	var best: Building = null
	var best_cost := FURTHEST
	for building in _game.entities.all_buildings():
		if building.owner_id != unit.owner_id or not is_shelter(building):
			continue
		var cost := building.distance_to(here)
		# Not past whoever they are running from.
		if danger and building.distance_to(danger.global_position) < cost:
			cost += 30.0
		if cost < best_cost and _game.water.is_same_land(here, building.global_position):
			best = building
			best_cost = cost
	return best


static func is_shelter(building: Building) -> bool:
	return building.is_complete() and not building.breached and not building.health.is_dead() and not building.data.is_line() \
			and (building.data.is_base or building.data.villagers > 0 or building.data.id in QuestSystem.BOARDS)


## Whether it is quiet at the door, and where they go back to.
func is_over(unit: Unit) -> bool:
	if threat_to(unit.owner_id, unit.global_position, QUIET):
		return false
	if unit.queued_orders():
		var next: UnitOrder = unit.queued_orders()[0]
		var work := next.position
		if next.state == &"Build":
			var site := _game.entities.get_building(next.target_id)
			if site == null:
				return true
			work = site.global_position
		return threat_to(unit.owner_id, work, QUIET) == null
	return true


## Beasts that lie in their lair do nothing to those who leave them alone.
func _is_tame(other: Unit) -> bool:
	return _game.beasts.is_resting(other.entity_id)
