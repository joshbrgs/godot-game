extends MatchTest
## The pages over the match and their tabs; see [BookPage].


func test_two_books() -> void:
	await _clear()
	var pages: Array[BookPage] = game.find_child("ArmyPanel", true, false).pages
	controller.page_requested.emit(&"army")
	await _ticks(1)
	_check(_open(pages) == ["Army"] and _tabs(pages) == ["Captain", "Army", "Upgrades", "Court", "Spoils", "Notices", "Legacy", "Map"], "the realm's, from above: %s" % [_tabs(pages)])
	controller.page_requested.emit(&"skills")
	_check(_open(pages) == ["Upgrades"] and controller.menu_open, "another key turns the page")
	controller.page_requested.emit(&"skills")
	_check(_open(pages) == [] and not controller.menu_open, "and the same one closes it")
	var squad := game.entities.spawn_unit(game.get_unit_data(&"soldier"), 0, Vector3.ZERO)
	controller.captain.take_over(squad)
	await _ticks(3)
	controller.page_requested.emit(&"army")
	await _ticks(1)
	_check(_open(pages) == ["Inventory"] and _tabs(pages) == ["Inventory", "Equipment", "Skills", "Army", "Court", "Spoils", "Notices", "Legacy", "Map"], "one's own, in person: %s" % [_tabs(pages)])
	for i in 5:
		_shown(pages)._tabs.turn_to(i)
		await _ticks(1)
		_check(_open(pages).size() == 1 and _shown(pages)._tabs.chosen == i and _shown(pages)._page.size.y <= 700.0, "tab %d fits" % i)
	controller.page_requested.emit(&"court")
	_check(not controller.menu_open, "closed")


func test_hands_are_filled_from_the_page() -> void:
	await _clear()
	var squad := game.entities.spawn_unit(game.get_unit_data(&"soldier"), 0, Vector3.ZERO)
	controller.captain.take_over(squad)
	await _ticks(3)
	var page: EquipmentPanel = game.find_child("EquipmentPanel", true, false)
	page.open()
	page._pick(1, true)
	var torch: Array = page._choices.get_children().filter(func(c: Node) -> bool: return c is Button and c.text == Arms.title(&"torch"))
	_check(torch.size() == 1, "what one has is listed")
	page._pick(0, true)
	torch = page._choices.get_children().filter(func(c: Node) -> bool: return c is Button and c.text == Arms.title(&"torch"))
	(torch[0] as Button).pressed.emit()
	await _ticks(2)
	_check(page.in_hand(0, true) == &"torch" and game.characters.held(0, 0, true) == &"torch", "and goes into the hand")
	page.close()


func test_menu_pages_fit_the_screen() -> void:
	for page: VBoxContainer in [SettingsPage.new(), ControlsPage.new()]:
		add_child(page)
		page.open()
		for i in page._lists.size():
			page._tabs.turn_to(i)
			await get_tree().process_frame
			var needs := page.get_combined_minimum_size()
			_check(needs.y <= 650.0 and needs.x <= 1200.0, "tab %d of %s: %s" % [i, page.get_script().get_global_name(), needs])
		page.queue_free()


func _shown(pages: Array[BookPage]) -> BookPage:
	return pages.filter(func(p: BookPage) -> bool: return p.visible)[0]


func _open(pages: Array[BookPage]) -> Array:
	return pages.filter(func(p: BookPage) -> bool: return p.visible).map(func(p: BookPage) -> String: return p.title)


func _tabs(pages: Array[BookPage]) -> Array:
	return _shown(pages)._tabs._buttons.map(func(b: Button) -> String: return b.text)
