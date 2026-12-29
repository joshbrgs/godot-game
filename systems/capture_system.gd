class_name CaptureSystem
extends Node
## Hands over capturable buildings: beat whoever holds one, then keep fighting units next to
## it for a few seconds. Anyone can take it back in the same way.

const INTERVAL := 10
const HOLD_TIME := 8.0
## From the edge of the building.
const RADIUS := 12.0


class Claim:
	var player_id: int
	var held := 0.0


var _game: Match
## By building id. Not saved: whoever was at it just starts over.
var _claims: Dictionary[int, Claim] = {}


func setup(game: Match) -> void:
	_game = game


## How far along the capture of a building is, from 0 to 1.
func progress(building_id: int) -> float:
	return _claims[building_id].held / HOLD_TIME if _claims.has(building_id) else 0.0


func _physics_process(delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0:
		return
	for building in _game.entities.all_buildings():
		if building.data.capturable:
			_check(building, delta * INTERVAL)


func _check(building: Building, seconds: float) -> void:
	var id := building.entity_id
	var claimant := _claimant(building)
	if claimant < 0:
		if _claims.erase(id):
			building.show_capture(0.0)
		return
	if not _claims.has(id) or _claims[id].player_id != claimant:
		_claims[id] = Claim.new()
		_claims[id].player_id = claimant
	_claims[id].held += seconds
	building.show_capture(progress(id))
	if _claims[id].held >= HOLD_TIME:
		_claims.erase(id)
		EventBus.notice.emit(claimant, "%s captured" % building.data.display_name)
		EventBus.notice.emit(building.owner_id, "%s lost" % building.data.display_name)
		var from_camp := building.owner_id == _game.neutral
		var at := building.global_position
		_game.entities.change_owner(building, claimant)
		if from_camp:
			_game.heroes.find_treasure(claimant, at)


## The only player with fighters there, or -1 if it is nobody, disputed or already theirs.
func _claimant(building: Building) -> int:
	var found := -1
	for unit in _game.combat.units_near(building.global_position, RADIUS + building.footprint.size.length() / 2):
		if unit.data.attack == null or building.distance_to(unit.global_position) > RADIUS:
			continue
		if unit.owner_id == building.owner_id or (found >= 0 and unit.owner_id != found):
			return -1
		found = unit.owner_id
	return -1 if found == _game.neutral else found
