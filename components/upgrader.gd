class_name Upgrader
extends Node
## Raises a building through its tiers. Training pauses while it works.

signal upgraded

## 1 when built.
var tier := 1

var _data: BuildingData
var _elapsed := 0.0


func setup(data: BuildingData) -> void:
	_data = data
	set_physics_process(false)


## The next upgrade, or null at the top.
func next() -> BuildingTier:
	return _data.upgrades[tier - 1] if tier <= _data.upgrades.size() else null


func reached() -> Array[BuildingTier]:
	return _data.upgrades.slice(0, tier - 1)


func is_upgrading() -> bool:
	return is_physics_processing()


## From 0 to 1.
func progress() -> float:
	return _elapsed / next().time if is_upgrading() else 0.0


## The cost must have been paid already.
func start() -> void:
	_elapsed = 0.0
	set_physics_process(true)


func cancel() -> void:
	set_physics_process(false)


func finish() -> void:
	set_physics_process(false)
	tier += 1
	upgraded.emit()


func _physics_process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= next().time:
		finish()


func save_state() -> Dictionary:
	return {tier = tier, elapsed = _elapsed if is_upgrading() else -1.0}


func load_state(state: Dictionary) -> void:
	if state.tier > tier:
		tier = state.tier
		upgraded.emit()
	if state.elapsed >= 0.0:
		start()
		_elapsed = state.elapsed
