class_name PlayerController
extends Node
## Turns local input into selection changes and [Command]s.
##
## Mouse and gamepad share everything through [method pointer]: the mouse position,
## or the centre of the screen on a gamepad, where the camera moves instead.

## Escape was pressed with nothing left to cancel.
signal menu_requested
## The army and what it carries.
signal army_requested
## Another page, by the action that opens it.
signal page_requested(action: StringName)

## An order that waits for a click to say where.
enum Aim { NONE, ATTACK_MOVE, PATROL, ABILITY }

const LAYER_ENTITIES := 2 | 4
const DRAG_THRESHOLD := 8.0
## How close to a shoal one has to point.
const SHOAL_CLICK_RADIUS := 7.0
const DOUBLE_TAP_TIME := 0.35
## Holding select on a gamepad for this long starts painting units.
const PAINT_DELAY := 0.25
const PAINT_RADIUS := 90.0
const PICK_RADIUS_MOUSE := 14.0
const PICK_RADIUS_GAMEPAD := 45.0

@export var game: Match
@export var rig: CameraRig

## How far squads would carry a ladder, and seconds between looks for walls.
const LADDER_RANGE := 24.0
const LOOK_FOR_WALLS := 0.4

var _wall_id := 0
var _next_wall_look := 0.0
var using_gamepad := false
## Whether options were last picked with the keyboard.
var uses_keys := false
## How the selected army stands when sent somewhere: see [ArmyFormation]. With [constant ArmyFormation.Shape.CUSTOM],
## the saved shape in [member custom_slot].
var army_shape := ArmyFormation.Shape.BLOCK
## The build bar shows what can be built rather than what the chosen buildings offer; a new selection resets it.
var showing_buildings := false
## Whether the building menu is open. Otherwise there is only a button for it.
var build_open := false
var custom_slot := 0
var aiming := Aim.NONE
## What the next click uses while aiming an ability.
var aimed_ability: Ability
## Whether the interface explains things, rather than only naming them.
var details := false
## While a menu is open, input goes there instead of to the world.
var menu_open := false:
	set(value):
		menu_open = value
		_select_held = false
		captain_changed()

var _select_held := false
var _select_time := 0.0
var _drag_start := Vector2.ZERO
var _last_tap_time := -INF
var _last_tap_type: StringName
var _last_built: BuildingData
var _train_index := 0
## Whether part of a wall was ordered since placement began; the rest is queued behind it.
var _wall_started := false
## Whether the drag that is going on draws a box, and whether it moved the map.
var _boxing := false
var _dragged := false
## The keep looked at last.
var _keep_index := -1
## The idle worker selected last.
var _idle_index := -1

@onready var selection: Selection = $Selection
@onready var ghost: PlacementGhost = $PlacementGhost
## First person. While that is on, nothing else here takes any input.
@onready var captain: Captain = $Captain


func _ready() -> void:
	captain.setup(game, self)
	EventBus.selection_changed.connect(func(_selected: Array[Selectable]) -> void: showing_buildings = false)
	var mark := CaptainMark.new()
	mark.setup(self)
	game.add_child.call_deferred(mark)


func pointer() -> Vector2:
	if using_gamepad:
		return get_viewport().get_visible_rect().get_center()
	return get_viewport().get_mouse_position()


## The mouse drag rectangle, or an empty one when not dragging.
func drag_rect() -> Rect2:
	if using_gamepad or not _select_held or not _boxing or pointer().distance_to(_drag_start) < DRAG_THRESHOLD:
		return Rect2()
	return Rect2(_drag_start, pointer() - _drag_start).abs()


func is_painting() -> bool:
	return using_gamepad and _select_held and _select_time >= PAINT_DELAY


## Own finished buildings in the selection.
func selected_buildings() -> Array[Building]:
	var result: Array[Building] = []
	for item in selection.items():
		var building := item.entity as Building
		if building and building.owner_id == Match.LOCAL_PLAYER and building.is_complete():
			result.append(building)
	return result


## Those of them that can be opened and barred.
func selected_gates() -> Array[Building]:
	return selected_buildings().filter(func(b: Building) -> bool: return b.is_gate())


## Opens all selected gates to everybody, bars them, or lets only one's own through again.
func cycle_gates() -> void:
	var gates := selected_gates()
	if gates.is_empty():
		return
	var ids := PackedInt32Array()
	for building in gates:
		ids.append(building.entity_id)
	game.commands.submit(GateCommand.new(Match.LOCAL_PLAYER, ids, wrapi(gates[0].gate + 1, 0, Building.Gate.size())))
	Audio.play(&"order")


## Those of them that train units.
func selected_producers() -> Array[Building]:
	return selected_buildings().filter(func(b: Building) -> bool: return not b.trainable().is_empty())


## What the selected buildings offer between them: [UnitData] to train, then
## [BuildingTier] to upgrade to, and any [Technology] that goes on a section of wall.
func building_options() -> Array[Resource]:
	var units: Array[Resource] = []
	var tiers: Array[Resource] = []
	for building in selected_buildings():
		for unit in building.trainable():
			if unit not in units:
				units.append(unit)
		var tier := building.upgrader.next()
		if tier and not building.upgrader.is_working() and tier not in tiers:
			tiers.append(tier)
	var decisions: Array[Resource] = []
	if selected_buildings().size() == 1:
		decisions.assign(game.digs.choices(selected_buildings()[0]))
		decisions.append_array(game.town_walls.plans(selected_buildings()[0]))
		if selected_buildings()[0].data.id == &"market":
			decisions.append_array(game.trade.wholesale(Match.LOCAL_PLAYER))
	return units + tiers + _wall_fittings() + decisions


func _wall_fittings() -> Array[Resource]:
	var found: Array[Resource] = []
	for building in selected_buildings():
		if building.data.is_wall:
			for technology in game.research.tree(building.data.id, Match.LOCAL_PLAYER):
				if (technology not in found and technology.is_fitting
						and game.research.status(building, technology) == ResearchSystem.Status.AVAILABLE):
					found.append(technology)
	return found


func idle_workers() -> Array[Unit]:
	return game.entities.units_of(Match.LOCAL_PLAYER).filter(func(unit: Unit) -> bool:
		return unit.owner_id == Match.LOCAL_PLAYER and unit.data.can_build() and unit.is_idle())


## Each time, goes on to the next one.
func select_idle_worker() -> void:
	var idle := idle_workers()
	if idle.is_empty():
		EventBus.notice.emit(Match.LOCAL_PLAYER, "Every worker is busy")
		return
	_idle_index = (_idle_index + 1) % idle.size()
	selection.replace([idle[_idle_index].selectable])
	rig.look_at_point(idle[_idle_index].global_position)


## The next click gives this order.
func aim(order: Aim) -> void:
	ghost.stop()
	aiming = order


## Units drop their orders; buildings take back what they started last, or send out their garrison.
func stop() -> void:
	for building in selected_buildings():
		if building.producer.queue().is_empty() and building.garrison.size() > 0:
			game.commands.submit(ReleaseCommand.new(Match.LOCAL_PLAYER, building.entity_id))
			continue
		game.commands.submit(CancelTrainingCommand.new(Match.LOCAL_PLAYER, building.entity_id))
	game.commands.submit(StopCommand.new(Match.LOCAL_PLAYER, selection.unit_ids()))


func demolish() -> void:
	for item in selection.items():
		if item.entity is Building:
			game.commands.submit(DemolishCommand.new(Match.LOCAL_PLAYER, item.entity_id))


## The selected building, if it can be turned and moved.
func movable() -> Building:
	var chosen := selected_buildings()
	return chosen[0] if chosen.size() == 1 and chosen[0].data.can_move() and not chosen[0].breached else null


## Turns it on the spot. What stands already and is longer than wide only turns around, since anything else means to
## take it down; see [method move_building].
func turn_building() -> void:
	var building := movable()
	if building:
		var is_square := building.data.size.x == building.data.size.y
		var turns := (building.turns + (2 if building.is_started() and not is_square else 1)) % 4
		var cells := building.cells if is_square or building.is_started() else game.placement.cells_at(building.data, building.global_position, turns)
		game.commands.submit(MoveBuildingCommand.new(Match.LOCAL_PLAYER, building.entity_id, cells.position, turns))


func move_building() -> void:
	var building := movable()
	if building:
		_select_held = false
		aiming = Aim.NONE
		ghost.stop()
		ghost.start(building.data, building)


## The option that the train button would pick.
func highlighted_option() -> Resource:
	var options := building_options()
	return options[posmod(_train_index, options.size())] if options else null


func choose(option: Resource) -> void:
	if option is UnitData:
		train(option)
	elif option is BuildingTier:
		upgrade(option)
	elif option is Technology:
		_fit(option)
	elif option is WallPlan:
		game.commands.submit(WallPlanCommand.new(Match.LOCAL_PLAYER, selected_buildings()[0].entity_id, option.id))
	elif option is Wholesale:
		game.commands.submit(WholesaleCommand.new(Match.LOCAL_PLAYER, option.kind))
	elif option is DigChoice:
		game.commands.submit(DigCommand.new(Match.LOCAL_PLAYER, selected_buildings()[0].entity_id, option.id))


## Trains at whichever selected building has the shortest queue.
func train(unit: UnitData) -> void:
	for i in MANY if Input.is_action_pressed(&"queue") else 1:
		_train_one(unit)


func _train_one(unit: UnitData) -> void:
	var best: Building = null
	for building in selected_producers():
		if building.producer.can_train(unit) and (best == null
				or building.producer.queue().size() < best.producer.queue().size()):
			best = building
	if best:
		game.commands.submit(TrainCommand.new(Match.LOCAL_PLAYER, best.entity_id, unit.id))


## Upgrades one of the selected buildings at a time, but every section of a wall.
func upgrade(tier: BuildingTier) -> void:
	for building in selected_buildings():
		if building.upgrader.next() == tier and not building.upgrader.is_working():
			game.commands.submit(UpgradeCommand.new(Match.LOCAL_PLAYER, building.entity_id))
			if not building.data.is_wall:
				return


## Puts a tower or gate on every selected section of wall.
func _fit(technology: Technology) -> void:
	for building in selected_buildings():
		if game.research.status(building, technology) == ResearchSystem.Status.AVAILABLE:
			game.commands.submit(ResearchCommand.new(Match.LOCAL_PLAYER, building.entity_id, technology.id))


## The selected units that could put up that.
func builders_for(data: BuildingData) -> PackedInt32Array:
	var ids := PackedInt32Array()
	for id in selection.unit_ids():
		if game.entities.get_unit(id).data.can_place(data):
			ids.append(id)
	return ids


## What the selected units can put up: anything for workers, settlements for caravans, and a camp for soldiers in the
## evening.
func placeable() -> Array[BuildingData]:
	return game.buildings.filter(func(data: BuildingData) -> bool:
		return (not builders_for(data).is_empty() and game.builds(data, Match.LOCAL_PLAYER) and (not data.is_camp or game.rest.is_evening())
				and (not data.is_effigy or _is_near_fallen_enemy())))


## What workers could put up, offered from above when nobody who builds is chosen; free workers then go and build it
## (see [FreeHands]).
func buildable() -> Array[BuildingData]:
	return game.buildings.filter(func(data: BuildingData) -> bool:
		return game.builds(data, Match.LOCAL_PLAYER) and not data.is_camp and not data.is_effigy)


## What the build bar offers: what the chosen builders can put up; else what the chosen buildings offer; else, with
## nothing that offers anything chosen, everything that workers can build.
## With [member showing_buildings], buildings even when the chosen buildings offer something.
func offered() -> Array[Resource]:
	var wanted: Array[Resource] = []
	wanted.assign(placeable())
	if wanted.is_empty() and not showing_buildings:
		wanted.assign(building_options())
	if wanted.is_empty():
		wanted.assign(buildable())
	return wanted


## Whether the bar could show either what the chosen buildings offer or what can be built, and so has a tab for each.
func has_orders_and_buildings() -> bool:
	return placeable().is_empty() and not building_options().is_empty()


func _is_near_fallen_enemy() -> bool:
	for id in selection.unit_ids():
		if game.burials.enemy_near(game.entities.get_unit(id).global_position, Match.LOCAL_PLAYER, BurialSystem.RAISING):
			return true
	return false


## A building is being dragged off the build bar; see [BuildDrop].
var dragging := false


## Starts dragging a building off the bar: it shows where it would go until let go. Returns it, or null if it can't be
## placed now. Not for walls and other lines, which are drawn by dragging.
func drag_building(data: BuildingData) -> BuildingData:
	if data.is_line():
		return null
	begin_placement(data)
	dragging = ghost.is_active() and ghost.data == data
	return data if dragging else null


## Let go over the land: plans it there, for the first free workers to put up.
func drop_building() -> void:
	dragging = false
	if ghost.is_active():
		_confirm_placement()
		ghost.stop()


func begin_placement(data: BuildingData) -> void:
	if builders_for(data).is_empty() and data not in buildable():
		EventBus.notice.emit(Match.LOCAL_PLAYER, "Select a builder first")
		return
	_select_held = false
	_last_built = data
	_wall_started = false
	ghost.stop()
	ghost.start(data)


func _input(event: InputEvent) -> void:
	if game.rest.sleeping:
		if event.is_pressed() and not event.is_echo():
			game.rest.wake(false)
			get_viewport().set_input_as_handled()
		return
	note_device(event)


## Called before the GUI, so that device switching is noticed even over buttons.
func note_device(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion
			and absf((event as InputEventJoypadMotion).axis_value) > 0.5):
		_set_gamepad(true)
	elif event is InputEventMouse or event is InputEventKey:
		_set_gamepad(false)
	if event is InputEventMouseMotion:
		uses_keys = false


func _process(delta: float) -> void:
	if captain.is_active():
		return
	# Polled because a trigger sends many events per pull.
	if Input.is_action_just_pressed(&"attack_move") and not menu_open and not ghost.is_active():
		_issue_move(true)
	if ghost.is_active():
		if game.entities.get_building(ghost.moves) == null if ghost.moves else builders_for(ghost.data).is_empty() and ghost.data not in buildable():
			ghost.stop()
		else:
			var ground: Variant = _ground_under_pointer()
			ghost.visible = ground != null
			if ground != null:
				ghost.update(game, ground, Match.LOCAL_PLAYER)
	_drop_hidden_from_selection()
	if aiming != Aim.NONE and selection.unit_ids().is_empty():
		aiming = Aim.NONE
	if _select_held:
		_select_time += delta
		if is_painting():
			var center := pointer()
			selection.add(_own_units_where(func(at: Vector2) -> bool:
				return at.distance_to(center) <= PAINT_RADIUS))


## Enemies that slipped into the fog.
func _drop_hidden_from_selection() -> void:
	var shown := selection.items().filter(
			func(item: Selectable) -> bool: return item.entity.visible)
	if shown.size() < selection.items().size():
		selection.replace(shown)


func _unhandled_input(event: InputEvent) -> void:
	if menu_open or captain.is_active() or event.is_echo() or _handle_command_keys(event) or _handle_control_group(event):
		return
	if aiming != Aim.NONE and _handle_aim(event):
		return
	var motion := event as InputEventMouseMotion
	if motion and _select_held and not _boxing and (_dragged or pointer().distance_to(_drag_start) >= DRAG_THRESHOLD):
		rig.drag(motion.position - motion.relative if _dragged else _drag_start, motion.position)
		_dragged = true
		return
	var held := event is InputEventJoypadButton and Input.is_action_pressed(&"queue")
	if (event.is_action_pressed(&"lead") and event is InputEventKey) or (held and event.is_action_pressed(&"build_menu")):
		lead()
	elif event.is_action_pressed(&"sneak") or (held and event.is_action_pressed(&"cancel")):
		sneak()
	elif event.is_action_pressed(&"night_watch") or (held and event.is_action_pressed(&"select_screen") and event is InputEventJoypadButton):
		keep_watch()
	elif event.is_action_pressed(&"raise_ladder") or (held and event.is_action_pressed(&"select_army")):
		if village_to_sack():
			sack()
		elif ladder_wall() and not can_blast():
			raise_ladder()
		else:
			lay_trap()
	elif event.is_action_pressed(&"details") or (held and event.is_action_pressed(&"go_home")):
		details = not details
	elif event.is_action_pressed(&"cancel"):
		if ghost.is_active():
			ghost.stop()
		elif build_open:
			build_open = false
			showing_buildings = false
		elif selection.items().is_empty() and event is InputEventKey:
			menu_requested.emit()
		else:
			selection.replace([])
	elif event.is_action_pressed(&"build_menu"):
		if building_options() and placeable().is_empty() and not showing_buildings:
			choose(highlighted_option())
		elif not build_open and event is InputEventKey:
			build_open = true # Once to look at it, and again to begin.
		else:
			build_open = true
			_cycle_building(1 if ghost.is_active() else 0)
	elif ghost.is_active() and _handle_placement(event):
		pass
	elif event.is_action_pressed(&"build_rotate") and movable():
		if Input.is_action_pressed(&"queue"):
			move_building()
		else:
			turn_building()
	elif event.is_action_pressed(&"select"):
		_boxing = Settings.drag_map == 0 or Input.is_action_pressed(&"queue")
		_dragged = false
		_select_held = true
		_select_time = 0.0
		_drag_start = pointer()
	elif event.is_action_released(&"select") and _select_held:
		_finish_select()
	elif event.is_action_pressed(&"order"):
		_issue_order()
	elif event.is_action_pressed(&"patrol") or (event.is_action_pressed(&"stance") and event is InputEventJoypadButton
			and Input.is_action_pressed(&"queue")):
		_issue_move(true, true)
	elif event.is_action_pressed(&"stance"):
		cycle_stance()
	elif event.is_action_pressed(&"build_next"):
		_train_index += 1
		uses_keys = true
	elif event.is_action_pressed(&"build_prev"):
		_train_index -= 1
		uses_keys = true
	elif event.is_action_pressed(&"ability") or (event.is_action_pressed(&"stop") and event is InputEventJoypadButton
			and Input.is_action_pressed(&"queue")):
		use_abilities()
	elif event.is_action_pressed(&"stop"):
		stop()
	elif event.is_action_pressed(&"sleep") or (event.is_action_pressed(&"demolish") and event is InputEventJoypadButton
			and Input.is_action_pressed(&"queue")):
		game.rest.sleep()
	elif event.is_action_pressed(&"demolish"):
		demolish()
	elif event.is_action_pressed(&"idle_worker"):
		select_idle_worker()
	elif event.is_action_pressed(&"go_home"):
		_look_at_next_keep()
	elif event.is_action_pressed(&"select_army"):
		# Caravans had better not go to war with it, and the watch stays at home.
		var army := _own_units_where(func(_at: Vector2) -> bool: return true, false)
		selection.replace(army.filter(func(item: Selectable) -> bool: return not (item.entity as Unit).data.is_caravan and not game.watch.has(item.entity as Unit)))
	elif event.is_action_pressed(&"select_screen"):
		selection.replace(_own_units_where(func(_at: Vector2) -> bool: return true))


## For places that aren't under the pointer, such as on the minimap.
func move_selection_to(point: Vector3) -> void:
	var ids := selection.unit_ids()
	if ids:
		_send(ids, point, Input.is_action_pressed(&"queue"), false)


func _look_at_next_keep() -> void:
	var keeps := game.entities.all_buildings().filter(
			func(b: Building) -> bool: return b.owner_id == Match.LOCAL_PLAYER and b.data.is_base)
	if keeps:
		_keep_index = (_keep_index + 1) % keeps.size()
		rig.look_at_point(keeps[_keep_index].global_position)
	else: # Still on the road.
		var units := game.entities.units_of(Match.LOCAL_PLAYER)
		units.sort_custom(func(a: Unit, b: Unit) -> bool: return a.data.is_caravan and not b.data.is_caravan)
		if units:
			rig.look_at_point(units[0].global_position)


func _handle_aim(event: InputEvent) -> bool:
	if event.is_action_pressed(&"select") and aiming == Aim.ABILITY:
		var ground: Variant = _ground_under_pointer()
		if ground != null:
			game.commands.submit(AbilityCommand.new(Match.LOCAL_PLAYER, selection.unit_ids(), aimed_ability.id, ground))
	elif event.is_action_pressed(&"select"):
		_issue_move(true, aiming == Aim.PATROL)
	elif not (event.is_action_pressed(&"order") or event.is_action_pressed(&"cancel")):
		return false
	aiming = Aim.NONE
	return true


func _handle_placement(event: InputEvent) -> bool:
	if event.is_action_pressed(&"select"):
		if ghost.data.is_line():
			_update_ghost()
			ghost.begin_line()
		else:
			_confirm_placement()
	elif event.is_action_released(&"select") and ghost.is_drawing():
		_confirm_wall()
	elif event.is_action_pressed(&"order"):
		ghost.stop()
	elif event.is_action_pressed(&"build_rotate"):
		ghost.turns = (ghost.turns + 1) % 4
	elif event.is_action_pressed(&"build_next"):
		_cycle_building(1)
	elif event.is_action_pressed(&"build_prev"):
		_cycle_building(-1)
	else:
		return false
	return true


func _confirm_placement() -> void:
	if not _update_ghost():
		return
	if ghost.result != PlacementSystem.Result.OK:
		EventBus.notice.emit(Match.LOCAL_PLAYER, PlacementSystem.describe(ghost.result))
		return
	if ghost.moves:
		game.commands.submit(MoveBuildingCommand.new(Match.LOCAL_PLAYER, ghost.moves, ghost.cells.position, ghost.turns))
		ghost.stop()
		return
	var queued := Input.is_action_pressed(&"queue")
	game.commands.submit(BuildCommand.new(Match.LOCAL_PLAYER, builders_for(ghost.data),
			ghost.data.id, ghost.cells.position, ghost.turns, queued))
	if not queued:
		ghost.stop()


## Placement goes on afterwards, for the next stretch.
func _confirm_wall() -> void:
	if not _update_ghost():
		ghost.end_line()
		return
	var queued := _wall_started or Input.is_action_pressed(&"queue")
	game.commands.submit(BuildWallCommand.new(Match.LOCAL_PLAYER, selection.unit_ids(true),
			ghost.data.id, ghost.line[0], ghost.line[-1], queued, Earthworks.LIFTS[ghost.turns] if ghost.data.is_earthwork else 0.0))
	_wall_started = true
	ghost.end_line()


## The pointer may have moved since the ghost was last drawn. Returns false off the map.
func _update_ghost() -> bool:
	var ground: Variant = _ground_under_pointer()
	if ground != null:
		ghost.update(game, ground, Match.LOCAL_PLAYER)
	return ground != null


func _cycle_building(step: int) -> void:
	var choices := placeable()
	if choices.is_empty():
		choices = buildable() # Free workers build it, whatever is chosen.
	if choices:
		begin_placement(choices[posmod(maxi(choices.find(ghost.data if ghost.is_active() else _last_built), 0) + step, choices.size())])
	else:
		EventBus.notice.emit(Match.LOCAL_PLAYER, "Select a builder first")


func _handle_control_group(event: InputEvent) -> bool:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.physical_keycode < KEY_0 or key.physical_keycode > KEY_9:
		return false
	var index := key.physical_keycode - KEY_0
	if index >= 1 and index <= Sections.COUNT: # 0 and 9 remember whatever one likes.
		if key.is_command_or_control_pressed():
			assign_section(index)
		else:
			select_section(index)
	elif key.is_command_or_control_pressed():
		selection.store_group(index)
	else:
		selection.recall_group(index)
	return true


func _finish_select() -> void:
	var box := drag_rect()
	var painted := is_painting()
	_select_held = false
	if painted or _dragged:
		return
	var adding := Input.is_action_pressed(&"queue")
	if box.has_area():
		var units := _own_units_where(func(at: Vector2) -> bool: return box.has_point(at))
		if adding:
			selection.add(units)
		else:
			selection.replace(units)
		return

	var picked := _pick()
	if picked == null:
		if not adding:
			selection.replace([])
		return
	var now := Time.get_ticks_msec() / 1000.0
	var double_tap := now - _last_tap_time < DOUBLE_TAP_TIME and _last_tap_type == picked.type_id
	_last_tap_time = now
	_last_tap_type = picked.type_id
	if double_tap and picked.entity is Unit and picked.owner_id == Match.LOCAL_PLAYER:
		var same_type := _own_units_where(func(_at: Vector2) -> bool: return true).filter(
				func(item: Selectable) -> bool: return item.type_id == picked.type_id)
		selection.add(same_type)
	elif double_tap and _is_own_wall(picked):
		selection.add(_connected_wall(picked.entity as Building))
	elif adding and picked.owner_id == Match.LOCAL_PLAYER:
		selection.toggle(picked)
	else:
		selection.replace([picked])


func _is_own_wall(item: Selectable) -> bool:
	return item.entity is Building and (item.entity as Building).data.is_wall and item.owner_id == Match.LOCAL_PLAYER


## Every section that hangs together with [param start].
func _connected_wall(start: Building) -> Array[Selectable]:
	var found: Dictionary[int, Selectable] = {start.entity_id: start.selectable}
	var open: Array[Building] = [start]
	while open:
		var cell := open.pop_back().cells.position as Vector2i
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := game.entities.get_building(game.placement.building_id_in(cell + step))
			if next and not found.has(next.entity_id) and _is_own_wall(next.selectable):
				found[next.entity_id] = next.selectable
				open.append(next)
	return found.values()


func _issue_order() -> void:
	var ids := selection.unit_ids()
	if ids.is_empty():
		_set_rally()
		return
	var queued := Input.is_action_pressed(&"queue")
	var picked := _pick(true)
	if picked and picked.owner_id != Match.LOCAL_PLAYER:
		game.commands.submit(AttackCommand.new(Match.LOCAL_PLAYER, ids, picked.entity_id, queued))
		Audio.play(&"order")
		return
	var boat := picked.entity as Unit if picked else null
	if boat and boat.data.carries > 0 and Array(ids).any(func(id: int) -> bool: return not game.entities.get_unit(id).data.is_boat):
		game.commands.submit(BoardCommand.new(Match.LOCAL_PLAYER, ids, boat.entity_id))
		Audio.play(&"order")
		return
	var building := picked.entity as Building if picked else null
	if building and building.owner_id == Match.LOCAL_PLAYER and (not building.is_complete() or
			(building.needs_repair() and selection.unit_ids(true))):
		game.commands.submit(AssistBuildCommand.new(Match.LOCAL_PLAYER, ids, building.entity_id, queued))
		Audio.play(&"order")
		return
	if building and building.owner_id == Match.LOCAL_PLAYER and _wants_in(building, ids):
		game.commands.submit(GarrisonCommand.new(Match.LOCAL_PLAYER, ids, building.entity_id, queued))
		Audio.play(&"order")
		return
	# On a market, mine the vein below it.
	var ground: Variant = building.global_position if building and building.data.walkway == 0.0 else _ground_under_pointer()
	var workers := selection.unit_ids(true)
	var source: Variant = game.economy.gatherable_at(Match.LOCAL_PLAYER, ground) if ground != null else null
	if source != null and workers.size() == ids.size():
		game.commands.submit(GatherCommand.new(Match.LOCAL_PLAYER, workers, source, ground, queued))
		Audio.play(&"order")
		return
	var fishers := Array(ids).filter(func(id: int) -> bool: return game.entities.get_unit(id).data.fish_rate > 0.0)
	if ground != null and fishers.size() == ids.size() and game.water.shoal_near(ground, SHOAL_CLICK_RADIUS) != WaterSystem.NOWHERE:
		game.commands.submit(FishCommand.new(Match.LOCAL_PLAYER, ids, ground, queued))
		Audio.play(&"order")
		return
	_issue_move(false)


## Selected boats with units aboard.
func laden_boats() -> PackedInt32Array:
	var ids := PackedInt32Array()
	for id in selection.unit_ids():
		if game.entities.get_unit(id).passengers:
			ids.append(id)
	return ids


## Lets everyone off right there, if there is a shore.
func land() -> void:
	for id in laden_boats():
		game.commands.submit(LandCommand.new(Match.LOCAL_PLAYER, PackedInt32Array([id]), game.entities.get_unit(id).global_position))


func _wants_in(building: Building, ids: PackedInt32Array) -> bool:
	return (building.needs_lord() or building.garrison.capacity() > 0) and Array(ids).any(func(id: int) -> bool:
		return game.entities.get_unit(id).can_garrison())


func _set_rally() -> void:
	var ground: Variant = _ground_under_pointer()
	if ground != null:
		for building: Building in selected_producers() + selected_buildings().filter(func(b: Building) -> bool: return b.data.is_aviary):
			game.commands.submit(RallyCommand.new(Match.LOCAL_PLAYER, building.entity_id, ground))


func _issue_move(aggressive: bool, patrol := false) -> void:
	var ids := selection.unit_ids()
	var ground := _place_under_pointer()
	if not ids.is_empty():
		_send(ids, ground, Input.is_action_pressed(&"queue") and not patrol, aggressive, patrol)
		Audio.play(&"order")


## Those who march with an army go in the formations of their sections; workers, wagons and boats just go, as do patrols and a
## shape of one's own.
func _send(ids: PackedInt32Array, to: Vector3, queued: bool, aggressive: bool, patrol := false) -> void:
	var marching := PackedInt32Array()
	if not patrol and army_shape != ArmyFormation.Shape.CUSTOM:
		for id in ids:
			if Sections.marches(game.entities.get_unit(id)):
				marching.append(id)
	if marching:
		var order := SectionCommand.new(Match.LOCAL_PLAYER, marching, SectionCommand.What.GO)
		order.target = to
		order.queued = queued
		order.aggressive = aggressive
		game.commands.submit(order)
	var others := PackedInt32Array(Array(ids).filter(func(id: int) -> bool: return id not in marching))
	if others:
		var command := MoveCommand.new(Match.LOCAL_PLAYER, others, to, queued, aggressive)
		command.patrol = patrol
		_shape(command)
		game.commands.submit(command)


## Gives a move the chosen formation, if it is more than the plain square.
func _shape(command: MoveCommand) -> void:
	if army_shape == ArmyFormation.Shape.BLOCK and not ids_mixed_kinds(command.unit_ids):
		return
	command.shape = army_shape
	if army_shape == ArmyFormation.Shape.CUSTOM:
		var saved := ArmyFormation.load_slot(custom_slot)
		command.custom = saved[0]
		command.custom_kinds = saved[1]


## Whether these squads are of more than one kind, and so stand better arranged by it.
func ids_mixed_kinds(ids: PackedInt32Array) -> bool:
	var kinds := {}
	for id in ids:
		var unit := game.entities.get_unit(id)
		if unit:
			kinds[ArmyFormation.kind_of(unit.data)] = true
	return kinds.size() > 1


## The squads that go to war: not workers, caravans, boats or lords.
func army() -> Array[Unit]:
	return game.entities.units_of(Match.LOCAL_PLAYER).filter(func(unit: Unit) -> bool:
		return (unit.visible and not unit.data.can_build() and not unit.data.is_caravan and not unit.data.is_boat
				and not unit.data.is_lord and unit.led() == null))


## Picks every squad of the army of that kind, or all of it for -1. With the queue key, adds them.
func select_kind(kind: int) -> void:
	var picked: Array[Selectable] = []
	for unit in army():
		if kind < 0 or ArmyFormation.is_of(unit.data, kind as ArmyFormation.Kind):
			picked.append(unit.selectable)
	if picked.is_empty():
		EventBus.notice.emit(Match.LOCAL_PLAYER, "No %s in the army" % ("squads" if kind < 0 else ArmyFormation.KIND_NAMES[kind].to_lower()))
		return
	if Input.is_action_pressed(&"queue"):
		for item in selection.items():
			if item not in picked:
				picked.append(item)
	selection.replace(picked)


## Chooses how the selected army stands, and has it form up so where it is, facing the way it faces now.
func set_shape(shape: ArmyFormation.Shape, slot := 0) -> void:
	if shape == ArmyFormation.Shape.CUSTOM and ArmyFormation.load_slot(slot)[0].is_empty():
		EventBus.notice.emit(Match.LOCAL_PLAYER, "Nothing saved there yet: Ctrl-click to save how the selected stand")
		return
	army_shape = shape
	custom_slot = slot
	var units: Array[Unit] = []
	for id in selection.unit_ids():
		units.append(game.entities.get_unit(id))
	if units.is_empty():
		return
	Audio.play(&"order")
	if shape != ArmyFormation.Shape.CUSTOM:
		var order := SectionCommand.new(Match.LOCAL_PLAYER, selection.unit_ids(), SectionCommand.What.FORM)
		order.shape = shape
		game.commands.submit(order)
		return
	var facing := _facing_of(units)
	var middle := Vector3.ZERO
	for unit in units:
		middle += unit.global_position / units.size()
	var command := MoveCommand.new(Match.LOCAL_PLAYER, selection.unit_ids(), middle)
	command.facing = facing
	command.shape = shape
	var saved := ArmyFormation.load_slot(slot)
	command.custom = saved[0]
	command.custom_kinds = saved[1]
	game.commands.submit(command)


## The formation of the first of the selected, or a line.
func shown_shape() -> ArmyFormation.Shape:
	if army_shape == ArmyFormation.Shape.CUSTOM:
		return army_shape
	for id in selection.unit_ids():
		var unit := game.entities.get_unit(id)
		if unit and Sections.marches(unit):
			return game.sections.shape_of(Match.LOCAL_PLAYER, Sections.of(unit))
	return ArmyFormation.Shape.LINE


## Picks everyone of that section; with the queue key, adds them.
func select_section(number: int) -> void:
	var picked: Array[Selectable] = []
	for unit in army():
		if Sections.of(unit) == number:
			picked.append(unit.selectable)
	if picked.is_empty():
		EventBus.notice.emit(Match.LOCAL_PLAYER, "Nobody is in section %s. Ctrl+%d puts the selected in it" % [Sections.NUMERALS[number], number])
		return
	if Input.is_action_pressed(&"queue"):
		for item in selection.items():
			if item not in picked:
				picked.append(item)
	selection.replace(picked)


## Puts the selected in that section.
func assign_section(number: int) -> void:
	var ids := PackedInt32Array(Array(selection.unit_ids()).filter(func(id: int) -> bool: return Sections.marches(game.entities.get_unit(id))))
	if ids.is_empty():
		EventBus.notice.emit(Match.LOCAL_PLAYER, "Select squads first")
		return
	var order := SectionCommand.new(Match.LOCAL_PLAYER, ids, SectionCommand.What.ASSIGN)
	order.number = number
	game.commands.submit(order)
	EventBus.notice.emit(Match.LOCAL_PLAYER, "They are section %s now" % Sections.NUMERALS[number])


## Orders for the whole of what is chosen, as in a field battle: charge whatever is nearest, hold where they stand, or
## advance or fall back so far, keeping the formation.
enum ArmyOrder { CHARGE, HOLD, ADVANCE, FALL_BACK }
const ARMY_ORDER_NAMES: PackedStringArray = ["Charge", "Hold", "Advance", "Fall back"]
const ARMY_ORDER_TIPS: PackedStringArray = [
	"At the nearest enemy, and fight whoever they meet",
	"Stand where they are and don't chase anyone",
	"Forward %d m, keeping the formation",
	"Back %d m, keeping the formation",
]
const ARMY_STEP := 15.0


func army_order(what: ArmyOrder) -> void:
	var ids := selection.unit_ids()
	var units: Array[Unit] = []
	for id in ids:
		var unit := game.entities.get_unit(id)
		if unit and not unit.data.can_build():
			units.append(unit)
	if units.is_empty():
		EventBus.notice.emit(Match.LOCAL_PLAYER, "Select squads first")
		return
	ids = PackedInt32Array(units.map(func(u: Unit) -> int: return u.entity_id))
	var middle := Vector3.ZERO
	for unit in units:
		middle += unit.global_position / units.size()
	if what == ArmyOrder.CHARGE and _nearest_enemy(middle) == null:
		EventBus.notice.emit(Match.LOCAL_PLAYER, "No enemy in sight")
		return
	game.commands.submit(SectionCommand.new(Match.LOCAL_PLAYER, ids, ([SectionCommand.What.CHARGE, SectionCommand.What.HOLD,
			SectionCommand.What.ADVANCE, SectionCommand.What.FALL_BACK] as Array[SectionCommand.What])[what]))
	EventBus.notice.emit(Match.LOCAL_PLAYER, ARMY_ORDER_NAMES[what])
	Audio.play(&"order")


## The nearest enemy that can be seen, or null.
func _nearest_enemy(from: Vector3) -> Unit:
	var best: Unit = null
	for unit in game.entities.all_units():
		if (unit.visible and game.combat.are_enemies(Match.LOCAL_PLAYER, unit.owner_id) and not unit.health.is_dead()
				and (best == null or unit.global_position.distance_squared_to(from) < best.global_position.distance_squared_to(from))):
			best = unit
	return best


## Saves how the selected squads stand now, to use again on any others.
func save_shape(slot: int) -> void:
	var units: Array[Unit] = []
	for id in selection.unit_ids():
		units.append(game.entities.get_unit(id))
	if units.size() < 2:
		EventBus.notice.emit(Match.LOCAL_PLAYER, "Select the squads whose places to save")
		return
	var spacing := 0.0
	for unit in units:
		spacing = maxf(spacing, unit.data.radius * 2.0 + MoveCommand.GAP)
	var shape := ArmyFormation.capture(units, _facing_of(units), spacing)
	ArmyFormation.save_slot(slot, shape[0], shape[1])
	army_shape = ArmyFormation.Shape.CUSTOM
	custom_slot = slot
	EventBus.notice.emit(Match.LOCAL_PLAYER, "Formation %d saved" % (slot + 1))


## Which way they face, between them; ahead of the camera if they face every way.
func _facing_of(units: Array[Unit]) -> Vector3:
	var sum := Vector3.ZERO
	for unit in units:
		sum += -unit.global_basis.z * Vector3(1, 0, 1)
	if sum.length() < 0.3 * units.size():
		sum = -rig.camera.global_basis.z * Vector3(1, 0, 1)
	return sum.normalized() if sum.length() > 0.01 else Vector3.FORWARD


## With Alt: 1 to 6 pick the army or a kind of it, Q W E R T Y U set a formation, 7 to 0 a saved one; with Ctrl too,
## 7 to 0 save one. Looked at before anything else, so that the same keys without Alt keep their meaning.
## With the queue key, so many squads are trained at once.
const MANY := 5
const SHAPE_KEYS: Array[Key] = [KEY_Q, KEY_W, KEY_E, KEY_R, KEY_T, KEY_Y, KEY_U]


func _handle_command_keys(event: InputEvent) -> bool:
	var key := event as InputEventKey
	if key == null or not key.pressed or not key.alt_pressed:
		return false
	if key.physical_keycode in SHAPE_KEYS:
		set_shape(SHAPE_KEYS.find(key.physical_keycode) as ArmyFormation.Shape)
	elif key.physical_keycode >= KEY_1 and key.physical_keycode <= KEY_6:
		select_kind(key.physical_keycode - KEY_1 - 1)
	elif key.physical_keycode in [KEY_7, KEY_8, KEY_9, KEY_0]:
		var slot := posmod(key.physical_keycode - KEY_7, 10)
		if key.is_command_or_control_pressed():
			save_shape(slot)
		else:
			set_shape(ArmyFormation.Shape.CUSTOM, slot)
	else:
		return false
	return true


## Goes on in first person, as the captain of a selected unit, or else of the one closest to where the camera looks.
func lead() -> void:
	var able := Array(selection.unit_ids()).map(game.entities.get_unit).filter(func(u: Unit) -> bool: return u.data.can_be_led())
	if able.is_empty() and selection.unit_ids().is_empty():
		able = game.entities.units_of(Match.LOCAL_PLAYER).filter(func(u: Unit) -> bool: return u.data.can_be_led())
	if able.is_empty():
		EventBus.notice.emit(Match.LOCAL_PLAYER, "You can only be a soldier on foot")
		return
	able.sort_custom(func(a: Unit, b: Unit) -> bool:
		if (a == captain.own()) != (b == captain.own()):
			return a == captain.own()
		return a.global_position.distance_squared_to(rig.position) < b.global_position.distance_squared_to(rig.position))
	ghost.stop()
	aiming = Aim.NONE
	_select_held = false
	captain.take_over(able[0])


## The selected building, if one could go in there.
func enterable() -> Building:
	var items := selection.items()
	var building := items[0].entity as Building if items.size() == 1 else null
	return building if building and game.interiors.trouble(Match.LOCAL_PLAYER, building) == "" else null


## In first person, with the squad that is closest to the selected building.
func go_inside() -> void:
	var building := enterable()
	var able := game.entities.units_of(Match.LOCAL_PLAYER).filter(func(u: Unit) -> bool:
		return building != null and u.data.can_be_led() and building.distance_to(u.global_position) <= InteriorSystem.REACH)
	if able.is_empty():
		EventBus.notice.emit(Match.LOCAL_PLAYER, "Bring a squad there first")
		return
	able.sort_custom(func(a: Unit, b: Unit) -> bool:
		return building.distance_to(a.global_position) < building.distance_to(b.global_position))
	ghost.stop()
	aiming = Aim.NONE
	_select_held = false
	captain.take_over(able[0])
	captain.go_inside(building)


## Selected units that can go crouched.
func sneakers() -> Array[Unit]:
	var found: Array[Unit] = []
	for id in selection.unit_ids():
		if game.entities.get_unit(id).can_sneak():
			found.append(game.entities.get_unit(id))
	return found


## Everyone selected crouches, or gets up if they all do already.
func sneak() -> void:
	var units := sneakers()
	if units.is_empty():
		return
	var down := not units.all(func(u: Unit) -> bool: return u.sneaking)
	game.commands.submit(SneakCommand.new(Match.LOCAL_PLAYER, selection.unit_ids(), down))
	EventBus.notice.emit(Match.LOCAL_PLAYER, "Sneaking: slower, and only seen from close by" if down else "On their feet again")


## Selected squads that could go on watch around a keep or village.
func watchers() -> Array[Unit]:
	var found: Array[Unit] = []
	for id in selection.unit_ids():
		var unit := game.entities.get_unit(id)
		if Watch.may_serve(unit) and game.watch.home_near(Match.LOCAL_PLAYER, unit.global_position):
			found.append(unit)
	return found


## Everyone selected goes on watch, or is relieved if they all are already.
func keep_watch() -> void:
	var units := watchers()
	if units.is_empty():
		return
	var serve := not units.all(func(u: Unit) -> bool: return game.watch.has(u))
	game.commands.submit(WatchCommand.new(Match.LOCAL_PLAYER, selection.unit_ids(), serve))


## Selected squads that have horses, or could catch or buy some where they are.
func horsemen() -> Array[Unit]:
	var found: Array[Unit] = []
	for id in selection.unit_ids():
		var unit := game.entities.get_unit(id)
		if RideCommand.way_for(game, unit) != RideCommand.Way.NOTHING:
			found.append(unit)
	return found


## The enemy wall that the selected squads could put a ladder up at, or null.
func ladder_wall() -> Building:
	var able := Array(selection.unit_ids()).map(func(id: int) -> Unit: return game.entities.get_unit(id)).filter(func(u: Unit) -> bool: return u.can_raise_ladder())
	if able.is_empty():
		_wall_id = 0
		return null
	if game.time_played >= _next_wall_look or game.time_played < _next_wall_look - LOOK_FOR_WALLS:
		_next_wall_look = game.time_played + LOOK_FOR_WALLS
		var wall := RaiseLadderCommand.wall_near(game, Match.LOCAL_PLAYER, (able[0] as Unit).global_position, LADDER_RANGE)
		_wall_id = wall.entity_id if wall else 0
	return game.entities.get_building(_wall_id)


## The village that the selected squads stand in and could sack, or null.
func village_to_sack() -> Building:
	for id in selection.unit_ids():
		var unit := game.entities.get_unit(id)
		if unit and unit.data.attack and not unit.data.is_boat:
			var village := game.plunder.target_near(Match.LOCAL_PLAYER, unit.global_position)
			if village:
				return village
	return null


func sack() -> void:
	var village := village_to_sack()
	if village:
		game.commands.submit(SackCommand.new(Match.LOCAL_PLAYER, village.entity_id))


func raise_ladder() -> void:
	var wall := ladder_wall()
	if wall:
		game.commands.submit(RaiseLadderCommand.new(Match.LOCAL_PLAYER, selection.unit_ids(), wall.entity_id))
		_next_wall_look = 0.0


## Whether one of the selected squads stands close to a road.
func can_lay_trap() -> bool:
	return Array(selection.unit_ids()).any(func(id: int) -> bool:
		var unit := game.entities.get_unit(id)
		return TrapSystem.may_lay(unit) and game.traps.spot_for(unit, unit.global_position) != null)


## Whether that would be a powder charge against a building.
func can_blast() -> bool:
	return Array(selection.unit_ids()).any(func(id: int) -> bool:
		var unit := game.entities.get_unit(id)
		return TrapSystem.may_lay(unit) and game.powder.spot_for(unit.owner_id, unit.global_position) != null)


func lay_trap() -> void:
	if can_lay_trap():
		game.commands.submit(LayTrapCommand.new(Match.LOCAL_PLAYER, selection.unit_ids()))


## They buy horses or mount up, or get off if they all ride already.
func ride() -> void:
	var units := horsemen()
	var up := units.any(func(u: Unit) -> bool: return RideCommand.way_for(game, u) != RideCommand.Way.DISMOUNT)
	for unit in units:
		game.commands.submit(RideCommand.new(Match.LOCAL_PLAYER, unit.entity_id, up))


## Selected squads with a curse.
func cursed() -> Array[Unit]:
	var found: Array[Unit] = []
	for id in selection.unit_ids():
		if game.entities.get_unit(id).curse:
			found.append(game.entities.get_unit(id))
	return found


func decide_on_curse(choice: Curse.Choice) -> void:
	game.commands.submit(CurseCommand.new(Match.LOCAL_PLAYER, selection.unit_ids(), choice))


## Of the first selected own unit; -1 without one.
func current_stance() -> int:
	var ids := selection.unit_ids()
	return game.entities.get_unit(ids[0]).stance if ids else -1


func cycle_stance() -> void:
	var stance := current_stance()
	if stance < 0:
		cycle_gates()
	else:
		set_stance((stance + 1) % Unit.Stance.size())


func set_stance(stance: int) -> void:
	game.commands.submit(StanceCommand.new(Match.LOCAL_PLAYER, selection.unit_ids(), stance as Unit.Stance))
	EventBus.notice.emit(Match.LOCAL_PLAYER, "Stance: %s" % Unit.STANCE_NAMES[stance])


## What the selected units have been taught, each once.
func abilities() -> Array[Ability]:
	var found: Array[Ability] = []
	for id in selection.unit_ids():
		for ability in game.entities.get_unit(id).abilities:
			if ability not in found:
				found.append(ability)
	return found


## The selected units that know it.
func units_with(ability: Ability) -> Array[Unit]:
	var found: Array[Unit] = []
	for id in selection.unit_ids():
		var unit := game.entities.get_unit(id)
		if ability in unit.abilities:
			found.append(unit)
	return found


## One of them, or else whatever is ready: everything that squads were drilled in, or one spell after the other.
func use_abilities(only: Ability = null) -> void:
	var known := abilities()
	if known.is_empty():
		EventBus.notice.emit(Match.LOCAL_PLAYER, "They haven't learned anything special. See the upgrades of the Barracks, and look for ancient tomes")
		return
	var ready := known.filter(func(a: Ability) -> bool:
		return (only == null or a == only) and units_with(a).any(func(u: Unit) -> bool: return u.can_use(a)))
	if ready.is_empty():
		EventBus.notice.emit(Match.LOCAL_PLAYER, "Not ready yet")
		return
	var spells := ready.filter(func(a: Ability) -> bool: return a.is_spell())
	for ability: Ability in ready:
		if ability not in spells and (only or not ability.changes or ready.size() == 1):
			_use(ability)
	if spells:
		# Asking again while aiming goes on to the next.
		var index := spells.find(aimed_ability) + 1 if aiming == Aim.ABILITY else 0
		_use(spells[index % spells.size()])


func _use(ability: Ability) -> void:
	if ability.is_aimed():
		aim(Aim.ABILITY)
		aimed_ability = ability
		return
	aiming = Aim.NONE
	game.commands.submit(AbilityCommand.new(Match.LOCAL_PLAYER, selection.unit_ids(), ability.id))


## Where what is being aimed would land; null when nothing is.
func aim_point() -> Variant:
	var ground: Variant = _ground_under_pointer() if aiming == Aim.ABILITY else null
	var units := units_with(aimed_ability) if ground != null else ([] as Array[Unit])
	return units[0].aim(aimed_ability, ground) if units else null


## What the pointer is on, or else the nearest unit within a forgiving radius: an enemy
## when picking something to attack, otherwise one of ours.
func _pick(enemies := false) -> Selectable:
	var hit := _raycast(LAYER_ENTITIES)
	if hit and (hit.collider as Node3D).visible:
		var unit := hit.collider as Unit
		return unit.selectable if unit else (hit.collider as Building).selectable
	var center := pointer()
	var best: Selectable = null
	var best_distance := PICK_RADIUS_GAMEPAD if using_gamepad else PICK_RADIUS_MOUSE
	for item in _units_where(func(at: Vector2) -> bool: return at.distance_to(center) < best_distance, enemies):
		var distance := _screen_position(item.entity).distance_to(center)
		if distance < best_distance:
			best = item
			best_distance = distance
	return best


## Own units whose screen position passes [param test].
func _own_units_where(test: Callable, on_screen_only := true) -> Array[Selectable]:
	return _units_where(test, false, on_screen_only)


func _units_where(test: Callable, enemies: bool, on_screen_only := true) -> Array[Selectable]:
	var result: Array[Selectable] = []
	var screen := get_viewport().get_visible_rect()
	for unit in game.entities.all_units():
		if (unit.owner_id != Match.LOCAL_PLAYER) != enemies or not unit.visible:
			continue
		if on_screen_only:
			if rig.camera.is_position_behind(unit.global_position):
				continue
			var at := _screen_position(unit)
			if not screen.has_point(at) or not test.call(at):
				continue
		result.append(unit.selectable)
	return result


func _screen_position(entity: Node3D) -> Vector2:
	return rig.camera.unproject_position(entity.global_position + Vector3.UP * 0.8)


## Vector3, or null when the pointer is off the map.
func _ground_under_pointer() -> Variant:
	return game.terrain.intersect_ray(
			rig.camera.project_ray_origin(pointer()), rig.camera.project_ray_normal(pointer()))


## The same, or the closest place on the map if that is beyond its edge.
func _place_under_pointer() -> Vector3:
	var ground: Variant = _ground_under_pointer()
	if ground != null:
		return ground
	var from := rig.camera.project_ray_origin(pointer())
	var way := rig.camera.project_ray_normal(pointer())
	var at := from + way * (-from.y / way.y if way.y < -0.01 else game.terrain.size * 2.0)
	var area := game.terrain.bounds().grow(-1.0)
	return Vector3(clampf(at.x, area.position.x, area.end.x), 0, clampf(at.z, area.position.y, area.end.y))


func _raycast(mask: int) -> Dictionary:
	var from := rig.camera.project_ray_origin(pointer())
	var to := from + rig.camera.project_ray_normal(pointer()) * 500.0
	return game.get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(from, to, mask))


func _set_gamepad(active: bool) -> void:
	if using_gamepad == active:
		return
	using_gamepad = active
	rig.using_gamepad = active
	_select_held = false
	apply_mouse_mode()


## Whoever moves the camera with the mouse has no pointer.
func apply_mouse_mode() -> void:
	if captain.mode == Captain.Mode.LEADING and not menu_open:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if using_gamepad else Input.MOUSE_MODE_VISIBLE


## Call when first person begins or ends.
func captain_changed() -> void:
	rig.set_process(not menu_open and not captain.is_active())
	rig.set_process_unhandled_input(not captain.is_active())
	apply_mouse_mode()
