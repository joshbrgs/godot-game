class_name Wildlife
extends Node
## Deer and boar around whoever has to live off the land; see [OutlawSystem]. Nobody else needs them, so there are none
## otherwise: lodges bring in the meat then. They belong to the neutral player.

const DEER := preload("res://data/units/deer.tres")
const BOAR := preload("res://data/units/boar.tres")
const INTERVAL := 10
const MOST := 7
const BOARS := 0.3
## How far away they appear, and are forgotten, in metres.
const NEAREST := 32.0
const FURTHEST := 70.0
const GONE := 110.0
## Deer run from anybody this close, and only from this close if somebody is on tiptoe. They run so far.
const SHY := 15.0
const UNAWARE := 5.0
const FLIGHT := 28.0
## Boars go for anybody this close.
const TOO_CLOSE := 6.0
const NEXT := 6.0

var _game: Match
var _animals: Dictionary[int, bool] = {}
var _next := 0.0


func setup(game: Match) -> void:
	_game = game


func get_unit_data(id: StringName) -> UnitData:
	return DEER if id == DEER.id else BOAR if id == BOAR.id else null


func animals() -> Array[Unit]:
	var found: Array[Unit] = []
	for id: int in _animals.keys():
		var animal := _game.entities.get_unit(id)
		if animal:
			found.append(animal)
		else:
			_animals.erase(id)
	return found


func save_state() -> Array:
	return _animals.keys()


func load_state(ids: Array) -> void:
	for id: int in ids:
		_animals[id] = true


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0:
		return
	var hunter := _game.outlaw.unit() if _game.outlaw.active else _game.wanderer.unit()
	if hunter == null:
		for animal in animals():
			if not _game.fog.can_see(Match.LOCAL_PLAYER, animal.global_position):
				_game.entities.remove(animal.entity_id)
		return
	var here := _game.interiors.outside(hunter.global_position)
	for animal in animals():
		if animal.global_position.distance_to(here) > GONE:
			_game.entities.remove(animal.entity_id)
		else:
			_live(animal)
	if _animals.size() < MOST and _game.time_played >= _next:
		_next = _game.time_played + NEXT
		var at: Variant = _game.outlaw.find_spot(here, NEAREST, FURTHEST, 1, 12.0)
		if at != null:
			add(BOAR if randf() < BOARS else DEER, at)


func add(data: UnitData, at: Vector3) -> Unit:
	var animal := _game.entities.spawn_unit(data, _game.neutral, at)
	animal.stance = Unit.Stance.HOLD
	animal.rotation.y = randf() * TAU
	_animals[animal.entity_id] = true
	return animal


func _live(animal: Unit) -> void:
	_game.entities.set_asleep(animal, false)
	var at := animal.global_position
	var closest: Unit = null
	for other in _game.combat.units_near(at, SHY):
		if other.owner_id == _game.neutral or not _game.combat.is_noticed(other, _game.neutral):
			continue
		if closest == null or other.global_position.distance_squared_to(at) < closest.global_position.distance_squared_to(at):
			closest = other
	if closest and closest.sneaking and closest.global_position.distance_to(at) > UNAWARE:
		closest = null
	if animal.data == BOAR:
		if closest and (closest.global_position.distance_to(at) < TOO_CLOSE or animal.health.fraction() < 1.0):
			if animal.is_idle() or animal.order.state != &"Attack":
				animal.issue_order(UnitOrder.attack(closest.entity_id))
			return
	elif closest:
		if animal.is_idle() or animal.order.position.distance_to(closest.global_position) < SHY:
			var away := ((at - closest.global_position) * Vector3(1, 0, 1)).normalized().rotated(Vector3.UP, randf_range(-0.6, 0.6))
			animal.issue_order(UnitOrder.move(_game.navigation.closest_point(at + away * FLIGHT)))
		return
	if animal.is_idle() and randf() < 0.03:
		animal.issue_order(UnitOrder.move(_game.navigation.closest_point(at + Vector3.BACK.rotated(Vector3.UP, randf() * TAU) * randf_range(2.0, 7.0))))
