extends MatchTest
## Boats, boathouses, fishing, crossing over, and fights on the water, on a map of isles.


func start_match() -> void:
	await _start_isles()


func test_isles_need_boats() -> void:
	var here := game.plan.starts[0]
	var there := game.plan.starts[1]
	_check(game.plan.fords.is_empty() and not game.water.is_same_land(here, there), "no way to walk")
	var path := game.navigation.find_path(game.navigation.closest_point(here + Vector3(0, 0, 8)), there)
	_check(path.is_empty() or _flat_distance(path[-1], there) > 20.0, "the navmesh agrees")
	var from := _off(here)
	var by_boat := game.water.find_path(from, there)
	_check(_flat_distance(by_boat[-1], _off(there)) < 1.0, "a boat gets to the other shore")
	for i in by_boat.size() - 1:
		for step in 11:
			var at := by_boat[i].lerp(by_boat[i + 1], step / 10.0)
			_check(game.terrain.height_at(at.x, at.z) < WaterSystem.DRAFT, "over deep water all the way")
	_check(game.water.shoals.size() >= 3 and Array(game.water.shoals).all(game.water.is_sailable), "there is fish")


func test_boathouse_needs_a_shore() -> void:
	var data := game.get_building_data(&"boathouse")
	var inland := game.placement.cells_at(data, game.plan.starts[0] + Vector3(0, 0, 14), 0).position
	_check(game.placement.check(data, inland, 0, 0) == PlacementSystem.Result.NO_WATER, "not inland")
	var shore: Variant = _shore_cell()
	_check(shore != null, "but there are places")
	var worker := _spawn(&"worker", Vector2(game.plan.starts[0].x, game.plan.starts[0].z + 8.0))
	game.economy.account(0).add(Account.Kind.WOOD, 1000.0)
	game.economy.account(0).add(Account.Kind.GOLD, 1000.0)
	game.commands.submit(BuildCommand.new(0, PackedInt32Array([worker.entity_id]), &"boathouse", shore))
	await _ticks(3)
	var house := _newest_building()
	_check(house.data == data, "work begins")
	await _until(house.is_complete, 60.0)
	_check(house.is_complete(), "a worker gets there and builds it")
	game.commands.submit(TrainCommand.new(0, house.entity_id, &"ferry"))
	await _until(func() -> bool: return not _ids(&"ferry").is_empty(), 30.0)
	_check(not _ids(&"ferry").is_empty(), "it builds boats")
	if _ids(&"ferry"):
		var boat := game.entities.get_unit(_ids(&"ferry")[0])
		_check(game.water.is_sailable(boat.global_position), "which are launched into the water")
		_check(not house.footprint.has_point(Vector2(boat.global_position.x, boat.global_position.z)), "beside the house")


func test_fishing_brings_food() -> void:
	var house := _boathouse()
	var boat := _spawn(&"fishing_boat", _at_sea(house))
	var account := game.economy.account(0)
	account.food = 0.0
	game.commands.submit(FishCommand.new(0, PackedInt32Array([boat.entity_id]), house.global_position))
	await _until(func() -> bool: return boat.is_working(), 40.0)
	_check(boat.is_working(), "it finds the shoal")
	await _until(func() -> bool: return account.food > 15.0, 60.0)
	_check(account.food > 15.0, "and brings the catch home")
	await _until(func() -> bool: return boat.is_working(), 40.0)
	_check(boat.is_working(), "then goes out again")
	var shoal := game.water.shoal_near(boat.global_position)
	_check(is_equal_approx(game.water.catch_at(shoal), 1.0), "enough for one")
	for i in 3:
		var other := _spawn(&"fishing_boat", shoal + Vector3(i - 1, 0, 0))
		other.issue_order(UnitOrder.fish(shoal))
	await _until(func() -> bool: return game.water.catch_at(shoal) < 0.6, 20.0)
	_check(is_equal_approx(game.water.catch_at(shoal), 0.5), "but four get in each other's way")


func test_ferry_takes_units_across() -> void:
	var ferry := _spawn(&"ferry", _off(game.plan.starts[0]))
	var ids := PackedInt32Array()
	for i in 9:
		var unit := _spawn(&"soldier", game.navigation.closest_point(ferry.global_position + Vector3(i, 0, 12)))
		ids.append(unit.entity_id)
	var veteran := game.entities.get_unit(ids[0])
	veteran.squad.learn(200.0)
	var rank := veteran.squad.rank
	await _ticks(3)
	var population := game.economy.population(0)
	game.commands.submit(BoardCommand.new(0, ids, ferry.entity_id))
	await _until(func() -> bool: return ferry.passengers.size() == 8, 40.0)
	_check(ferry.passengers.size() == 8, "eight get in (%d)" % ferry.passengers.size())
	_check(_ids(&"soldier").size() == 1, "one stays behind")
	_check(game.economy.population(0) == population, "all of them still count")
	var goal := game.plan.starts[1]
	game.commands.submit(MoveCommand.new(0, PackedInt32Array([ferry.entity_id]), goal))
	await _until(func() -> bool: return ferry.passengers.is_empty(), 150.0)
	_check(ferry.passengers.is_empty(), "sent ashore, it lets them off")
	var over := Array(ids).filter(func(id: int) -> bool:
		var unit := game.entities.get_unit(id)
		return unit != null and game.water.is_same_land(unit.global_position, goal))
	_check(over.size() == 8, "on the other isle (%d)" % over.size())
	await _ticks(10)
	_check(over.all(func(id: int) -> bool: return not game.entities.get_unit(id).is_idle()), "and they walk on")
	_check(game.entities.get_unit(ids[0]) == null or game.entities.get_unit(ids[0]).squad.rank == rank, "as good as before")


func test_passengers_go_down_with_the_boat() -> void:
	var ferry := _spawn(&"ferry", _off(game.plan.starts[0]))
	var soldier := _spawn(&"soldier", game.navigation.closest_point(ferry.global_position))
	ferry.take_aboard(soldier)
	await _ticks(3)
	ferry.health.take_damage(100000.0, 0)
	await _ticks(3)
	_check(_ids(&"soldier").is_empty() and _ids(&"ferry").is_empty(), "nobody is left")


func test_fights_at_sea() -> void:
	var at := _off(game.plan.starts[0])
	var galley := _spawn(&"warship", at)
	var land := game.navigation.closest_point(at)
	var blade := _spawn(&"soldier", land, 1)
	var bow := _spawn(&"archer", land + Vector3(2, 0, 0), 1)
	game.fog.update_all()
	await _ticks(3)
	_check(not blade.attacker.can_touch(galley.health), "swords don't reach it")
	var seen := blade.attacker.find_target(30.0)
	_check(seen == null or not (seen.entity is Unit and (seen.entity as Unit).data.is_boat), "so they don't try (%s)" % (seen.entity.data.id if seen else &""))
	_check(bow.attacker.find_target(30.0) == galley.health, "but arrows do")
	var blade_id := blade.entity_id
	var bow_id := bow.entity_id
	await _until(func() -> bool: return not _fighting(blade_id) and not _fighting(bow_id), 180.0)
	_check(not _fighting(blade_id) and not _fighting(bow_id), "it clears the shore")
	var prey := _spawn(&"ferry", game.water.closest(at + Vector3(12, 0, 12)), 1)
	var prey_id := prey.entity_id
	await _until(func() -> bool: return game.entities.get_unit(prey_id) == null, 60.0)
	_check(game.entities.get_unit(prey_id) == null, "and sinks other boats")
	_check(game.water.is_sailable(galley.global_position), "without running aground")


func test_bridges_are_in_the_way() -> void:
	# Across the whole channel.
	var data := game.get_building_data(&"bridge")
	var from := _off(game.plan.starts[0])
	var body := game.water.body_at(from)
	var cell := Vector2i(floori(from.x / 2.0), floori(from.z / 2.0))
	var before := _sailable_near(from)
	var bridge := game.entities.spawn_building(data, 0, cell, 0)
	_check(_sailable_near(from) == before, "not while it is being built")
	bridge.add_work(data.build_time)
	_check(_sailable_near(from) < before, "but once it stands")
	_check(game.water.closest(from) != from and body > 0, "boats keep off")
	game.entities.remove(bridge.entity_id)
	_check(_sailable_near(from) == before, "until it is gone")


func test_boats_survive_saving() -> void:
	var house := _boathouse()
	var ferry := _spawn(&"ferry", _at_sea(house))
	var soldier := _spawn(&"soldier", game.navigation.closest_point(house.global_position))
	var soldier_id := soldier.entity_id
	ferry.take_aboard(soldier)
	var fisher := _spawn(&"fishing_boat", _at_sea(house))
	fisher.issue_order(UnitOrder.fish(house.global_position))
	await _ticks(30)
	var saved := game.save_state()
	var ferry_id := ferry.entity_id
	var fisher_id := fisher.entity_id
	await end_match()
	MatchSave.pending = bytes_to_var(var_to_bytes(saved))
	await _start_isles(false)
	MatchSave.pending = {}
	ferry = game.entities.get_unit(ferry_id)
	_check(ferry != null and ferry.passengers.size() == 1, "still aboard")
	_check(game.entities.get_unit(fisher_id).order.state == &"Fish", "still fishing")
	_check(game.water.is_split() and game.water.is_sailable(ferry.global_position), "on the same map")
	_check(ferry.put_ashore(game.plan.starts[0], 30.0) and game.entities.get_unit(soldier_id) != null, "and can get off")


func test_vikingr_sail_longships() -> void:
	var vikingr := MatchSettings.load_faction(&"vikingr")
	var boat := vikingr.own(game.get_unit_data(&"ferry"))
	_check(boat.id == &"longship" and boat.carries == 8 and boat.attack != null, "which fight back")


func test_fords_let_boats_through() -> void:
	await end_match()
	var settings := MatchSettings.new()
	settings.size = 256
	settings.peace = MatchSettings.Peace.NONE
	settings.sieges = MatchSettings.Sieging.SHORT
	MatchSettings.current = settings
	await _start(settings)
	var fords := game.plan.fords
	_check(fords.size() == 4 and Array(fords).all(game.water.is_sailable), "one can sail over them")
	_check(game.water.is_same_land(game.plan.starts[0], game.plan.starts[1]), "and walk")


func _start_isles(fresh := true) -> void:
	var settings := MatchSettings.new()
	settings.size = 256
	settings.opponents = 1
	settings.map_seed = 3
	settings.isles = true
	await _start(settings)
	if fresh:
		game.night_raids.set_physics_process(false)


func _start(settings: MatchSettings) -> void:
	settings.peace = MatchSettings.Peace.NONE
	settings.sieges = MatchSettings.Sieging.SHORT
	MatchSettings.current = settings
	game = preload("res://maps/realm.tscn").instantiate()
	add_child(game)
	controller = game.get_node("PlayerController")
	for ai in game.ai_players():
		ai.set_physics_process(false)
	await _navmesh_settled()
	game.fog.explore(0, Vector3.ZERO, 400.0)
	game.fog.update_all()
	for id in _ids(&"soldier"):
		game.entities.remove(id)
	await _ticks(2)



func test_boats_ride_the_swell_and_leave_a_wake() -> void:
	var from := _off(game.plan.starts[0])
	var ship := _spawn(&"warship", from)
	var motion: BoatMotion = ship.get_node(^"BoatMotion")
	var wake: GPUParticles3D = motion.get_child(0)
	var heights := PackedFloat32Array()
	for i in ceili(BoatMotion.PERIOD * Engine.physics_ticks_per_second): # A whole swell, since it hardly moves near a crest.
		await get_tree().process_frame
		heights.append(ship.squad.position.y)
	_check(Array(heights).max() - Array(heights).min() > 0.01, "it rises and falls lying still")
	_check(not wake.emitting, "and leaves no wake")
	game.commands.submit(MoveCommand.new(0, PackedInt32Array([ship.entity_id]), game.plan.starts[1]))
	await _until(func() -> bool: return wake.emitting, 20.0)
	_check(wake.emitting, "but it does once under way (it went %.1f m)" % _flat_distance(ship.global_position, from))
	_check(is_zero_approx(ship.rotation.x) and is_zero_approx(ship.rotation.z), "only its looks rock, not the unit")

func test_captain_takes_the_helm() -> void:
	var start := game.plan.starts[0]
	var ship := _spawn(&"warship", _off(start))
	var shore := game.navigation.closest_point(ship.global_position)
	ship.global_position = game.water.closest(shore, game.water.main_body())
	var squad := _spawn(&"soldier", game.navigation.closest_point(ship.global_position))
	var squad_id := squad.entity_id
	var out := ship.global_position - shore
	ship.rotation.y = atan2(-out.x, -out.z) # Or it might run aground at once.
	var captain := controller.captain
	captain.take_over(squad)
	await _ticks(8)
	var hand := captain.at_hand()
	_check(not hand.is_empty() and "helm" in hand[0], "the ship is at hand from the shore")
	hand[1].call()
	await _ticks(8)
	_check(game.entities.get_unit(squad_id) == null and ship.passengers.size() == 1, "the squad goes aboard")
	_check(captain.unit() == ship and ship.led() != null and captain.weapon() == &"", "and one steers the ship")
	var from := ship.global_position
	var heading := ship.rotation.y
	Input.action_press(&"cam_up")
	Input.action_press(&"cam_right")
	await _ticks(90)
	Input.action_release(&"cam_up")
	Input.action_release(&"cam_right")
	_check(((ship.global_position - from) * Vector3(1, 0, 1)).length() > 1.0, "it gets under way")
	_check(absf(angle_difference(heading, ship.rotation.y)) > 0.2, "and turns to starboard")
	_check(captain.global_position.y > ship.global_position.y + 1.0, "one stands on deck")
	# Back to the shore, and off.
	ship.global_position = game.water.closest(shore, game.water.main_body())
	await _ticks(5)
	hand = captain.at_hand()
	_check(hand[0] == "go ashore", "the shore is near")
	hand[1].call()
	await _ticks(12)
	_check(game.entities.get_unit(squad_id) != null and captain.unit().entity_id == squad_id and ship.led() == null, "the squad lands, and one is with them")
	await _ticks(10)
	_check(captain.unit() != null and captain.led() != null, "still leading them")


func _spawn(id: StringName, at: Variant, owner_id := 0) -> Unit:
	var point: Vector3 = at if at is Vector3 else Vector3(at.x, 0, at.y)
	return game.entities.spawn_unit(game.get_unit_data(id), owner_id, point)


func _shore_cell() -> Variant:
	var data := game.get_building_data(&"boathouse")
	for spot in game.water.coasts_near(game.plan.starts[0], 130.0, true):
		var inland := (game.plan.starts[0] - spot).normalized()
		for step: float in [4.0, 6.0, 8.0, 10.0]:
			var cell := game.placement.cells_at(data, spot + inland * step, 0).position
			if game.placement.check(data, cell, 0, 0) == PlacementSystem.Result.OK:
				return cell
	return null


func _boathouse() -> Building:
	var data := game.get_building_data(&"boathouse")
	var house := game.entities.spawn_building(data, 0, _shore_cell(), 0)
	house.add_work(data.build_time)
	return house


## The nearest spot on the water between the isles, rather than on some pond.
func _off(point: Vector3) -> Vector3:
	return game.water.closest(point, game.water.main_body())


func _at_sea(house: Building) -> Vector3:
	return game.water.closest(house.global_position)


func _sailable_near(point: Vector3) -> int:
	var count := 0
	for z in range(-8, 9, 2):
		for x in range(-8, 9, 2):
			count += int(game.water.is_sailable(point + Vector3(x, 0, z)))
	return count


func test_ai_crosses_the_water() -> void:
	var ai := game.ai_players()[0]
	var home := game.plan.starts[1]
	for i in 2:
		_spawn(&"ferry", game.water.closest(home + Vector3(i * 8, 0, 0), game.water.main_body()), 1)
	for i in 14:
		_spawn(&"ironguard", game.navigation.closest_point(home + Vector3(i * 2 - 14, 0, 16)), 1)
	ai.first_attack_time = 0.0
	ai.first_attack_strength = 100.0
	ai.set_physics_process(true)
	var over := func() -> int:
		return ai.units().filter(func(u: Unit) -> bool: return u.data.attack != null and game.water.is_same_land(u.global_position, game.plan.starts[0])).size()
	await _until(func() -> bool: return over.call() >= 12, 150.0)
	_check(over.call() >= 12, "it lands an army on the other isle (%d)" % over.call())
