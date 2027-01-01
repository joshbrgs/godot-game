class_name CaptainOrders
extends RefCounted
## A captain's orders to the army from within it: first which sections, then what, on a wheel around the middle of the view.
## Everyone within [constant HORN] hears them, and everybody else as well once birds carry them: see [Ravens]. See [OrderWheel], which draws it, and [SectionCommand].

enum Entry { GO, FOLLOW, CHARGE, ADVANCE, HOLD, FALL_BACK, SHAPES }

## A horn carries further than a voice.
const HORN := 140.0
const ENTRIES: Array[String] = ["Go there", "Follow me", "Charge", "Advance", "Hold", "Fall back", "Formation"]
const SHAPES: Array[ArmyFormation.Shape] = [
	ArmyFormation.Shape.LINE, ArmyFormation.Shape.SHIELD_WALL, ArmyFormation.Shape.LOOSE, ArmyFormation.Shape.WEDGE,
	ArmyFormation.Shape.COLUMN, ArmyFormation.Shape.BLOCK, ArmyFormation.Shape.CIRCLE,
]
## How far the pointer gets from the middle, and how far it has to for a choice.
const REACH := 120.0
const DEAD := 36.0
## How far ahead they go if one looks at the sky.
const AHEAD := 40.0

var open := false
## The one that is told, or 0 for all of them.
var section := 0
## Choosing a formation rather than an order.
var shaping := false
var pointer := Vector2.ZERO

var _game: Match
var _captain: Captain


func _init(game: Match, captain: Captain) -> void:
	_game = game
	_captain = captain


func toggle() -> void:
	open = not open and _captain.unit() != null
	shaping = false
	pointer = Vector2.ZERO


func close() -> void:
	open = false
	shaping = false


func entries() -> Array[String]:
	if not shaping:
		return ENTRIES
	var names: Array[String] = []
	for shape in SHAPES:
		names.append(ArmyFormation.NAMES[shape])
	return names


## What the pointer is on, or -1.
func chosen() -> int:
	if pointer.length() < DEAD:
		return -1
	var count := entries().size()
	return posmod(roundi((pointer.angle() + PI / 2.0) / TAU * count), count)


## Takes the events it has a use for while it is open.
func handle(event: InputEvent) -> bool:
	if not open:
		return false
	var motion := event as InputEventMouseMotion
	if motion:
		pointer = (pointer + motion.relative * 0.8).limit_length(REACH)
		return true
	if event.is_echo() or not event.is_pressed():
		return false
	var key := event as InputEventKey
	if key and key.physical_keycode >= KEY_0 and key.physical_keycode <= KEY_9:
		var number := key.physical_keycode - KEY_0
		if number <= Sections.COUNT:
			pick(number)
		return true
	if event.is_action_pressed(&"captain_orders"):
		close()
	elif event.is_action_pressed(&"cancel") or event.is_action_pressed(&"captain_guard"):
		if shaping:
			shaping = false
		else:
			close()
	elif event.is_action_pressed(&"captain_strike") or event.is_action_pressed(&"select"):
		if chosen() >= 0:
			give(chosen())
	elif event is InputEventJoypadButton and (event as InputEventJoypadButton).button_index in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
		_step(1 if (event as InputEventJoypadButton).button_index == JOY_BUTTON_DPAD_RIGHT else -1)
	else:
		return false
	return true


## From the right stick.
func point(stick: Vector2) -> void:
	if stick.length() > 0.5:
		pointer = stick.limit_length(1.0) * REACH


func pick(number: int) -> void:
	if number > 0 and not hearers(number):
		EventBus.notice.emit(Match.LOCAL_PLAYER, "Nobody of section %s is near" % Sections.NUMERALS[number])
		return
	section = number


## Through all of them and those that somebody is in.
func _step(by: int) -> void:
	for i in Sections.COUNT + 1:
		section = posmod(section + by, Sections.COUNT + 1)
		if section == 0 or hearers(section):
			return


## Those of that section, or of all for 0, who hear it.
func hearers(number: int) -> Array[Unit]:
	var own := _captain.unit()
	if own == null:
		return []
	var near := _game.entities.units_of(own.owner_id) if _game.ravens.carry_messages(own.owner_id) else _game.combat.units_near(own.global_position, HORN)
	return near.filter(func(unit: Unit) -> bool:
		return unit.owner_id == own.owner_id and Sections.marches(unit) and (number == 0 or Sections.of(unit) == number))


func give(entry: int) -> void:
	if not shaping and entry == Entry.SHAPES:
		shaping = true
		pointer = Vector2.ZERO
		return
	var own := _captain.unit()
	var units := hearers(section)
	var company := own.squad.company() if own else null
	# One's own squad hears what everybody is told.
	var with_own := section == 0 and company != null and not shaping and entry in [Entry.FOLLOW, Entry.CHARGE, Entry.HOLD]
	if units.is_empty() and not with_own:
		EventBus.notice.emit(Match.LOCAL_PLAYER, "Nobody is close enough to hear you")
		return
	if with_own:
		_game.commands.submit(CallCommand.new(Match.LOCAL_PLAYER, own.entity_id, {
			Entry.FOLLOW: CallCommand.Call.FOLLOW, Entry.CHARGE: CallCommand.Call.CHARGE, Entry.HOLD: CallCommand.Call.HOLD}[entry]))
	var ids := PackedInt32Array(units.map(func(u: Unit) -> int: return u.entity_id))
	var said := entries()[entry]
	var order: SectionCommand
	var ahead := -Basis(Vector3.UP, _captain.yaw).z
	if shaping:
		order = SectionCommand.new(Match.LOCAL_PLAYER, ids, SectionCommand.What.FORM)
		order.shape = SHAPES[entry]
	else:
		order = SectionCommand.new(Match.LOCAL_PLAYER, ids, ([SectionCommand.What.GO, SectionCommand.What.FOLLOW, SectionCommand.What.CHARGE,
				SectionCommand.What.ADVANCE, SectionCommand.What.HOLD, SectionCommand.What.FALL_BACK] as Array[SectionCommand.What])[entry])
		order.number = own.entity_id
		if entry == Entry.GO:
			order.target = spot()
			order.facing = ahead
	if units:
		_game.commands.submit(order)
	EventBus.notice.emit(Match.LOCAL_PLAYER, "%s: %s" % ["Everyone" if section == 0 else "Section %s" % Sections.NUMERALS[section], said.to_lower()])
	Audio.play(&"horn" if order.what == SectionCommand.What.CHARGE else &"order")
	close()


## Where one looks, on the ground.
func spot() -> Vector3:
	var camera := _captain.camera
	var ground: Variant = _game.terrain.intersect_ray(camera.global_position, -camera.global_basis.z)
	var own := _captain.unit().global_position
	var at: Vector3 = ground if ground != null else own - camera.global_basis.z * AHEAD
	return _game.navigation.closest_point(own + (at - own).limit_length(HORN))
