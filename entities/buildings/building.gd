class_name Building
extends StaticBody3D
## A placed building. It reserves its cells immediately, but only blocks movement
## once a builder starts work, so distant sites can't be used as instant walls.

signal construction_started
signal completed

## Gap between footprint edge and visible walls.
const MARGIN := 0.2
const FOUNDATION_DEPTH := 3.0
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
const GATE_TIME := 0.7
var gate := Gate.GUARDED
## How far the doors are up, from 0 to 1. Only for looks.
var _raised := 0.0
var _is_wanted_open := false
var _doors: MeshInstance3D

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
@onready var _shape: CollisionShape3D = $CollisionShape3D


## Call after adding to the tree.
func setup(game: Match, p_data: BuildingData, p_entity_id: int, p_owner_id: int, p_cells: Rect2i,
		reverse := false) -> void:
	data = p_data
	entity_id = p_entity_id
	owner_id = p_owner_id
	cells = p_cells
	footprint = game.placement.cells_to_world(cells)
	var center := footprint.get_center()
	global_position = Vector3(center.x, Terrain.DECK_LEVEL if data.is_bridge else game.terrain.height_range(footprint).y, center.y)

	if data.is_stairs:
		facing = game.placement.stairs_facing(cells, owner_id, reverse)
	_placement = game.placement
	_terrain = game.terrain
	_combat = game.combat
	_faction = game.faction_of(owner_id)

	# Sections of wall join up.
	var margin := 0.0 if data.is_line() or data.is_stairs else MARGIN
	var size := Vector3(footprint.size.x - margin * 2, data.height, footprint.size.y - margin * 2)
	if cells.size != data.size:
		_body.rotation.y = PI / 2.0
	if data.is_shore:
		_body.rotation.y = shore_turn(game.placement.way_to_water(cells))
	_body.material_override = game.get_player_material(owner_id)
	# Hides the gap to the ground on uneven terrain.
	var base := BoxMesh.new()
	base.size = Vector3(footprint.size.x, FOUNDATION_DEPTH, footprint.size.y)
	_foundation.mesh = base
	_foundation.visible = not (data.is_road or data.is_bridge or data.is_stairs or data.is_for_soldiers() or data.is_cemetery)
	_fitting.material_override = _body.material_override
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
	var fitting := upgrader.fitting()
	return "%s, %s" % [name_now, fitting.display_name] if fitting else name_now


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
		return villagers()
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
	var total := data.villagers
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


## What it looks like right now, on its own.
func likeness() -> Node3D:
	var whole := Node3D.new()
	for part: MeshInstance3D in [_body, _fitting, _doors]:
		if part and part.visible and part.mesh:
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
			EventBus.notice.emit(owner_id, "The keep stands empty: send a unit to become its lord")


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
	for part: MeshInstance3D in [_body, _foundation, _fitting, _doors]:
		if part == null or not part.visible:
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
		turns = 0 if cells.size == data.rotated_size(0) else 1,
		work = _work,
		residents = residents,
		breached = breached,
		founders = founders,
		awaits = awaits,
		richness = richness,
		facing = facing,
		gate = gate,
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
	if state.work > 0.0:
		add_work(state.work)
	founders = state.get("founders", 0)
	awaits = state.get("awaits", 0)
	if founders > 0 and awaits == 0 and not is_complete():
		set_physics_process(true)
	upgrader.load_state(state.upgrader, _research)
	refresh_stats()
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
	_economy.refresh_income()
	EventBus.notice.emit(owner_id, "%s finished" % project.display_name)


## Call when a rampart or stairs next to this one appear or go.
func update_joints() -> void:
	_update_body()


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
		for step in 2:
			var other := _entities.get_building(_placement.building_id_in(cells.position + sides[i] + along * step))
			if other and other.data.walkway > 0.0 and (not other.data.is_stairs or _is_top_of(other, cells.position + sides[i] + along * step)):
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
	if not _in_view or _doors == null:
		return
	if (Engine.get_process_frames() + entity_id) % 8 == 0:
		_is_wanted_open = gate == Gate.OPEN or (gate == Gate.GUARDED and _combat.units_near(global_position, GATE_REACH).any(
				func(unit: Unit) -> bool: return (unit.owner_id == owner_id and distance_to(unit.global_position) < GATE_REACH
						and not _combat.is_on_wall(unit.global_position))))
	_raised = move_toward(_raised, float(_is_wanted_open), delta / GATE_TIME)
	_hang_doors()


## They are drawn up into the arch.
func _hang_doors() -> void:
	var up := lerpf(1.0, 0.1, smoothstep(0.0, 1.0, _raised))
	var top := _doors.mesh.get_aabb().end.y
	_doors.basis = _gate_turn() * Basis.from_scale(Vector3(1, up, 1))
	_doors.position = Vector3.UP * (_body.position.y + top * (1.0 - up))


## Gates in ramparts lead along z, unless the wall goes on that way.
func _gate_turn() -> Basis:
	var joined := _joints() if data.is_rampart() else 0
	return Basis(Vector3.UP, PI / 2.0) if joined & 12 and not joined & 3 else Basis.IDENTITY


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
	_body.mesh = data.model(tier, technology != null and technology.is_gate and not data.is_rampart())
	if _faction:
		_body.mesh = _faction.model(_body.mesh)
	if data.walkway > 0.0:
		if data.joined_models:
			_body.mesh = data.joined_models[_joints()]
			if technology and technology.is_gate and amount >= 1.0:
				_body.mesh = data.gate_models[int(_gate_turn() != Basis.IDENTITY)]
		var slanted := _slant()
		_body.basis = Basis(slanted.x, slanted.y * amount, slanted.z)
	else:
		_body.scale.y = amount
	var top := _body.mesh.get_aabb().end.y * amount
	_fitting.visible = technology != null and technology.model != null
	if data.is_rampart():
		top = _body.position.y + data.walkway * amount
		_fitting.basis = _slant() * (_gate_turn() if technology and technology.is_gate else Basis.IDENTITY)
		if technology and technology.faces_out:
			var out := _outwards()
			_fitting.basis = _slant() * Basis(Vector3.UP, atan2(-out.x, -out.z))
			attacker.muzzle_ahead = out * data.size.x
	if _fitting.visible:
		_fitting.mesh = technology.model
		_fitting.position.y = top
		top += technology.model.get_aabb().end.y
	if data.is_rampart():
		top = maxf(top, _body.mesh.get_aabb().end.y * amount)
	_health_bar.position.y = top + 0.6
	var has_doors := technology != null and technology.is_gate and amount >= 1.0
	if has_doors and _doors == null:
		_doors = MeshInstance3D.new()
		_doors.material_override = _body.material_override
		add_child(_doors)
	if _doors:
		_doors.visible = has_doors
		if has_doors:
			_doors.mesh = technology.doors if data.is_rampart() else data.door_models[mini(tier, data.door_models.size()) - 1]
			_hang_doors()
	fire.refresh()


func _multiplier(stat: TechEffect.Stat) -> float:
	return _research.multiplier(owner_id, stat, data.id) + upgrader.bonus(stat)
