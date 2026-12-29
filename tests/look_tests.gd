extends MatchTest
## Models, icons and how buildings change their looks.


func test_everything_has_a_look() -> void:
	for id: StringName in [&"worker", &"soldier", &"archer", &"rider", &"ironguard", &"sellsword", &"stormcaller",
			&"mender", &"ram", &"catapult", &"siege_tower", &"bandit", &"wight", &"wolf", &"troll",
			&"werewolf", &"vampire", &"militia"]:
		var unit := game.get_unit_data(id)
		_check(unit != null and unit.body_mesh != null and unit.icon != null and unit.description != "", "%s has a look" % id)
	for id: StringName in [&"keep", &"barracks", &"watchtower", &"market", &"shrine", &"lumber_yard", &"road", &"wall", &"house", &"village",
			&"tavern", &"wayside_tavern", &"mine", &"mill", &"lodge", &"bridge", &"rampart", &"stairs", &"old_mine", &"forgotten_shrine"]:
		var building := game.get_building_data(id)
		_check(building.models.size() == building.upgrades.size() + 1, "%s has a model for each tier" % id)
		_check(building.icon != null and building.description != "", "%s has an icon" % id)
		for tier in building.upgrades:
			_check(tier.icon != null, "%s has an icon" % tier.display_name)
		var bounds := building.model(1).get_aabb()
		_check(bounds.size.x <= building.size.x * 2 + 0.7 and bounds.size.z <= building.size.y * 2 + 0.7,
				"%s fits its footprint" % id)
	for technology in game.research.tree(&"wall"):
		if technology.is_fitting:
			_check(technology.icon != null and (technology.is_gate or technology.model != null),
					"%s has a look" % technology.id)


func test_looks_follow_the_tier() -> void:
	var data := game.get_building_data(&"wall")
	var wall := game.entities.spawn_building(data, 0, Vector2i(3, 3), 0)
	wall.add_work(data.build_time)
	var body: MeshInstance3D = wall.get_node("Body")
	_check(body.mesh == data.model(1), "starts as a palisade")
	wall.upgrader.finish_tier()
	_check(body.mesh == data.model(2), "becomes stone")
	wall.upgrader.gain(game.research.get_technology(&"gate"))
	wall.refresh_stats()
	_check(body.mesh == data.model(2, true), "becomes a gate")


func test_idle_workers_are_found_in_turn() -> void:
	for unit in game.entities.all_units():
		game.entities.remove(unit.entity_id)
	await _ticks(2)
	var worker := game.get_unit_data(&"worker")
	var ids: Array[int] = []
	for i in 2:
		ids.append(game.entities.spawn_unit(worker, 0, Vector3(i * 3, 0, 4)).entity_id)
	controller.select_idle_worker()
	var first := controller.selection.unit_ids()
	controller.select_idle_worker()
	var second := controller.selection.unit_ids()
	_check(first.size() == 1 and second.size() == 1 and first != second, "one after the other")
	game.commands.submit(MoveCommand.new(0, first, Vector3(10, 0, 10), false, false))
	await _ticks(3)
	_check(controller.idle_workers().size() == 1, "busy ones don't count")
