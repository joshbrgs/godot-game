class_name MoveCommand
extends Command

## Room between neighbours in a formation, in metres.
const GAP := 0.4
## Units that fit on a section of rampart.
const PER_SECTION := 2

var unit_ids: PackedInt32Array
var target: Vector3
var queued: bool
## Fight enemies met on the way.
var aggressive: bool
## Go back and forth between here and there, fighting on the way.
var patrol := false
## How they stand when they get there, as [enum ArmyFormation.Shape]; -1 for the plain square of old.
var shape := -1
## Which way they face there; zero for from where they are towards [member target].
var facing := Vector3.ZERO
## A saved shape, for [constant ArmyFormation.Shape.CUSTOM]: offsets, and the kind of squad for each.
var custom := PackedVector2Array()
var custom_kinds := PackedInt32Array()


func _init(p_player_id: int, p_unit_ids: PackedInt32Array, p_target: Vector3,
		p_queued := false, p_aggressive := false) -> void:
	super(p_player_id)
	unit_ids = p_unit_ids
	target = p_target
	queued = p_queued
	aggressive = p_aggressive


func execute(game: Match) -> void:
	var units := own_units(game, unit_ids)
	_sail(game, units.filter(func(u: Unit) -> bool: return u.data.is_boat))
	units = units.filter(func(u: Unit) -> bool: return not u.data.is_boat)
	if units.is_empty():
		return
	var wall := game.placement.rampart_at(target)
	if wall:
		_man(game, wall, units)
		return
	var center := Vector3.ZERO
	var spacing := 0.0
	for unit in units:
		spacing = maxf(spacing, unit.data.radius * 2.0 + GAP)
		center += unit.global_position / units.size()
	var forward := (target - center) * Vector3(1, 0, 1)
	forward = forward.normalized() if forward.length() > 0.1 else Vector3.FORWARD
	if facing.length() > 0.1:
		forward = (facing * Vector3(1, 0, 1)).normalized()
	var right := forward.cross(Vector3.UP)
	if shape >= 0 and shape != ArmyFormation.Shape.CUSTOM and not patrol:
		SectionCommand.form_up(game, [[units, shape]], target, forward, queued, aggressive)
		return
	if shape >= 0:
		var slots := ArmyFormation.place(shape as ArmyFormation.Shape, units, target, forward, spacing, custom, custom_kinds)
		for unit in units:
			var slot := game.navigation.clamp_to_navmesh(slots[unit.entity_id])
			_send(unit, slot)
			if not queued and not patrol:
				unit.spot = slot
			if shape == ArmyFormation.Shape.SHIELD_WALL and unit.data.has_shield:
				unit.set_walled(true)
		return

	# Rows are filled front to back by the units already closest to the front, and
	# left to right within a row, so units rarely cross each other.
	units.sort_custom(func(a: Unit, b: Unit) -> bool:
		return a.global_position.dot(forward) > b.global_position.dot(forward))
	var columns := ceili(sqrt(units.size()))
	var rows := ceili(float(units.size()) / columns)
	for row in rows:
		var line := units.slice(row * columns, (row + 1) * columns)
		line.sort_custom(func(a: Unit, b: Unit) -> bool:
			return a.global_position.dot(right) < b.global_position.dot(right))
		for i in line.size():
			var offset := right * (i - (line.size() - 1) / 2.0) - forward * (row - (rows - 1) / 2.0)
			var slot := game.navigation.clamp_to_navmesh(target + offset * spacing)
			_send(line[i], slot)


## Boats go as close as they can. Those with units aboard let them off, if that is ashore.
func _sail(game: Match, boats: Array[Unit]) -> void:
	for i in boats.size():
		var boat := boats[i]
		if boat.passengers and not game.water.is_sailable(target) and not patrol:
			boat.issue_order(UnitOrder.land(target), queued)
			continue
		var aside := Vector3.FORWARD.rotated(Vector3.UP, i * 2.4) * sqrt(i) * (boat.data.radius * 2.0 + GAP)
		_send(boat, game.water.closest(target + aside, game.water.body_at(boat.global_position)))


func _send(unit: Unit, slot: Vector3) -> void:
	var fights := aggressive and unit.data.attack != null
	var legs := [slot, unit.global_position] if patrol else [slot]
	for leg in legs.size():
		var order := UnitOrder.attack_move(legs[leg]) if fights else UnitOrder.move(legs[leg])
		order.repeats = patrol
		unit.issue_order(order, queued or leg > 0)


## Spreads them out along the rampart, from the section pointed at.
func _man(game: Match, wall: Building, units: Array[Unit]) -> void:
	var sections: Array[Building] = [wall]
	var next := 0
	while next < sections.size() and sections.size() * PER_SECTION < units.size():
		for beside in game.placement.joined_ramparts(sections[next]):
			if beside not in sections:
				sections.append(beside)
		next += 1
	for i in units.size():
		# One for each section first, then a second one, and so on.
		var section := sections[i % sections.size()]
		var place := Vector3.ZERO
		if units.size() > sections.size():
			place = Vector3(1, 0, 1) if (i / sections.size()) % 2 == 0 else Vector3(-1, 0, -1)
		var at := section.global_position + place * 0.9
		at.y = game.terrain.height_at(at.x, at.z)
		_send(units[i], game.navigation.closest_point(at))
