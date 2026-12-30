extends MatchTest

const OUTPOST := Vector2i(-10, -15)


func _init() -> void:
	map = SKIRMISH


## Without the AI and the starting units, so that nothing moves by itself.
func start_match() -> void:
	await super()
	game.get_node("AiPlayer").queue_free()
	for unit in game.entities.all_units():
		game.entities.remove(unit.entity_id)
	await _ticks(10)


func test_must_explore_before_building() -> void:
	var market := game.get_building_data(&"lumber_yard") # Needs no keep nearby.
	var cell := game.placement.cells_at(market, Vector3(-52, 0, 20), 0).position
	_check(game.placement.check(market, cell, 0, 0) == PlacementSystem.Result.UNEXPLORED, "unexplored at first")
	await _look_at(Vector3(-52, 0, 20))
	_check(not game.fog.can_see(0, Vector3(-52, 0, 20)), "out of view again")
	_check(game.placement.check(market, cell, 0, 0) == PlacementSystem.Result.OK, "explored ground stays buildable")


func test_enemies_hide_in_fog() -> void:
	var enemy := game.entities.spawn_unit(game.get("soldier"), 1, Vector3(0, 0, 14))
	await _ticks(10)
	_check(enemy.visible, "seen near our base")
	enemy.issue_order(UnitOrder.move(Vector3(0, 0, -20)), false)
	await _until(func() -> bool: return not enemy.visible, 20.0)
	_check(not enemy.visible, "disappears when it leaves")
	_check(not game.fog.can_see(0, enemy.global_position), "because its place is out of view")


func test_cannot_attack_what_is_hidden() -> void:
	var enemy := game.entities.spawn_unit(game.get("soldier"), 1, Vector3(-18, 0, -30))
	var ours := game.entities.spawn_unit(game.get("soldier"), 0, Vector3(0, 0, 10))
	await _ticks(10)
	game.commands.submit(AttackCommand.new(0, PackedInt32Array([ours.entity_id]), enemy.entity_id))
	await _ticks(5)
	_check(ours.is_idle(), "the order is refused")


func test_buildings_are_remembered() -> void:
	var data := game.get_building_data(&"barracks")
	var building := game.entities.spawn_building(data, 1, OUTPOST, 0)
	building.add_work(data.build_time)
	await _ticks(10)
	var id := building.entity_id
	var lookout := building.global_position + Vector3(0, 0, 8)
	_check(not building.visible and game.fog.recall_building(0, id) == null, "unknown at first")
	await _look_at(lookout)
	_check(building.visible and game.fog.recall_building(0, id) != null, "remembered after a look")
	game.entities.remove(id)
	await _ticks(10)
	_check(game.fog.recall_building(0, id) != null, "we don't notice that it is gone")
	_check(game.fog.get_child_count() == 1, "and still see it standing")
	await _look_at(lookout)
	_check(game.fog.recall_building(0, id) == null, "until we look again")
	_check(game.fog.get_child_count() == 0, "then it disappears")


func test_remembered_ruins_leave_nothing_twice() -> void:
	var data := game.get_building_data(&"barracks")
	var building := game.entities.spawn_building(data, 1, OUTPOST, 0)
	building.add_work(data.build_time)
	var id := building.entity_id
	await _look_at(building.global_position + Vector3(0, 0, 8))
	building.health.take_damage(100000.0, 0)
	await _ticks(10)
	_check(game.entities.get_building(id) == null and game.fog.recall_building(0, id) != null, "gone, but we don't know")
	var found := game.spoils.heaps.size()
	_check(found > 0, "it left something behind")
	var state: Dictionary = bytes_to_var(var_to_bytes(game.fog.save_state()))
	game.fog.load_state(state)
	_check(game.spoils.heaps.size() == found and game.fog.recall_building(0, id) != null, "loading drops nothing again")
	var gold: float = game.spoils.heaps[0].haul.get("gold", 0.0)
	game.fog.load_state(state)
	_check(game.spoils.heaps[0].haul.get("gold", 0.0) == gold, "nor adds to what lies there")


func test_construction_out_of_sight_stays_secret() -> void:
	var data := game.get_building_data(&"barracks")
	var building := game.entities.spawn_building(data, 1, OUTPOST, 0)
	building.add_work(data.build_time * 0.2)
	await _look_at(building.global_position + Vector3(0, 0, 8))
	var body: MeshInstance3D = building.get_node("Body")
	var before := body.scale.y
	building.add_work(data.build_time)
	await _ticks(10)
	_check(building.visible and body.scale.y == before, "looks the way we last saw it")
	await _look_at(building.global_position + Vector3(0, 0, 8))
	_check(is_equal_approx(body.scale.y, 1.0), "up to date after another look")
	building.upgrader.finish_tier()
	await _ticks(10)
	_check(is_equal_approx(body.scale.y, 1.0), "upgrades stay secret too")


func test_ai_knows_only_what_it_has_seen() -> void:
	var ai := AiPlayer.new()
	game.add_child(ai)
	ai.set_physics_process(false) # Only its knowledge matters here.
	ai.intel.update()
	_check(ai.intel.enemy_home() == null and ai.intel.strength() == 0.0, "knows nothing at first")
	await _look_at(Vector3(0, 0, 10), 1)
	_check(ai.intel.enemy_home() != null, "remembers our keep once seen")


## Puts a unit there for a moment.
func _look_at(point: Vector3, player_id := 0) -> void:
	var scout := game.entities.spawn_unit(game.get("soldier"), player_id, point)
	await _ticks(10)
	game.entities.remove(scout.entity_id)
	await _ticks(10)
