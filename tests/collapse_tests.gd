extends MatchTest
## Trees and walls that come down on people.


func start_match() -> void:
	await super()
	await _clear()


func _soldiers(owner_id: int, at: Vector3) -> Unit:
	var unit := game.entities.spawn_unit(game.soldier, owner_id, at)
	unit.stance = Unit.Stance.HOLD
	return unit


func _finished(id: StringName, cell: Vector2i, owner_id: int) -> Building:
	var data := game.get_building_data(id)
	var building := game.entities.spawn_building(data, owner_id, cell, 0)
	building.add_work(data.build_time)
	return building


## One with nobody near it.
func _tree() -> Vector2i:
	return game.forest._wood.keys()[0]


func _fell_all() -> void:
	await _until(func() -> bool: return game.collapses.falls.is_empty(), 8.0)


func test_a_tree_falls_on_whoever_is_below() -> void:
	var cell := _tree()
	var stood := game.forest.position_of(cell)
	var below := _soldiers(1, stood + Vector3(0, 0, 2.5))
	var behind := _soldiers(1, stood + Vector3(0, 0, -4))
	await _ticks(4)
	game.forest._come_down(cell, Vector3.BACK)
	_check(game.collapses.falls.size() == 1 and game.collapses.falls[0].left > 0.7, "it takes its time (%s)" % game.collapses.falls[0].left)
	await _ticks(5)
	_check(below.health.fraction() == 1.0, "nobody is hurt before it is down")
	await _fell_all()
	_check(below.squad.alive in [4, 5], "some of those below are killed (%d left)" % below.squad.alive)
	_check(behind.squad.alive == 6 and behind.health.fraction() == 1.0, "and nobody on the other side")


func test_one_can_step_aside() -> void:
	var cell := _tree()
	var stood := game.forest.position_of(cell)
	var below := _soldiers(0, stood + Vector3(0, 0, 2.0))
	await _ticks(4)
	below.follow_captain()
	var warned: Array[Unit] = []
	game.collapses.looming.connect(func(captain: Unit, _from: Vector3, _seconds: float) -> void: warned.append(captain))
	game.forest._come_down(cell, Vector3.BACK)
	_check(warned == [below], "a captain is warned")
	below.global_position += Vector3(6, 0, 0)
	await _ticks(4)
	await _fell_all()
	_check(below.health.fraction() == 1.0, "and gets away")


func test_workers_know_how_to_fell_trees() -> void:
	var cell := _tree()
	var ids := game._spawn_row(game.worker, 0, game.forest.position_of(cell) + Vector3(0, 0, 3), 3)
	await _ticks(4)
	game.forest._wood[cell] = 3.0
	game.commands.submit(GatherCommand.new(0, ids, Account.Kind.WOOD, game.forest.position_of(cell)))
	await _until(func() -> bool: return not game.forest.has_tree(cell), 30.0)
	_check(not game.forest.has_tree(cell), "the tree is cut")
	await _fell_all()
	for id in ids:
		_check(game.entities.get_unit(id).health.fraction() == 1.0, "nobody is hurt")


func test_a_wall_falls_on_those_behind_it() -> void:
	var wall := _finished(&"wall", Vector2i(0, 0), 1)
	var middle := wall.global_position
	var attackers := _soldiers(0, middle + Vector3(0, 0, 3.0))
	var defenders := _soldiers(1, middle + Vector3(0, 0, -2.0))
	await _ticks(4)
	game.combat.harmed.emit(attackers, wall.health, 0)
	wall.health.take_damage(INF, attackers.entity_id)
	_check(game.collapses.falls.size() == 1 and game.collapses.falls[0].way.z < -0.9, "it falls away from the blow")
	await _fell_all()
	_check(defenders.squad.alive == 3, "on the defenders (%d left)" % defenders.squad.alive)
	_check(defenders.last_attacker == attackers.entity_id, "who know whose work it was")
	_check(attackers.health.fraction() == 1.0, "not on those who struck it")


func test_rubble_hits_those_beside_but_not_those_who_fell_with_it() -> void:
	var rampart := _finished(&"rampart", Vector2i(0, 0), 1)
	await _navmesh_settled()
	var above := _soldiers(1, rampart.global_position + Vector3.UP * 2.4)
	var beside := _soldiers(0, rampart.global_position + Vector3(0, 0, 1.6))
	await _ticks(4)
	_check(game.combat.is_on_wall(above.global_position), "one squad is on top")
	rampart.health.take_damage(INF, 0)
	await _fell_all()
	_check(is_equal_approx(above.health.fraction(), 1.0 - Entities.FALL_DAMAGE) or above.squad.alive < above.squad.size, "they fall")
	_check(above.health.current >= above.health.maximum * 0.64 or above.squad.alive == 4, "and are hurt only once (%.2f, %d)" % [above.health.fraction(), above.squad.alive])
	_check(beside.squad.alive < 6, "stones hit those beside (%d left)" % beside.squad.alive)


func test_nothing_happens_when_a_road_or_camp_goes() -> void:
	for id: StringName in [&"camp", &"road", &"bridge"]:
		_finished(id, Vector2i(0, 0), 0).health.take_damage(INF, 0)
	_check(game.collapses.falls.is_empty(), "nothing to be hit by")
