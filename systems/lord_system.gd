class_name LordSystem
extends Node
## Last stands. A keep beaten down to nothing is breached rather than destroyed: it stops working, and its lord
## comes out to fight with the garrison. Whoever kills the lord gets the keep, to rule or to raze. Driven off, the
## attackers have to start over.

signal breached(keep: Building)

## Ticks between looking around.
const INTERVAL := 15
## How far from the walls enemies count as still being there, and seconds without any until the breach is closed.
const RADIUS := 18.0
const QUIET := 12.0
## How likely it is that lords without one have a weapon with a name in the house when their keep is breached, for each tier.
const HEIRLOOM := 0.25
## A lord holds out in his hall if somebody in person is there to see it, with so many of the garrison. If nobody
## comes in for so many seconds, he comes out; and sooner once they have been and gone.
const GUARDS := 2
const HOLDS_OUT := 60.0
## Share of its health that the keep has left when the breach is closed, and when it falls into other hands.
const HELD := 0.12
const TAKEN := 0.2
## Share of their health that wounded lords regain each second back inside.
const REST := 0.005

## What a lord starts from, and what each further tier of the keep adds to that. Rank comes on top, as for any squad.
const HEALTH := 650.0
const DAMAGE_PER_SECOND := 34.0
const PER_TIER := 0.25
## Those who fight from afar are harder to get at.
const SHOOTER_DAMAGE := 0.8
const SCALE := 1.45
const RADIUS_ON_FOOT := 0.8
## What beating one is worth.
const WORTH := 300
## Rank from which lords know what their old unit can learn, whether it has or not: Lieutenant.
const ABILITY_RANK := 3
const PREFIX := "lord_"


class Stand:
	var unit_id: int
	var quiet := 0.0
	## Who gets the keep once the lord is dead.
	var victor := -1
	## In the hall. Until then.
	var inside := false
	var until := 0.0


var heirloom := HEIRLOOM
var _game: Match
## By the id of the keep.
var _stands: Dictionary[int, Stand] = {}
## Made when they are first needed, by id.
var _kinds: Dictionary[StringName, UnitData] = {}


func setup(game: Match) -> void:
	_game = game
	game.entities.unit_lost.connect(_on_unit_lost)


## The lord of a breached keep. Null if there is none out there.
func lord_of(keep: Building) -> Unit:
	return _game.entities.get_unit(_stands[keep.entity_id].unit_id) if _stands.has(keep.entity_id) else null


## The keep that a lord fights for, or null.
func keep_of(lord: Unit) -> Building:
	for id in _stands:
		if _stands[id].unit_id == lord.entity_id:
			return _game.entities.get_building(id)
	return null


## Whether that is a lord who waits in his hall for those who want his keep.
func is_holding_out(unit: Unit) -> bool:
	var keep := keep_of(unit) if unit.data.is_lord else null
	return keep != null and _stands[keep.entity_id].inside


## What the lord of a keep looks like.
func figure_of(keep: Building) -> UnitData:
	return kind(StringName("%s%d_%s" % [PREFIX, keep.upgrader.tier, _calling(keep)]))


## A lord as a unit. The id tells which unit it used to be and the tier of the keep.
func kind(id: StringName) -> UnitData:
	if _kinds.has(id):
		return _kinds[id]
	var parts := id.trim_prefix(PREFIX).split("_", true, 1)
	var power := 1.0 + PER_TIER * (int(parts[0]) - 1)
	var from := _game.get_unit_data(parts[1])
	var data: UnitData = from.duplicate()
	data.id = id
	data.display_name = "Lord"
	data.stands_for = from.line()
	data.description = "Fights for the keep to the last. Takes no orders."
	data.is_lord = true
	data.soldiers = 1
	data.soldier_scale = from.soldier_scale * SCALE
	data.radius = maxf(RADIUS_ON_FOOT, from.radius)
	data.population = 0
	data.max_health = HEALTH * power
	data.attack = from.attack.duplicate()
	data.attack.damage = (DAMAGE_PER_SECOND * from.attack.cooldown * power
			* (SHOOTER_DAMAGE if from.attack.projectile_speed > 0.0 else 1.0))
	data.cost = Cost.new()
	data.cost.gold = WORTH
	_kinds[id] = data
	return data


## What lords can do, whose unit may not have learned it yet.
func ability_of(lord: Unit) -> Ability:
	var known := _game.research.ability_of(lord.owner_id, lord.data)
	if known or lord.squad.rank < ABILITY_RANK:
		return known
	for ability in _game.research.abilities():
		if lord.data.line() in ability.units:
			return ability
	return null


## Call once the keep has nothing left. [param attacker_id] is who did it.
func breach(keep: Building, attacker_id: int) -> void:
	var lord := keep.garrison.lord
	var attacker := _game.entities.get_health(attacker_id)
	var towards := attacker.entity.global_position if attacker else keep.global_position + Vector3.BACK * 20.0
	_game.court.call_home(keep)
	keep.set_breached(true)
	keep.garrison.release()
	var data := figure_of(keep)
	var door := _game.navigation.closest_point(keep.approach_point(towards, data.radius + 0.8))
	var unit := _game.entities.spawn_unit(data, keep.owner_id, door)
	unit.squad.restore(1, maxf(lord.get("experience", 0.0), Squad.THRESHOLDS[lord.rank] * WORTH))
	if not lord.has("searched"): # Once in a lifetime.
		lord.searched = true
		if lord.get("relic", {}).is_empty() and randf() < heirloom * keep.upgrader.tier:
			var random := RandomNumberGenerator.new()
			random.randomize()
			lord.relic = _game.digs.find_heirloom(data.attack.kind, random)
	unit.relic = lord.get("relic", {})
	unit.put_on(lord.get("gear", {}))
	unit.set_curse(Curse.from_state(lord.get("curse", {})))
	unit.refresh_stats()
	unit.health.restore(unit.health.maximum * _fitness(lord))
	unit.show_name(lord.name)
	var stand := Stand.new()
	stand.unit_id = unit.entity_id
	_stands[keep.entity_id] = stand
	if _is_watched(keep):
		_retreat(keep, unit, stand)
	breached.emit(keep)
	if unit.relic and attacker and attacker.owner_id != keep.owner_id:
		EventBus.notice.emit(attacker.owner_id, "%s bears %s" % [lord.name, unit.relic.name])
	EventBus.tell(keep.owner_id, "The %s is breached! %s makes a last stand%s" % [keep.title(), lord.name, " in the hall" if stand.inside else ""], EventBus.Weight.GRAVE)
	if attacker and attacker.owner_id != keep.owner_id:
		EventBus.tell(attacker.owner_id, ("The %s is breached. Go in, and beat %s in the hall" if stand.inside else "The %s is breached. Beat %s to take it") % [keep.title(), lord.name], EventBus.Weight.GRAVE)


## Whether anybody who fights here is led in person.
func _is_watched(keep: Building) -> bool:
	return _game.entities.awake_units().any(func(u: Unit) -> bool:
		return u.led() != null and keep.distance_to(_game.interiors.outside(u.global_position)) <= RADIUS \
				and (u.owner_id == keep.owner_id or _game.diplomacy.are_enemies(u.owner_id, keep.owner_id)))


func _retreat(keep: Building, lord: Unit, stand: Stand) -> void:
	var guards: Array[Unit] = []
	for unit in _game.entities.units_of(keep.owner_id):
		if (unit != lord and keep.distance_to(unit.global_position) < 2.0 and guards.size() < GUARDS and unit.led() == null
				and unit.data.attack and unit.can_garrison()):
			guards.append(unit)
	stand.inside = true
	stand.until = _game.time_played + HOLDS_OUT
	_game.interiors.hold_hall(keep, lord, guards)


## Nobody came, or they left again.
func _come_out(keep: Building, stand: Stand) -> void:
	stand.inside = false
	_game.interiors.clear(keep)
	var told := {keep.owner_id: true}
	for enemy in enemies_at(keep):
		told[enemy.owner_id] = true
	for player_id: int in told:
		EventBus.tell(player_id, "%s comes out to fight" % keep.garrison.lord.name)


func save_state() -> Dictionary:
	var states := {}
	for id in _stands:
		states[id] = [_stands[id].unit_id, _stands[id].quiet, _stands[id].victor, _stands[id].inside, _stands[id].until]
	return states


## Needs units and buildings to be there.
func load_state(states: Dictionary) -> void:
	for id: int in states:
		var stand := Stand.new()
		stand.unit_id = states[id][0]
		stand.quiet = states[id][1]
		stand.victor = states[id][2]
		if states[id].size() > 3:
			stand.inside = states[id][3]
			stand.until = states[id][4]
		_stands[id] = stand
		var unit := _game.entities.get_unit(stand.unit_id)
		if unit:
			unit.show_name(_game.entities.get_building(id).garrison.lord.name)


func _physics_process(delta: float) -> void:
	for id: int in _stands.keys():
		var stand := _stands[id]
		var keep := _game.entities.get_building(id)
		var lord := _game.entities.get_unit(stand.unit_id)
		if keep == null:
			_stands.erase(id)
			if lord:
				_game.entities.remove(lord.entity_id)
		elif lord == null:
			_stands.erase(id)
			_fall(keep, stand.victor)
		elif Engine.get_physics_frames() % INTERVAL == 0:
			var enemies := enemies_at(keep)
			stand.quiet = 0.0 if enemies else stand.quiet + delta * INTERVAL
			if stand.quiet >= QUIET:
				_stands.erase(id)
				_hold(keep, lord)
			elif stand.inside and _is_tired_of_waiting(keep, stand):
				_come_out(keep, stand)
			elif enemies and lord.attacker.is_striking():
				for ability in lord.abilities:
					if lord.can_use(ability) and not lord.is_using_ability():
						lord.use_ability(ability)


func _is_tired_of_waiting(keep: Building, stand: Stand) -> bool:
	var room := _game.interiors.room_of(keep.entity_id)
	if room == null:
		return true
	if room.alone == 0.0:
		stand.until = _game.time_played + InteriorSystem.LEFT_ALONE # Somebody is there.
	return _game.time_played >= stand.until


## The attackers are gone.
func _hold(keep: Building, unit: Unit) -> void:
	var lord := keep.garrison.lord
	if unit.squad.rank > lord.rank:
		lord.rank = unit.squad.rank # Earned in office.
	lord.experience = unit.squad.experience
	lord.relic = unit.relic
	lord.gear = unit.gear.duplicate()
	lord.fitness = unit.health.fraction()
	lord.hurt_at = _game.time_played
	_game.entities.remove(unit.entity_id)
	keep.set_breached(false)
	keep.health.restore(keep.health.maximum * HELD)
	EventBus.tell(keep.owner_id, "%s held the %s. Repair it" % [lord.name, keep.title()])


func _fall(keep: Building, victor: int) -> void:
	var title := keep.title()
	var who := keep.garrison.lord
	var lord: String = who.name
	var loser := keep.owner_id
	keep.garrison.lord = {}
	keep.set_breached(false)
	if victor < 0 or victor == _game.neutral:
		EventBus.tell(loser, "%s has fallen, and the %s with them" % [lord, title], EventBus.Weight.GRAVE)
		keep.refresh_stats()
		keep.health.held = 0.0
		keep.health.take_damage(INF, 0)
		return
	keep.health.restore(keep.health.maximum * TAKEN)
	_game.legacy.count(victor, &"keeps")
	EventBus.tell(loser, "%s has fallen. The %s is lost" % [lord, title], EventBus.Weight.GRAVE)
	EventBus.tell(victor, "%s has fallen. The %s is yours, to rule or to raze" % [lord, title], EventBus.Weight.GRAVE)
	if _around(keep).any(func(u: Unit) -> bool: return u.owner_id == victor and u.led() != null):
		_game.characters.earn(victor, CharacterSystem.KEEP_TAKEN)
	var at := keep.cells.position
	var where := keep.footprint.get_center()
	var chest := _game.spoils.seize(keep, victor)
	_game.entities.change_owner(keep, victor)
	for other in _game.entities.all_buildings():
		if other.data.is_base and other.cells.position == at:
			_game.spoils.put_chest(other, chest)
			_game.sieges.taken(other, victor)
			_game.town_walls.hand_over(other, loser)
	_game.prison.seize_lord(who, loser, victor, Vector3(where.x, 0, where.y))


func _on_unit_lost(unit: Unit) -> void:
	if not unit.data.is_lord:
		return
	var keep := keep_of(unit)
	if keep == null:
		return
	var killer := _game.entities.get_health(unit.last_attacker)
	var victor := killer.owner_id if killer else -1
	if victor < 0 or victor == unit.owner_id:
		var enemies := enemies_at(keep)
		enemies.sort_custom(func(a: Unit, b: Unit) -> bool:
			return (a.global_position.distance_squared_to(unit.global_position)
					< b.global_position.distance_squared_to(unit.global_position)))
		victor = enemies[0].owner_id if enemies else -1
	_stands[keep.entity_id].victor = victor


## Everybody near a keep, and in its hall.
func _around(keep: Building) -> Array[Unit]:
	var found := _game.combat.units_near(keep.global_position, RADIUS + keep.footprint.size.length() / 2.0)
	var room := _game.interiors.room_of(keep.entity_id)
	if room:
		found.append_array(room.units())
	return found


## Those who fight this close to its walls, or inside.
func enemies_at(keep: Building) -> Array[Unit]:
	return _around(keep).filter(func(u: Unit) -> bool:
		return _game.diplomacy.are_enemies(u.owner_id, keep.owner_id) and u.data.attack != null \
				and (_game.terrain.is_indoors(u.global_position.x) or keep.distance_to(u.global_position) <= RADIUS))


## Share of their health that they have got back since the last time.
func _fitness(lord: Dictionary) -> float:
	return minf(lord.get("fitness", 1.0) + (_game.time_played - lord.get("hurt_at", 0.0)) * REST, 1.0)


## Which unit the lord used to be. Those who were there from the beginning come from the proudest one of their people.
func _calling(keep: Building) -> StringName:
	var type: StringName = keep.garrison.lord.get("type", &"")
	if type:
		return type
	var best := _game.soldier
	var faction := _game.faction_of(keep.owner_id)
	for unit: UnitData in faction.units.values() if faction else []:
		if unit.attack and not unit.is_machine() and unit.cost.total() > best.cost.total():
			best = unit
	return best.id
