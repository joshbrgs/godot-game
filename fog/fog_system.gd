class_name FogSystem
extends Node3D
## Fog of war for every player, and what the local player gets to see of it.

## Ticks between updates of one player's vision. Players take turns.
const INTERVAL := 6
## How much further one sees who looks around in person.
const CAPTAIN_VISION := 2.5

## When off, everybody sees everything.
@export var enabled := true

var _game: Match
var _visions: Array[PlayerVision] = []
## Stand-ins for remembered buildings that were destroyed out of sight, by entity id.
var _ghosts: Dictionary[int, Node3D] = {}
## How those looked, for saving.
var _ghost_states: Dictionary[int, Dictionary] = {}
var _texture_before: ImageTexture
var _texture_now: ImageTexture
var _since_update := 0.0


func setup(game: Match, player_count: int) -> void:
	_game = game
	for i in player_count:
		_visions.append(PlayerVision.new(game.terrain.size))
	var image := _visions[Match.LOCAL_PLAYER].image
	_texture_before = ImageTexture.create_from_image(image)
	_texture_now = ImageTexture.create_from_image(image)
	_set_shader(&"fog_map_size", float(game.terrain.size))
	EventBus.match_ended.connect(func(_winner: int) -> void: _reveal())
	_apply_enabled()


## Call once the starting units are placed, so that nothing is dark on the first frame.
func update_all() -> void:
	for player_id in _visions.size():
		_update(player_id)
	_texture_before.update(_visions[Match.LOCAL_PLAYER].image)


## Lets a player know some land from the start. Call before [method update_all].
func explore(player_id: int, center: Vector3, radius: float) -> void:
	_visions[player_id].explore(center, radius)


## [param to] knows the land as well as [param from].
func inherit(from: int, to: int) -> void:
	_visions[to].load_state(_visions[from].save_state(), _game)


## The wild side always does: they don't plan, and how far each of them looks for a fight is up to its own sight.
func can_see(player_id: int, point: Vector3) -> bool:
	if _game.terrain.is_indoors(point.x):
		return _game.interiors.can_see(player_id, point)
	var vision := _visions[player_id]
	return not enabled or player_id == _game.neutral or vision.is_visible(vision.cell_of(point))


## False for those who hide, too.
func can_see_unit(player_id: int, unit: Unit) -> bool:
	if unit.sheltered:
		return false # Not even to their own: they are inside.
	return unit.owner_id == player_id or not unit.is_hidden() and can_see(player_id, unit.global_position) \
			and (not unit.sneaking or _game.combat.is_noticed(unit, player_id))


func is_explored(player_id: int, point: Vector3) -> bool:
	var vision := _visions[player_id]
	return not enabled or vision.is_explored(vision.cell_of(point))


## What the local player sees; see the shaders for its channels.
func texture() -> Texture2D:
	return _texture_now


## Whether any part of [param area] is in view.
func can_see_area(player_id: int, area: Rect2) -> bool:
	return not enabled or player_id == _game.neutral or _any_visible(area, _visions[player_id])


## Whether the player may target this: in view, or a building they remember.
func is_known(player_id: int, target: Health) -> bool:
	if target.owner_id == player_id:
		return true
	var building := target.entity as Building
	if building:
		return _visions[player_id].known.has(target.entity_id) or can_see_area(player_id, building.footprint)
	return can_see_unit(player_id, target.entity as Unit)


func remember(player_id: int, building: Building) -> void:
	_visions[player_id].known[building.entity_id] = BuildingSighting.of(building)


func known_buildings(player_id: int) -> Array[BuildingSighting]:
	return _visions[player_id].known.values()


func recall_building(player_id: int, id: int) -> BuildingSighting:
	return _visions[player_id].known.get(id)


func on_unit_spawned(unit: Unit) -> void:
	_show_unit(unit)


func on_building_spawned(building: Building) -> void:
	_show_building(building)


## Leaves a stand-in if the local player wouldn't know that it is gone.
func on_building_removed(building: Building) -> void:
	var known := _visions[Match.LOCAL_PLAYER].known
	if (known.has(building.entity_id) and building.visible
			and not can_see_area(Match.LOCAL_PLAYER, building.footprint)):
		var ghost := building.create_ghost()
		add_child(ghost)
		ghost.global_position = building.global_position
		_ghosts[building.entity_id] = ghost
		_ghost_states[building.entity_id] = building.save_state()


func _exit_tree() -> void:
	_set_shader(&"fog_enabled", false) # For whatever is shown next.


func save_state() -> Dictionary:
	return {
		players = _visions.map(func(vision: PlayerVision) -> Dictionary: return vision.save_state()),
		ghosts = _ghost_states.values(),
	}


## Call before the buildings are there, since ghosts may stand where something else is now.
func load_state(state: Dictionary) -> void:
	for player_id in _visions.size():
		_visions[player_id].load_state(state.players[player_id], _game)
	for ghost: Dictionary in state.ghosts:
		# Losing it again leaves the same stand-in as before.
		_game.entities.load_building(ghost)
		_game.entities.remove(ghost.id, true)


func _physics_process(_delta: float) -> void:
	var phase := Engine.get_physics_frames() % INTERVAL
	for player_id in _visions.size():
		if phase == player_id * INTERVAL / _visions.size():
			_update(player_id)


func _process(delta: float) -> void:
	_since_update += delta
	var interval := float(INTERVAL) / Engine.physics_ticks_per_second
	_set_shader(&"fog_blend", minf(_since_update / interval, 1.0))


func _set_shader(parameter: StringName, value: Variant) -> void:
	RenderingServer.global_shader_parameter_set(parameter, value)


func _update(player_id: int) -> void:
	if player_id == _game.neutral:
		return # They know no fog; see [method can_see].
	var vision := _visions[player_id]
	if enabled:
		if player_id != Match.LOCAL_PLAYER and not _game.diplomacy.is_taken(player_id):
			return # Nobody plays there.
		vision.update(_viewers(vision, player_id))
	for building in _game.entities.all_buildings():
		if building.owner_id != player_id and not vision.known.has(building.entity_id) \
				and can_see_area(player_id, building.footprint):
			vision.known[building.entity_id] = BuildingSighting.of(building)
	for id: int in vision.known.keys():
		if _game.entities.get_building(id) == null and can_see_area(player_id, vision.known[id].footprint):
			vision.known.erase(id)
	if player_id == Match.LOCAL_PLAYER:
		_present(vision)


## Units standing in the same cell only count once.
func _viewers(vision: PlayerVision, player_id: int) -> Dictionary[Vector2i, float]:
	var viewers: Dictionary[Vector2i, float] = {}
	var reach := _game.day_night.vision()
	for unit in _game.entities.units_of(player_id):
		if _game.terrain.is_indoors(unit.global_position.x):
			continue
		var cell := vision.cell_of(unit.global_position)
		viewers[cell] = maxf(viewers.get(cell, 0.0), unit.data.vision * reach * (CAPTAIN_VISION if unit.led() else 1.0))
	for building in _game.entities.all_buildings():
		if building.owner_id == player_id and building.is_started():
			var cell := vision.cell_of(building.global_position)
			viewers[cell] = maxf(viewers.get(cell, 0.0), building.data.vision * reach)
	for at in _game.ravens.lookouts(player_id):
		var cell := vision.cell_of(at)
		viewers[cell] = maxf(viewers.get(cell, 0.0), Ravens.SEES * reach)
	return viewers


## Updates everything the local player sees.
func _present(vision: PlayerVision) -> void:
	if enabled:
		var recycled := _texture_before
		_texture_before = _texture_now
		_texture_now = recycled
		_texture_now.update(vision.image)
		_set_shader(&"fog_before", _texture_before)
		_set_shader(&"fog_now", _texture_now)
		_set_shader(&"fog_blend", 0.0)
		_since_update = 0.0
	for unit in (_game.entities.awake_units() if enabled else _game.entities.all_units()):
		_show_unit(unit)
	for building in _game.entities.all_buildings():
		_show_building(building)
	_game.forest.refresh(vision.viewed if enabled else ([] as Array[Rect2]))
	for id: int in _ghosts.keys():
		if not vision.known.has(id):
			_ghosts[id].queue_free()
			_ghosts.erase(id)
			_ghost_states.erase(id)


func _show_unit(unit: Unit) -> void:
	unit.visible = can_see_unit(Match.LOCAL_PLAYER, unit)
	unit.squad.show_hidden(unit.is_hidden())


func _show_building(building: Building) -> void:
	var seen := building.owner_id == Match.LOCAL_PLAYER or can_see_area(Match.LOCAL_PLAYER, building.footprint)
	building.visible = seen or _visions[Match.LOCAL_PLAYER].known.has(building.entity_id)
	building.set_in_view(seen)


func _any_visible(area: Rect2, vision: PlayerVision) -> bool:
	var from := vision.cell_of(Vector3(area.position.x, 0, area.position.y))
	var to := vision.cell_of(Vector3(area.end.x - 0.01, 0, area.end.y - 0.01))
	for y in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			if vision.is_visible(Vector2i(x, y)):
				return true
	return false


func _reveal() -> void:
	enabled = false
	_apply_enabled()
	_present(_visions[Match.LOCAL_PLAYER])


func _apply_enabled() -> void:
	_set_shader(&"fog_enabled", enabled)
