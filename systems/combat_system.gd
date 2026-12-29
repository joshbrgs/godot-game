class_name CombatSystem
extends MultiMeshInstance3D
## Target search, damage, and projectiles. All projectiles are drawn as one multimesh.

## A shot was fired from there.
signal launched(attack: AttackData, at: Vector3)
## A blow or a shot hit.
signal landed(attack: AttackData, target: Health, at: Vector3)
signal ability_used(unit: Unit, ability: Ability)
signal spell_cast(ability: Ability, at: Vector3)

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
	var time := 0.0

	func position_at(at_time: float) -> Vector3:
		var t := clampf(at_time / duration, 0.0, 1.0)
		return from.lerp(to, t) + Vector3.UP * sin(t * PI) * from.distance_to(to) * ARC


var _game: Match
var _grid := SpatialGrid.new()
## Buildings that can be attacked, by every square they touch.
var _building_grid: Dictionary[Vector2i, Array] = {}
var _building_grid_version := -1
var _projectiles: Array[Projectile] = []


func setup(game: Match) -> void:
	_game = game
	multimesh.instance_count = MAX_PROJECTILES
	multimesh.visible_instance_count = 0
	custom_aabb = AABB(Vector3(-0.5, 0, -0.5) * game.terrain.size + Vector3.DOWN * 10,
			Vector3(game.terrain.size, 60, game.terrain.size))


## Nearest enemy within [param radius]. Units come before buildings, since they fight back. Leaves out boats
## unless [param boats] is set.
func find_target(owner_id: int, from: Vector3, radius: float, ignored: Dictionary[int, bool] = {}, boats := true) -> Health:
	var best: Health = null
	var best_distance := radius
	for id in _grid.query(from, radius):
		var unit := _game.entities.get_unit(id)
		if unit == null or unit.owner_id == owner_id or unit.is_hidden() or ignored.has(id) or (unit.data.is_boat and not boats):
			continue
		var distance := unit.health.distance_to(from)
		if distance <= best_distance:
			best = unit.health
			best_distance = distance
	return best if best else find_building(owner_id, from, radius, ignored)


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
		if building.owner_id == owner_id or ignored.has(building.entity_id):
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
	if squad and attack.projectile_speed > 0.0 and is_on_wall(target.entity.global_position):
		multiplier *= 1.0 - cover_at(target.entity.global_position)
	if squad:
		multiplier *= 1.0 - (target.entity as Unit).averted(attack.kind)
	landed.emit(attack, target, target.aim_point())
	target.take_damage(attack.damage_against(target.armor) * multiplier, attacker_id)
	var attacker := _game.entities.get_unit(attacker_id)
	if stood and target.is_dead() and target.entity is Building:
		_plunder(target.entity as Building, attacker)
	if attacker == null:
		return
	if squad and attack.drain > 0.0:
		attacker.health.heal(attack.damage_against(target.armor) * multiplier * attack.drain)
	attacker.squad.practise(attack.kind)
	if squad:
		attacker.squad.learn(squad.value_of(before - squad.alive))
	elif target.is_dead():
		attacker.squad.learn((target.entity as Building).data.cost.total() * Squad.BUILDING_EXPERIENCE)


## Some factions carry off what is left of a building that their units bring down.
func _plunder(building: Building, attacker: Unit) -> void:
	var faction := _game.faction_of(attacker.owner_id) if attacker else null
	if faction == null or faction.plunder <= 0.0 or not building.is_complete() or building.data.cost == null:
		return
	_game.economy.account(attacker.owner_id).refund(building.data.cost, faction.plunder)
	EventBus.notice.emit(attacker.owner_id, "%s plundered" % building.data.display_name)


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
	return maxf(COVER, fitting.cover if fitting else 0.0)


## What standing there adds to the reach of those who shoot.
func high_ground(point: Vector3) -> float:
	var rampart := rampart_below(point)
	if rampart == null:
		return 0.0
	var fitting := rampart.upgrader.fitting()
	return Attacker.HIGH_GROUND + (fitting.high_ground if fitting else 0.0)


## The nearest enemy unit that is at least so much lower than [param from], give or take a slope.
func find_below(owner_id: int, from: Vector3, radius: float, height: float) -> Health:
	var best: Health = null
	for unit in units_near(from, radius):
		if unit.owner_id != owner_id and not unit.is_hidden() and unit.global_position.y < from.y + height / 3.0 and unit.health.distance_to(from) <= radius:
			if best == null or unit.health.distance_to(from) < best.distance_to(from):
				best = unit.health
	return best


## Projectiles home in on their target, so a shot only misses if the target dies first.
func launch(attack: AttackData, attacker_id: int, owner_id: int, from: Vector3, target: Health, multiplier: float,
		splash := 0.0) -> void:
	var projectile := Projectile.new()
	projectile.multiplier = multiplier
	projectile.attack = attack
	projectile.splash = maxf(attack.splash, splash)
	projectile.count = VOLLEY if splash > attack.splash else 1
	projectile.attacker_id = attacker_id
	projectile.owner_id = owner_id
	projectile.target_id = target.entity_id
	projectile.from = from
	projectile.to = target.aim_point()
	projectile.duration = maxf(from.distance_to(projectile.to) / attack.projectile_speed, 0.05)
	_projectiles.append(projectile)
	launched.emit(attack, from)


## Carries out a spell at [param at].
func cast(caster: Unit, ability: Ability, at: Vector3) -> void:
	var power := caster.spell_power()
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
			if target.owner_id != caster.owner_id and target.distance_to(at) <= ability.radius:
				hit(ability.strike, caster.entity_id, target, power)
	if ability.heal > 0.0:
		for unit in units_near(at, ability.radius):
			if unit.owner_id == caster.owner_id and not unit.data.is_machine():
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
	var targets: Dictionary[Health, bool] = {}
	for unit in units_near(projectile.to, radius):
		targets[unit.health] = true
	if not projectile.attack.pours:
		for building in _buildings_near(projectile.to, radius):
			targets[building.health] = true
	for target in targets:
		if (target.owner_id != projectile.owner_id and target.entity_id != projectile.target_id
				and target.distance_to(projectile.to) <= radius
				and not (projectile.attack.pours and is_on_wall(target.entity.global_position))):
			hit(projectile.attack, projectile.attacker_id, target, projectile.multiplier * 0.5)


func _physics_process(delta: float) -> void:
	if Engine.get_physics_frames() % GRID_INTERVAL == 0:
		_grid.rebuild(_game.entities.awake_units())
	var flying: Array[Projectile] = []
	for projectile in _projectiles:
		var target := _game.entities.get_health(projectile.target_id)
		if target:
			projectile.to = target.aim_point()
		projectile.time += delta
		if projectile.time < projectile.duration:
			flying.append(projectile)
		elif target:
			hit(projectile.attack, projectile.attacker_id, target, projectile.multiplier)
			_splash(projectile)
		else:
			_splash(projectile)
	_projectiles = flying


func _process(_delta: float) -> void:
	var ahead := Engine.get_physics_interpolation_fraction() / Engine.physics_ticks_per_second
	var count := 0
	for projectile in _projectiles:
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
	multimesh.visible_instance_count = count
