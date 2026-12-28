class_name GatherSpot
extends RefCounted
## One worker's place at a tree or a gold vein. Held until released, so that workers
## spread out instead of crowding the same spot.

var kind: ResourceSite.Kind
## The tree or vein itself.
var center: Vector3
## Where the worker stands, and how close is close enough.
var stand: Vector3
var reach: float

var _game: Match
var _unit_id: int
var _owner_id: int
var _cell: Vector2i
var _site: ResourceSite


## Finds and claims the free spot nearest to [param near]. Null if there is none.
static func claim(unit: Unit, p_kind: ResourceSite.Kind, near: Vector3, radius: float,
		skipped: Dictionary[Vector2i, bool]) -> GatherSpot:
	var spot := GatherSpot.new()
	spot.kind = p_kind
	spot._game = unit.game
	spot._unit_id = unit.entity_id
	spot._owner_id = unit.owner_id
	var found := (spot._claim_tree(unit, near, radius, skipped) if p_kind == ResourceSite.Kind.WOOD
			else spot._claim_vein(unit, near, radius))
	return spot if found else null


func is_valid() -> bool:
	if _site:
		return _site.is_open_to_miners(_owner_id, _game)
	return _game.forest.has_tree(_cell)


## Returns how much was gathered.
func take(amount: float) -> float:
	return amount if _site else _game.forest.chop(_cell, amount)


func release() -> void:
	if _site:
		_site.leave(_unit_id)
	else:
		_game.forest.release(_cell, _unit_id)


## Remembers this spot as one to skip in later searches.
func skip(skipped: Dictionary[Vector2i, bool]) -> void:
	if _site == null:
		skipped[_cell] = true


func _claim_tree(unit: Unit, near: Vector3, radius: float, skipped: Dictionary[Vector2i, bool]) -> bool:
	var cell: Variant = _game.forest.nearest(unit.owner_id, near, radius, unit.entity_id, skipped)
	if cell == null:
		return false
	_cell = cell
	_game.forest.claim(_cell, _unit_id)
	center = _game.forest.position_of(_cell)
	stand = center
	reach = 1.6
	return true


func _claim_vein(unit: Unit, near: Vector3, radius: float) -> bool:
	var best_distance := radius
	for site in _game.economy.sites():
		var distance := Vector2(site.position.x - near.x, site.position.z - near.z).length()
		if (site.kind == kind and distance < best_distance and site.has_room_for(_unit_id, _owner_id, _game)
				and _game.fog.is_explored(unit.owner_id, site.position)):
			_site = site
			best_distance = distance
	if _site == null:
		return false
	var angle := TAU * _site.join(_unit_id, _game) / ResourceSite.MAX_MINERS
	center = _site.position
	# Clear of a market built on the vein.
	stand = center + Vector3.RIGHT.rotated(Vector3.UP, angle) * 3.0
	stand.y = _game.terrain.height_at(stand.x, stand.z)
	reach = 1.0
	return true
