class_name RestSystem
extends Node
## Nights in the open wear soldiers out. They sleep in turns near a keep, in a village with a tavern, or around a
## campfire, where they also have to eat. The player can sleep too, which passes the time until morning or trouble.

signal slept
signal woke(alarmed: bool)

enum Fatigue { RESTED, TIRED, EXHAUSTED }

const INTERVAL := 15
const NAMES: PackedStringArray = ["Rested", "Tired", "Exhausted"]
## From how much weariness on, and what remains of speed and damage.
const LIMITS: PackedFloat32Array = [0.0, 0.3, 0.7]
const VIGOUR: PackedFloat32Array = [1.0, 0.92, 0.8]
## Hours of the match until someone fresh is worn out, until they have slept that off, and until the day alone has.
const HOURS_AWAKE := 8.0
## How long vampires go without blood, and beasts by day.
const HOURS_THIRSTY := 30.0
const HOURS_AS_BEAST := 3.0
const HOURS_ASLEEP := 4.0
const HOURS_OF_DAY := 14.0
## How far from a campfire there is room, in metres.
const CAMP_RADIUS := 14.0
## What one takes in population eats this much an hour at a camp.
const RATION := 0.4
## Camps are pitched from this hour on, and have burnt down by this one.
const EVENING := 17.0
const BURNT_DOWN := 7.0
## Times as fast while the player sleeps.
const SLEEP_PACE := 8
## An enemy in sight this close to anyone wakes everybody, in metres.
const ALARM_RADIUS := 17.0

var sleeping := false

var _game: Match
## Where each player's campfires are. Renewed every round.
var _camps: Dictionary[int, Array] = {}
var _hungry_until := 0.0


func setup(game: Match) -> void:
	_game = game
	game.combat.landed.connect(func(_attack: AttackData, target: Health, _at: Vector3) -> void:
		if sleeping and target.owner_id == Match.LOCAL_PLAYER:
			wake(true))
	EventBus.match_ended.connect(func(_winner: int) -> void: wake(false))


func _exit_tree() -> void:
	wake(false)


## Whether it is late enough to pitch a camp.
func is_evening() -> bool:
	return _game.day_night.hour() >= EVENING or _game.day_night.hour() < DayNight.DAWN


static func fatigue_of(weariness: float) -> Fatigue:
	return Fatigue.EXHAUSTED if weariness >= LIMITS[2] else Fatigue.TIRED if weariness >= LIMITS[1] else Fatigue.RESTED


## Peoples who never sleep, those who live out in the wild, summoned help, and whoever only drives something, don't tire.
func tires(unit: Unit) -> bool:
	var faction := _game.faction_of(unit.owner_id)
	if faction and faction.never_sleeps and unit.curse == null:
		return false
	if _game.watch.has(unit):
		return false # They sleep by day.
	return unit.owner_id != _game.neutral and unit.data.attack != null and not unit.data.is_machine() and unit.data.lifetime <= 0.0 and not unit.data.is_lord


## Near a keep, or in a village that has a tavern.
func has_roof(player_id: int, at: Vector3) -> bool:
	at = _game.interiors.outside(at)
	var point := Vector2(at.x, at.z)
	for center in _game.placement.centers_of(player_id, true):
		if center.footprint.get_center().distance_to(point) <= center.build_radius() and (center.data.is_base or _has_tavern(center)):
			return true
	return false


## The player's burning campfire near there, or null.
func camp_near(player_id: int, at: Vector3) -> Building:
	for camp: Building in _camps.get(player_id, []):
		if is_instance_valid(camp) and camp.distance_to(at) <= CAMP_RADIUS:
			return camp
	return null


## Why the player can't sleep now, or an empty string.
func trouble() -> String:
	if not _game.day_night.is_night():
		return "Nobody sleeps in broad daylight"
	if _is_disturbed():
		return "There are enemies about"
	if _game.interiors.is_lodging(Match.LOCAL_PLAYER):
		return ""
	var own := _game.entities.all_buildings().filter(func(b: Building) -> bool: return b.owner_id == Match.LOCAL_PLAYER)
	if not own.any(func(b: Building) -> bool:
			return b.is_complete() and (b.data.is_camp or b.data.is_dig or (b.data.is_base and b.is_ruled()) or (b.data.build_radius > 0.0 and _has_tavern(b)))):
		return "Pitch a camp first, or find a village with a tavern"
	return ""


func sleep() -> void:
	var reason := trouble()
	if reason:
		EventBus.notice.emit(Match.LOCAL_PLAYER, reason)
		return
	sleeping = true
	Engine.time_scale = SLEEP_PACE
	# Steps stay as short as ever; there are just more of them.
	Engine.physics_ticks_per_second *= SLEEP_PACE
	slept.emit()


func wake(alarmed: bool) -> void:
	if not sleeping:
		return
	sleeping = false
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second /= SLEEP_PACE
	woke.emit(alarmed)
	if alarmed:
		EventBus.notice.emit(Match.LOCAL_PLAYER, "Wake up! Enemies!")


func _physics_process(delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0:
		return
	_tend_camps()
	var hours := delta * INTERVAL / DayNight.DAY_LENGTH * 24.0
	var night := _game.day_night.is_night()
	for unit in _game.entities.all_units():
		if tires(unit):
			_tire(unit, hours, night)
	if sleeping:
		if not night:
			wake(false)
		elif _is_disturbed():
			wake(true)


func _tire(unit: Unit, hours: float, night: bool) -> void:
	if unit.curse and unit.curse.is_vampire():
		# Thirst, rather. Cattle will do, wherever they find any.
		var at_table := has_roof(unit.owner_id, unit.global_position) or camp_near(unit.owner_id, unit.global_position) != null
		var drinks := at_table and unit.weariness > 0.0 and _feed(unit, hours)
		unit.set_weariness(clampf(unit.weariness + (-hours / HOURS_ASLEEP if drinks else hours / HOURS_THIRSTY), 0.0, 1.0))
		return
	if unit.curse and unit.curse.is_werewolf():
		if unit.curse.changed and not night:
			unit.set_weariness(minf(unit.weariness + hours / HOURS_AS_BEAST, 1.0))
		if unit.curse.changed or night:
			return # The night is theirs.
	if not night and unit.weariness <= 0.0:
		return
	var change := hours / HOURS_AWAKE if night else -hours / HOURS_OF_DAY
	if has_roof(unit.owner_id, unit.global_position):
		change = -hours / HOURS_ASLEEP
	elif camp_near(unit.owner_id, unit.global_position) and _feed(unit, hours):
		change = -hours / HOURS_ASLEEP
	unit.set_weariness(clampf(unit.weariness + change, 0.0, 1.0))


## False if there is nothing left to eat.
func _feed(unit: Unit, hours: float) -> bool:
	var account := _game.economy.account(unit.owner_id)
	var meal := RATION * unit.data.population * hours
	if account.food < meal:
		if unit.owner_id == Match.LOCAL_PLAYER and _game.time_played >= _hungry_until:
			_hungry_until = _game.time_played + 60.0
			EventBus.notice.emit(unit.owner_id, "There is no food for the camp: nobody can sleep")
		return false
	account.food -= meal
	return true


## Puts out those of last night.
func _tend_camps() -> void:
	_camps.clear()
	var hour := _game.day_night.hour()
	for building in _game.entities.all_buildings():
		if building.data.is_dig and building.is_complete():
			_camps.get_or_add(building.owner_id, []).append(building)
		if not building.data.is_camp:
			continue
		if hour >= BURNT_DOWN and hour < EVENING and not _game.outlaw.keeps_burning(building.entity_id) and not _game.wanderer.keeps_burning(building.entity_id):
			_game.entities.remove(building.entity_id)
		elif building.is_complete():
			_camps.get_or_add(building.owner_id, []).append(building)


func _has_tavern(center: Building) -> bool:
	return _game.entities.all_buildings().any(func(b: Building) -> bool:
		return (b.owner_id == center.owner_id and b.data.is_inn and b.is_complete()
				and b.distance_to(center.global_position) <= center.build_radius()))


func _is_disturbed() -> bool:
	for unit in _game.entities.awake_units():
		if not _game.diplomacy.are_enemies(unit.owner_id, Match.LOCAL_PLAYER) or unit.data.attack == null or not _game.fog.can_see_unit(Match.LOCAL_PLAYER, unit):
			continue
		if _game.combat.units_near(unit.global_position, ALARM_RADIUS).any(func(u: Unit) -> bool: return u.owner_id == Match.LOCAL_PLAYER):
			return true
		if _game.entities.all_buildings().any(func(b: Building) -> bool:
				return b.owner_id == Match.LOCAL_PLAYER and b.distance_to(unit.global_position) < ALARM_RADIUS):
			return true
	return false
