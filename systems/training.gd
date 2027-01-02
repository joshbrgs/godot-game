class_name Training
extends Node
## Proving grounds: squads are sent in like a garrison, and one at a time is taught until it has earned its next rank. It is slow and
## costs gold, and there are ranks that only a battle teaches. Who has learned all there is to learn comes out by themselves.
## The captain earns theirs in the ring; see [Bouts].

const INTERVAL := 15
## The highest rank they teach, by the tier of the building.
const HIGHEST: PackedInt32Array = [2, 3]
## Seconds it takes to get from each rank to the next, and the gold for it, paid at the start.
const LESSONS: PackedFloat32Array = [100.0, 200.0, 340.0, 500.0]
const FEES: PackedInt32Array = [20, 40, 70, 120]


class School:
	## Whose turn it is, by unit id, or 0.
	var pupil := 0
	var learned := 0.0


var _game: Match
## By building id.
var _schools: Dictionary[int, School] = {}


func setup(game: Match) -> void:
	_game = game


## The highest rank that one can get there.
static func highest(building: Building) -> int:
	return HIGHEST[mini(building.upgrader.tier, HIGHEST.size()) - 1]


static func can_learn(building: Building, data: UnitData, experience: float) -> bool:
	return data.attack != null and Squad.rank_for(data, experience) < highest(building)


## Who is being taught, or null.
func pupil(building: Building) -> Garrison.Member:
	if not _schools.has(building.entity_id):
		return null
	return building.garrison.member(_schools[building.entity_id].pupil)


## How far the one whose turn it is has come, from 0 to 1.
func progress(building: Building) -> float:
	var who := pupil(building)
	return _schools[building.entity_id].learned / LESSONS[Squad.rank_for(who.data, who.state.experience)] if who else 0.0


## For the panel: what goes on in there.
func describe(building: Building) -> String:
	var who := pupil(building)
	if who:
		return "%s train for the rank of %s" % [who.data.display_name, Squad.RANKS[Squad.rank_for(who.data, who.state.experience) + 1]]
	var next := _next(building)
	if next:
		return "Lessons cost %d gold" % FEES[Squad.rank_for(next.data, next.state.experience)]
	return "Send squads in to be trained up to %s, one after the other" % Squad.RANKS[highest(building)]


func _physics_process(delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0:
		return
	for building in _game.entities.all_buildings():
		if building.data.is_proving_grounds and building.is_complete() and not building.breached:
			_teach(building, delta * INTERVAL)
	for id: int in _schools.keys():
		if _game.entities.get_building(id) == null:
			_schools.erase(id)


func _teach(building: Building, seconds: float) -> void:
	var school: School = _schools.get_or_add(building.entity_id, School.new())
	var who := pupil(building)
	if who == null:
		school.pupil = 0
		school.learned = 0.0
		var next := _next(building)
		if next == null:
			for id in building.garrison.member_ids(): # Nothing left to learn for them here.
				_let_go(building, id)
			return
		var fee := Cost.new()
		fee.gold = FEES[Squad.rank_for(next.data, next.state.experience)]
		if _game.economy.account(building.owner_id).spend(fee):
			school.pupil = next.state.id
		return
	var rank := Squad.rank_for(who.data, who.state.experience)
	if building.upgrader.is_working():
		return
	school.learned += seconds
	if school.learned < LESSONS[rank]:
		return
	who.state.experience = maxf(who.state.experience, Squad.needed_for(who.data, rank + 1))
	school.pupil = 0
	EventBus.tell(building.owner_id, "%s at the %s: %s" % [who.data.display_name, building.title(), Squad.RANKS[rank + 1]], EventBus.Weight.SMALL, &"rank")
	if not can_learn(building, who.data, who.state.experience):
		_let_go(building, who.state.id)


## The first in line who can still learn something.
func _next(building: Building) -> Garrison.Member:
	for id in building.garrison.member_ids():
		var who := building.garrison.member(id)
		if can_learn(building, who.data, who.state.experience):
			return who
	return null


func _let_go(building: Building, id: int) -> void:
	building.garrison.release_one(id)


func save_state() -> Dictionary:
	var packed := {}
	for id in _schools:
		packed[id] = [_schools[id].pupil, _schools[id].learned]
	return packed


func load_state(state: Dictionary) -> void:
	for id: int in state:
		var school := School.new()
		school.pupil = state[id][0]
		school.learned = state[id][1]
		_schools[id] = school
