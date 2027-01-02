class_name Dragon
extends Node
## The dragon, which sleeps under its mountain for the first days of a match and is in nobody's way. Then it wakes, and every now and
## then flies out to burn a town: it circles over it and breathes fire, comes down to fight once it has been hurt or has burnt enough, and flies
## home to sleep it off. In the air only arrows, bolts and the like reach it. Its lair, its hoard and the reward for it are like those of
## the other [Beasts]; this is only what it does when it is out.

enum Phase { ASLEEP, HOME, OUT, CIRCLES, FIGHTS, BACK }

## The days on which people begin to talk, and on which it wakes.
const OMEN_DAY := 5
const WAKES_DAY := 7
## In days: from waking until it first flies, and from one flight to the next.
const FIRST_FLIGHT := 0.4
const BETWEEN := Vector2(1.3, 2.2)
const SPEED := 15.0
const CIRCLING := 11.0
const CLIMB := 7.0
## How high it flies on the way, and over a town, in metres.
const HIGH := 17.0
const LOW := 9.0
const RADIUS := 14.0
const TURNS := 1.5
const ARRIVES := 20.0
const GLIDES := 16.0
## Seconds over the town, and on the ground at most, and until it is bored without anybody to fight.
const BURNS := 30.0
const STANDS := 40.0
const BORED := 9.0
## It lands after losing this share of its health in the air, and flees with less than that, once for each flight.
const PROVOKED := 0.07
const FLEES := 0.3
## Breath comes in bursts: so many shots, then so many seconds without.
const SHOTS := 5
const PAUSE := 2.6
const SHOT := 0.28
const SEES := 19.0
## Seconds that it roars.
const ROARS := 1.6
## From its middle to its mouth.
const MOUTH := Vector3(0, 3.0, -4.1)

var phase := Phase.ASLEEP
var target := Vector3.ZERO
## Whom it is after.
var prey := -1
var next_flight := INF

var _game: Match
var _since := 0.0
var _health_then := 1.0
var _quiet := 0.0
var _shots := SHOTS
var _wait := 0.0
var _told := false
var _fled := false
var _bank := 0.0
var _random := RandomNumberGenerator.new()


func setup(game: Match) -> void:
	_game = game
	_random.randomize()
	game.combat.launched.connect(_on_launched)


## Whether it flies or fights away from home, when [Beasts] leaves it alone.
func is_out() -> bool:
	return phase >= Phase.OUT


func beast() -> Beasts.Beast:
	for each in _game.beasts.all:
		if each.kind == Beasts.Kind.DRAGON:
			return each
	return null


func unit() -> Unit:
	var own := beast()
	return _game.entities.get_unit(own.unit_id) if own and own.unit_id else null


func save_state() -> Dictionary:
	return {phase = phase, target = target, prey = prey, next = next_flight, since = _since, health = _health_then, told = _told, fled = _fled}


func load_state(state: Dictionary) -> void:
	if state.is_empty():
		return
	phase = state.phase
	target = state.target
	prey = state.prey
	next_flight = state.next
	_since = state.since
	_health_then = state.health
	_told = state.told
	_fled = state.fled


func wake() -> void:
	var own := beast()
	if own == null or phase != Phase.ASLEEP:
		return
	phase = Phase.HOME
	_game.beasts.rouse(own)
	next_flight = _game.time_played + FIRST_FLIGHT * DayNight.DAY_LENGTH
	for player_id in _game.player_count:
		EventBus.tell(player_id, "The mountain broke open in the night. The dragon is awake", EventBus.Weight.GRAVE)
	Audio.play(&"roar", -4.0)


## Takes off for a town of that player's. Returns whether there is one.
func fly_out(player_id: int) -> bool:
	var own := unit()
	var town := _town_of(player_id)
	if own == null or town == null:
		return false
	prey = player_id
	target = town.global_position
	_fled = false
	_take_off(own)
	_enter(Phase.OUT, own)
	EventBus.tell(player_id, "A shadow passes over the hills. The dragon is coming for your %s" % town.title().to_lower(), EventBus.Weight.GRAVE)
	if player_id == Match.LOCAL_PLAYER:
		Audio.play(&"bell")
	return true


func _physics_process(delta: float) -> void:
	if phase == Phase.ASLEEP:
		if Engine.get_physics_frames() % 30 == 0:
			_sleep_on()
		return
	var own := unit()
	if own == null or own.health.is_dead():
		return
	_since += delta
	own.attacker.muzzle_ahead = own.global_basis.orthonormalized() * (MOUTH * Vector3(0, 0, 1)) * own.data.soldier_scale
	match phase:
		Phase.HOME:
			if _game.time_played >= next_flight and Engine.get_physics_frames() % 30 == 0:
				_choose()
		Phase.OUT:
			if _fly(own, target, SPEED, HIGH, delta) < ARRIVES:
				_enter(Phase.CIRCLES, own)
				_roar(own)
		Phase.CIRCLES:
			_circle(own, delta)
		Phase.FIGHTS:
			_fight(own, delta)
		Phase.BACK:
			_go_home(own, delta)
	if phase != Phase.HOME:
		_game.entities.set_asleep(own, false)


func _roar(own: Unit) -> void:
	Audio.play_at(&"roar", own.global_position, 8.0)
	own.squad.gesture(&"roar", ROARS)


func _sleep_on() -> void:
	if beast() == null:
		return
	var day := _game.day_night.day()
	if day >= WAKES_DAY:
		wake()
	elif day >= OMEN_DAY and not _told:
		_told = true
		for player_id in _game.player_count:
			EventBus.tell(player_id, "The wells are warm, and the old people look at the mountains. Put up towers, they say")


func _enter(next: Phase, own: Unit) -> void:
	phase = next
	_since = 0.0
	_quiet = 0.0
	_health_then = own.health.fraction()


## One of those who have a town, and the richest more often than others.
func _choose() -> void:
	next_flight = _game.time_played + _random.randf_range(BETWEEN.x, BETWEEN.y) * DayNight.DAY_LENGTH
	if _game.night_raids.danger == NightRaids.Danger.NONE or unit().health.fraction() < 0.8 or not _game.beasts.is_resting(unit().entity_id):
		next_flight = _game.time_played + 0.15 * DayNight.DAY_LENGTH
		return
	var built: Dictionary[int, int] = {}
	for building in _game.entities.all_buildings():
		if building.owner_id != _game.neutral and building.owner_id < _game.player_count and _burns(building):
			built[building.owner_id] = built.get(building.owner_id, 0) + 1
	var all := 0
	for count: int in built.values():
		all += count
	var pick := _random.randi() % maxi(all, 1)
	for player_id in built:
		pick -= built[player_id]
		if pick < 0:
			fly_out(player_id)
			return


static func _burns(building: Building) -> bool:
	return building.is_complete() and not building.data.is_line() and not building.data.is_road and not building.data.capturable and not building.data.is_earthwork


func _town_of(player_id: int) -> Building:
	var all := _game.entities.all_buildings().filter(func(b: Building) -> bool: return b.owner_id == player_id and _burns(b))
	return all[_random.randi() % all.size()] if all else null


func _take_off(own: Unit) -> void:
	own.clear_orders()
	own.stance = Unit.Stance.HOLD
	own.mover.stop()
	own.mover.set_physics_process(false)
	own.aloft = true
	_game.entities.set_asleep(own, false)


## Moves towards that, and returns how far it still is.
func _fly(own: Unit, to: Vector3, speed: float, height: float, delta: float) -> float:
	if not own.aloft: # Loaded.
		_take_off(own)
	var way := (to - own.global_position) * Vector3(1, 0, 1)
	var wanted := atan2(-way.x, -way.z)
	var turn := clampf(angle_difference(own.rotation.y, wanted), -TURNS * delta, TURNS * delta)
	own.rotation.y += turn
	_bank = lerpf(_bank, clampf(turn / delta * 0.35, -0.5, 0.5), 1.0 - exp(-2.5 * delta))
	# Coming down it glides straight in, or it would circle around the spot for ever.
	var ahead := way.normalized() if height <= 0.0 and way.length() < GLIDES else -own.global_basis.z.normalized()
	var at := own.global_position + ahead * minf(speed, way.length() / delta) * delta
	var over := maxf(_game.terrain.height_at(at.x, at.z), Terrain.WATER_LEVEL) + height
	at.y = move_toward(at.y, over, CLIMB * delta)
	own.global_position = at
	own.squad.rotation = Vector3(clampf((over - at.y) * 0.05, -0.25, 0.35), 0, _bank)
	return way.length()


func _circle(own: Unit, delta: float) -> void:
	var out := (own.global_position - target) * Vector3(1, 0, 1)
	if out.length() < 1.0:
		out = Vector3.BACK
	_fly(own, target + out.normalized().rotated(Vector3.UP, 0.8) * RADIUS, CIRCLING, LOW, delta)
	_wait -= delta
	if _wait <= 0.0:
		var found := _game.combat.find_target(own.owner_id, own.global_position, SEES)
		if _game.combat.find_building(own.owner_id, own.global_position, SEES) and (_shots % 2 == 0 or found == null):
			found = _game.combat.find_building(own.owner_id, own.global_position, SEES)
		if found:
			_breathe(own, found)
	if own.health.fraction() < FLEES and not _fled:
		_turn_home(own)
	elif _since > BURNS or _health_then - own.health.fraction() > PROVOKED:
		_land(own, _game.navigation.closest_point(own.global_position))


## One of a burst, out of its mouth.
func _breathe(own: Unit, at: Health) -> void:
	var from := own.global_position + own.global_basis.orthonormalized() * MOUTH * own.data.soldier_scale
	_game.combat.launch(own.data.attack, own.entity_id, own.owner_id, from, at, own.attacker.damage_multiplier)


## Also what it breathes on the ground, by itself: a pause after every burst.
func _on_launched(attack: AttackData, _at: Vector3) -> void:
	var own := unit()
	if own == null or attack != own.data.attack:
		return
	own.squad.gesture(&"breath", SHOT + 0.1)
	_shots -= 1
	_wait = SHOT
	if _shots <= 0:
		_shots = SHOTS
		_wait = PAUSE
	own.attacker.cooldown_left = _wait # Attackers set theirs before they shoot, so that this one counts.


func _land(own: Unit, at: Vector3) -> void:
	target = at
	_enter(Phase.FIGHTS, own)


func _fight(own: Unit, delta: float) -> void:
	if own.aloft:
		var left := _fly(own, target, CIRCLING, 0.0, delta)
		if left < 2.5 and own.global_position.y - _game.terrain.height_at(own.global_position.x, own.global_position.z) < 0.6:
			settle_down(own)
			_since = 0.0
			_roar(own)
			_game.combat.blasted.emit(own.global_position, 2.5, own.owner_id)
		return
	own.stance = Unit.Stance.AGGRESSIVE
	_quiet = 0.0 if own.attacker.is_striking() or own.last_hurt > 0.0 and _game.time_played - own.last_hurt < 1.0 else _quiet + delta
	if _since > STANDS or _quiet > BORED or (own.health.fraction() < FLEES and not _fled):
		_turn_home(own)


## Both feet on the ground again, where it walks and can be reached like anybody else.
func settle_down(own: Unit) -> void:
	var at := _game.navigation.closest_point(own.global_position)
	own.global_position = Vector3(at.x, _game.terrain.height_at(at.x, at.z), at.z)
	own.squad.rotation = Vector3.ZERO
	own.aloft = false
	own.mover.set_physics_process(true)


func _turn_home(own: Unit) -> void:
	_fled = true
	target = beast().bed()
	_take_off(own)
	_enter(Phase.BACK, own)
	if prey >= 0:
		EventBus.notice.emit(prey, "The dragon flies home" if own.health.fraction() > FLEES else "The dragon flees to its lair, badly hurt. After it, before it heals!")


func _go_home(own: Unit, delta: float) -> void:
	var left := _fly(own, target, SPEED if (own.global_position - target).length() > 30.0 else 8.0, HIGH if (own.global_position - target).length() > 30.0 else 0.0, delta)
	if left < 2.0 and own.global_position.y - _game.terrain.height_at(own.global_position.x, own.global_position.z) < 0.8:
		settle_down(own)
		_enter(Phase.HOME, own)
