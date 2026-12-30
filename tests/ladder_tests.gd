extends MatchTest
## Ladders and siege towers against walls, and what breaks and falls.

const TOP := Vector3.UP * 2.4


func start_match() -> void:
	await super()
	await _clear()
	for player_id in 2:
		var account := game.economy.account(player_id)
		account.gold = 5000.0
		account.wood = 5000.0
		account.ore = 5000.0
		account.food = 5000.0


## A rampart of the enemy's across the middle of the valley.
func _ramparts(sections := 4) -> Array[Building]:
	var parts: Array[Building] = []
	for i in sections:
		parts.append(_finished(&"rampart", Vector2i(-sections + i * 2, 0), 1))
	await _navmesh_settled()
	return parts


func _finished(id: StringName, cell: Vector2i, owner_id: int) -> Building:
	var data := game.get_building_data(id)
	var building := game.entities.spawn_building(data, owner_id, cell, 0)
	building.add_work(data.build_time)
	return building


func _ladders() -> Array[Unit]:
	return game.entities.units_of(0).filter(func(u: Unit) -> bool: return u.data.is_ladder())


func _is_up(unit: Unit) -> bool:
	return game.combat.is_on_wall(unit.global_position) and unit.global_position.y > game.terrain.ground_height_at(
			unit.global_position.x, unit.global_position.z) + 2.0


func test_a_squad_raises_a_ladder_and_climbs() -> void:
	var parts := await _ramparts()
	var ids := game._spawn_row(game.soldier, 0, Vector3(-3, 0, 10), 3)
	var wood := game.economy.account(0).wood
	game.commands.submit(RaiseLadderCommand.new(0, ids, parts[1].entity_id))
	await _ticks(2)
	game.commands.submit(RaiseLadderCommand.new(0, ids, parts[1].entity_id))
	await _until(func() -> bool: return not _ladders().is_empty(), 25.0)
	_check(_ladders().size() == 1, "one ladder, though asked twice (%d)" % _ladders().size())
	if _ladders().is_empty():
		return
	_check(is_equal_approx(wood - game.economy.account(0).wood, game.ladder.cost.wood), "paid for once")
	await _until(func() -> bool: return game.navigation.has_passage(_ladders()[0].entity_id), 5.0)
	await _navmesh_settled()
	game.commands.submit(MoveCommand.new(0, ids, parts[2].global_position + TOP, false, false))
	await _ticks(3)
	await _until(func() -> bool: return _all_idle(ids), 40.0)
	for id in ids:
		_check(_is_up(game.entities.get_unit(id)), "%s climbed it" % game.entities.get_unit(id).global_position)
	# It goes with the wall.
	parts[1].health.take_damage(100000.0, 0)
	await _ticks(10)
	_check(_ladders().is_empty(), "nothing left to lean on")


func test_defenders_push_ladders_over() -> void:
	var parts := await _ramparts()
	var climber := game.entities.spawn_unit(game.soldier, 0, Vector3(parts[1].global_position.x, 0, 4))
	climber.global_position = Vector3(parts[1].global_position.x, 0, 4)
	_check(climber.raise_ladder(parts[1]), "raised")
	climber.global_position = Vector3(0, 0, 30)
	climber.stance = Unit.Stance.HOLD
	await _ticks(30 * 6)
	_check(_ladders().size() == 1, "stands while nobody is up there")
	var guard := game.entities.spawn_unit(game.archer, 1, parts[1].global_position + TOP)
	guard.stance = Unit.Stance.HOLD
	await _until(func() -> bool: return _ladders().is_empty(), 10.0)
	_check(_ladders().is_empty(), "pushed over")
	_check(game.debris.trunks.size() == 1, "and it falls")


func test_a_captain_climbs_in_person() -> void:
	var parts := await _ramparts()
	var unit := game.entities.spawn_unit(game.soldier, 0, Vector3(parts[1].global_position.x, 0, 4))
	await _ticks(2)
	game.commands.submit(LeadCommand.new(0, unit.entity_id, true))
	await _ticks(2)
	game.commands.submit(RaiseLadderCommand.new(0, PackedInt32Array([unit.entity_id]), parts[1].entity_id))
	await _ticks(5)
	_check(_ladders().size() == 1, "raised at once")
	_check(RaiseLadderCommand.wall_near(game, 0, unit.global_position, 3.0, 3.0) == null, "no second one next to it")
	await _navmesh_settled()
	for i in 90:
		game.commands.submit(SteerCommand.new(0, unit.entity_id, Vector3.FORWARD, 0.0))
		await _ticks(1)
		if _is_up(unit) and unit.global_position.z < parts[1].global_position.z + 0.5:
			break
	_check(_is_up(unit), "up there, %v" % unit.global_position)


func test_a_ladder_leads_over_a_palisade() -> void:
	var walls: Array[Building] = []
	for x in range(-6, 6):
		walls.append(_finished(&"wall", Vector2i(x, 0), 1))
	await _navmesh_settled()
	var soldier := game.entities.spawn_unit(game.soldier, 0, Vector3(1, 0, 6))
	_check(soldier.raise_ladder(walls[6]), "raised")
	await _ticks(5)
	await _navmesh_settled()
	var path := game.navigation.find_path(Vector3(1, 0, 6), Vector3(1, 0, -6), 0)
	_check(_flat_distance(path[-1], Vector3(1, 0, -6)) < 1.0 and NavigationSystem._length(path) < 16.0, "straight over")
	_check(NavigationSystem._length(game.navigation.find_path(Vector3(1, 0, 6), Vector3(1, 0, -6), 1)) > 16.0, "not for the enemy")


func test_ladders_survive_saving() -> void:
	var parts := await _ramparts()
	var soldier := game.entities.spawn_unit(game.soldier, 0, Vector3(parts[1].global_position.x, 0, 4))
	soldier.raise_ladder(parts[1])
	await _ticks(5)
	var saved := UnitOrder.from_state(_ladders()[0].order.save_state())
	_check(saved.state == &"Dock" and saved.target_id == parts[1].entity_id, "knows its wall")


func test_ladders_need_a_free_spot_and_wood() -> void:
	var parts := await _ramparts()
	var soldier := game.entities.spawn_unit(game.soldier, 0, Vector3(parts[1].global_position.x, 0, 4))
	game.economy.account(0).wood = 10.0
	_check(not soldier.raise_ladder(parts[1]) and _ladders().is_empty(), "no wood, no ladder")
	var rider := game.entities.spawn_unit(game.rider, 0, Vector3(8, 0, 6))
	_check(not rider.can_raise_ladder(), "not on horseback")
	_check(RaiseLadderCommand.wall_near(game, 1, soldier.global_position, 10.0) == null, "not at one's own wall")


func test_siege_towers_shoot_and_shelter() -> void:
	var tower := game.entities.spawn_unit(game.get_unit_data(&"siege_tower"), 0, Vector3(0, 0, 0))
	var parts := await _ramparts(2)
	tower.global_position = Vector3(-1, 0, 5)
	var behind := game.entities.spawn_unit(game.soldier, 0, tower.global_position + Vector3(0, 0, 3))
	var apart := game.entities.spawn_unit(game.soldier, 0, Vector3(20, 0, 20))
	for unit: Unit in [behind, apart]:
		unit.stance = Unit.Stance.HOLD
	await _ticks(4)
	_check(game.combat._is_behind_tower(behind) and not game.combat._is_behind_tower(apart), "shelters those close to it")
	var victim := game.entities.spawn_unit(game.archer, 1, Vector3(-1, 0, 12))
	victim.stance = Unit.Stance.HOLD
	game.entities.remove(behind.entity_id)
	game.commands.submit(AttackCommand.new(0, PackedInt32Array([tower.entity_id]), parts[0].entity_id))
	await _until(func() -> bool: return not is_instance_valid(victim) or victim.health.fraction() < 1.0, 15.0)
	_check(not is_instance_valid(victim) or victim.health.fraction() < 1.0, "bowmen aboard shoot")


func test_felled_trees_tip_over() -> void:
	var cell: Vector2i = game.forest.nearest(0, Vector3.ZERO, 200.0)
	var at := game.forest.position_of(cell)
	game.entities.spawn_unit(game.soldier, 0, at + Vector3(3, 0, 0))
	await _ticks(20)
	game.forest.chop(cell, Forest.WOOD_PER_TREE)
	_check(not game.forest.has_tree(cell), "gone")
	_check(game.debris.trunks.size() == 1, "one falls (%d)" % game.debris.trunks.size())
	if game.debris.trunks:
		var trunk := game.debris.trunks[0]
		for i in 400:
			game.debris._move_trunk(trunk, 1.0 / 60.0)
			if trunk.rested >= 0.0:
				break
		_check(trunk.rested >= 0.0 and trunk.angle > 0.7, "and comes to rest (%.2f)" % trunk.angle)
	# A bomb takes everything around it.
	var before := game.forest.count()
	var other: Vector2i = game.forest.nearest(0, Vector3.ZERO, 200.0)
	game.forest.blast(game.forest.position_of(other), 3.0)
	_check(game.forest.count() < before and not game.forest.has_tree(other), "knocked down")


func test_buildings_break_into_pieces() -> void:
	game.entities.spawn_unit(game.soldier, 0, Vector3(0, 0, 8))
	var wall := _finished(&"wall", Vector2i(0, 0), 1)
	var barracks := _finished(&"barracks", Vector2i(-8, -4), 1)
	await _ticks(10)
	wall.health.take_damage(100000.0, 0)
	await _ticks(2)
	_check(not game.debris.pieces.is_empty(), "pieces fly")
	barracks.health.take_damage(100000.0, 0)
	await _ticks(2)
	_check(game.debris.pieces.size() <= Debris.MOST_PIECES, "but not too many")
	for i in 60 * 14:
		game.debris._process(1.0 / 60.0)
	_check(game.debris.pieces.is_empty(), "and are gone in the end (%d)" % game.debris.pieces.size())


func test_unseen_things_break_unseen() -> void:
	game.fog.enabled = true
	var wall := _finished(&"wall", Vector2i(0, 0), 1)
	await _ticks(20)
	wall.health.take_damage(100000.0, 0)
	await _ticks(2)
	_check(game.debris.pieces.is_empty() and game.debris.trunks.is_empty(), "nothing given away through the fog")


func test_the_key_raises_a_ladder() -> void:
	var parts := await _ramparts()
	var soldier := game.entities.spawn_unit(game.soldier, 0, Vector3(parts[1].global_position.x, 0, 7))
	var chosen: Array[Selectable] = [soldier.selectable]
	controller.selection.replace(chosen)
	await _ticks(2)
	var press := InputEventAction.new()
	press.action = &"raise_ladder"
	press.pressed = true
	controller._unhandled_input(press)
	await _ticks(3)
	_check(soldier.order != null and soldier.order.state == &"Raise", "on the way")
