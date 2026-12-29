class_name Producer
extends Node3D
## Trains units one at a time and sends them to the rally point.

const MAX_QUEUE := 8
## Units spread around the rally point in a spiral with this spacing.
const SPREAD := 1.3
const SPREAD_SLOTS := 16

var rally: Vector3

var _game: Match
var _building: Building
var _queue: Array[UnitData] = []
var _elapsed := 0.0
var _trained := 0

@onready var _flag: MeshInstance3D = $Flag


func setup(game: Match, building: Building) -> void:
	_game = game
	_building = building
	set_physics_process(false)
	# In front, towards the default camera.
	var front := Vector3(building.global_position.x, 0, building.footprint.end.y + 4.0)
	set_rally(game.water.closest(building.global_position) if building.data.is_shore and game.water.exists() else game.navigation.closest_point(front))
	building.selectable.visibility_changed.connect(refresh)
	building.upgrader.upgraded.connect(refresh.unbind(1))
	refresh()


func can_train(unit: UnitData) -> bool:
	return _building.is_complete() and unit in _building.trainable()


func set_rally(point: Vector3) -> void:
	rally = point
	_flag.global_position = point + Vector3.UP


func queue() -> Array[UnitData]:
	return _queue


## Of the unit in training, from 0 to 1.
func progress() -> float:
	return _elapsed / _queue[0].train_time if _queue else 0.0


func queued_population() -> int:
	var total := 0
	for unit in _queue:
		total += unit.population
	return total


## The cost must have been paid already.
func enqueue(unit: UnitData) -> void:
	_queue.append(unit)
	set_physics_process(true)


## Removes the newest entry and returns it, or null if nothing is queued.
func cancel_last() -> UnitData:
	if _queue.is_empty():
		return null
	var cancelled: UnitData = _queue.pop_back()
	if _queue.is_empty():
		_elapsed = 0.0
		set_physics_process(false)
	return cancelled


func save_state() -> Dictionary:
	return {
		queue = _queue.map(func(unit: UnitData) -> StringName: return unit.id),
		elapsed = _elapsed,
		trained = _trained,
		rally = rally,
	}


func load_state(state: Dictionary) -> void:
	for id: StringName in state.queue:
		enqueue(_game.get_unit_data(id))
	_elapsed = state.elapsed
	_trained = state.trained
	set_rally(state.rally)


func _physics_process(delta: float) -> void:
	if _building.upgrader.is_upgrading() or _building.breached:
		return
	_elapsed += delta * _building.train_speed()
	if _elapsed < _queue[0].train_time:
		return
	_elapsed = 0.0
	_spawn(_queue.pop_front())
	set_physics_process(not _queue.is_empty())


func _spawn(data: UnitData) -> void:
	if data.is_boat:
		_launch(data)
		return
	var door := _game.navigation.closest_point(_building.approach_point(rally, data.radius + 0.5))
	var unit := _game.entities.spawn_unit(data, _building.owner_id, door)
	_game.burials.inspire(unit, _building)
	var source: Variant = _game.economy.gatherable_at(_building.owner_id, rally) if data.can_gather() else null
	if source != null:
		unit.issue_order(UnitOrder.gather(source, rally))
		return
	var slot := _trained % SPREAD_SLOTS
	_trained += 1
	var offset := Vector3.FORWARD.rotated(Vector3.UP, slot * 2.4) * sqrt(slot) * SPREAD
	var target := _game.navigation.clamp_to_navmesh(rally + offset)
	unit.issue_order(UnitOrder.attack_move(target) if data.attack else UnitOrder.move(target))


## Boats start next to the jetty. Fishing boats get to work by themselves.
func _launch(data: UnitData) -> void:
	var water := _game.water
	var boat := _game.entities.spawn_unit(data, _building.owner_id, water.closest(_building.global_position))
	if data.fish_rate > 0.0:
		boat.issue_order(UnitOrder.fish(rally))
		return
	var slot := _trained % SPREAD_SLOTS
	_trained += 1
	var offset := Vector3.FORWARD.rotated(Vector3.UP, slot * 2.4) * sqrt(slot) * data.radius * 2.2
	boat.issue_order(UnitOrder.move(water.closest(rally + offset, water.body_at(boat.global_position))))


## Call when what can be trained here has changed.
func refresh() -> void:
	_flag.visible = _building.selectable.visible and not _building.trainable().is_empty() \
			and _building.owner_id == Match.LOCAL_PLAYER
