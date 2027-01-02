class_name Building
extends StaticBody3D
## A placed building. It reserves its cells immediately, but only blocks movement
## once a builder starts work, so distant sites can't be used as instant walls.

signal construction_started
signal completed

## Gap between footprint edge and visible walls.
const MARGIN := 0.2
const FOUNDATION_DEPTH := 3.0
## Where the top of the foundation is under a gateway: just below the floor of the way through.
const GATEWAY_FOUNDATION := -0.03
## How much higher weapons on top of a wall are.
const FITTING_HEIGHT := 2.2
## Share of full health a site has before any work is done; the rest comes with progress.
const SITE_HEALTH := 0.1
## How close to it a crew must be.
const CREW_REACH := 3.5
## How far along stairs one is up. The rest is the landing.
const STAIRS_TOP := 0.75
## Repairs take this much longer than building did, and cost this share of the price.
const REPAIR_TIME := 1.5
const REPAIR_COST := 0.35

var data: BuildingData
var entity_id: int
var owner_id: int
## Occupied cells of the build grid.
var cells: Rect2i
## Quarter turns from how its model was made.
var turns := 0
## Footprint on the world XZ plane.
var footprint: Rect2

## Villagers living here. Part of one is on the way.
var residents := 0.0
## How good its place is for what it earns, from 0 to 1. Found out once it is finished.
var richness := 1.0
## Match time at which it last took damage.
var last_hurt := -INF
## Beaten, while its lord still fights for it. Nothing in it works. See [LordSystem].
var breached := false

## How many caravans it is being founded with, and how many of those aren't there yet.
var founders := 0
var awaits := 0

## For stairs: which way they go up.
var facing := Vector2i.ZERO
## The last captain to use its weapon himself; see [ManCommand].
var gunner_id := 0
## For stairs, where the rampart is that they run along.
var _wall_side := Vector2i.ZERO

var _work := 0.0
var _target_id := 0
var _in_view := true
## How much of it stands as it looks now, from 0 to 1, and which tier that is.
var _shown := 0.0
var _shown_tier := 1
## The tower or gate it is shown with, if any.
var _shown_fitting := &""
var _entities: Entities
var _research: ResearchSystem
## What its gate does, if it has one. A guarded one opens by itself for its owner's units.
enum Gate { GUARDED, OPEN, BARRED }
const GATE_NAMES: PackedStringArray = ["opens only for your own", "stands open to everybody", "is barred, even to your own"]
## Its owner's units this close make a guarded gate open, and seconds that takes.
const GATE_REACH := 4.5
const GATE_TIME := 0.9
## How far the leaves swing, in degrees, and how much of the way through the towers on both sides take.
const GATE_SWING := 96.0
const GATE_POSTS := 0.55
## Most sections that count as one.
const WIDEST := 3
var gate := Gate.GUARDED
## For an earthwork: how high the ground will be.
var earth_to := 0.0
## How far the doors are up, from 0 to 1. Only for looks.
var _raised := 0.0
var _is_wanted_open := false
## Both leaves of the gate. In a wide one, only its first section has them.
var _leaves: Array[MeshInstance3D] = []
## Sections with the same on them along the wall count as one: how many that are, and which of them this is.
var row_length := 1
var _row_index := 0

var _economy: EconomySystem
var _navigation: NavigationSystem
var _placement: PlacementSystem
var _terrain: Terrain
var _combat: CombatSystem
## Null if the owner has none.
var _faction: Faction

@onready var health: Health = $Health
@onready var attacker: Attacker = $Attacker
@onready var producer: Producer = $Producer
@onready var upgrader: Upgrader = $Upgrader
@onready var garrison: Garrison = $Garrison
@onready var selectable: Selectable = $Selectable
@onready var fire: Fire = $Fire
@onready var _body: MeshInstance3D = $Body
@onready var _health_bar: Node3D = $HealthBar
@onready var _foundation: MeshInstance3D = $Foundation
@onready var _fitting: MeshInstance3D = $Fitting
var _fitting_effects := FittingEffects.new()
@onready var _shape: CollisionShape3D = $CollisionShape3D


## Call after adding to the tree.
func setup(game: Match, p_data: BuildingData, p_entity_id: int, p_owner_id: int, p_cells: Rect2i,
		p_turns := 0) -> void:
	data = p_data
	entity_id = p_entity_id
	owner_id = p_owner_id
	cells = p_cells
	turns = p_turns
	footprint = game.placement.cells_to_world(cells)
	var center := footprint.get_center()
	global_position = Vector3(center.x, Terrain.DECK_LEVEL if data.is_bridge else game.terrain.height_range(footprint).y, center.y)

	if data.is_stairs:
		facing = game.placement.stairs_facing(cells, owner_id, turns >= 2)
	_placement = game.placement
	_terrain = game.terrain
	_combat = game.combat
	_faction = game.faction_of(owner_id)

	# Sections of wall join up.
	var margin := 0.0 if data.is_line() or data.is_stairs else MARGIN
	var size := Vector3(footprint.size.x - margin * 2, data.height, footprint.size.y - margin * 2)
	_body.material_override = game.get_player_material(owner_id)
	# Hides the gap to the ground on uneven terrain.
	var base := BoxMesh.new()
	base.size = Vector3(footprint.size.x, FOUNDATION_DEPTH, footprint.size.y)
	_foundation.mesh = base
	_foundation.visible = not (data.is_road or data.is_earthwork or data.is_bridge or data.is_stairs or data.is_for_soldiers() or data.is_cemetery)
	_fitting.material_override = _body.material_override
	_fitting.add_child(_fitting_effects)
	_foundation.position.y = 0.1 - FOUNDATION_DEPTH / 2
	var box := BoxShape3D.new()
	box.size = size
	_shape.shape = box
	_shape.position.y = data.height / 2
	selectable.setup(self, entity_id, owner_id, data.id, footprint.size.length() / 2)
	health.setup(self, entity_id, owner_id, data.max_health, AttackData.Armor.BUILDING, 0.0, data.height / 2)
	attacker.setup(game.combat, self, entity_id, owner_id, data.attack, 0.0, data.height)
	($HealthBar as HealthBar).setup(health, selectable, data.height + 0.8, footprint.size.x)
	_entities = game.entities
	_research = game.research
	garrison.setup(game, self)
	fire.setup(self, _body)
	upgrader.setup(data)
	upgrader.upgraded.connect(_on_upgraded)
	_economy = game.economy
	_navigation = game.navigation
	health.damaged.connect(func(_attacker_id: int) -> void: last_hurt = game.time_played)
	health.gave_in.connect(func(attacker_id: int) -> void: game.lords.breach(self, attacker_id))
	refresh_stats()
	health.current = health.maximum * SITE_HEALTH
	producer.setup(game, self)
	set_physics_process(false) # Until it is complete and can shoot.
	set_process(false)
	_update_body()


func _physics_process(delta: float) -> void:
	if breached:
		return
	if not is_complete(): # The people of the caravans build it.
		add_work(delta)
		return
	var gunner := _entities.get_unit(gunner_id)
	if gunner and gunner.led() and gunner.led().post_id == entity_id:
		return # Aims it himself.
	var target := _entities.get_health(_target_id)
	if target and attacker.in_range(target):
		if attacker.cooldown_left <= 0.0 and not _load():
			_target_id = 0
			return
		attacker.strike(target)
		_fitting_effects.strike()
		if attacker.attack.pours:
			_target_id = 0 # Whoever is closest next time.
	elif attacker.may_search():
		target = attacker.find_target(attacker.reach)
		_target_id = target.entity_id if target else 0


## Gets the next shot ready. False without a crew or anything to shoot with.
func _load() -> bool:
	if not is_manned():
		return false
	var account := _economy.account(owner_id)
	if account.wood < attacker.attack.wood:
		return false
	account.wood -= attacker.attack.wood
	return true


## False when what is on this section needs a crew that isn't there.
func is_manned() -> bool:
	var fitting := upgrader.fitting()
	return fitting == null or not fitting.needs_crew or _combat.units_near(global_position, CREW_REACH).any(func(unit: Unit) -> bool:
		return unit.owner_id == owner_id and not unit.data.is_machine() and _combat.is_on_wall(unit.global_position))


func _turn_of_body() -> float:
	if data.is_shore:
		return shore_turn(_placement.way_to_water(cells))
	return PI / 2.0 * turns


## The way its door faces: models are made with it on +z.
func front() -> Vector3:
	return Vector3.BACK.rotated(Vector3.UP, _turn_of_body())


## Where nobody can walk once it is finished: all of it, but for the front of those that are open there.
func blocked() -> Rect2:
	var out := front() * data.open_front
	var area := footprint
	if data.open_front > 0.0:
		area.size -= Vector2(absf(out.x), absf(out.z))
		area.position += Vector2(maxf(-out.x, 0.0), maxf(-out.z, 0.0))
	return area


## Just outside its door, [param gap] from the walls.
func door(gap: float) -> Vector3:
	return approach_point(global_position + front() * 20.0, gap)


## Only for those that take up as much room either way.
func turn_to(value: int) -> void:
	turns = value % 4
	_body.rotation.y = _turn_of_body()
	_entities.update_joints(self) if data.row_models else _update_body()


## Call when the owner's research or this building's tier changes.
func refresh_stats() -> void:
	var tier_bonus := 1.0
	for tier in upgrader.reached():
		tier_bonus += tier.health_bonus
	tier_bonus *= _lord_bonus(Garrison.Talent.DEFENCE)
	health.set_maximum(data.max_health * tier_bonus * _multiplier(TechEffect.Stat.HEALTH))
	var reached := upgrader.reached()
	health.armor = AttackData.Armor.STONE if reached and reached[-1].stone or data.walkway > 0.0 else AttackData.Armor.BUILDING
	health.stands = data.is_base and not garrison.lord.is_empty()
	attacker.attack = upgrader.attack()
	attacker.muzzle_height = data.height + (FITTING_HEIGHT if upgrader.fitting() else 0.0)
	_update_gate()
	if attacker.attack:
		attacker.set_physics_process(true)
		set_physics_process(is_complete())
		attacker.reach = attacker.attack.reach * _multiplier(TechEffect.Stat.REACH)
		attacker.damage_multiplier = _multiplier(TechEffect.Stat.DAMAGE)
	_update_body()


## Its name at the current tier.
func title() -> String:
	var reached := upgrader.reached()
	var name_now := reached[-1].display_name if reached else data.display_name
	if row_length > 1 and data.row_names:
		name_now = data.row_names[row_length - 2]
	if data.is_base and _faction and _faction.keep_name:
		name_now = "%s, %s" % [_faction.keep_name, name_now] if reached else _faction.keep_name
	var fitting := upgrader.fitting()
	return "%s, %s" % [name_now, fitting.row_name if row_length > 1 else fitting.display_name] if fitting else name_now


## Units that can be trained at the current tier.
func trainable() -> Array[UnitData]:
	if not is_ruled():
		return []
	var units := data.trains.duplicate()
	units.append_array(_research.taught_units(owner_id, data.id))
	for tier in upgrader.reached():
		units.append_array(tier.trains)
	if _faction:
		units.assign(units.map(_faction.own))
	return units


## Homes make room for as many units as they have villagers.
func housing() -> int:
	if data.villagers > 0:
		return roundi(villagers() * (1.0 + (_faction.brood if _faction else 0.0)))
	if needs_lord():
		return 0
	var total := data.housing
	for tier in upgrader.reached():
		total += tier.housing
	return total


func villagers() -> int:
	return int(residents)


## Most villagers it can take as things are. Those of a burning home flee.
func room() -> int:
	if data.villagers == 0 or not is_complete():
		return 0
	var total := data.villagers + (row_length - 1 if data.row_models else 0)
	for tier in upgrader.reached():
		total += tier.housing
	return ceili(total * health.fraction())


## How far from its middle other buildings may be placed. Zero unless it is a keep or a village hall.
func build_radius() -> float:
	var total := data.build_radius
	for tier in upgrader.reached():
		total += tier.build_radius
	return total * (1.0 + upgrader.bonus(TechEffect.Stat.BUILD_RADIUS) + Garrison.LORD_LAND * garrison.points(Garrison.Talent.STEWARDSHIP))


func train_speed() -> float:
	return _lord_bonus(Garrison.Talent.TRAINING) * _multiplier(TechEffect.Stat.TRAIN_SPEED)


## A finished keep is of no use until someone rules it.
func needs_lord() -> bool:
	return data.is_base and is_complete() and garrison.lord.is_empty()


## Whether anyone can use it. Always true for what needs no lord.
func is_ruled() -> bool:
	return not breached and not needs_lord()


## Only for [LordSystem].
func set_breached(value: bool) -> void:
	breached = value
	health.sealed = value
	_entities.building_changes += 1 # Nobody attacks it any more, or again.
	producer.refresh()
	fire.refresh()


func _lord_bonus(talent: Garrison.Talent) -> float:
	return 1.0 + Garrison.LORD_BONUS * garrison.points(talent)


## [param progress_made] goes from 0 to 1; 0 hides it.
func show_capture(progress_made: float) -> void:
	($HealthBar as HealthBar).show_progress(progress_made)


## What tiers and research multiply the income by.
func income_multiplier() -> float:
	var total := 1.0
	for tier in upgrader.reached():
		total += tier.income_bonus
	return total * _multiplier(TechEffect.Stat.INCOME) * _lord_bonus(Garrison.Talent.STEWARDSHIP)


func is_started() -> bool:
	return _work > 0.0


## Whether anything of it stands.
func has_begun() -> bool:
	return _shown > 0.1


func _parts() -> Array[MeshInstance3D]:
	var parts: Array[MeshInstance3D] = [_body, _fitting]
	parts.append_array(_leaves)
	return parts


func visible_parts() -> Array[MeshInstance3D]:
	return _parts().filter(func(part: MeshInstance3D) -> bool: return part.visible and part.mesh != null)


## What it looks like right now, on its own.
func likeness() -> Node3D:
	var whole := Node3D.new()
	for part: MeshInstance3D in _parts():
		if part.visible and part.mesh:
			var copy := MeshInstance3D.new()
			copy.mesh = part.mesh
			copy.material_override = part.material_override
			copy.transform = part.transform
			whole.add_child(copy)
	return whole


func is_complete() -> bool:
	return _work >= data.build_time


func progress() -> float:
	return clampf(_work / data.build_time, 0.0, 1.0)


## Nothing happens there until so many caravans have come.
func found(caravans: int) -> void:
	founders = caravans
	awaits = caravans


## Call when one of them arrives.
func take_caravan() -> void:
	awaits -= 1
	set_physics_process(awaits == 0)


func add_work(seconds: float) -> void:
	if is_complete() or awaits > 0:
		return
	var was_started := is_started()
	_work += seconds
	health.heal(seconds / data.build_time * health.maximum * (1.0 - SITE_HEALTH))
	_update_body()
	if not was_started:
		construction_started.emit()
	if is_complete():
		fire.refresh()
		var led := founders > 0
		founders = 0
		richness = _economy.richness_at(data, footprint)
		set_physics_process(attacker.attack != null)
		completed.emit()
		if needs_lord() and led and _placement.keeps_of(owner_id).filter(func(b: Building) -> bool: return b != self and b.is_ruled()).is_empty():
			garrison.appoint(0) # Whoever led the settlers here.
		elif needs_lord():
			EventBus.tell(owner_id, "The keep stands empty: send a unit to become its lord")


func needs_repair() -> bool:
	return is_complete() and not data.capturable and not breached and health.current < health.maximum - 0.5


## Returns false when the owner can't pay for it.
func repair(seconds: float) -> bool:
	var share := minf(seconds / (data.build_time * REPAIR_TIME), 1.0 - health.fraction())
	var account := _economy.account(owner_id)
	var gold := data.cost.gold
	var wood := data.cost.wood
	for tier in upgrader.reached():
		gold += tier.cost.gold
		wood += tier.cost.wood
	if account.gold < gold * REPAIR_COST * share or account.wood < wood * REPAIR_COST * share:
		return false
	account.gold -= gold * REPAIR_COST * share
	account.wood -= wood * REPAIR_COST * share
	health.heal(share * health.maximum)
	return true


## False while the local player only remembers this building: it then keeps looking the
## way it did when last seen.
func is_in_view() -> bool:
	return _in_view


func set_in_view(in_view: bool) -> void:
	var changed := in_view != _in_view
	_in_view = in_view
	if changed:
		_update_body()
		fire.refresh()
		if not in_view:
			_health_bar.position.y = -100.0


## A copy of how it looks now, without any behaviour.
func create_ghost() -> Node3D:
	var ghost := Node3D.new()
	for part: MeshInstance3D in [_foundation] + _parts():
		if not part.visible:
			continue
		var copy := MeshInstance3D.new()
		copy.mesh = part.mesh
		copy.material_override = part.material_override
		copy.transform = part.transform
		ghost.add_child(copy)
	return ghost


func save_state() -> Dictionary:
	return {
		id = entity_id,
		type = data.id,
		owner = owner_id,
		cell = cells.position,
		turns = turns,
		work = _work,
		residents = residents,
		breached = breached,
		founders = founders,
		awaits = awaits,
		richness = richness,
		facing = facing,
		gate = gate,
		earth_to = earth_to,
		garrison = garrison.save_state(),
		health = health.current,
		cooldown = attacker.cooldown_left,
		shown = _shown,
		shown_tier = _shown_tier,
		shown_fitting = _shown_fitting,
		upgrader = upgrader.save_state(),
		producer = producer.save_state(),
	}


func load_state(state: Dictionary) -> void:
	garrison.load_state(state.garrison)
	facing = state.facing
	gate = state.get("gate", Gate.GUARDED)
	earth_to = state.get("earth_to", 0.0)
	if state.work > 0.0:
		add_work(state.work)
	founders = state.get("founders", 0)
	awaits = state.get("awaits", 0)
	if founders > 0 and awaits == 0 and not is_complete():
		set_physics_process(true)
	upgrader.load_state(state.upgrader, _research)
	refresh_stats()
	if data.is_wall or data.row_models:
		_entities.update_joints(self)
	producer.refresh()
	producer.load_state(state.producer)
	health.restore(state.health)
	if state.get("breached", false):
		set_breached(true)
	residents = state.residents
	richness = state.richness
	_economy.refresh_income()
	attacker.cooldown_left = state.cooldown
	if not _in_view:
		# As the local player last saw it.
		_show(state.shown, state.shown_tier, state.shown_fitting)


## Distance from the footprint edge; zero inside.
func distance_to(point: Vector3) -> float:
	var flat := Vector2(point.x, point.z)
	return flat.distance_to(flat.clamp(footprint.position, footprint.end))


## The spot nearest to [param from] that is [param gap] metres outside the footprint.
func approach_point(from: Vector3, gap: float) -> Vector3:
	var area := footprint.grow(gap)
	var point := Vector2(from.x, from.z)
	if area.has_point(point):
		var to_left := point.x - area.position.x
		var to_right := area.end.x - point.x
		var to_top := point.y - area.position.y
		var to_bottom := area.end.y - point.y
		var nearest := minf(minf(to_left, to_right), minf(to_top, to_bottom))
		if nearest == to_left:
			point.x = area.position.x
		elif nearest == to_right:
			point.x = area.end.x
		elif nearest == to_top:
			point.y = area.position.y
		else:
			point.y = area.end.y
	else:
		point = point.clamp(area.position, area.end)
	return Vector3(point.x, from.y, point.y)


func _on_upgraded(project: Resource) -> void:
	var technology := project as Technology
	if technology and technology.shared:
		_research.complete(owner_id, technology)
	refresh_stats()
	if (technology and technology.is_fitting) or data.row_models:
		_entities.update_joints(self)
	_economy.refresh_income()
	if not data.is_wall: # There are so many of those.
		EventBus.tell(owner_id, "%s finished" % project.display_name, EventBus.Weight.SMALL)


## Call when a wall or stairs next to this one appear, go, or have something else on them.
func update_joints() -> void:
	_find_row()
	_update_body()


## The ground below was moved.
func settle() -> void:
	if not data.is_bridge:
		global_position.y = _terrain.height_range(footprint).y
		reset_physics_interpolation()
		_update_body()


## Which way the wall goes on: along x or z.
func wall_axis() -> Vector2i:
	var joined := _joints()
	var across := (joined & 1) + (joined >> 1 & 1)
	var down := (joined >> 2 & 1) + (joined >> 3 & 1)
	if across != down:
		return Vector2i.RIGHT if across > down else Vector2i.DOWN
	return Vector2i.RIGHT if joined & 3 or not joined else Vector2i.DOWN


## Which way the row goes that it may be in.
func row_axis() -> Vector2i:
	if data.is_wall:
		return wall_axis()
	var across := _count(Vector2i.RIGHT, _looks_alike)
	var down := _count(Vector2i.DOWN, _looks_alike)
	if across == down:
		return Vector2i.RIGHT if turns % 2 == 0 else Vector2i.DOWN
	return Vector2i.RIGHT if across > down else Vector2i.DOWN


## Whether there is anything about it that could go on in the next one.
func may_join() -> bool:
	if not is_complete():
		return false
	var fitting := upgrader.fitting() if data.is_wall else null
	return not data.row_models.is_empty() or (fitting != null and not fitting.row_name.is_empty())


## Finds out which of its neighbours are the same. Beyond [constant WIDEST], another row begins.
func _find_row() -> void:
	row_length = 1
	_row_index = 0
	if not may_join():
		return
	var axis := row_axis()
	var joins := func(sections: Vector2i) -> bool: return _looks_alike(sections) and _beside(sections).row_axis() == axis
	var before := _count_towards(-axis, joins)
	_row_index = before % WIDEST
	row_length = mini(_row_index + 1 + _count_towards(axis, joins), WIDEST)


func _count(axis: Vector2i, joins: Callable) -> int:
	return _count_towards(axis, joins) + _count_towards(-axis, joins)


func _count_towards(way: Vector2i, joins: Callable) -> int:
	var count := 0
	while count < WIDEST * 4 and joins.call(way * (count + 1)):
		count += 1
	return count


## The building so many sections away, if it lines up with this one.
func _beside(sections: Vector2i) -> Building:
	var at := cells.position + sections * cells.size
	var other := _entities.get_building(_placement.building_id_in(at))
	return other if other and other.cells == Rect2i(at, cells.size) else null


func _looks_alike(sections: Vector2i) -> bool:
	var other := _beside(sections)
	return (other != null and other.data == data and other.owner_id == owner_id and other.may_join()
			and (other.upgrader.fitting() == upgrader.fitting() if data.is_wall else other.upgrader.tier == upgrader.tier))


## All sections that belong to the same gate or gallery, this one among them.
func row() -> Array[Building]:
	var found: Array[Building] = []
	for i in row_length:
		var id := _placement.building_id_in(cells.position + row_axis() * cells.size * (i - _row_index))
		var other := _entities.get_building(id)
		if other:
			found.append(other)
	return found


## Bit by bit: whether the row goes on towards -x and +x, once it is turned the way the wall goes.
func _goes_on() -> int:
	return int(_row_index > 0) | int(_row_index < row_length - 1) << 1


## Lets one walk over it: the height of its top at the corners of each of its cells.
func deck_corners(cell: Vector2i) -> PackedFloat32Array:
	var corners := _terrain.corners_of(cell)
	if data.is_bridge:
		for i in 4:
			corners[i] = maxf(corners[i], Terrain.DECK_LEVEL)
		return corners
	for i in 4:
		corners[i] += data.walkway * _rise_at(cell + ([Vector2i.ZERO, Vector2i.RIGHT, Vector2i.ONE, Vector2i.DOWN] as Array[Vector2i])[i])
	return corners


## How far up the stairs a corner of the grid is, from 0 to 1. Always 1 on a rampart.
func _rise_at(corner: Vector2i) -> float:
	if not data.is_stairs:
		return 1.0
	var gone := (corner - cells.position) * facing.abs()
	var share := float(gone.x + gone.y) / (cells.size.x if facing.x else cells.size.y)
	# Level at the top.
	return minf((share if facing.x + facing.y > 0 else 1.0 - share) / STAIRS_TOP, 1.0)


## Ramparts and stairs lean with the ground, so that neighbours line up.
func _slant() -> Basis:
	var a := _terrain.corners_of(cells.position)[0]
	var b := _terrain.corners_of(Vector2i(cells.end.x - 1, cells.position.y))[1]
	var c := _terrain.corners_of(cells.end - Vector2i.ONE)[2]
	var d := _terrain.corners_of(Vector2i(cells.position.x, cells.end.y - 1))[3]
	_body.position.y = (a + b + c + d) / 4.0 - global_position.y
	var slope_x := (b + c - a - d) / 2.0 / footprint.size.x
	var slope_z := (c + d - a - b) / 2.0 / footprint.size.y
	var turned := Basis.IDENTITY
	if data.is_stairs:
		var wall := _placement.wall_beside_stairs(cells, facing, owner_id)
		if wall:
			_wall_side = wall
		turned = stairs_turn(facing, _wall_side)
	return Basis(Vector3(1, slope_x, 0), Vector3.UP, Vector3(0, slope_z, 1)) * turned


## Turns the model, which climbs towards -z beside a wall at +x.
static func stairs_turn(climbs: Vector2i, wall: Vector2i) -> Basis:
	var turn := Basis(Vector3.UP, atan2(-climbs.x, -climbs.y))
	var mirrored := turn.x.dot(Vector3(wall.x, 0, wall.y)) < 0.0
	return turn * Basis.from_scale(Vector3(-1, 1, 1)) if mirrored else turn


## Turns the model of a boathouse, whose jetty points along +z.
static func shore_turn(water: Vector2i) -> float:
	return atan2(water.x, water.y) if water else 0.0


## Which sides go on into another rampart or into stairs, for [member BuildingData.joined_models].
func _joints() -> int:
	var joined := 0
	var sides: Array[Vector2i] = [Vector2i(cells.size.x, 0), Vector2i(-1, 0), Vector2i(0, cells.size.y), Vector2i(0, -1)]
	for i in 4:
		var along := Vector2i.DOWN if i < 2 else Vector2i.RIGHT
		for step in mini(2, cells.size.x):
			var other := _entities.get_building(_placement.building_id_in(cells.position + sides[i] + along * step))
			if other and not data.is_rampart() and other.data.is_wall:
				joined |= 1 << i
			elif other and other.data.walkway > 0.0 and (not other.data.is_stairs or _is_top_of(other, cells.position + sides[i] + along * step)):
				joined |= 1 << i
	return joined


## Whether that cell is where one steps off the stairs, rather than some way up.
func _is_top_of(stairs: Building, cell: Vector2i) -> bool:
	return PlacementSystem.stairs_landing(stairs.cells, stairs.facing) == cell


func _update_body() -> void:
	if _in_view:
		var fitting := upgrader.fitting()
		_show(maxf(progress(), 0.05), upgrader.tier, fitting.id if fitting else &"")


func is_gate() -> bool:
	var fitting := upgrader.fitting()
	return fitting != null and fitting.is_gate


func set_gate(value: Gate) -> void:
	gate = value
	_navigation.close_passage(entity_id)
	_update_gate()


## Whether anybody would be shut in.
func is_gateway_busy() -> bool:
	return _combat.units_near(global_position, footprint.size.length()).any(func(unit: Unit) -> bool:
		return distance_to(unit.global_position) < unit.data.radius and not _combat.is_on_wall(unit.global_position))


## Who can pass depends on [member gate].
func _update_gate() -> void:
	set_process(is_gate() and is_complete())
	if not is_gate() or gate == Gate.BARRED:
		_navigation.close_passage(entity_id)
	elif is_complete() and not _navigation.has_passage(entity_id):
		_navigation.open_passage(entity_id, footprint, owner_id, -data.walkway, Vector2.ZERO, gate == Gate.OPEN)


## Only runs for gates, and only moves the doors.
func _process(delta: float) -> void:
	if not _in_view or _leaves.is_empty() or not _leaves[0].visible:
		return
	if (Engine.get_process_frames() + entity_id) % 8 == 0:
		_is_wanted_open = row().any(func(b: Building) -> bool: return b.gate == Gate.OPEN or (b.gate == Gate.GUARDED and b._is_somebody_coming()))
	var before := _raised
	_raised = move_toward(_raised, float(_is_wanted_open), delta / GATE_TIME)
	if _raised != before:
		_hang_doors()


func _is_somebody_coming() -> bool:
	return _combat.units_near(global_position, GATE_REACH).any(func(unit: Unit) -> bool:
		return unit.owner_id == owner_id and distance_to(unit.global_position) < GATE_REACH and not _combat.is_on_wall(unit.global_position))


## Each leaf turns around its hinge at one end of the row, inwards. Those of a rampart are at its outer face.
func _hang_doors() -> void:
	var wide := footprint.size.x
	var share := smoothstep(0.0, 1.0, _raised)
	var turn := _wall_turn()
	var inwards := 1.0
	if data.is_rampart():
		inwards = -1.0 if _outwards().dot(turn.z) > 0.0 else 1.0
	var span := (row_length * wide - GATE_POSTS * 2.0) / 2.0
	for i in 2:
		var hinge := Vector3(-wide / 2.0 + GATE_POSTS if i == 0 else (row_length - 0.5) * wide - GATE_POSTS, 0, -wide * 0.53 * inwards if data.is_rampart() else 0.0)
		var swing := deg_to_rad(GATE_SWING) * share * (-inwards if i == 0 else inwards)
		_leaves[i].basis = turn * Basis(Vector3.UP, swing + PI * i) * Basis.from_scale(Vector3(span, 1, 1))
		_leaves[i].position = turn * hinge
		var at := global_position + _leaves[i].position
		_leaves[i].position.y = _terrain.ground_height_at(at.x, at.z) - global_position.y


## Turns what is made for a wall along x, so that its left end stays where the row begins.
func _wall_turn() -> Basis:
	return Basis.IDENTITY if row_axis() == Vector2i.RIGHT else Basis(Vector3.UP, -PI / 2.0)


## Which way is away from what the wall protects.
func _outwards() -> Vector3:
	var home := global_position
	var best := INF
	for keep in _placement.centers_of(owner_id, true):
		if keep.global_position.distance_to(global_position) < best:
			home = keep.global_position
			best = home.distance_to(global_position)
	var ways: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]
	var joined := _joints()
	var chosen := Vector3.FORWARD
	var furthest := -INF
	for i in 4:
		var out := ways[i].dot(global_position - home) - (1000.0 if joined & 1 << i else 0.0)
		if out > furthest:
			chosen = ways[i]
			furthest = out
	return chosen


func _show(amount: float, tier: int, fitting: StringName) -> void:
	_shown = amount
	_shown_tier = tier
	_shown_fitting = fitting
	var technology := _research.get_technology(fitting) if fitting else null
	var is_gateway := technology != null and technology.is_gate and amount >= 1.0
	_body.mesh = data.model(tier)
	var turn := Basis.IDENTITY
	# Under a gateway it stays below the way through, which has a floor of its own, rather than lying across it.
	_foundation.position.y = (GATEWAY_FOUNDATION if is_gateway else 0.1) - FOUNDATION_DEPTH / 2
	if is_gateway:
		var tiers := data.gate_models.size() / 4
		_body.mesh = data.gate_models[(clampi(tier, 1, tiers) - 1) * 4 + _goes_on()]
		turn = _wall_turn()
	elif data.joined_models:
		_body.mesh = data.joined_models[_joints()]
	elif data.row_models and row_length > 1 and amount >= 1.0:
		_body.mesh = data.row_models[(mini(tier, data.row_models.size() / 3) - 1) * 3 + _goes_on() - 1]
	if _faction:
		_body.mesh = _faction.model(_body.mesh)
	if data.walkway > 0.0:
		var slanted := _slant()
		_body.basis = Basis(slanted.x, slanted.y * amount, slanted.z) * turn
	elif data.is_wall:
		_body.basis = turn * Basis.from_scale(Vector3(1, amount, 1))
	elif data.row_models and row_length > 1 and amount >= 1.0:
		_body.basis = _wall_turn()
	else:
		_body.basis = Basis(Vector3.UP, _turn_of_body()) * Basis.from_scale(Vector3(1, amount, 1))
	var top := _body.mesh.get_aabb().end.y * amount
	_fitting.visible = technology != null and technology.model != null
	if _fitting.visible:
		_fitting.mesh = technology.row_models[_goes_on() - 1] if row_length > 1 and technology.row_models else technology.model
	_fitting_effects.show_for(_fitting, technology if _fitting.visible else null)
	if data.is_rampart():
		top = _body.position.y + data.walkway * amount
		_fitting.basis = _slant() * (_wall_turn() if technology and technology.row_models else Basis.IDENTITY)
		if technology and technology.faces_out:
			var out := _outwards()
			_fitting.basis = _slant() * Basis(Vector3.UP, atan2(-out.x, -out.z))
			attacker.muzzle_ahead = out * data.size.x
	if _fitting.visible:
		_fitting.position.y = top
		top += _fitting.mesh.get_aabb().end.y
	if data.is_rampart():
		top = maxf(top, _body.mesh.get_aabb().end.y * amount)
	_health_bar.position.y = top + 0.6
	var has_doors := is_gateway and _row_index == 0
	if has_doors and _leaves.is_empty():
		for i in 2:
			var leaf := MeshInstance3D.new()
			leaf.material_override = _body.material_override
			add_child(leaf)
			_leaves.append(leaf)
	for leaf in _leaves:
		leaf.visible = has_doors
		if has_doors:
			leaf.mesh = technology.doors if data.is_rampart() else data.door_models[mini(tier, data.door_models.size()) - 1]
	if has_doors:
		_hang_doors()
	fire.refresh()


func _multiplier(stat: TechEffect.Stat) -> float:
	return _research.multiplier(owner_id, stat, data.id) + upgrader.bonus(stat)
