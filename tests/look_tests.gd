extends MatchTest
## Models, icons and how buildings change their looks.


func test_everything_has_a_look() -> void:
	for id: StringName in [&"worker", &"soldier", &"spearman", &"archer", &"rider", &"ironguard", &"sellsword", &"stormcaller",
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


func test_badly_damaged_buildings_burn() -> void:
	var barracks := _finished(&"barracks", Vector2i(3, 3))
	barracks.health.take_damage(1, 1)
	_check(not barracks.fire.visible, "scratches don't start a fire")
	barracks.health.restore(barracks.health.maximum * 0.45)
	barracks.fire.refresh()
	_check(barracks.fire.visible, "burns once below half")
	var before := barracks.fire.multimesh.instance_count
	barracks.health.restore(barracks.health.maximum * 0.1)
	barracks.fire.refresh()
	_check(barracks.fire.multimesh.instance_count > before, "worse when close to falling")
	barracks.set_in_view(false)
	_check(not barracks.fire.visible, "unseen in the fog")
	barracks.set_in_view(true)
	barracks.health.restore(barracks.health.maximum)
	barracks.fire.refresh()
	_check(not barracks.fire.visible, "repairs put it out")
	var road := _finished(&"road", Vector2i(8, 3))
	road.health.restore(1.0)
	road.fire.refresh()
	_check(not road.fire.visible, "roads don't burn")


func test_mills_have_fields() -> void:
	var fields: Fields = game.get_node("Fields")
	_check(fields.count() == 0, "none without a mill")
	var mill := _finished(&"mill", Vector2i(-6, -4))
	await _ticks(Fields.INTERVAL * 2)
	var small := fields.count()
	_check(small > 10, "wheat around the mill")
	_check(game.placement.building_id_in(Vector2i(-4, -4)) == 0, "nothing is in the way")
	mill.upgrader.finish_tier()
	await _ticks(Fields.INTERVAL * 2)
	_check(fields.count() > small, "more around a great one")
	mill.health.take_damage(99999, 1)
	await _ticks(Fields.INTERVAL * 2)
	_check(fields.count() == 0, "gone with it")


func test_woods_are_mixed() -> void:
	var kinds := {}
	for y in range(-40, 40):
		for x in range(-40, 40):
			var cell := Vector2i(x, y)
			if game.forest.has_tree(cell):
				kinds[game.forest.kind_of(cell)] = true
	_check(kinds.size() >= 3, "several kinds of trees")


func _finished(id: StringName, cell: Vector2i) -> Building:
	var data := game.get_building_data(id)
	var building := game.entities.spawn_building(data, 0, cell, 0)
	building.add_work(data.build_time)
	return building
