extends MatchTest
## The army in numbered sections, each in its formation, and a captain's orders to them from within it.


func start_match() -> void:
	await super()
	await _clear()


func test_everyone_has_a_section_by_what_they_are() -> void:
	var soldier := _unit(&"soldier", Vector3(0, 0, 0))
	var archer := _unit(&"archer", Vector3(5, 0, 0))
	var rider := _unit(&"rider", Vector3(10, 0, 0))
	await _ticks(2)
	_check([Sections.of(soldier), Sections.of(archer), Sections.of(rider)] == [1, 2, 3], "foot, archers and horse")
	controller.select_section(2)
	_check(Array(controller.selection.unit_ids()) == [archer.entity_id], "picked by its number")
	controller.assign_section(6)
	await _ticks(2)
	_check(Sections.of(archer) == 6, "and put in another")
	controller.select_section(2)
	_check(Array(controller.selection.unit_ids()) == [archer.entity_id], "an empty one leaves the selection alone")


func test_soldiers_of_a_section_stand_in_one_line() -> void:
	var units: Array[Unit] = [_unit(&"soldier", Vector3(-3, 0, 6)), _unit(&"soldier", Vector3(0, 0, 6)), _unit(&"soldier", Vector3(3, 0, 6))]
	_order(units, SectionCommand.What.GO, Vector3(0, 0, -4))
	await _ticks(2)
	await _until(func() -> bool: return units.all(func(u: Unit) -> bool: return u.is_idle()), 20.0)
	await _ticks(120)
	var front := 0
	var all: Array[Vector3] = []
	for unit in units:
		for i in unit.squad.alive:
			all.append(unit.squad.stands_at(i))
	for at in all:
		if absf(at.z + 4.0) < 0.5:
			front += 1
	_check(front * 2 == all.size(), "half of them in the front rank, %d of %d" % [front, all.size()])
	var xs := all.map(func(at: Vector3) -> float: return at.x)
	_check(xs.max() - xs.min() > ArmyFormation.EACH * (all.size() / 2.0 - 1.0) - 0.6, "side by side without gaps or crowding, %.1f m" % (xs.max() - xs.min()))


func test_each_section_keeps_its_own_formation() -> void:
	var foot := _unit(&"soldier", Vector3(0, 0, 0))
	var archers := _unit(&"archer", Vector3(0, 0, 4))
	var form := SectionCommand.new(0, PackedInt32Array([foot.entity_id]), SectionCommand.What.FORM)
	form.shape = ArmyFormation.Shape.SHIELD_WALL
	game.commands.submit(form)
	await _ticks(2)
	_check(foot.walled and not archers.walled, "only those who were told")
	_order([foot, archers], SectionCommand.What.GO, Vector3(0, 0, -6))
	await _ticks(2)
	_check(foot.walled, "and they keep it when they go somewhere")
	_check(game.sections.shape_of(0, 2) == ArmyFormation.Shape.LINE, "the others in theirs")


func test_in_a_circle_they_look_outwards() -> void:
	var unit := _unit(&"soldier", Vector3(0, 0, 0))
	var body := ArmyFormation.body_of(ArmyFormation.Shape.CIRCLE, [unit], Vector3.RIGHT)
	var slots := body.slots[unit.entity_id]
	var middle := Vector2.ZERO
	for slot in slots:
		middle += slot / slots.size()
	for i in slots.size():
		var looks := Vector3.FORWARD.rotated(Vector3.UP, body.turns[unit.entity_id][i])
		_check(Vector2(looks.x, looks.z).dot((slots[i] - middle).normalized()) > 0.9, "number %d" % i)


func test_a_captain_orders_sections_from_the_field() -> void:
	var own := _unit(&"soldier", Vector3(0, 0, 10))
	var foot := _unit(&"soldier", Vector3(6, 0, 6))
	var archers := _unit(&"archer", Vector3(-6, 0, 6))
	await _ticks(2)
	controller.captain.take_over(own)
	await _ticks(10)
	var orders := controller.captain.orders
	orders.toggle()
	orders.pick(2)
	_check(orders.hearers(orders.section) == [archers], "only the archers are told")
	orders.pointer = Vector2.DOWN.rotated(0.01) * 100.0
	_check(orders.chosen() >= 0, "the pointer is on something")
	orders.give(CaptainOrders.Entry.FOLLOW)
	await _ticks(3)
	_check(archers.order != null and archers.order.state == &"Follow" and foot.order == null, "they follow, the others don't")
	_check(not orders.open, "and the wheel is gone")
	orders.toggle()
	orders.pick(0)
	orders.give(CaptainOrders.Entry.SHAPES)
	_check(orders.open and orders.shaping, "then a choice of formations")
	orders.give(CaptainOrders.SHAPES.find(ArmyFormation.Shape.LOOSE))
	await _ticks(3)
	_check(game.sections.shape_of(0, 1) == ArmyFormation.Shape.LOOSE and game.sections.shape_of(0, 2) == ArmyFormation.Shape.LOOSE, "for all of them")
	orders.toggle()
	orders.give(CaptainOrders.Entry.HOLD)
	await _ticks(3)
	_check(foot.stance == Unit.Stance.HOLD and archers.order == null, "and hold")
	controller.captain.let_go()


func test_sections_survive_a_save() -> void:
	var unit := _unit(&"soldier", Vector3(0, 0, 0))
	unit.section = 5
	_order([unit], SectionCommand.What.GO, Vector3(0, 0, -3))
	await _ticks(2)
	var state := unit.save_state()
	_check(state.section == 5 and (state.files[0] as PackedVector3Array).size() == unit.squad.size, "section and places are kept")
	game.sections.set_shape(0, 5, ArmyFormation.Shape.WEDGE)
	var other := Sections.new()
	other.load_state(game.sections.save_state())
	_check(other.shape_of(0, 5) == ArmyFormation.Shape.WEDGE, "and the formation")


func _order(units: Array[Unit], what: SectionCommand.What, to: Vector3) -> void:
	var order := SectionCommand.new(0, PackedInt32Array(units.map(func(u: Unit) -> int: return u.entity_id)), what)
	order.target = to
	game.commands.submit(order)


func _unit(id: StringName, at: Vector3) -> Unit:
	return game.entities.spawn_unit(game.get_unit_data(id), 0, at)
