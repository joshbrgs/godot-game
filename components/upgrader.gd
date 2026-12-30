class_name Upgrader
extends Node
## Works on a building's upgrade tree, one project at a time: its next tier, or a technology.
## Training pauses for a new tier, but not for a technology.

## Everything but towers and gates takes this many times as long as it says; see [method time_of].
const PATIENCE := 2.5

## A project was finished.
signal upgraded(project: Resource)

## 1 when built.
var tier := 1
## The [BuildingTier] or [Technology] in progress, or null.
var project: Resource

var _data: BuildingData
var _elapsed := 0.0
## Finished work on this building alone.
var _own: Dictionary[StringName, Technology] = {}


func setup(data: BuildingData) -> void:
	_data = data
	set_physics_process(false)


## The next tier, or null at the top.
func next() -> BuildingTier:
	return _data.upgrades[tier - 1] if tier <= _data.upgrades.size() else null


func reached() -> Array[BuildingTier]:
	return _data.upgrades.slice(0, tier - 1)


## Seconds for a tier or a technology.
static func time_of(what: Resource) -> float:
	return what.time * (1.0 if what is Technology and what.is_fitting else PATIENCE)


func is_working() -> bool:
	return project != null


## Whether it is working on a new tier.
func is_upgrading() -> bool:
	return project is BuildingTier


## From 0 to 1.
func progress() -> float:
	return _elapsed / time_of(project) if project else 0.0


## The cost must have been paid already.
func start(new_project: Resource) -> void:
	project = new_project
	_elapsed = 0.0
	set_physics_process(true)


func cancel() -> void:
	project = null
	set_physics_process(false)


## Completes the next tier at once.
func finish_tier() -> void:
	cancel()
	tier += 1
	upgraded.emit(reached()[-1])


func has(technology: Technology) -> bool:
	return _own.has(technology.id)


## What work on this building adds to a stat, as a share of its basic value.
func bonus(stat: TechEffect.Stat) -> float:
	var total := 0.0
	for technology: Technology in _own.values():
		for effect in technology.effects:
			if effect.stat == stat:
				total += effect.amount
	return total


## The building's own weapon, or one that was added to it. Null if it can't shoot.
func attack() -> AttackData:
	if _data.attack:
		return _data.attack
	for technology: Technology in _own.values():
		if technology.attack:
			return technology.attack
	return null


## The tower or gate on this section of wall, or null.
func fitting() -> Technology:
	for technology: Technology in _own.values():
		if technology.is_fitting:
			return technology
	return null


func gain(technology: Technology) -> void:
	if technology.is_fitting and fitting():
		_own.erase(fitting().id)
	_own[technology.id] = technology


func save_state() -> Dictionary:
	return {
		tier = tier,
		own = _own.keys(),
		technology = (project as Technology).id if project is Technology else &"",
		elapsed = _elapsed if project else -1.0,
	}


## Doesn't tell anyone, unlike finishing something.
func load_state(state: Dictionary, research: ResearchSystem) -> void:
	tier = state.tier
	for id: StringName in state.own:
		gain(research.get_technology(id))
	if state.elapsed >= 0.0:
		start(research.get_technology(state.technology) if state.technology else next())
		_elapsed = state.elapsed


func _physics_process(delta: float) -> void:
	if (get_parent() as Building).breached:
		return
	_elapsed += delta
	if _elapsed < time_of(project):
		return
	if project is BuildingTier:
		finish_tier()
		return
	var technology: Technology = project
	cancel()
	if not technology.shared:
		gain(technology)
	upgraded.emit(technology)
