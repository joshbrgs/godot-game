extends MatchTest
## Caravans, and what they found.



func _init() -> void:
	settled = false
	map = SKIRMISH


func test_the_start_is_on_the_road() -> void:
	_check(game.placement.keeps_of(0).is_empty() and game.entities.all_buildings().filter(func(b: Building) -> bool: return b.owner_id == 0).is_empty(), "nobody has a keep")
	_check(_ids(&"caravan").size() == 3 and _ids(&"worker").size() == 1 and game.entities.units_of(0).size() == 5, "a worker, three caravans, and a unit of soldiers")


func test_three_caravans_found_a_keep() -> void:
	var before := game.economy.account(0).gold
	var keep := await _found(&"keep")
	_check(keep != null and keep.awaits == 3, "it waits for three")
	_check(game.economy.account(0).gold >= before, "and costs nothing else")
	await _until(func() -> bool: return keep.awaits == 0, 30.0)
	_check(_ids(&"caravan").is_empty(), "they become part of it")
	await _until(keep.is_complete, 100.0)
	_check(keep.is_complete() and keep.is_ruled(), "it stands, and the settlers brought a lord")
	_check(keep.trainable().has(game.worker) and keep.trainable().has(game.caravan), "it can train")


func test_two_are_not_enough() -> void:
	game.entities.remove(_ids(&"caravan")[0])
	_check(await _found(&"keep") == null, "nothing is begun")


func test_giving_up_sends_them_back() -> void:
	var keep := await _found(&"keep")
	await _until(func() -> bool: return keep.awaits < 3, 30.0)
	var there := 3 - keep.awaits
	var left := _ids(&"caravan").size()
	game.commands.submit(DemolishCommand.new(0, keep.entity_id))
	await _ticks(3)
	_check(_ids(&"caravan").size() == left + there, "all three can go elsewhere")


func test_later_keeps_need_a_lord() -> void:
	game._place_finished(&"keep", 0, Vector3(0, 0, 22))
	var data := game.get_building_data(&"keep")
	var second := game.entities.spawn_building(data, 0, _place_for(&"keep", 16.0), 0)
	second.add_work(data.build_time)
	_check(second.needs_lord(), "the second one has none")


func test_villages_near_and_far() -> void:
	game._place_finished(&"keep", 0, Vector3(0, 0, 22))
	var village := game.get_building_data(&"village")
	var near := Rect2i(Vector2i(6, 4), village.size)
	var far := Rect2i(Vector2i(-24, -24), village.size)
	_check(game.placement.caravans_needed(village, near, 0) == 0, "no caravan inside of a keep's land")
	_check(game.placement.caravans_needed(village, far, 0) == 1, "one outside")


func test_founding_survives_saving() -> void:
	var keep := await _found(&"keep")
	await _until(func() -> bool: return keep.awaits < 3, 30.0)
	var state := keep.save_state()
	_check(state.founders == 3 and state.awaits == keep.awaits, "who is there is remembered")


func test_ai_settles_down() -> void:
	var ai: AiPlayer = game.find_children("*", "AiPlayer", true, false)[0]
	await _until(func() -> bool: return ai.home() != null, 200.0)
	_check(ai.home() != null and ai.home().is_ruled(), "it has a keep")
	await _until(func() -> bool: return ai.buildings().size() >= 3, 360.0)
	_check(ai.buildings().size() >= 3, "and goes on from there")


func _found(id: StringName) -> Building:
	game.commands.submit(BuildCommand.new(0, _ids(&"caravan"), id, _place_for(id, 14.0)))
	await _ticks(3)
	return _newest_building()


## Somewhere that far from the wagons.
func _place_for(id: StringName, distance: float) -> Vector2i:
	var data := game.get_building_data(id)
	for i in 24:
		var at := Vector3(0, 0, 22) + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 24.0) * distance
		var cell := game.placement.cells_at(data, at, 0).position
		if game.placement.check(data, cell, 0, 0) == PlacementSystem.Result.OK:
			return cell
	return Vector2i.ZERO


func test_lessons_follow_what_is_done() -> void:
	var kept := Settings.lessons
	Settings.lessons = 1
	var lessons := Lessons.new()
	game.add_child(lessons)
	lessons.setup(game, game.get_node("PlayerController"))
	await _ticks(150)
	_check(lessons.step() == 4, "from above, there is nothing to learn about walking (%d)" % lessons.step())
	Settings.lessons = 0
	await _ticks(3)
	_check(not is_instance_valid(lessons), "gone when they aren't wanted")
	Settings.lessons = kept
