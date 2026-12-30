extends MatchTest
## Building from above without choosing anyone: the bar is always there, and free workers put up what was ordered.


func test_nothing_chosen_still_offers_buildings() -> void:
	controller.selection.replace([])
	await _ticks(1)
	var offered := controller.offered()
	_check(game.get_building_data(&"barracks") in offered, "the bar offers buildings with nobody chosen")
	_check(offered.all(func(option: Resource) -> bool: return option is BuildingData and not (option as BuildingData).is_camp),
			"buildings only, and no camps")


func test_free_workers_build_what_nobody_was_told_to() -> void:
	var workers := _ids(&"worker")
	game.commands.submit(StopCommand.new(0, workers))
	await _ticks(2)
	_check(FreeHands.count(game, 0) == workers.size(), "%d of %d free" % [FreeHands.count(game, 0), workers.size()])
	var gold := game.economy.account(0).gold
	var data := game.get_building_data(&"barracks")
	game.commands.submit(BuildCommand.new(0, PackedInt32Array(), data.id, Vector2i(-2, -3)))
	await _ticks(2)
	var site := _newest_building()
	_check(site != null and site.data == data, "placed with nobody chosen")
	_check(game.economy.account(0).gold < gold, "and paid for")
	var busy := workers.size() - FreeHands.count(game, 0)
	_check(busy == mini(FreeHands.HANDS, workers.size()), "free workers go to it: %d" % busy)
	await _until(site.is_complete, 40.0)
	_check(site.is_complete(), "and put it up")
