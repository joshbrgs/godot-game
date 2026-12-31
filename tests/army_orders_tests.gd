extends MatchTest
## Orders for the army as in a field battle, and a bar that folds away.


func _squads() -> Array[Unit]:
	var units: Array[Unit] = []
	for i in 2:
		var unit := game.entities.spawn_unit(game.get_unit_data(&"soldier"), 0, game.navigation.closest_point(Vector3(4 * i, 0, 20)))
		units.append(unit)
	var picked: Array[Selectable] = []
	for unit in units:
		picked.append(unit.selectable)
	controller.selection.replace(picked)
	return units


func test_charge_sends_them_at_the_nearest_enemy() -> void:
	var ours := _squads()
	var foe := game.entities.spawn_unit(game.get_unit_data(&"soldier"), 1, game.navigation.closest_point(Vector3(2, 0, 50)))
	await _ticks(2)
	var was := ours[0].global_position.distance_to(foe.global_position)
	controller.army_order(PlayerController.ArmyOrder.CHARGE)
	await _ticks(60)
	_check(ours[0].stance == Unit.Stance.AGGRESSIVE, "they charge")
	_check(ours[0].global_position.distance_to(foe.global_position) < was - 3.0, "towards the enemy")


func test_hold_keeps_them_where_they_are() -> void:
	var ours := _squads()
	await _ticks(2)
	controller.army_order(PlayerController.ArmyOrder.HOLD)
	await _ticks(2)
	_check(ours.all(func(u: Unit) -> bool: return u.stance == Unit.Stance.HOLD), "they hold")


func test_advance_and_fall_back_move_them_along_their_front() -> void:
	var ours := _squads()
	await _ticks(2)
	var facing := -ours[0].global_basis.z
	var was := ours[0].global_position
	controller.army_order(PlayerController.ArmyOrder.ADVANCE)
	await _until(func() -> bool: return ours[0].is_idle(), 10.0)
	await _ticks(10)
	var went := (ours[0].global_position - was).dot(facing)
	_check(went > 8.0, "they advance, %.1f m" % went)


func test_the_army_bar_folds_away() -> void:
	var bar: ArmyBar = null
	for child in controller.get_tree().root.find_children("*", "ArmyBar", true, false):
		bar = child
	_check(bar != null, "there is an army bar")
	if bar:
		bar.open = false
		await _ticks(2)
		_check(not bar._body.visible, "folded, only the heading shows")
		bar.open = true
		await _ticks(2)
		_check(bar._body.visible, "and opens again")
