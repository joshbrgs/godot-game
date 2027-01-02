class_name CombatSystem
extends MultiMeshInstance3D
## Target search, damage, and projectiles. All projectiles are drawn as one multimesh.

## A shot was fired from there.
signal launched(attack: AttackData, at: Vector3)
## A blow or a shot hit.
signal landed(attack: AttackData, target: Health, at: Vector3)
## A captain struck somebody, and how. See [LedState].
signal captain_hit(captain: Unit, target: Health, to_the_head: bool)
signal parried(captain: Unit)
## A captain's strong blow or bash threw somebody off balance, or somebody broke a captain's guard.
signal staggered(captain: Unit, target: Unit, power: bool)
signal guard_broken(captain: Unit)
## Somebody held up a weapon where a captain struck.
signal warded_off(captain: Unit, by: Unit)
## Whoever led that squad in person died, and others are left.
signal captain_fell(captain: Unit)
## The shields of a squad, or only that of its captain, fell to pieces.
signal shield_broke(unit: Unit, is_captains: bool)
## A stone or a bomb came down there.
signal blasted(at: Vector3, radius: float, owner_id: int)
## Somebody raises a weapon against a captain, and strikes after so many seconds.
signal winding_up(attacker: Unit, captain: Unit, seconds: float)
## A captain was hurt: by whom, or null, for which share of all health, and whether a raised weapon took part of it.
signal captain_struck(captain: Unit, attacker: Unit, share: float, warded: bool)
## A captain's blade touched something, or an arrow of theirs struck or landed: where, and which part of a body it goes for.
signal contact(captain: Unit, at: Vector3, part: HurtBoxes.Part)
## A captain killed somebody by hand.
signal captain_felled(captain: Unit, target: Unit)
## After every blow: by whom, or null, and how many soldiers fell.
## A captain killed somebody who never saw them coming, or wounded someone too great for that.
signal assassinated(captain: Unit, target: Unit, killed: bool)
signal harmed(attacker: Unit, target: Health, felled: int)
signal ability_used(unit: Unit, ability: Ability)
signal spell_cast(ability: Ability, at: Vector3)

## What archer posts in a row do on top of what each would alone.
const GALLERY_COVER := 0.1
const GALLERY_REACH := 1.0
## Share of the harm to a squad that is meant for whoever leads it in person.
const AIMED := 0.45
const MAX_PROJECTILES := 256
## Side of the squares that buildings are sorted into, in metres.
const BUILDING_CELL := 16.0
const GRID_INTERVAL := 3
## Arc height per metre of flight.
const ARC := 0.12
## Share of the damage by arrows and the like that the parapet of a rampart averts.
const COVER := 0.45
## Arrows drawn for each shot of a volley, and how far apart. Only for looks.
const VOLLEY := 6
const VOLLEY_SPREAD := 0.8
## Seconds by which each shot of a spell takes longer than the one before.
const SHOT_DELAY := 0.06
## Of shots that are aimed by hand: how they fall, how long they fly at most, and how thick they are.
const GRAVITY := 9.8
const FLIGHT := 4.0
const SHAFT := 0.09
## Arrows shot by hand stay where they stick in the ground or a wall for so many seconds, so many at most, and this deep.
const STUCK_TIME := 25.0
const MOST_STUCK := 48
const STUCK_DEPTH := 0.15
## How long the box that every projectile is drawn as is; see maps/match.tscn.
const ARROW_LENGTH := 0.9
## Nobody with more health than this dies of one dagger in the back. What it takes from them instead.
const GREAT := 150.0
const MORTAL_WOUND := 0.35
## The middle of a squad may be so much further away than the closest of its bodies.
const BODY_REACH := 3.0
const TO_THE_HEAD := 2.5
## Without a helmet it kills a soldier at once, unless he is as tough as this to begin with, like trolls and lords.
const THICK_SKULL := 80.0
## What blades do there: to a head, bare or in a helmet, and to legs.
const CLEAVES_HEADS := 1.6
const CLEAVES_HELMETS := 1.2
const AT_THE_LEGS := 0.8
## Blows of clubs and stones are this much worse for shields.
const CRUSHES_SHIELDS := 2.0
## And so are axes, in the hands of those who know how; see [member Faction.splits_shields].
const SPLITS_SHIELDS := 2.0
## What is left of arrows for those this close to their siege tower.
const TOWER_SHELTERS := 4.5
const BEHIND_TOWER := 0.45
## Between squads, so that a fight between two of a kind lasts most of a minute rather than seconds: every blow counts for
## this much.
const SQUAD_HARM := 0.25
## Shots count for more: they land while the enemy is still on the way, and that time does not get any longer.
const SQUAD_SHOT_HARM := 0.35
## A shield wall catches this share of what comes at it from the front; loose, shields catch nothing the squad does not
## already account for. Within so far of straight ahead counts as the front, and beyond so far as the back; between them
## is the flank.
const WALL_BLOCKS := 0.55
const FRONT := 0.5
const BACK := -0.5
## What comes from the flank or from behind hurts this much more.
const FLANKED := 1.15
const FROM_BEHIND := 1.4


class Projectile:
	var attack: AttackData
	var multiplier: float
	var attacker_id: int
	var owner_id: int
	var target_id: int
	var from: Vector3
	var to: Vector3
	var duration: float
	var splash := 0.0
	## Drawn as so many.
	var count := 1
	## Meant for that one of them, or below zero for nobody in particular; and how much of a whole squad's shot it is.
	var who := -1
	var share := 1.0
	var time := 0.0
	## Only for shots aimed by hand, which fly on their own rather than to a target.
	var velocity := Vector3.ZERO

	func is_free() -> bool:
		return velocity != Vector3.ZERO

	func position_at(at_time: float) -> Vector3:
		if is_free():
			var fall := GRAVITY if attack.kind != AttackData.Kind.MAGIC else 0.0
			return from + velocity * at_time + Vector3.DOWN * fall * at_time * at_time / 2.0
		var t := clampf(at_time / duration, 0.0, 1.0)
		return from.lerp(to, t) + Vector3.UP * sin(t * PI) * from.distance_to(to) * ARC


var _game: Match
var _grid := SpatialGrid.new()
## Buildings that can be attacked, by every square they touch.
var _building_grid: Dictionary[Vector2i, Array] = {}
var _building_grid_version := -1
## Set during a blow by one of those who follow a captain, so that nobody takes it for the captain's own.
var by_companion := false
## How much of what a whole squad does in one blow the current one is, for what it teaches and how it shakes them.
var share := 1.0

var _projectiles: Array[Projectile] = []
## Arrows that stuck somewhere: how each lies, and how much longer, as [Transform3D, seconds].
var _stuck: Array[Array] = []


func setup(game: Match) -> void:
	_game = game
	multimesh.instance_count = MAX_PROJECTILES
	multimesh.visible_instance_count = 0
	custom_aabb = AABB(Vector3(-0.5, 0, -0.5) * game.terrain.size + Vector3.DOWN * 10,
			Vector3(game.terrain.size, 60, game.terrain.size))


func are_enemies(a: int, b: int) -> bool:
	return _game.diplomacy.are_enemies(a, b)


## Nearest enemy within [param radius]. Units come before buildings, since they fight back. Leaves out boats and what flies
## unless [param boats] is set.
## Those who run away count only within [param running].
func find_target(owner_id: int, from: Vector3, radius: float, ignored: Dictionary[int, bool] = {}, boats := true, running := INF) -> Health:
	var best: Health = null
	var best_distance := radius
	for id in _grid.query(from, radius):
		var unit := _game.entities.get_unit(id)
		if unit == null or not are_enemies(unit.owner_id, owner_id) or unit.is_hidden() or ignored.has(id) or ((unit.data.is_boat or unit.aloft) and not boats) \
				or (_game.terrain.is_indoors(from.x) and not _game.interiors.is_clear(from, unit.global_position)):
			continue
		var distance := unit.health.distance_to(from)
		if distance <= best_distance and not (unit.nerve.routing and distance > running) and not (unit.sneaking and not is_noticed(unit, owner_id)):
			best = unit.health
			best_distance = distance
	return best if best else find_building(owner_id, from, radius, ignored)


## Whether anyone of that player is close enough to see through its sneaking.
func is_noticed(unit: Unit, by_player: int) -> bool:
	if not unit.sneaking:
		return true
	var at := unit.global_position
	var distance := unit.seen_from()
	for other in units_near(at, distance + 1.0):
		if other.owner_id == by_player and other.global_position.distance_to(at) <= distance and other.looks_at(at):
			return true
	for building in _buildings_near(at, distance):
		if building.owner_id == by_player and building.is_complete() and building.distance_to(at) <= distance:
			return true
	return false


func units_near(point: Vector3, radius: float) -> Array[Unit]:
	var found: Array[Unit] = []
	for id in _grid.query(point, radius):
		var unit := _game.entities.get_unit(id)
		if unit:
			found.append(unit)
	return found


## Leaves out walls that can't hurt anyone, unless [param walls] is set.
func find_building(owner_id: int, from: Vector3, radius: float, ignored: Dictionary[int, bool] = {},
		walls := false) -> Health:
	var best: Health = null
	var best_distance := radius
	for building in _buildings_near(from, radius):
		if not are_enemies(building.owner_id, owner_id) or ignored.has(building.entity_id):
			continue
		if (building.data.is_line() or building.data.is_stairs) and not walls and building.attacker.attack == null:
			continue
		var distance := building.distance_to(from)
		if distance <= best_distance:
			best = building.health
			best_distance = distance
	return best


## May contain the same one more than once, and some that are a little too far.
func _buildings_near(point: Vector3, radius: float) -> Array[Building]:
	if _building_grid_version != _game.entities.building_changes:
		_building_grid_version = _game.entities.building_changes
		_building_grid.clear()
		for building in _game.entities.all_buildings():
			if not building.data.capturable and not building.breached:
				for cell in _cells_in(building.footprint):
					_building_grid.get_or_add(cell, []).append(building)
	var found: Array[Building] = []
	for cell in _cells_in(Rect2(point.x, point.z, 0, 0).grow(radius)):
		if _building_grid.has(cell):
			found.append_array(_building_grid[cell])
	return found


func _cells_in(area: Rect2) -> Array[Vector2i]:
	var from := Vector2i((area.position / BUILDING_CELL).floor())
	var to := Vector2i((area.end / BUILDING_CELL).floor())
	var cells: Array[Vector2i] = []
	for y in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			cells.append(Vector2i(x, y))
	return cells


func hit(attack: AttackData, attacker_id: int, target: Health, multiplier: float) -> void:
	var squad := (target.entity as Unit).squad if target.entity is Unit else null
	var before := squad.alive if squad else 0
	var stood := not target.is_dead()
	var health_before := target.current
	var led: LedState = null
	if squad and attack.projectile_speed > 0.0 and is_on_wall(target.entity.global_position):
		multiplier *= 1.0 - cover_at(target.entity.global_position)
	if squad:
		var struck := target.entity as Unit
		multiplier *= 1.0 - struck.averted(attack.kind)
		if attack.kind == AttackData.Kind.ARROW and _is_behind_tower(struck):
			multiplier *= BEHIND_TOWER
		var striker := _game.entities.get_unit(attacker_id)
		squad.struck_from = striker.global_position if striker else Vector3.INF
		led = struck.led()
		if led and squad.struck < 0 and striker and attack.projectile_speed <= 0.0 and struck.riders() == 0:
			var closest := squad.closest_to(striker.global_position)
			squad.struck = closest if closest > 0 else -1 # Whoever stands in their way falls first.
		if striker:
			multiplier *= DigSystem.bane(striker, struck, attack.kind)
			if not led and not striker.led() and struck.data.attack != null: # Those who can't fight back go down quickly.
				multiplier *= battle_share(striker, struck, attack)
		if struck.hex:
			multiplier *= 1.0 + struck.hex.frailty
		var wear := attack.damage_against(target.armor) * multiplier * (CRUSHES_SHIELDS if attack.kind == AttackData.Kind.CRUSHING else SPLITS_SHIELDS if _splits_shields(striker) else 1.0)
		if led:
			var through := led.let_through(attack.kind, _game.entities.get_unit(attacker_id))
			multiplier *= through
			if led.warded:
				struck.batter_shields(wear * maxf(1.0 - through, 0.0), true)
		else:
			struck.batter_shields(wear, false)
	var harm := attack.damage_against(target.armor) * multiplier
	var on_mount := (target.entity as Unit).take_on_mount(harm) if squad else 0.0
	landed.emit(attack, target, target.aim_point())
	# With others around, part of it is meant for the captain alone.
	var aimed := (harm - on_mount) * AIMED if led and squad.alive > 1 else 0.0
	target.take_damage(harm - on_mount - aimed, attacker_id)
	var fell := aimed > 0.0 and not target.is_dead() and (target.entity as Unit).wound_captain(aimed)
	if aimed > 0.0 and squad.alive == 1 and not target.is_dead(): # Now all of it is theirs.
		target.restore(minf(target.current, target.maximum * maxf((target.entity as Unit).vigour, 0.05)))
		fell = false
	var attacker := _game.entities.get_unit(attacker_id)
	if led and (target.current < health_before or aimed > 0.0):
		captain_struck.emit(target.entity as Unit, attacker, (health_before - target.current) / target.maximum, led.warded)
	if fell:
		_game.burials.captain_fell(target.entity as Unit)
		(target.entity as Unit).lose_captain()
		captain_fell.emit(target.entity as Unit)
	if squad and not led:
		var struck_unit := target.entity as Unit
		if target.is_dead():
			struck_unit.nerve.fell()
		elif attacker:
			struck_unit.nerve.struck(before - squad.alive, ahead_of(struck_unit, attacker.global_position), share)
	if squad:
		if attacker and not by_companion and squad.struck >= 0 and squad.alive < before:
			captain_felled.emit(attacker, target.entity as Unit)
		squad.struck = -1
		squad.struck_mount = false
	harmed.emit(attacker, target, before - squad.alive if squad else 0)
	if stood and target.is_dead() and target.entity is Building:
		_plunder(target.entity as Building, attacker)
	if attacker == null:
		return
	if squad and attack.drain > 0.0 and attacker.can_heal() and not _game.outlaw.is_outlaw(attacker):
		attacker.health.heal(harm * attack.drain)
	if squad:
		_game.curses.on_blow(attacker, target.entity as Unit, harm - on_mount, before - squad.alive)
	if squad and attack.ensnares > 0.0:
		(target.entity as Unit).ensnare(attack.ensnares)
	attacker.squad.practise(attack.kind, share)
	if squad:
		_teach(attacker, squad.value_of(before - squad.alive))
	elif target.is_dead() and (target.entity as Building).data.cost:
		_teach(attacker, (target.entity as Building).data.cost.total() * Squad.BUILDING_EXPERIENCE)


## The same, by one soldier at another, [param who] of the squad that is the target, or below zero for nobody in particular.
## [param part] is how much of a whole squad's blow it is.
func hit_one(attack: AttackData, attacker_id: int, target: Health, multiplier: float, who: int, part: float) -> void:
	var unit := target.entity as Unit
	if unit and who >= 0 and not unit.led():
		unit.squad.struck = mini(who, unit.squad.alive - 1)
		unit.squad.struck_mount = unit.squad.is_mounted(unit.squad.struck) and randf() < Unit.MOUNT_SHARE
	share = part
	by_companion = true
	hit(attack, attacker_id, target, multiplier)
	by_companion = false
	share = 1.0


## Where a shot at that target goes, or at one of them.
static func _aim_at(target: Health, who: int) -> Vector3:
	var unit := target.entity as Unit
	if unit == null or who < 0 or unit.squad.size == 1:
		return target.aim_point()
	var at := unit.squad.stands_at(mini(who, maxi(unit.squad.alive - 1, 0)))
	return Vector3(at.x, at.y + target.aim_point().y - unit.global_position.y, at.z)


## What becomes of a blow of one squad at another: it counts for less than against buildings, so that fights last,
## a shield wall catches much of what comes from the front, and the flank and the back are open.
func battle_share(striker: Unit, struck: Unit, attack: AttackData) -> float:
	var share := SQUAD_HARM if attack.projectile_speed <= 0.0 else SQUAD_SHOT_HARM
	var drill := Drill.of(struck.shape)
	share *= drill.blows * Drill.of(striker.shape).strikes if attack.projectile_speed <= 0.0 else drill.shots
	if striker.fights_mounted() and attack.projectile_speed <= 0.0:
		share *= drill.horse
	if struck.fights_mounted() and attack.projectile_speed <= 0.0:
		share *= 2.0 - Drill.of(striker.shape).horse
	var ahead := ahead_of(struck, striker.global_position)
	if ahead >= FRONT:
		# Clubs, engines and spells go through.
		if struck.walled and struck.has_shield() and attack.kind not in [AttackData.Kind.CRUSHING, AttackData.Kind.MAGIC] and not attack.siege:
			share *= 1.0 - WALL_BLOCKS
	elif ahead <= BACK:
		share *= lerpf(1.0, FROM_BEHIND, drill.flanks)
	else:
		share *= lerpf(1.0, FLANKED, drill.flanks)
	return share


## How far in front of [param unit] that point is, from -1 right behind to 1 straight ahead.
static func ahead_of(unit: Unit, point: Vector3) -> float:
	var way := (point - unit.global_position) * Vector3(1, 0, 1)
	if way.length() < 0.01:
		return 1.0
	return (-unit.global_basis.z * Vector3(1, 0, 1)).normalized().dot(way.normalized())


## Everybody hostile within [param reach] of [param target] but itself takes a blow of [param rider] too.
func trample(rider: Unit, target: Health, reach: float, impact: float) -> void:
	for unit in units_near(target.entity.global_position, reach):
		if unit.health != target and are_enemies(unit.owner_id, rider.owner_id) and not unit.data.is_boat and not unit.braces():
			hit(rider.data.attack, rider.entity_id, unit.health, rider.attacker.damage_multiplier * impact)


func _splits_shields(striker: Unit) -> bool:
	if striker == null or striker.is_changed():
		return false
	var weapon := striker.led().weapon() if striker.led() else striker.data.weapon
	return Arms.model_of(weapon) in [&"axe", &"great_axe"] and _game.faction_of(striker.owner_id) != null and _game.faction_of(striker.owner_id).splits_shields


## Whether a siege tower or mantlet of theirs is close enough to hide behind.
func _is_behind_tower(unit: Unit) -> bool:
	return units_near(unit.global_position, TOWER_SHELTERS).any(func(u: Unit) -> bool:
		return u != unit and u.owner_id == unit.owner_id and u.data.shelters)


## Whoever leads them learns from it, too.
func _teach(attacker: Unit, worth: float) -> void:
	var led := attacker.led() != null
	attacker.squad.learn(worth * (CharacterSystem.DRILL if led and _game.characters.has(attacker.owner_id, CharacterSystem.Skill.DRILLMASTER) else 1.0))
	if led:
		_game.characters.earn(attacker.owner_id, worth)


## Some factions carry off what is left of a building that their units bring down.
func _plunder(building: Building, attacker: Unit) -> void:
	if attacker and building.data.villagers > 0 and building.is_complete() and building.owner_id != _game.neutral:
		_game.renown.add(attacker.owner_id, RenownSystem.Deed.BURNT_HOME)
	var faction := _game.faction_of(attacker.owner_id) if attacker else null
	if faction == null or faction.plunder <= 0.0 or not building.is_complete() or building.data.cost == null:
		return
	_game.economy.account(attacker.owner_id).refund(building.data.cost, faction.plunder)
	EventBus.tell(attacker.owner_id, "%s plundered" % building.data.display_name, EventBus.Weight.SMALL, &"plunder")


## Whether that is up on a rampart.
func is_on_wall(point: Vector3) -> bool:
	return rampart_below(point) != null


## The section someone at [param point] stands on. Null for those next to it, or in its gate.
func rampart_below(point: Vector3) -> Building:
	var rampart := _game.placement.rampart_at(point)
	return rampart if rampart and point.y > _game.terrain.height_at(point.x, point.z) - rampart.data.walkway / 2.0 else null


## Share of the damage by arrows averted there.
func cover_at(point: Vector3) -> float:
	var rampart := rampart_below(point)
	if rampart == null:
		return 0.0
	var fitting := rampart.upgrader.fitting()
	return maxf(COVER, fitting.cover + (GALLERY_COVER if rampart.row_length > 1 and fitting.cover > 0.0 else 0.0) if fitting else 0.0)


## What standing there adds to the reach of those who shoot.
func high_ground(point: Vector3) -> float:
	var rampart := rampart_below(point)
	if rampart == null:
		return 0.0
	var fitting := rampart.upgrader.fitting()
	return Attacker.HIGH_GROUND + (fitting.high_ground + (GALLERY_REACH if rampart.row_length > 1 and fitting.high_ground > 0.0 else 0.0) if fitting else 0.0)


## The nearest enemy unit that is at least so much lower than [param from], give or take a slope.
func find_below(owner_id: int, from: Vector3, radius: float, height: float) -> Health:
	var best: Health = null
	for unit in units_near(from, radius):
		if are_enemies(unit.owner_id, owner_id) and not unit.is_hidden() and is_noticed(unit, owner_id) and unit.global_position.y < from.y + height / 3.0 and unit.health.distance_to(from) <= radius:
			if best == null or unit.health.distance_to(from) < best.distance_to(from):
				best = unit.health
	return best


## Projectiles home in on their target, so a shot only misses if the target dies first.
func launch(attack: AttackData, attacker_id: int, owner_id: int, from: Vector3, target: Health, multiplier: float,
		splash := 0.0, who := -1, part := 1.0) -> void:
	var projectile := Projectile.new()
	projectile.who = who
	projectile.share = part
	projectile.multiplier = multiplier
	projectile.attack = attack
	projectile.splash = maxf(attack.splash, splash)
	projectile.count = VOLLEY if splash > attack.splash else 1
	projectile.attacker_id = attacker_id
	projectile.owner_id = owner_id
	projectile.target_id = target.entity_id
	projectile.from = from
	projectile.to = _aim_at(target, who)
	projectile.duration = maxf(from.distance_to(projectile.to) / attack.projectile_speed, 0.05)
	_projectiles.append(projectile)
	launched.emit(attack, from)


## A shot that flies where it was aimed and hits whatever is in the way.
func shoot(attack: AttackData, captain: Unit, from: Vector3, velocity: Vector3, multiplier: float) -> void:
	var projectile := Projectile.new()
	projectile.attack = attack
	projectile.multiplier = multiplier
	projectile.splash = attack.splash
	projectile.attacker_id = captain.entity_id
	projectile.owner_id = captain.owner_id
	projectile.from = from
	projectile.velocity = velocity
	projectile.duration = FLIGHT
	_projectiles.append(projectile)
	launched.emit(attack, from)


## The first hostile body that a blade from [param from] to [param to] touches: [unit, which soldier, which part, where], or
## nothing. Leaves out those in [param touched], by [method Swing.key].
func body_at(owner_id: int, from: Vector3, to: Vector3, thickness: float, touched: Dictionary[int, bool] = {}) -> Array:
	var found := []
	var closest := INF
	for unit in units_near((from + to) / 2.0, from.distance_to(to) / 2.0 + BODY_REACH):
		if not are_enemies(unit.owner_id, owner_id) or unit.data.is_boat:
			continue
		for i in unit.squad.alive:
			if touched.has(Swing.key(unit, i)):
				continue
			for box in HurtBoxes.of(unit, i):
				if box.distance_to(from, to) > thickness:
					continue
				var middle := (box.from + box.to) / 2.0
				var away := middle.distance_to(from)
				if away < closest and not (_game.terrain.is_indoors(from.x) and not _game.interiors.is_clear(from, middle)):
					closest = away
					found = [unit, i, box.part, Geometry3D.get_closest_point_to_segment(middle, from, to)]
	return found


## Which part of that soldier a line comes closest to.
func part_along(unit: Unit, index: int, from: Vector3, to: Vector3) -> HurtBoxes.Part:
	var part := HurtBoxes.Part.BODY
	var closest := INF
	for box in HurtBoxes.of(unit, index):
		var distance := box.distance_to(from, to)
		if distance < closest:
			closest = distance
			part = box.part
	return part


## The hostile building that [param point] is in, or null.
func building_at(owner_id: int, point: Vector3) -> Building:
	for building in _buildings_near(point, 0.1):
		if are_enemies(building.owner_id, owner_id) and building.distance_to(point) <= 0.1 and point.y < building.global_position.y + building.data.height:
			return building
	return null


## Whether the blade of somebody at [param from], who aimed that way, meets anyone of [param prey].
func blow_meets(from: Vector3, aim: Vector3, reach: float, prey: Unit) -> bool:
	for turn: float in [0.0, -0.2, 0.2, -0.4, 0.4]:
		var tip := from + aim.rotated(Vector3.UP, turn) * reach
		for i in prey.squad.alive:
			for box in HurtBoxes.of(prey, i):
				if box.distance_to(from, tip) <= Swing.THICKNESS:
					return true
	return false


## A blade or an arrow is about to hit that one there. Tells what that part of the body makes of it.
func strike_part(captain: Unit, unit: Unit, index: int, part: HurtBoxes.Part) -> float:
	unit.squad.struck = index
	unit.squad.struck_mount = part == HurtBoxes.Part.MOUNT
	captain_hit.emit(captain, unit.health, part == HurtBoxes.Part.HEAD)
	match part:
		HurtBoxes.Part.HEAD: return CLEAVES_HELMETS if unit.has_helmet() else CLEAVES_HEADS
		HurtBoxes.Part.LEGS: return AT_THE_LEGS
	return 1.0


## Moves on a shot that was aimed by hand. Returns whether it is over.
## A dagger in the back of that one: the end, but for lords and great beasts, who lose a good part of their health.
func assassinate(captain: Unit, unit: Unit, index: int, attack: AttackData) -> void:
	var squad := unit.squad
	var kills := not unit.data.is_lord and squad.wounds[index] <= GREAT
	var harm := squad.wounds[index] + 0.01 if kills else unit.health.maximum * MORTAL_WOUND
	squad.struck = index
	squad.struck_mount = false
	var softened := attack.damage_against(unit.health.armor) * (1.0 - unit.averted(attack.kind)) * (1.0 - unit.health.protection)
	hit(attack, captain.entity_id, unit.health, harm / maxf(softened, 0.01))
	assassinated.emit(captain, unit, kills)


func _fly(projectile: Projectile, delta: float) -> bool:
	var before := projectile.position_at(projectile.time)
	projectile.time += delta
	var after := projectile.position_at(projectile.time)
	var path := after - before
	var hits: Unit = null
	var who := -1
	var first := INF
	var part := HurtBoxes.Part.BODY
	for unit in units_near((before + after) / 2.0, path.length() / 2.0 + BODY_REACH):
		if not are_enemies(unit.owner_id, projectile.owner_id):
			continue
		for i in unit.squad.alive:
			var deepest := INF
			var entry := INF
			var grazed := HurtBoxes.Part.BODY
			for box in HurtBoxes.of(unit, i):
				var points := Geometry3D.get_closest_points_between_segments(before, after, box.from, box.to)
				var gap := points[0].distance_to(points[1]) - box.radius
				# Where it goes in deepest, for its size, or else heads would hide behind shoulders.
				if gap <= SHAFT and gap / box.radius < deepest:
					deepest = gap / box.radius
					entry = (points[0].distance_to(before) - box.radius) / maxf(path.length(), 0.001)
					grazed = box.part
			if entry < first:
				first = entry
				hits = unit
				who = i
				part = grazed
	projectile.to = after
	if hits:
		projectile.to = before + path * clampf(first, 0.0, 1.0)
		projectile.target_id = hits.entity_id
		hits.squad.struck = who
		hits.squad.struck_mount = part == HurtBoxes.Part.MOUNT
		var to_the_head := part == HurtBoxes.Part.HEAD
		var captain := _game.entities.get_unit(projectile.attacker_id)
		if captain:
			captain_hit.emit(captain, hits.health, to_the_head)
			contact.emit(captain, projectile.to, part)
		var harm := projectile.multiplier * (TO_THE_HEAD * (CharacterSystem.EYE if _game.characters.has(projectile.owner_id, CharacterSystem.Skill.HUNTERS_EYE) else 1.0) if to_the_head else 1.0)
		if to_the_head and not hits.has_helmet() and hits.data.max_health / hits.data.soldiers < THICK_SKULL:
			var least := hits.health.maximum / hits.squad.alive + 0.01
			var softened := projectile.attack.damage_against(hits.health.armor) * (1.0 - hits.averted(projectile.attack.kind))
			harm = maxf(harm, least / maxf(softened, 0.01))
		hit(projectile.attack, projectile.attacker_id, hits.health, harm)
		_splash(projectile)
		return true
	for building in _buildings_near(after, 0.1):
		if (are_enemies(building.owner_id, projectile.owner_id) and building.distance_to(after) <= 0.1
				and after.y < building.global_position.y + building.data.height):
			projectile.target_id = building.entity_id
			hit(projectile.attack, projectile.attacker_id, building.health, projectile.multiplier)
			_splash(projectile)
			_stick(projectile, before, after)
			_lands(projectile, after)
			return true
	var ground := _game.terrain.height_at(after.x, after.z)
	if after.y <= ground or (_game.terrain.is_indoors(after.x) and not _game.interiors.is_clear(before, after)):
		_splash(projectile)
		if after.y <= ground and before.y > ground:
			after = before.lerp(after, (before.y - ground) / (before.y - after.y))
		_stick(projectile, before, after)
		_lands(projectile, after)
		return true
	return projectile.time >= projectile.duration


## Leaves an arrow where it struck, head first, as it flew.
func _stick(projectile: Projectile, before: Vector3, after: Vector3) -> void:
	if projectile.attack.kind != AttackData.Kind.ARROW or projectile.attack.pours or (after - before).length() < 0.001:
		return
	var way := (after - before).normalized()
	if absf(way.y) > 0.99:
		way = (way + Vector3(0.01, 0, 0)).normalized()
	var lies := Transform3D(Basis.looking_at(way).scaled(Vector3.ONE * projectile.attack.projectile_scale), after - way * (ARROW_LENGTH / 2.0 * projectile.attack.projectile_scale - STUCK_DEPTH))
	_stuck.append([lies, STUCK_TIME])
	if _stuck.size() > MOST_STUCK:
		_stuck.pop_front()


## Where a shot of a captain's ends in a wall or the ground, for the grit it throws up; see [Impacts].
func _lands(projectile: Projectile, at: Vector3) -> void:
	var captain := _game.entities.get_unit(projectile.attacker_id)
	if captain and projectile.attack.kind != AttackData.Kind.MAGIC:
		contact.emit(captain, at, HurtBoxes.Part.BODY)


## How many arrows stick somewhere now.
func stuck_count() -> int:
	return _stuck.size()


## Carries out a spell at [param at].
func cast(caster: Unit, ability: Ability, at: Vector3, share := 1.0) -> void:
	var power := caster.spell_power() * share
	if ability.leaps:
		caster.leap(_game.navigation.closest_point(at))
	if ability.strike and ability.strike.projectile_speed > 0.0:
		for i in ability.shots:
			_launch_at(ability, i, caster, at, power)
	elif ability.strike:
		var targets: Dictionary[Health, bool] = {}
		for unit in units_near(at, ability.radius):
			targets[unit.health] = true
		for building in _buildings_near(at, ability.radius):
			targets[building.health] = true
		for target in targets:
			if are_enemies(target.owner_id, caster.owner_id) and target.distance_to(at) <= ability.radius:
				hit(ability.strike, caster.entity_id, target, power)
	if ability.hex:
		for unit in units_near(at, ability.radius):
			if are_enemies(unit.owner_id, caster.owner_id):
				unit.lay_hex(ability.hex, caster.entity_id)
	if ability.heal > 0.0:
		for unit in units_near(at, ability.radius):
			if unit.owner_id == caster.owner_id and not unit.data.is_machine() and unit.can_heal():
				unit.health.heal(unit.health.maximum * ability.heal * power)
	for i in ability.summon_count:
		var beside := at + Vector3.BACK.rotated(Vector3.UP, TAU * i / ability.summon_count) * 2.5
		var helper := _game.entities.spawn_unit(ability.summons, caster.owner_id, _game.navigation.closest_point(beside))
		helper.stance = Unit.Stance.AGGRESSIVE
	spell_cast.emit(ability, at)


## One of the shots of a spell. They land evenly spread, the first in the middle.
func _launch_at(ability: Ability, index: int, caster: Unit, at: Vector3, power: float) -> void:
	var offset := Vector3.FORWARD.rotated(Vector3.UP, index * 2.4) * sqrt(float(index) / ability.shots) * ability.radius
	var projectile := Projectile.new()
	projectile.attack = ability.strike
	projectile.multiplier = power
	projectile.splash = ability.strike.splash
	projectile.attacker_id = caster.entity_id
	projectile.owner_id = caster.owner_id
	projectile.from = caster.global_position + Vector3.UP * caster.attacker.muzzle_height
	projectile.to = at + offset
	projectile.duration = maxf(projectile.from.distance_to(projectile.to) / ability.strike.projectile_speed, 0.05) + index * SHOT_DELAY
	_projectiles.append(projectile)
	launched.emit(ability.strike, projectile.from)


func _splash(projectile: Projectile) -> void:
	var radius := projectile.splash
	if radius <= 0.0:
		return
	if projectile.attack.kind == AttackData.Kind.CRUSHING and not projectile.attack.pours:
		_game.forest.blast(projectile.to, radius)
		blasted.emit(projectile.to, radius, projectile.owner_id)
	var targets: Dictionary[Health, bool] = {}
	for unit in units_near(projectile.to, radius):
		targets[unit.health] = true
	if not projectile.attack.pours:
		for building in _buildings_near(projectile.to, radius):
			targets[building.health] = true
	for target in targets:
		if (are_enemies(target.owner_id, projectile.owner_id) and target.entity_id != projectile.target_id
				and target.distance_to(projectile.to) <= radius
				and not (projectile.attack.pours and is_on_wall(target.entity.global_position))):
			hit(projectile.attack, projectile.attacker_id, target, projectile.multiplier * 0.5)


## Everything there that is hostile to that player, the less the further away.
func explode(attack: AttackData, at: Vector3, radius: float, owner_id: int, attacker_id := 0) -> void:
	_game.forest.blast(at, radius)
	blasted.emit(at, radius, owner_id)
	var targets: Array[Health] = []
	for unit in units_near(at, radius):
		targets.append(unit.health)
	for building in _buildings_near(at, radius):
		targets.append(building.health)
	for target in targets:
		var away := target.distance_to(at)
		if are_enemies(target.owner_id, owner_id) and away <= radius and not target.is_dead():
			hit(attack, attacker_id, target, 1.0 if target.entity is Building else lerpf(1.0, 0.5, away / radius))


func _physics_process(delta: float) -> void:
	if Engine.get_physics_frames() % GRID_INTERVAL == 0:
		_grid.rebuild(_game.entities.awake_units())
	var flying: Array[Projectile] = []
	for projectile in _projectiles:
		if projectile.is_free():
			if not _fly(projectile, delta):
				flying.append(projectile)
			continue
		var target := _game.entities.get_health(projectile.target_id)
		if target:
			projectile.to = _aim_at(target, projectile.who)
		projectile.time += delta
		if projectile.time < projectile.duration:
			flying.append(projectile)
		elif target:
			hit_one(projectile.attack, projectile.attacker_id, target, projectile.multiplier, projectile.who, projectile.share)
			_splash(projectile)
		else:
			_splash(projectile)
	_projectiles = flying
	for each in _stuck.duplicate():
		each[1] -= delta
		if each[1] <= 0.0:
			_stuck.erase(each)


## Spells in the air, which [SpellEffects] draws rather than this. Only to look at.
func spells_in_flight() -> Array[Projectile]:
	return _projectiles.filter(func(projectile: Projectile) -> bool: return projectile.attack.kind == AttackData.Kind.MAGIC)


func _process(_delta: float) -> void:
	var ahead := Engine.get_physics_interpolation_fraction() / Engine.physics_ticks_per_second
	var count := 0
	for projectile in _projectiles:
		if projectile.attack.kind == AttackData.Kind.MAGIC:
			continue
		var at := projectile.position_at(projectile.time + ahead)
		if not _game.fog.can_see(Match.LOCAL_PLAYER, at):
			continue
		var direction := projectile.position_at(projectile.time + ahead + 0.02) - at
		var facing := Basis.IDENTITY
		if direction.length() > 0.001 and absf(direction.normalized().y) < 0.99:
			facing = Basis.looking_at(direction)
		facing = facing.scaled(Vector3.ONE * projectile.attack.projectile_scale)
		for i in mini(projectile.count, MAX_PROJECTILES - count):
			var aside := Vector3(sin(i * 2.4), sin(i * 4.1) * 0.4, cos(i * 2.4)) * VOLLEY_SPREAD if i > 0 else Vector3.ZERO
			multimesh.set_instance_transform(count, Transform3D(facing, at + aside))
			count += 1
	for each in _stuck:
		if count >= MAX_PROJECTILES:
			break
		var lies: Transform3D = each[0]
		if _game.fog.can_see(Match.LOCAL_PLAYER, lies.origin):
			multimesh.set_instance_transform(count, lies)
			count += 1
	multimesh.visible_instance_count = count
