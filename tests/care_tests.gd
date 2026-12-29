extends MatchTest
## Repairs, healing, stances and patrols.


func start_match() -> void:
	await super()
	await _clear()
	game.economy.account(0).gold = 1000.0
	game.economy.account(0).wood = 1000.0


func test_workers_repair_for_a_price() -> void:
	var market := _finished(&"market", Vector3(6, 0, 0), 0)
	var worker := _spawn(&"worker", 0, Vector3.ZERO)
	await _navmesh_settled()
	market.health.take_damage(market.health.maximum * 0.5, 0)
	var account := game.economy.account(0)
	var gold := account.gold
	var wood := account.wood
	_repair(worker, market)
	await _until(func() -> bool: return worker.is_idle(), 40.0)
	_check(not market.needs_repair(), "good as new")
	var price := market.data.cost.total() * Building.REPAIR_COST * 0.5
	# Basic income comes in meanwhile.
	_check(wood - account.wood <= price and wood + gold - account.wood - account.gold > price - 40.0, "paid its share")
	_repair(worker, market)
	await _ticks(3)
	_check(worker.is_idle(), "nothing left to do")
	market.health.take_damage(100.0, 0)
	account.gold = 0.0
	account.gold_income = 0.0
	account.wood = 0.0
	var before := market.health.current
	_repair(worker, market)
	await _until(func() -> bool: return worker.is_idle(), 20.0)
	_check(worker.is_idle() and market.health.current < before + 5.0, "not on credit")


func test_rest_near_a_keep_closes_wounds() -> void:
	_finished(&"keep", Vector3.ZERO, 0)
	var near := _spawn(&"soldier", 0, Vector3(0, 0, 12))
	var far := _spawn(&"soldier", 0, Vector3(0, 0, 45))
	for unit: Unit in [near, far]:
		unit.health.take_damage(unit.health.maximum * 0.3, 0)
	var alive := near.squad.alive
	var hurt := near.health.current
	await _ticks(int(RecoverySystem.REST_DELAY * 30) - 20)
	_check(near.health.current == hurt, "not right after a fight")
	await _ticks(600)
	_check(near.health.current > hurt and near.squad.alive == alive, "wounds close, the dead stay dead")
	_check(far.health.current == hurt, "only near a keep")


func test_menders_find_the_wounded() -> void:
	var mender := _spawn(&"mender", 0, Vector3.ZERO)
	var ours := _spawn(&"soldier", 0, Vector3(12, 0, 0))
	var ram := _spawn(&"ram", 0, Vector3(3, 0, 0))
	for unit: Unit in [ours, ram]:
		unit.health.take_damage(5.0, 0)
	await _until(func() -> bool: return ours.health.fraction() >= 0.999, 10.0)
	_check(ours.health.fraction() >= 0.999, "walked over and healed")
	_check(ram.health.fraction() < 1.0, "machines have no wounds")
	await _until(func() -> bool: return _flat_distance(mender.global_position, Vector3.ZERO) < 2.5, 10.0)
	_check(_flat_distance(mender.global_position, Vector3.ZERO) < 2.5, "and came back")


func test_stances() -> void:
	var units: Array[Unit] = []
	for i in 3:
		units.append(_spawn(&"soldier", 0, Vector3(-40 + 40 * i, 0, 0)))
		# Can't fight back, and stays put.
		_spawn(&"worker", 1, Vector3(-40 + 40 * i, 0, 9))
		game.commands.submit(StanceCommand.new(0, PackedInt32Array([units[i].entity_id]), i as Unit.Stance))
	await _until(func() -> bool: return game.entities.all_units().size() <= 4, 25.0)
	_check(_flat_distance(units[2].global_position, Vector3(40, 0, 0)) < 0.5, "held its position")
	var left := game.entities.all_units().filter(func(u: Unit) -> bool: return u.owner_id == 1)
	_check(left.size() == 1 and left[0].global_position.x > 30.0, "the others attacked")
	# Something that comes within reach is fair game.
	var visitor := _spawn(&"worker", 1, Vector3(40, 0, 1.6)).entity_id
	await _until(func() -> bool: return game.entities.get_unit(visitor) == null, 25.0)
	_check(game.entities.get_unit(visitor) == null, "hits what is in reach")


func test_patrols_go_back_and_forth() -> void:
	var guard := _spawn(&"soldier", 0, Vector3.ZERO)
	var command := MoveCommand.new(0, PackedInt32Array([guard.entity_id]), Vector3(14, 0, 0), false, true)
	command.patrol = true
	game.commands.submit(command)
	for round_trip in 2:
		await _until(func() -> bool: return guard.global_position.x > 13.0, 10.0)
		_check(guard.global_position.x > 13.0, "there")
		await _until(func() -> bool: return guard.global_position.x < 1.0, 10.0)
		_check(guard.global_position.x < 1.0, "and back")
	_check(guard.save_state().orders.size() == 2 and guard.save_state().orders[0][4], "saved as a patrol")
	game.commands.submit(StopCommand.new(0, PackedInt32Array([guard.entity_id])))
	await _ticks(3)
	_check(guard.is_idle(), "until told to stop")


func _repair(worker: Unit, building: Building) -> void:
	game.commands.submit(AssistBuildCommand.new(0, PackedInt32Array([worker.entity_id]), building.entity_id))


func _spawn(type: StringName, owner_id: int, at: Vector3) -> Unit:
	return game.entities.spawn_unit(game.get_unit_data(type), owner_id, at)


func _finished(type: StringName, at: Vector3, owner_id: int) -> Building:
	var data := game.get_building_data(type)
	var building := game.entities.spawn_building(data, owner_id, game.placement.cells_at(data, at, 0).position, 0)
	if data.is_base:
		building.garrison.appoint(0)
	building.add_work(data.build_time)
	return building
