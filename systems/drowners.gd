class_name Drowners
extends Node
## Whoever drowned in a swamp and never left. They lie on the bed in pools, where nobody can see them, until somebody wades
## by; then they come up all around them. They don't leave the swamp, and lie down again once nobody is left there. Those who were
## killed stay dead, but every night the swamp finds new ones.

const INTERVAL := 10
## How close somebody must come, by day and by night.
const WAKES := 5.5
const WAKES_AT_NIGHT := 8.0
## They come up this far from whom they heard.
const CLOSE := Vector2(1.7, 3.0)
## How far from their pool they go after anybody, and how long they look about for more.
const LEASH := 20.0
const PATIENCE := 5.0
const IN_A_POOL := Vector2i(2, 4)
## Pools are this far apart, and there is one for each so many square metres.
const APART := 11.0
const AREA_PER_POOL := 520.0
const RISES := 0.55
const DEPTH := 2.1


class Pool:
	var at: Vector3
	## How many lie in it, and how many there is room for.
	var count := 0
	var most := 0
	## Those who came up, by unit id, and since when they have found nobody.
	var up: Array[int] = []
	var idle_since := 0.0


## Loaded here, as units know of everything that knows of this.
var drowner: UnitData = load("res://data/units/drowner.tres")
var pools: Array[Pool] = []

var _game: Match
var _dice := RandomNumberGenerator.new()


func setup(game: Match) -> void:
	_game = game
	_dice.randomize()
	game.day_night.night_fell.connect(_refill)
	game.entities.unit_lost.connect(func(unit: Unit) -> void:
		if unit.data == drowner:
			for pool in pools:
				pool.up.erase(unit.entity_id))


## Lets them lie in every swamp of a new map.
func settle(plan: MapPlan, map_seed: int) -> void:
	if plan.swamps == null:
		return
	var dice := RandomNumberGenerator.new()
	for s in plan.swamps.all.size():
		var swamp := plan.swamps.all[s]
		dice.seed = hash([map_seed, "drowners", s])
		var wanted := maxi(roundi(PI * swamp.radius * swamp.radius / AREA_PER_POOL), 2)
		for attempt in wanted * 40:
			if wanted == 0:
				break
			var flat := swamp.at + Vector2.from_angle(dice.randf() * TAU) * swamp.radius * 0.9 * sqrt(dice.randf())
			var at := Vector3(flat.x, _game.terrain.height_at(flat.x, flat.y), flat.y)
			if not _game.terrain.is_water(at.x, at.z) or not _game.terrain.is_swamp(at.x, at.z) or pools.any(func(p: Pool) -> bool: return p.at.distance_to(at) < APART):
				continue
			add_pool(at, dice.randi_range(IN_A_POOL.x, IN_A_POOL.y))
			wanted -= 1


func add_pool(at: Vector3, count: int) -> Pool:
	var pool := Pool.new()
	pool.at = at
	pool.count = count
	pool.most = count
	pools.append(pool)
	return pool


## They come up around that one. Returns them.
func wake(pool: Pool, prey: Unit) -> Array[Unit]:
	var risen: Array[Unit] = []
	var first := _dice.randf() * TAU
	for i in pool.count:
		var beside := Vector3.BACK.rotated(Vector3.UP, first + TAU * i / pool.count) * _dice.randf_range(CLOSE.x, CLOSE.y)
		var unit := _game.entities.spawn_unit(drowner, _game.neutral, _game.navigation.closest_point(prey.global_position + beside))
		unit.stance = Unit.Stance.AGGRESSIVE
		unit.rotation.y = atan2(beside.x, beside.z)
		_come_up(unit)
		unit.issue_order(UnitOrder.attack(prey.entity_id))
		pool.up.append(unit.entity_id)
		risen.append(unit)
	pool.count = 0
	pool.idle_since = INF
	Audio.play_at(&"splash", prey.global_position, 2.0)
	if prey.owner_id < _game.player_count:
		EventBus.notice.emit(prey.owner_id, "Something rises out of the swamp!")
	return risen


func save_state() -> Array:
	return pools.map(func(p: Pool) -> Dictionary: return {at = p.at, count = p.count, most = p.most, up = p.up})


func load_state(state: Array) -> void:
	pools.clear()
	for each: Dictionary in state:
		var pool := add_pool(each.at, each.most)
		pool.count = each.count
		pool.up.assign(each.up)
		pool.idle_since = INF


func _physics_process(_delta: float) -> void:
	if pools.is_empty() or Engine.get_physics_frames() % INTERVAL != 0:
		return
	for pool in pools:
		if pool.up:
			_mind(pool)
		elif pool.count:
			var prey := _heard_at(pool, WAKES_AT_NIGHT if _game.day_night.is_night() else WAKES)
			if prey:
				wake(pool, prey)


## Whoever wades by. Those who creep can come closer, and nobody hears a boat.
func _heard_at(pool: Pool, reach: float) -> Unit:
	var nearest: Unit = null
	for unit in _game.combat.units_near(pool.at, reach):
		var away := Vector2(unit.global_position.x - pool.at.x, unit.global_position.z - pool.at.z).length()
		if unit.owner_id == _game.neutral or unit.sheltered or unit.data.is_boat or away > reach * (0.5 if unit.sneaking else 1.0):
			continue
		if nearest == null or away < Vector2(nearest.global_position.x - pool.at.x, nearest.global_position.z - pool.at.z).length():
			nearest = unit
	return nearest


func _mind(pool: Pool) -> void:
	var prey := _heard_at(pool, LEASH)
	if prey:
		pool.idle_since = INF
	elif pool.idle_since == INF:
		pool.idle_since = _game.time_played
	var gives_up := prey == null and _game.time_played - pool.idle_since > PATIENCE
	for id: int in pool.up.duplicate():
		var unit := _game.entities.get_unit(id)
		if unit == null:
			pool.up.erase(id)
			continue
		if gives_up:
			pool.up.erase(id)
			pool.count = mini(pool.count + 1, pool.most)
			_game.entities.remove(id)
		elif prey == null or Vector2(unit.global_position.x - pool.at.x, unit.global_position.z - pool.at.z).length() > LEASH:
			unit.stance = Unit.Stance.DEFENSIVE
			unit.issue_order(UnitOrder.move(pool.at))
		elif unit.is_idle():
			unit.stance = Unit.Stance.AGGRESSIVE
			unit.issue_order(UnitOrder.attack(prey.entity_id))


func _refill() -> void:
	for pool in pools:
		if pool.up.is_empty():
			pool.count = mini(pool.count + 1, pool.most)


func _come_up(unit: Unit) -> void:
	unit.squad.position.y = -DEPTH
	unit.create_tween().tween_property(unit.squad, ^"position:y", 0.0, RISES).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_game.impacts.burst(Impacts.Kind.WATER, unit.global_position + Vector3.UP * 0.4)
