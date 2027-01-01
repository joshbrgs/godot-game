class_name CurseSystem
extends Node
## Vampirism and lycanthropy. A bite gives a squad a fever, and a day later they turn. Those who have turned pass it on to
## whoever stays close. A mender or a shrine breaks a fever; after that it takes a shrine, gold and patience, or the death of
## an elder of that kind. Or one lives with it; see [Curse] for what it does. Only people of human blood catch it.

enum Spread { NEVER, RARE, COMMON }

const INTERVAL := 30
const FACTORS: PackedFloat32Array = [0.0, 0.5, 1.5]
## How likely one blow of a wild one is to pass it on, how much more so for an elder, and for soldiers who have turned.
const PER_BLOW := 0.012
const ELDER := 4.0
const SOLDIERS := 0.25
## And one hour next to them, for a single squad nearby. Those who are used to it take more care.
const PER_HOUR := 0.03
const CLOSE := 6.0
const CAREFUL := 0.5
## Shrines help this far away.
const SHRINE_REACH := 14.0
const FEVER_HOURS := 2.0
const CURE_HOURS := 6.0
const CURE_GOLD := 30
## A vampire without blood for too long bites what it finds: villagers this close, or else friends. That is how much it helps.
const PREY_REACH := 24.0
const RELIEF := 0.6
const BITE := 0.1
## What each soldier that vampires kill is worth to them.
const BLOOD := 0.12
## Beasts that wear themselves out by day are people again at this point.
const SPENT := 0.9
## Nobody moves in this close to them.
const DREAD := 20.0
const HONOUR := 3.0
const DISTRUST := 0.15

@export var spread := Spread.NEVER

var _game: Match
## Where those who have turned are, by owner.
var _feared: Dictionary[int, PackedVector3Array] = {}


func setup(game: Match) -> void:
	_game = game
	game.entities.unit_lost.connect(_on_lost)
	game.day_night.night_fell.connect(_on_nightfall)


func can_catch(unit: Unit) -> bool:
	var faction := _game.faction_of(unit.owner_id)
	return (unit.curse == null and unit.owner_id != _game.neutral and (faction == null or faction.is_human) and unit.data.can_be_led()
			and not unit.data.is_cavalry() and unit.data.lifetime <= 0.0 and unit.data.soldiers > 1 and not unit.health.is_dead())


func infect(unit: Unit, kind: Curse.Kind) -> void:
	if kind == Curse.Kind.NONE or not can_catch(unit):
		return
	unit.set_curse(Curse.of(kind))
	EventBus.notice.emit(unit.owner_id, "A squad (%s) was bitten and has a fever. They turn within a day, unless a mender or a library helps" % unit.data.display_name)


## At once, without a fever.
func turn(unit: Unit, kind: Curse.Kind) -> void:
	var curse := unit.curse if unit.curse else Curse.of(kind)
	curse.fever = 1.0
	curse.treatment = 0.0
	unit.set_curse(curse)
	unit.set_weariness(0.0)
	EventBus.notice.emit(unit.owner_id, "A squad (%s) has turned into %s. Cure them or embrace it: see the army" % [unit.data.display_name, Curse.NAMES[curse.kind].to_lower()])
	if unit.owner_id == Match.LOCAL_PLAYER:
		Audio.play(&"growl", -4.0)
	_look_after(unit)


## Call for each blow that lands, with how many it killed.
func on_blow(attacker: Unit, target: Unit, harm: float, killed: int) -> void:
	var curse := attacker.curse
	var kind := attacker.data.carries_curse
	var chance := PER_BLOW * FACTORS[spread] * (ELDER if attacker.data.is_elder else 1.0)
	if curse and curse.is_turned():
		if curse.is_vampire():
			if curse.can_heal():
				attacker.health.heal(harm * Curse.DRAIN)
			if killed > 0 and not target.data.is_machine():
				attacker.set_weariness(maxf(attacker.weariness - BLOOD * killed, 0.0))
		kind = curse.kind if curse.is_vampire() or curse.changed else Curse.Kind.NONE
		chance *= SOLDIERS
	if kind != Curse.Kind.NONE and chance > 0.0 and randf() < chance:
		infect(target, kind)


## Whether people keep away from there because of who is about.
func is_dreaded(player_id: int, at: Vector3) -> bool:
	for place in _feared.get(player_id, PackedVector3Array()):
		if place.distance_squared_to(at) < DREAD * DREAD:
			return true
	return false


## What others think less of that player for the company they keep.
func disgrace(player_id: int) -> float:
	return DISTRUST if _embraced(player_id) else 0.0


## Gold for the whole squad.
func price(unit: Unit) -> int:
	return CURE_GOLD * unit.squad.alive


func choose(unit: Unit, choice: Curse.Choice) -> void:
	if unit.curse == null:
		return
	unit.curse.choice = choice
	if choice == Curse.Choice.CURE and unit.curse.is_turned():
		EventBus.notice.emit(unit.owner_id, "They have to stay at a library for %d hours (%d gold). Or kill an elder of their kind" % [CURE_HOURS, price(unit)])
	elif choice == Curse.Choice.EMBRACE:
		EventBus.notice.emit(unit.owner_id, "They embrace it. Villagers and honourable lords won't like that")


func cure(unit: Unit) -> void:
	unit.set_curse(null)
	unit.set_weariness(0.5)
	EventBus.notice.emit(unit.owner_id, "A squad (%s) is cured of its curse" % unit.data.display_name)


## Whether werewolves have no say in what they are right now.
func is_forced(unit: Unit) -> bool:
	return _game.day_night.is_night() and (unit.squad.rank < Curse.TAMED or _game.day_night.is_full_moon())


func _physics_process(delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0:
		return
	_feared.clear()
	var hours := delta * INTERVAL / DayNight.DAY_LENGTH * 24.0
	for unit in _game.entities.all_units():
		if unit.curse == null or unit.health.is_dead():
			continue
		if not unit.curse.is_turned():
			unit.curse.fever = minf(unit.curse.fever + hours / Curse.HOURS_OF_FEVER, 0.999 if not _game.day_night.is_night() else 1.0)
			if unit.curse.is_turned():
				turn(unit, unit.curse.kind)
		_treat(unit, hours)
		if unit.curse and unit.curse.is_turned():
			_look_after(unit)
			_pass_on(unit, hours)
			_feared.get_or_add(unit.owner_id, PackedVector3Array()).append(_game.interiors.outside(unit.global_position))


func _look_after(unit: Unit) -> void:
	var curse := unit.curse
	var sun := not _game.day_night.is_night() and not _game.terrain.is_indoors(unit.global_position.x)
	if sun != curse.in_sun:
		curse.in_sun = sun
		unit.refresh_stats()
	if curse.is_vampire():
		if unit.weariness >= 1.0:
			_drink(unit)
		return
	var night := _game.day_night.is_night()
	if is_forced(unit) and not curse.changed:
		unit.set_changed(true)
		EventBus.notice.emit(unit.owner_id, "A squad (%s) can't hold the beast back" % unit.data.display_name)
	elif curse.changed and not night and (unit.weariness >= SPENT or _is_dawn()):
		unit.set_changed(false)


## The first hour of the day, when all beasts are people again.
func _is_dawn() -> bool:
	return _game.day_night.hour() < DayNight.DAWN + 1.0


## Out of blood: a villager, or whoever stands next to them.
func _drink(unit: Unit) -> void:
	unit.set_weariness(1.0 - RELIEF)
	for building in _game.entities.all_buildings():
		if building.owner_id == unit.owner_id and building.villagers() > 0 and building.distance_to(unit.global_position) < PREY_REACH:
			building.residents = maxf(building.residents - 1.0, 0.0)
			building.last_hurt = _game.time_played
			_game.economy.refresh_income()
			EventBus.notice.emit(unit.owner_id, "A squad (%s) was thirsty. A villager is missing" % unit.data.display_name)
			return
	var victim := _neighbour(unit)
	if victim:
		victim.health.take_damage(victim.health.current * BITE, unit.entity_id)
		infect(victim, unit.curse.kind)


## Somebody close by who could still catch it, or null.
func _neighbour(unit: Unit) -> Unit:
	var near := _game.combat.units_near(unit.global_position, CLOSE).filter(func(u: Unit) -> bool:
		return u.owner_id == unit.owner_id and can_catch(u))
	return near[randi() % near.size()] if near else null


func _pass_on(unit: Unit, hours: float) -> void:
	if randf() < PER_HOUR * FACTORS[spread] * hours * (CAREFUL if unit.curse.is_embraced() else 1.0):
		var victim := _neighbour(unit)
		if victim:
			infect(victim, unit.curse.kind)


func _treat(unit: Unit, hours: float) -> void:
	var curse := unit.curse
	if curse.is_embraced() or (curse.is_turned() and curse.choice != Curse.Choice.CURE):
		return
	var helped := _is_at_shrine(unit) or (not curse.is_turned() and _has_mender(unit))
	if not helped or _game.time_played - unit.last_hurt < RecoverySystem.REST_DELAY:
		return
	if curse.is_turned() and not curse.is_paid:
		var account := _game.economy.account(unit.owner_id)
		if account.gold < price(unit):
			return
		account.gold -= price(unit)
		curse.is_paid = true
	curse.treatment += hours / (CURE_HOURS if curse.is_turned() else FEVER_HOURS)
	if curse.treatment >= 1.0:
		cure(unit)


func _is_at_shrine(unit: Unit) -> bool:
	var shrine := shrine_near(unit, SHRINE_REACH)
	return shrine != null


## The nearest one of their own, no further than that; null without any.
func shrine_near(unit: Unit, reach := INF) -> Building:
	var best: Building = null
	for building in _game.entities.all_buildings():
		if building.owner_id == unit.owner_id and building.data.id == &"shrine" and building.is_complete():
			var distance := building.distance_to(unit.global_position)
			if distance <= reach:
				reach = distance
				best = building
	return best


func _has_mender(unit: Unit) -> bool:
	return _game.combat.units_near(unit.global_position, 9.0).any(func(u: Unit) -> bool:
		return u.owner_id == unit.owner_id and u.data.heal_power > 0.0 and u.global_position.distance_to(unit.global_position) <= u.data.heal_reach)


func _embraced(player_id: int) -> bool:
	return _game.entities.units_of(player_id).any(func(u: Unit) -> bool: return u.curse != null and u.curse.is_turned() and u.curse.is_embraced())


func _on_nightfall() -> void:
	if spread != Spread.NEVER and _game.day_night.is_full_moon():
		for player_id in _game.player_count:
			EventBus.notice.emit(player_id, "The moon is full tonight")
	for player_id in _game.player_count:
		if _embraced(player_id):
			_game.court.stir(player_id, -HONOUR, "Cursed soldiers in your ranks", CourtSystem.Nature.HONOURABLE, true)


## The death of an elder frees everyone of its kind who wants to be free, for whoever killed it.
func _on_lost(unit: Unit) -> void:
	if not unit.data.is_elder:
		return
	var killer := _game.entities.get_unit(unit.last_attacker)
	if killer == null or killer.owner_id == _game.neutral:
		return
	for other in _game.entities.units_of(killer.owner_id):
		if other.curse and other.curse.kind == unit.data.carries_curse and not other.curse.is_embraced():
			cure(other)
