class_name HUD
extends CanvasLayer
## Resources along the top; the map, the selection and what can be made along the bottom.

## An answer to what the player did is read at a glance, and makes room for the next.
const REPLY_TIME := 2.5
const LONGEST_REPLY := 6.0
## How long one has to look at something before it is explained.
const CURIOUS := 0.7
const LOSS := Color("ff9d85")

@export var game: Match
@export var controller: PlayerController

var _notice_left := 0.0
var _news := Notices.new()
var _report := BattleReport.new()
var _loading := LoadingScreen.new()
var _opening: Opening
var _stay: Button
var _tiles: Array[OptionTile] = []
var _looked_at: Resource
var _looked_for := 0.0
## Whether what the chosen buildings offer is open, or folded down to its heading. What can be built is folded away behind its
## button until it is wanted: see [member PlayerController.build_open].
var _orders_open := true
## Who does what, beside what can be built.
var _jobs := JobsPanel.new()
var _fold := Button.new()
var _free := Label.new()
## Beside the fold button when the chosen buildings offer something: switches the bar to building and back.
var _tab := Button.new()

@onready var _notice: Label = %Notice
@onready var _build_bar: GridContainer = %BuildBar
@onready var _build_panel: Control = %BuildPanel
@onready var _card: Control = %Card


func _ready() -> void:
	%PointerOverlay.controller = controller
	%PauseMenu.controller = controller
	%Selection.game = game
	%Selection.controller = controller
	controller.menu_requested.connect(%PauseMenu.open)
	EventBus.selection_changed.connect(_on_selection_changed)
	EventBus.notice.connect(_on_notice)
	EventBus.match_ended.connect(_on_match_ended)
	%UpgradesButton.pressed.connect(%UpgradePanel.toggle)
	%ArmyButton.pressed.connect(%ArmyPanel.toggle)
	%CaptainButton.pressed.connect(%CaptainPanel.toggle)
	%CourtButton.pressed.connect(%CourtPanel.toggle)
	%QuestsButton.pressed.connect(%QuestPanel.toggle)
	%MenuButton.pressed.connect(%PauseMenu.open)
	%SleepButton.pressed.connect(func() -> void: game.rest.sleep())
	%IdleButton.pressed.connect(controller.select_idle_worker)
	# The match is this node's parent, so its own nodes are ready only after this one.
	# In the order of their tabs, whichever of them are shown; see [BookPage].
	var map := MapPage.new()
	map.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(map)
	move_child(map, %QuestPanel.get_index())
	var spoils := SpoilsPage.new()
	spoils.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(spoils)
	move_child(spoils, %QuestPanel.get_index())
	var legacy := LegacyPage.new()
	legacy.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(legacy)
	move_child(legacy, %QuestPanel.get_index())
	var pages: Array[BookPage] = [%Inventory, %EquipmentPanel, %CaptainPanel, %ArmyPanel, %UpgradePanel, %CourtPanel, spoils, %QuestPanel, legacy, map]
	for page in pages:
		page.bind_to(pages)
		game.ready.connect(page.setup.bind(game, controller))
	game.ready.connect(func() -> void:
		%Minimap.setup(game, controller)
		map.share(%Minimap))
	game.ready.connect(%Roster.setup.bind(game, controller))
	game.ready.connect(%CaptainView.setup.bind(game, controller))
	var compass := Compass.new(game, controller)
	add_child(compass)
	move_child(compass, %CaptainView.get_index() + 1)
	add_child(OutlawView.new(game, controller))
	add_child(WandererView.new(game, controller))
	_add_army_bar()
	var cards := SectionCards.new()
	add_child(cards)
	move_child(cards, 0)
	game.ready.connect(cards.setup.bind(game, controller))
	add_child(OrderWheel.new(controller))
	var talk := TalkView.new()
	add_child(talk)
	game.ready.connect(talk.setup.bind(game, controller))
	add_child(_report)
	game.ready.connect(_report.setup.bind(game))
	add_child(_news)
	move_child(_news, 0) # Below the pages.
	_news.is_busy = func() -> bool:
		return controller.menu_open or talk.visible or _loading.visible or (is_instance_valid(_opening) and not _opening.is_queued_for_deletion())
	game.ready.connect(_news.setup.bind(game))
	var drop := BuildDrop.new(controller)
	add_child(drop)
	move_child(drop, 0) # Below everything else, so that letting go over the bar takes nothing.
	_jobs.add_theme_stylebox_override(&"panel", _build_panel.get_theme_stylebox(&"panel"))
	$Right.add_child(_jobs)
	$Right.move_child(_jobs, _build_panel.get_index())
	game.ready.connect(_jobs.setup.bind(game, controller))
	game.ready.connect(func() -> void: game.outlaw.began.connect(_on_last_stand))
	game.ready.connect(func() -> void:
		game.wanderer.came_to.connect(_on_came_to)
		game.wanderer.changed.connect(_on_risen))
	add_child(_loading)
	_loading.setup(controller)
	_add_heading()
	game.ready.connect(_rebuild_bar) # What it offers depends on the realm, which is ready after this.


## The commander's bar, above the map, where the selection card and the build bar leave room: kinds of troops,
## formations, and shapes of one's own.
func _add_army_bar() -> void:
	var bar := ArmyBar.new()
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	bar.offset_left = 12.0
	bar.offset_top = -228.0
	bar.offset_bottom = -228.0
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.add_theme_stylebox_override(&"panel", _build_panel.get_theme_stylebox(&"panel"))
	add_child(bar)
	move_child(bar, 0) # Below the pages.
	game.ready.connect(bar.setup.bind(game, controller))


## Above the build bar: a button that folds it away or opens it, and how many workers have nothing to do.
func _add_heading() -> void:
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_panel.remove_child(_build_bar)
	_build_panel.add_child(column)
	var heading := HBoxContainer.new()
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(heading)
	column.add_child(_build_bar)
	_fold.flat = true
	_fold.focus_mode = Control.FOCUS_NONE
	_fold.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_fold.pressed.connect(func() -> void:
		if _builds():
			controller.build_open = not controller.build_open
		else:
			_orders_open = not _orders_open)
	heading.add_child(_fold)
	_tab.focus_mode = Control.FOCUS_NONE
	_tab.pressed.connect(func() -> void:
		controller.showing_buildings = not controller.showing_buildings
		controller.build_open = controller.showing_buildings
		_orders_open = true
		_rebuild_bar())
	heading.add_child(_tab)
	_free.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_free.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	heading.add_child(_free)


## Whether the bar shows what can be built, rather than what the chosen buildings offer.
func _builds() -> bool:
	return not _tiles.is_empty() and _tiles[0].option is BuildingData


## For a new match: the road there, and then the basics.
var _taught := false


func show_opening() -> void:
	var opening := Opening.new()
	_opening = opening
	add_child(opening)
	opening.over.connect(func() -> void:
		if Settings.lessons:
			var lessons := Lessons.new()
			add_child(lessons)
			lessons.setup(game, controller, Lessons.ALONE if game.wanderer.active else Lessons.STEPS))
	opening.setup(game as Realm, controller)


func _on_came_to() -> void:
	var words := LastStand.new()
	add_child(words)
	words.setup(controller, ["Somebody carried you back to the inn.\nSomebody also went through your pockets."])


## The view from above has lessons of its own, for whoever gets there the long way.
func _on_risen() -> void:
	if game.wanderer.stage == WandererSystem.Stage.LORD and not _taught and Settings.lessons:
		_taught = true
		var lessons := Lessons.new()
		add_child(lessons)
		lessons.setup(game, controller, Lessons.FROM_ABOVE)


func _process(delta: float) -> void:
	# In first person there is no managing from afar.
	var above := not controller.captain.is_active()
	$Top.visible = above
	$Right.visible = above
	$Map.visible = above
	%PointerOverlay.visible = above
	_update_top()
	_update_bar()
	_update_card(delta)
	_news.position.y = _report.position.y + _report.size.y + 8.0 if _report.visible else 94.0
	_notice_left -= delta
	if _notice_left <= 0.0:
		_notice.text = ""
	if controller.ghost.is_active() and controller.ghost.result != PlacementSystem.Result.OK:
		_notice.text = PlacementSystem.describe(controller.ghost.result)
	elif controller.aiming == PlayerController.Aim.ABILITY and _notice_left <= 0.0:
		_notice.text = "%s: click where, right-click to cancel" % controller.aimed_ability.display_name
	elif controller.aiming != PlayerController.Aim.NONE and _notice_left <= 0.0:
		_notice.text = "Click where to go, right-click to cancel"


func _update_top() -> void:
	var account := game.economy.account(Match.LOCAL_PLAYER)
	%Gold.text = "%d" % account.gold
	_show_change(%GoldIncome, account.gold_income)
	%Wood.text = "%d" % account.wood
	_show_change(%WoodIncome, -account.wood_upkeep)
	%Ore.text = "%d" % account.ore
	_show_change(%OreIncome, account.ore_income)
	%Food.text = "%d" % account.food
	_show_change(%FoodIncome, account.food_income - account.food_upkeep)
	%Workers.text = "%d / %d" % [
		game.economy.worker_count(Match.LOCAL_PLAYER), game.economy.worker_limit(Match.LOCAL_PLAYER)]
	%Population.text = "%d / %d" % [
		game.economy.population(Match.LOCAL_PLAYER), game.economy.population_cap(Match.LOCAL_PLAYER)]
	var posted := game.economy.posted(Match.LOCAL_PLAYER)
	if posted > 0:
		%Population.text += "  +%d on guard" % posted
	%Clock.text = game.day_night.describe()
	var self_made := game.characters.of(Match.LOCAL_PLAYER)
	%CaptainButton.self_modulate = BookPage.CHOSEN if self_made.stat_points + self_made.skill_points > 0 else Color.WHITE
	%SleepButton.visible = game.day_night.is_night()
	%Night.visible = game.rest.sleeping
	%Asleep.text = "Everyone sleeps.  %s\nPress anything to get up" % game.day_night.describe()
	var idle := controller.idle_workers().size()
	%IdleButton.visible = idle > 0
	%IdleButton.text = "%d idle" % idle


func _show_change(label: Label, per_second: float) -> void:
	label.text = "%+.1f" % per_second if absf(per_second) >= 0.05 else ""
	label.self_modulate = LOSS if per_second < -0.05 else Color.WHITE


func _on_selection_changed(_selected: Array[Selectable]) -> void:
	_rebuild_bar()


## Workers offer buildings; otherwise, selected buildings offer units and upgrades; with neither, whatever free workers
## could build.
func _wanted_options() -> Array[Resource]:
	return controller.offered()


func _rebuild_bar() -> void:
	for old in _tiles:
		_build_bar.remove_child(old)
		old.queue_free()
	_tiles.clear()
	for option in _wanted_options():
		var tile := OptionTile.create(option, game.icon_for(option.icon, Match.LOCAL_PLAYER))
		if option is BuildingData:
			tile.caravans = option.caravans
			if option.is_base or option.is_dig:
				tile.cost = null # All that it takes is on them.
			tile.pressed.connect(controller.begin_placement.bind(option))
			tile.set_drag_forwarding(_drag_building.bind(tile), Callable(), Callable())
		else:
			tile.pressed.connect(controller.choose.bind(option))
		_build_bar.add_child(tile)
		_tiles.append(tile)
	_build_panel.visible = not _tiles.is_empty()


## Dragging a building off the bar onto the land plans it where it is let go; see [BuildDrop].
func _drag_building(_at: Vector2, tile: OptionTile) -> Variant:
	if tile.disabled:
		return null
	var dragged := controller.drag_building(tile.option as BuildingData)
	if dragged:
		var preview := TextureRect.new()
		preview.texture = game.icon_for(dragged.icon, Match.LOCAL_PLAYER)
		preview.custom_minimum_size = Vector2(40, 40)
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.modulate.a = 0.7
		tile.set_drag_preview(preview)
	return dragged


func _update_bar() -> void:
	var shown: Array[Resource] = []
	for tile in _tiles:
		shown.append(tile.option)
	if shown != _wanted_options(): # E.g. a selected barracks was just finished.
		_rebuild_bar()
	var account := game.economy.account(Match.LOCAL_PLAYER)
	var caravans := game.placement.free_caravans(Match.LOCAL_PLAYER).size()
	var for_keeps := game.placement.free_caravans(Match.LOCAL_PLAYER, game.get_building_data(&"keep")).size()
	var highlighted: Resource = controller.ghost.data if controller.ghost.is_active() else controller.highlighted_option()
	var builds := _builds()
	var open := controller.build_open if builds else _orders_open
	_build_bar.visible = open
	_jobs.visible = builds and open
	_free.visible = builds and open
	_fold.flat = open
	_fold.add_theme_constant_override(&"icon_max_width", 20)
	_fold.icon = null if open else preload("res://art/icons/symbols/hammer.svg")
	_fold.text = ("%s" if not open else "− %s") % ("Build" if builds else "Orders")
	_fold.tooltip_text = "Close (Esc)" if open else "What can be built (B)" if builds else ""
	_tab.visible = controller.has_orders_and_buildings()
	_tab.text = "Orders" if builds else "Build"
	var free := FreeHands.count(game, Match.LOCAL_PLAYER)
	_free.text = "%d free worker%s" % [free, "" if free == 1 else "s"]
	_free.self_modulate = LOSS if free == 0 else Color.WHITE
	for tile in _tiles:
		var is_keep := tile.option is BuildingData and (tile.option as BuildingData).is_base
		tile.disabled = not account.can_afford(tile.cost) if tile.cost else (for_keeps if is_keep else caravans) < tile.caravans
		if tile.cost and tile.caravans > 0 and caravans >= tile.caravans:
			tile.disabled = false
		if tile.option is BuildingData and game.feats.missing(tile.option as BuildingData, Match.LOCAL_PLAYER):
			tile.disabled = true # Says so when it is tried.
		tile.highlighted = tile.option == highlighted and (controller.using_gamepad or controller.ghost.is_active() or controller.uses_keys)


## Names the option that the mouse is on, or that was picked without one, and after a while explains it.
func _update_card(delta: float) -> void:
	var wanted: OptionTile = null
	for tile in _tiles:
		if tile.is_hovered():
			wanted = tile
		elif wanted == null and tile.highlighted and not controller.ghost.is_active():
			wanted = tile
	_card.visible = wanted != null
	var option: Resource = wanted.option if wanted else null
	_looked_for = _looked_for + delta if option == _looked_at else 0.0
	_looked_at = option
	if wanted:
		%CardText.visible = controller.details or _looked_for > CURIOUS
		%CardTitle.text = OptionTile.title_of(wanted.option)
		%CardCost.text = wanted.price()
		%CardText.text = Describe.option(wanted.option, game.faction_of(Match.LOCAL_PLAYER))
		var missing := game.feats.missing(wanted.option as BuildingData, Match.LOCAL_PLAYER) if wanted.option is BuildingData else ""
		if missing:
			%CardCost.text = missing


func _on_last_stand() -> void:
	if get_tree().current_scene != game: # Such as tests, which wait for nobody.
		return
	var words := LastStand.new()
	add_child(words)
	words.setup(controller)


func _on_match_ended(winner: int) -> void:
	%Result.show()
	match winner:
		Match.LOCAL_PLAYER: %Outcome.text = "Victory"
		VictorySystem.DRAW: %Outcome.text = "Draw"
		_: %Outcome.text = "Defeat"
	var alone := ""
	if game.outlaw.days_lasted > 0.0 and winner != Match.LOCAL_PLAYER:
		alone = "Alone, you lasted %s%s.  " % [DiplomacySystem.describe_days(game.outlaw.days_lasted), ", longer than ever" if game.outlaw.is_record else ""]
	var earned := "This realm earned your house %d renown." % game.legacy.points()
	var total := House.renown()
	if total > 0:
		earned += " It is %s now, with %d in all." % [House.title(total).to_lower(), total]
	%OutcomeText.text = alone + "After %s.  %s" % [Describe.duration(game.time_played), earned]
	if winner != Match.LOCAL_PLAYER:
		%OutcomeText.text += "\nPress %s for the menu." % ("Start" if controller.using_gamepad else "Esc")
	if winner == Match.LOCAL_PLAYER and _stay == null:
		_stay = Button.new()
		_stay.text = "Rule on"
		_stay.tooltip_text = "No kingdom is left to fight, but there are ambitions, monsters and old mines. The match can be saved as before"
		_stay.pressed.connect(func() -> void:
			%Result.hide()
			controller.menu_open = false
			game.autosave.go_on())
		%Result.get_child(0).add_child(_stay)
		var leave := Button.new()
		leave.text = "To the menu"
		leave.pressed.connect(func() -> void: %PauseMenu.leave_to_menu())
		%Result.get_child(0).add_child(leave)
		controller.menu_open = true
		_stay.grab_focus()


## Only answers: news have a place of their own; see [Notices].
func _on_notice(player_id: int, text: String) -> void:
	if player_id == Match.LOCAL_PLAYER and EventBus.weight == EventBus.Weight.REPLY:
		_notice.text = text
		_notice_left = clampf(Notices.reading_time(text) - 1.5, REPLY_TIME, LONGEST_REPLY)
