class_name CollapseSystem
extends Node
## Trees and walls come down on whoever is below. What that looks like is up to [Debris]; both ask this which way it goes
## and how long it takes, so that one can step aside in time.
##
## Hurts everybody alike, whoever brought it down. Falls last a second or two, and aren't saved.

## Something comes down where a captain stands, in so many seconds.
signal looming(captain: Unit, from: Vector3, seconds: float)

## The most harm for each soldier below. Never more than he can take, so that nobody pays for the others.
const TREE_HARM := 45.0
const WALL_HARM := 80.0
const RUBBLE_HARM := 55.0
## Of one squad, so many are hit at the most. The others jump clear.
const TREE_HITS := 2
const WALL_HITS := 3
const RUBBLE_HITS := 2
## Half as wide as the strip that a tree hits, and how far from the foot it begins.
const CROWN := 0.9
const FOOT := 0.6
const ELBOWS := 0.3
## A captain and those with him lose no more than this share of what one of them can take.
const CAPTAINS_LUCK := 0.7
## How far beside a building its rubble lands, and how far all of it is thrown by the last blow, in metres.
const RUBBLE := 1.0
const THROWN := 1.2
## Lower ones hurt nobody.
const LOW := 1.5
## Buildings cave in over so many seconds, and are down on people's heads after this share of it.
const CAVES_IN := 1.1
const HALFWAY := 0.65
## How something tall begins to tip: how far, in radians, and how fast.
const LEANS := 0.06
const TIPS := 0.12
const GRAVITY := 9.8


class Fall:
	## The middle of the edge that it turns around, and where it goes from there. Zero for what comes straight down.
	var at: Vector3
	var way: Vector3
	var from := 0.0
	var length: float
	var width: float
	var harm: float
	var hits: int
	var left: float
	var culprit := 0
	## Those who know better, or were on or in it and got hurt already.
	var spared: Dictionary[int, bool] = {}


var falls: Array[Fall] = []

var _game: Match
## Who struck each building last, and from where, as long as it stands.
var _struck_by: Dictionary[int, int] = {}
var _struck_from: Dictionary[int, Vector3] = {}


func setup(game: Match) -> void:
	_game = game
	game.combat.harmed.connect(_on_harmed)
	game.entities.building_lost.connect(_on_building_lost)
	game.entities.unit_lost.connect(_on_unit_lost)


## How much faster something of that length tips after [param delta] seconds: like a pendulum on its head, slowly at first.
static func quicken(length: float, angle: float, delta: float) -> float:
	return 1.5 * GRAVITY / length * sin(angle) * delta


## Seconds until it lies on the ground.
static func time_to_fall(length: float) -> float:
	var angle := LEANS
	var speed := TIPS
	var time := 0.0
	while angle < PI / 2.0:
		speed += quicken(maxf(length, 0.5), angle, 0.02)
		angle += speed * 0.02
		time += 0.02
	return time


## A tree goes over. Whoever cut it, and others at work in the woods, know to stay clear.
func fell(at: Vector3, height: float, away: Vector3) -> void:
	var fall := Fall.new()
	fall.at = at
	fall.way = away
	fall.from = FOOT
	fall.length = height
	fall.width = CROWN
	fall.harm = TREE_HARM
	fall.hits = TREE_HITS
	fall.left = time_to_fall(height)
	for unit in _game.combat.units_near(at, height + 3.0):
		if unit.order and unit.order.state == &"Gather":
			fall.spared[unit.entity_id] = true
	_begin(fall)


## Which way it was pushed by the last blow, or zero.
func push_on(building: Building) -> Vector3:
	if not _struck_from.has(building.entity_id):
		return Vector3.ZERO
	return ((building.global_position - _struck_from[building.entity_id]) * Vector3(1, 0, 1)).normalized()


## Thin walls fall over in one piece, away from the last blow. Everything else comes straight down.
func topples(building: Building) -> bool:
	return building.data.is_line() and not building.data.is_rampart() and push_on(building) != Vector3.ZERO


## Away from whoever broke it, or else backwards.
func push_on_engine(engine: Unit) -> Vector3:
	var striker := _game.entities.get_health(engine.last_attacker)
	var away := (engine.global_position - striker.entity.global_position) * Vector3(1, 0, 1) if striker else Vector3.ZERO
	return away.normalized() if away.length() > 0.1 else (engine.global_basis.z * Vector3(1, 0, 1)).normalized()


## Whether there is anything to come down.
func breaks(building: Building) -> bool:
	var data := building.data
	return not (data.is_road or data.is_earthwork or data.is_bridge or data.capturable) and building.has_begun()


func _physics_process(delta: float) -> void:
	if falls.is_empty():
		return
	for fall in falls:
		fall.left -= delta
		if fall.left <= 0.0:
			_land(fall)
	falls = falls.filter(func(f: Fall) -> bool: return f.left > 0.0)


func _begin(fall: Fall) -> void:
	falls.append(fall)
	for unit in _reached(fall):
		if unit.led() and _count_below(fall, unit) > 0:
			looming.emit(unit, fall.at, fall.left)


func _reached(fall: Fall) -> Array[Unit]:
	return _game.combat.units_near(fall.at, fall.length + fall.width + 3.0).filter(func(u: Unit) -> bool:
		return not fall.spared.has(u.entity_id) and not _game.terrain.is_indoors(u.global_position.x) and not u.data.is_boat)


func _count_below(fall: Fall, unit: Unit) -> int:
	var count := 0
	for i in unit.squad.alive:
		var beside := unit.squad.global_transform * unit.squad.place_of(i) - fall.at
		var along := beside.dot(fall.way)
		var across := absf(beside.dot(fall.way.cross(Vector3.UP)))
		if along >= fall.from - ELBOWS and along <= fall.length + ELBOWS and across <= fall.width + ELBOWS:
			count += 1
	return count


func _land(fall: Fall) -> void:
	for unit in _reached(fall):
		var below := mini(_count_below(fall, unit), fall.hits)
		if below == 0:
			continue
		var before := unit.health.current
		var most := unit.health.maximum
		# One man is as much as he can take, but trolls and wagons are only hurt. Captains throw themselves aside.
		var each := unit.health.maximum / unit.squad.alive if unit.data.soldiers > 1 else INF
		if unit.led():
			each = unit.health.maximum / unit.squad.alive * CAPTAINS_LUCK
		var culprit := _game.entities.get_unit(fall.culprit)
		var enemy := culprit != null and _game.diplomacy.are_enemies(culprit.owner_id, unit.owner_id)
		unit.squad.struck_from = fall.at
		unit.health.take_damage(minf(fall.harm * (1.0 - unit.averted(AttackData.Kind.CRUSHING)), each) * below, fall.culprit if enemy else 0)
		unit.squad.struck_from = Vector3.INF
		if unit.led():
			_game.combat.captain_struck.emit(unit, null, (before - unit.health.current) / most, false)


func _on_harmed(attacker: Unit, target: Health, _felled: int) -> void:
	if attacker and target.entity is Building and not target.is_dead():
		_struck_by[target.entity_id] = attacker.entity_id
		_struck_from[target.entity_id] = attacker.global_position


func _on_building_lost(building: Building) -> void:
	_come_down(building)
	(func() -> void: # Others want to know, too.
		_struck_by.erase(building.entity_id)
		_struck_from.erase(building.entity_id)).call_deferred()


## A siege tower comes down on whoever stands there.
func _on_unit_lost(unit: Unit) -> void:
	if not unit.data.is_engine() or not unit.data.scales_walls:
		return
	var fall := Fall.new()
	fall.at = unit.global_position
	fall.way = push_on_engine(unit)
	fall.length = unit.data.body_mesh.get_aabb().end.y * unit.data.soldier_scale
	fall.width = unit.data.radius
	fall.harm = WALL_HARM
	fall.hits = WALL_HITS
	fall.culprit = unit.last_attacker
	fall.left = time_to_fall(fall.length)
	_begin(fall)


func _come_down(building: Building) -> void:
	var data := building.data
	if not breaks(building) or data.is_for_soldiers() or data.is_dig or data.is_cemetery or data.height < LOW:
		return
	var push := push_on(building)
	var half := building.footprint.size / 2.0
	var fall := Fall.new()
	fall.culprit = _struck_by.get(building.entity_id, 0)
	for id in building.garrison.member_ids():
		fall.spared[id] = true
	for unit in _game.combat.units_near(building.global_position, half.length() + 2.0):
		if _game.combat.rampart_below(unit.global_position) == building:
			fall.spared[unit.entity_id] = true
	if topples(building):
		fall.way = push
		fall.at = building.global_position
		fall.length = data.height
		# As wide as it looks from where it was struck.
		fall.width = absf(push.z) * half.x + absf(push.x) * half.y
		fall.harm = WALL_HARM
		fall.hits = WALL_HITS
		fall.left = time_to_fall(data.height)
	else:
		fall.way = Vector3.RIGHT
		fall.at = building.global_position + push * THROWN
		fall.from = -half.x - RUBBLE
		fall.length = half.x + RUBBLE
		fall.width = half.y + RUBBLE
		fall.harm = RUBBLE_HARM
		fall.hits = RUBBLE_HITS
		fall.left = CAVES_IN * HALFWAY
	_begin(fall)
