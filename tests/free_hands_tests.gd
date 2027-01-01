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
	game.economy.account(0).gold += 500
	game.economy.account(0).wood += 500
	var gold := game.economy.account(0).gold
	var data := game.get_building_data(&"barracks")
	game.commands.submit(BuildCommand.new(0, PackedInt32Array(), data.id, Vector2i(-2, -3)))
	await _ticks(2)
	var site := _newest_building()
	_check(site != null and site.data == data, "placed with nobody chosen")
	_check(game.economy.account(0).gold < gold, "and paid for")
	var busy := workers.size() - FreeHands.count(game, 0)
	_check(busy == mini(FreeHands.HANDS, workers.size()), "free workers go to it: %d" % busy)
	await _until(site.is_complete, 100.0)
	_check(site.is_complete(), "and put it up")


func test_with_a_building_chosen_the_bar_can_still_build() -> void:
	var home: Building = game.entities.all_buildings().filter(func(b: Building) -> bool:
		return b.owner_id == 0 and b.is_complete())[0]
	controller.selection.replace([home.selectable])
	await _ticks(1)
	_check(not controller.building_options().is_empty() and controller.offered() == controller.building_options(),
			"a chosen %s offers what it makes" % home.data.id)
	_check(controller.has_orders_and_buildings(), "and the bar has a tab for building")
	controller.showing_buildings = true
	var barracks := game.get_building_data(&"barracks")
	_check(barracks in controller.offered(), "which shows buildings")
	controller.begin_placement(barracks)
	_check(controller.ghost.is_active() and controller.ghost.data == barracks, "and one can be placed, with no worker chosen")
	controller.ghost.stop()
	controller.selection.replace([])
	controller.selection.replace([home.selectable])
	await _ticks(1)
	_check(not controller.showing_buildings, "choosing anew shows its orders again")


func test_the_building_menu_waits_behind_its_button() -> void:
	controller.selection.replace([])
	var hud := get_tree().root.find_children("*", "CanvasLayer", true, false).filter(func(c: Node) -> bool: return c is HUD).front() as HUD
	_check(hud != null, "there is a HUD")
	for i in 2:
		await get_tree().process_frame
	var bar := hud._build_bar
	_check(not controller.build_open and not bar.visible, "folded away at first")
	var key := InputEventAction.new()
	key.action = &"build_menu"
	key.pressed = true
	controller.build_open = true
	for i in 2:
		await get_tree().process_frame
	_check(bar.is_visible_in_tree(), "there once asked for")
	key.action = &"cancel"
	controller._unhandled_input(key)
	for i in 2:
		await get_tree().process_frame
	_check(not controller.build_open and not bar.visible, "and gone again")
	key.action = &"build_menu"
	controller._unhandled_input(key)
	_check(controller.build_open and controller.ghost.is_active(), "a gamepad opens it and begins at once")
	controller.ghost.stop()
	controller.build_open = false
