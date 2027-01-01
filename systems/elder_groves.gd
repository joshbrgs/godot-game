class_name ElderGroves
extends Node
## Woods that close in around the keeps of some peoples ([member Faction.grows_woods]), from the day that one stands. Where
## trees are cut they come back, but only slowly.

const INTERVAL := 15
## The thick of it is from this share of what the keep reaches to so many metres beyond. Further in, from the other share on, a few
## stand between the houses.
const THICK_FROM := 0.72
const BEYOND := 20.0
const FROM := 0.28
## How many of those that come up do so in town.
const IN_TOWN := 0.5
## So many come up quickly, one for each of these seconds, and later ones take far longer.
const FIRST := 480
const QUICK := 0.4
const SLOW := 45.0
## No more than that in all, and never closer than this together.
const ENOUGH := 1000
const ENOUGH_IN_TOWN := 340
const CROWD := 7
const TOWN_CROWD := 3
const CROWD_RADIUS := 5.0
## They are young.
const WOOD := 30.0
## Kept free around buildings, and around mills for their fields.
const CLEARING := 5.0
const TOWN_CLEARING := 2.6
const FIELDS := 16.0
const TRIES := 8

var _game: Match
## How many each keep has grown, and when the next is due.
var _grown: Dictionary[int, int] = {}
var _due: Dictionary[int, float] = {}
var _random := RandomNumberGenerator.new()


func setup(game: Match) -> void:
	_game = game
	_random.randomize()


func save_state() -> Dictionary:
	return _grown.duplicate()


func load_state(state: Dictionary) -> void:
	_grown.assign(state)


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0:
		return
	for keep in _game.entities.all_buildings():
		if not keep.data.is_base or not keep.is_complete() or keep.owner_id == _game.neutral or _game.time_played < _due.get(keep.entity_id, 0.0):
			continue
		var faction := _game.faction_of(keep.owner_id)
		if faction and faction.grows_woods:
			var is_young: bool = _grown.get(keep.entity_id, 0) < FIRST
			_due[keep.entity_id] = _game.time_played + (QUICK if is_young else SLOW)
			if grow_at(keep):
				_grown[keep.entity_id] = _grown.get(keep.entity_id, 0) + 1


## One more tree. False if there was no room for it.
func grow_at(keep: Building) -> bool:
	var middle := keep.footprint.get_center()
	var edge := keep.build_radius() * THICK_FROM
	var inner := keep.build_radius() * FROM
	var far := keep.build_radius() + BEYOND
	# Where the woods are thick by themselves, there may still be none between the houses.
	var in_town := _game.forest.count_near(middle, edge)
	var is_town_full := in_town >= ENOUGH_IN_TOWN
	var is_ring_full := _game.forest.count_near(middle, far) - in_town >= ENOUGH
	if is_town_full and is_ring_full:
		return false
	for i in TRIES:
		var is_in_town := is_ring_full or not is_town_full and _random.randf() < IN_TOWN
		var near := inner if is_in_town else edge
		var at := middle + Vector2.from_angle(_random.randf() * TAU) * _random.randf_range(near, edge if is_in_town else far)
		var cell := Vector2i((at / PlacementSystem.CELL).floor())
		# Where it really stands, which may be nearer than where it was meant to.
		at = (Vector2(cell) + Vector2.ONE * 0.5) * PlacementSystem.CELL
		if at.distance_to(middle) >= near and _has_room(cell, at, keep.owner_id, is_in_town) and _game.forest.grow(cell, WOOD):
			return true
	return false


func _has_room(cell: Vector2i, at: Vector2, player_id: int, is_in_town: bool) -> bool:
	if _game.placement.check_cell(cell, player_id) != PlacementSystem.Result.OK or _game.forest.has_tree(cell) or _game.roads.road_in(Vector2i((at / RoadSystem.CELL).floor())) != RoadSystem.Kind.NONE:
		return false
	if _game.forest.count_near(at, CROWD_RADIUS) >= (TOWN_CROWD if is_in_town else CROWD):
		return false
	var point := Vector3(at.x, 0, at.y)
	return _game.placement.buildings_around(point, FIELDS).all(func(b: Building) -> bool:
		return b.data.is_line() or b.distance_to(point) > (FIELDS if b.data.source == BuildingData.Source.FIELDS else TOWN_CLEARING if is_in_town else CLEARING))
