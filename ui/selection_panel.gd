class_name SelectionPanel
extends PanelContainer
## What is selected, or about to be built: one thing with what matters about it right now, or a tile for each kind.
## Says what it is for only when asked to; see [member PlayerController.details].


const STANCES: Array[Array] = [
	[preload("res://art/icons/symbols/aggressive.svg"), "Aggressive: chase any enemy in sight"],
	[preload("res://art/icons/symbols/defensive.svg"), "Defensive: fight nearby, then come back"],
	[preload("res://art/icons/symbols/hold.svg"), "Hold: never leave the spot"],
]
## For peoples with gunpowder.
const POWDER_CHARGE := "Set a powder charge at the enemy building here (%d wood, %d ore). It goes off after 6 seconds, unless they put it out (J)"
const POWDER_KEG := "Bury a powder keg on the road or right here (%d wood, %d ore). It blows up under whoever steps on it (J)"
const TILE := 58.0
const QUEUE_TILE := 38.0

var game: Match
var controller: PlayerController

## Kinds of units and buildings shown as tiles.
var _kinds: Dictionary[StringName, PictureTile] = {}
var _queue_shown: Array[UnitData] = []
var _stance_buttons: Array[Button] = []
var _release: Button
var _raze: Button
var _turn: Button
var _move: Button
var _land: Button
var _gate: Button
var _inside: Button
var _embrace: Button
var _cure: Button
var _sneak: Button
var _ride: Button
var _watch: Button
var _lead: Button
var _ladder: Button
var _trap: Button
var _sack: Button
var _ability_buttons: Dictionary[Ability, Button] = {}

@onready var _portrait: TextureRect = %Portrait
@onready var _title: Label = %Title
@onready var _info: Label = %Info
@onready var _health: ProgressBar = %Health
@onready var _health_text: Label = %HealthText
@onready var _work: ProgressBar = %Work
@onready var _work_text: Label = %WorkText
@onready var _queue: HBoxContainer = %Queue
@onready var _group: HFlowContainer = %Group
@onready var _orders: GridContainer = %Orders


func _ready() -> void:
	for i in STANCES.size():
		var button := _add_order(STANCES[i][0], STANCES[i][1] + " (V)")
		button.toggle_mode = true
		button.pressed.connect(func() -> void: controller.set_stance(i))
		_stance_buttons.append(button)
	_add_order(preload("res://art/icons/symbols/attack.svg"), "Attack-move: then click where to (F)").pressed.connect(
			func() -> void: controller.aim(PlayerController.Aim.ATTACK_MOVE))
	_add_order(preload("res://art/icons/symbols/patrol.svg"), "Patrol: then click where to (P)").pressed.connect(
			func() -> void: controller.aim(PlayerController.Aim.PATROL))
	_add_order(preload("res://art/icons/symbols/stop.svg"), "Stop (X)").pressed.connect(
			func() -> void: controller.stop())
	_sneak = _add_order(preload("res://art/icons/symbols/sneak.svg"), "Sneak: slower, but only seen from close by, above all in the woods. The first blow hits twice as hard (C)")
	_sneak.toggle_mode = true
	_sneak.pressed.connect(func() -> void: controller.sneak())
	_watch = _add_order(preload("res://art/icons/symbols/watch.svg"), "Night watch: they walk around the nearest keep or village from dusk to dawn with a torch, and leave room for others in the army. Any other order relieves them (U)")
	_watch.toggle_mode = true
	_watch.pressed.connect(func() -> void: controller.keep_watch())
	_ride = _add_order(preload("res://art/icons/symbols/horse.svg"), "")
	_ride.toggle_mode = true
	_ride.pressed.connect(func() -> void: controller.ride())
	_ladder = _add_order(preload("res://art/icons/symbols/ladder.svg"), "Raise a ladder at the nearest enemy wall (30 wood). Everyone can climb it, until defenders push it over (J)")
	_ladder.pressed.connect(func() -> void: controller.raise_ladder())
	_sack = _add_order(preload("res://art/icons/symbols/sack.svg"), "Sack this village: it takes %d seconds without anybody to defend it. Gold, food and arms for you, and its people flee. You will be feared for it, and honourable lords won't like it (J)" % PlunderSystem.TAKES)
	_sack.pressed.connect(func() -> void: controller.sack())
	_trap = _add_order(preload("res://art/icons/symbols/trap.svg"), "Lay a trap on the road or in the woods here (15 wood). Enemies only see it when they sneak (J)")
	_trap.pressed.connect(func() -> void: controller.lay_trap())
	_lead = _add_order(preload("res://art/icons/symbols/lead.svg"), "Lead them in person, in first person (Enter)")
	_lead.pressed.connect(func() -> void: controller.lead())
	_release = _add_action("Send out", "The garrison leaves the building (X)")
	_release.pressed.connect(func() -> void: controller.stop())
	_raze = _add_action("Raze", "Tear it down, so that nobody has it. All that it is worth lies there in a heap, and has to be brought to another keep. Honourable lords won't like it (Delete)")
	_raze.pressed.connect(func() -> void: controller.demolish())
	_turn = _add_action("Turn", "Turn it on the spot (R)")
	_turn.pressed.connect(func() -> void: controller.turn_building())
	_move = _add_action("Move", "")
	_move.pressed.connect(func() -> void: controller.move_building())
	_land = _add_action("Land", "Everyone aboard gets off here. Or send the boat to a place on land")
	_land.pressed.connect(func() -> void: controller.land())
	_gate = _add_action("Gate", "Opens by itself for your own units, stands open to everybody, or is barred to all (V)")
	_gate.pressed.connect(func() -> void: controller.cycle_gates())
	_inside = _add_action("Go inside", "Your nearest squad goes in, and you with it")
	_inside.pressed.connect(func() -> void: controller.go_inside())
	_embrace = _add_action("Embrace the curse", "They live with it. Villagers keep away from them, honourable lords frown, and menders refuse to help")
	_embrace.pressed.connect(func() -> void: controller.decide_on_curse(Curse.Choice.EMBRACE))
	_cure = _add_action("Seek a cure", "A mender or a library breaks a fever. Those who have turned need a library, gold and six hours, or the death of an elder of their kind")
	_cure.pressed.connect(func() -> void: controller.decide_on_curse(Curse.Choice.CURE))
	tooltip_text = "Click to explain it (N)"
	hide()


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		controller.details = not controller.details
		accept_event()


## [param text] if one wants to know more.
func _more(text: String) -> String:
	return text if controller.details else ""


func _process(_delta: float) -> void:
	var items := controller.selection.items()
	var placing := controller.ghost.is_active()
	visible = placing or not items.is_empty()
	if not visible:
		return
	var grouped := not placing and items.size() > 1
	_portrait.visible = not grouped
	_info.visible = not grouped
	_group.visible = grouped
	_health.visible = false
	_work.visible = false
	var queue: Array[UnitData] = []
	if placing:
		_show_placement(controller.ghost.data)
	elif grouped:
		_show_group(items)
	elif items[0].entity is Unit:
		_show_unit(items[0].entity)
	else:
		queue = _show_building(items[0].entity)
	_info.text = _info.text.strip_edges()
	_info.visible = _info.visible and _info.text != ""
	_show_queue(queue)
	_release.visible = not placing and controller.selected_buildings().any(func(b: Building) -> bool:
		return b.garrison.size() > 0 and b.producer.queue().is_empty())
	_raze.visible = not placing and controller.selected_buildings().any(func(b: Building) -> bool: return b.needs_lord())
	var movable := controller.movable() if not placing else null
	_turn.visible = movable != null
	_move.visible = movable != null
	if movable:
		var price := MoveBuildingCommand.price_of(movable)
		_move.tooltip_text = "Put it somewhere else (Shift R). %s" % ("Workers take it down and build it again for %s" % price.describe() if price.total() > 0 else "Nobody has begun yet, so that costs nothing")
	_land.visible = not placing and not controller.laden_boats().is_empty()
	_inside.visible = not placing and controller.enterable() != null
	var cursed := controller.cursed()
	_embrace.visible = not placing and cursed.any(func(u: Unit) -> bool: return u.curse.choice != Curse.Choice.EMBRACE)
	_cure.visible = not placing and cursed.any(func(u: Unit) -> bool: return u.curse.choice != Curse.Choice.CURE)
	var gates := controller.selected_gates()
	_gate.visible = not placing and not gates.is_empty()
	if gates:
		_gate.text = ["Gate: guarded", "Gate: open", "Gate: barred"][gates[0].gate]
	var stance := controller.current_stance()
	_orders.visible = stance >= 0 and not placing
	for i in _stance_buttons.size():
		_stance_buttons[i].set_pressed_no_signal(i == stance)
	var sneakers := controller.sneakers()
	_sneak.visible = not sneakers.is_empty()
	_sneak.set_pressed_no_signal(not sneakers.is_empty() and sneakers.all(func(u: Unit) -> bool: return u.sneaking))
	var watchers := controller.watchers()
	_watch.visible = not placing and not watchers.is_empty()
	_watch.set_pressed_no_signal(not watchers.is_empty() and watchers.all(func(u: Unit) -> bool: return game.watch.has(u)))
	var horsemen := controller.horsemen()
	_ride.visible = not horsemen.is_empty()
	_ride.set_pressed_no_signal(not horsemen.is_empty() and horsemen.all(func(u: Unit) -> bool: return RideCommand.way_for(game, u) == RideCommand.Way.DISMOUNT))
	if horsemen:
		_ride.tooltip_text = _horse_text(horsemen)
	_ladder.visible = not placing and controller.ladder_wall() != null
	_sack.visible = not placing and controller.village_to_sack() != null
	_trap.visible = not placing and controller.can_lay_trap()
	if _trap.visible and game.powder.knows(Match.LOCAL_PLAYER):
		_trap.tooltip_text = (POWDER_CHARGE % [TrapSystem.KEG_WOOD, TrapSystem.CHARGE_ORE] if controller.can_blast()
				else POWDER_KEG % [TrapSystem.KEG_WOOD, TrapSystem.KEG_ORE])
	_lead.visible = Array(controller.selection.unit_ids()).any(func(id: int) -> bool:
		return game.entities.get_unit(id).data.can_be_led())
	_show_abilities()


func _horse_text(units: Array[Unit]) -> String:
	var price := Cost.new()
	for unit in units:
		if RideCommand.way_for(game, unit) == RideCommand.Way.CATCH:
			return "Catch the loose %s and mount up" % unit.mount_kind()
		if RideCommand.way_for(game, unit) == RideCommand.Way.BUY:
			price.gold += unit.horse_price().gold
			price.food += unit.horse_price().food
	if price.total() > 0:
		return "Buy horses from the stable and mount up (%s)" % price.describe()
	return "Mount up, or get off and lead the horses. Riders are faster, but spears hurt them, their horses can be killed, and they can't sneak"


## A button for each thing the selected units have learned, with the seconds until it can be used.
func _show_abilities() -> void:
	var known := controller.abilities()
	for ability in known:
		if not _ability_buttons.has(ability):
			var added := _add_order(ability.icon, "%s (G)%s\n%s" % [ability.display_name, ": then click where" if ability.is_aimed() else "", ability.description])
			added.pressed.connect(func() -> void: controller.use_abilities(ability))
			var seconds := Label.new()
			seconds.set_anchors_preset(Control.PRESET_FULL_RECT)
			seconds.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			seconds.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			seconds.mouse_filter = Control.MOUSE_FILTER_IGNORE
			added.add_child(seconds)
			_ability_buttons[ability] = added
	for ability in _ability_buttons:
		var button := _ability_buttons[ability]
		button.visible = ability in known
		if not button.visible:
			continue
		var units := controller.units_with(ability)
		var wait := INF
		for unit in units:
			wait = minf(wait, unit.wait_for(ability))
		button.disabled = wait > 0.0
		button.self_modulate = Color(1.0, 0.85, 0.5) if units.any(func(u: Unit) -> bool: return u.active == ability) else Color.WHITE
		(button.get_child(0) as Label).text = str(ceili(wait)) if wait > 0.0 else ""


func _show_unit(unit: Unit) -> void:
	_portrait.texture = unit.data.icon
	_title.text = unit.data.display_name
	_title.self_modulate = CaptainMark.COLOR if unit == controller.captain.own() else Color.WHITE
	if unit == controller.captain.own():
		_title.text = "Your squad, %s" % unit.data.display_name
	if unit.squad.rank > 0:
		_title.text += ", %s" % unit.squad.rank_name()
	_show_health(game.entities.get_health(unit.entity_id))
	var lines := PackedStringArray()
	var keep := game.lords.keep_of(unit) if unit.data.is_lord else null
	if keep:
		_title.text = keep.garrison.lord.name
		lines.append("Lord of the %s, %s" % [keep.title(), unit.squad.rank_name()])
	if unit.squad.size > 1:
		lines.append("%d of %d" % [unit.squad.alive, unit.squad.size])
	if unit.data.attack:
		lines.append("%d damage" % roundi(unit.data.attack.damage * unit.attacker.damage_multiplier))
		if unit.squad.skill(unit.data.attack.kind) > 0:
			lines.append("%s %d" % [Squad.CRAFTS[unit.data.attack.kind], unit.squad.skill(unit.data.attack.kind)])
	if game.watch.has(unit):
		lines.append(game.watch.describe(unit))
	if unit.relic:
		lines.append(unit.relic.name)
	for slot in unit.gear:
		lines.append(unit.worn(slot).display_name)
	if unit.mounts < unit.squad.alive and (unit.data.is_cavalry() or unit.mounts > 0):
		lines.append("On foot" if unit.mounts == 0 else "%d of %d still ride" % [unit.mounts, unit.squad.alive])
	if unit.haul:
		lines.append(("Loaded with %s" if unit.data.is_caravan else "Carrying %s") % CargoSystem.describe(unit.haul))
	if unit.curse and (unit.owner_id == Match.LOCAL_PLAYER or unit.curse.is_turned()):
		lines.append(unit.curse.describe())
	if CompanySystem.is_free(unit) and unit.spirits < CompanySystem.GRUMBLES and unit.owner_id == Match.LOCAL_PLAYER:
		lines.append("%s: %s" % ["Mean to leave" if unit.spirits < CompanySystem.MEANS_IT else "Unhappy", game.company.why(unit)])
	if unit.complaint():
		lines.append(unit.complaint())
	if unit.hex:
		lines.append("Cursed: %s" % unit.hex.display_name)
	if unit.landfall_left > 0.0:
		lines.append("Fresh off the boat")
	if unit.mood != Unit.Mood.STEADY:
		lines.append(Unit.MOOD_NAMES[unit.mood])
	if unit.data.carries > 0 and unit.owner_id == Match.LOCAL_PLAYER:
		lines.append("%d of %d aboard%s" % [unit.passengers.size(), unit.data.carries, ": " + unit.describe_passengers() if unit.passengers else ""])
	if unit.data.fish_rate > 0.0 and unit.owner_id == Match.LOCAL_PLAYER:
		lines.append("%d of %d fish" % [unit.cargo, unit.data.carry_capacity])
	if unit.data.scales_walls and unit.owner_id == Match.LOCAL_PLAYER:
		lines.append("Your army can climb over the wall here" if unit.data.is_ladder() else "Send it to an enemy wall")
	_info.text = "  ·  ".join(lines) + "\n" + _more(Describe.armor(unit.averted) + "\n") + _more(unit.data.description)


## Returns the units it is training.
func _show_building(building: Building) -> Array[UnitData]:
	var seen := building.is_in_view()
	var tier := building.upgrader.tier if seen else 1
	_portrait.texture = game.icon_for(building.data.icon if tier == 1 else building.data.upgrades[tier - 2].icon, building.owner_id)
	_title.text = building.title() if seen else building.data.display_name
	_info.text = _more(building.data.description)
	_title.self_modulate = Color.WHITE
	if seen and building.data.villagers > 0 and building.is_complete():
		_info.text = "%d of %d villagers" % [building.villagers(), building.room()]
		if game.economy.account(building.owner_id).is_short:
			_info.text += "\nThey are leaving: there is no food or firewood"
		elif building.villagers() < building.room() and game.time_played - building.last_hurt < SettlementSystem.FEAR:
			_info.text += "\nNobody dares to move in after the attack"
	var own := building.owner_id == Match.LOCAL_PLAYER
	if seen and own and game.economy.tax_of(building) > 0.0:
		_info.text += "\nThey pay %.1f gold a second in taxes" % game.economy.tax_of(building)
	if seen and own and building.is_complete() and building.data.earns():
		_info.text = "+%.1f %s a second%s\n" % [game.economy.income_at(building.data, building.footprint, building.owner_id, building.entity_id) * building.income_multiplier(),
				Account.NAMES[building.data.income_kind], "" if game.economy.is_open(building) else ", but closed: no food or firewood"] + _info.text
	if seen and own and building.is_complete() and (building.data.takes_helpers or building.data.speeds_chopping):
		var crew := game.economy.crew_of(building)
		_info.text = (("%d workers chop around it. Right-click it with workers to send more\n" % crew) if building.data.speeds_chopping
				else "%d of %d workers%s\n" % [crew, GatherSpot.MAX_HELPERS, ". Right-click it with workers to send them here" if crew < GatherSpot.MAX_HELPERS else ""]) + _info.text
	if seen and own:
		_info.text = _garrison_lines(building) + _info.text
	if seen and own and building.is_complete() and building.is_gate():
		_info.text = "The gate %s.\n" % Building.GATE_NAMES[building.gate] + _info.text
	if seen and own and not building.is_manned():
		_info.text = "It needs a unit on the wall next to it to fire.\n" + _info.text
	if seen and own and building.data.build_radius > 0.0:
		_info.text = game.town_walls.describe(building) + _info.text
	if seen and building.data.is_base and building.is_complete():
		_info.text = game.sieges.describe(building) + _info.text
	if seen and building.breached:
		_info.text = "Breached. " + ("Nothing here works until the enemy is dead or gone.\n" if own else "Beat its lord to take it.\n") + _info.text
	if building.data.capturable:
		if not own:
			_info.text = "Beat its guards, then stay next to it to take it.\n" + _more(building.data.description)
	elif seen:
		_show_health(game.entities.get_health(building.entity_id))
	if not seen:
		return []
	if seen and own and building.data.is_dig and building.is_complete():
		_info.text = game.digs.describe(building)
		var site := game.digs.site_of(building)
		if site and site.phase == DigSite.Phase.DIGGING and site.awake.is_empty():
			_show_work("Digging, layer %d" % (site.depth + 1), site.progress)
		_info.show()
		return []
	if building.data.is_cemetery or building.data.is_effigy:
		_info.text = game.burials.describe(building) + "\n" + _more(building.data.description)
	if building.data.is_aviary and own:
		_info.text = "%s\n%s" % [game.ravens.describe(building), "Send one: point at the ground and give the order to go there"]
	if building.data.is_proving_grounds and own and building.is_complete():
		_info.text = "%s\n%s" % [game.training.describe(building), _info.text]
	if building.awaits > 0:
		_info.text = "%d of %d caravans are here.\n%s" % [building.founders - building.awaits, building.founders, _info.text]
	elif not building.is_complete():
		_show_work("Under construction", building.progress())
	elif own and building.upgrader.is_working():
		_show_work(building.upgrader.project.display_name, building.upgrader.progress())
	elif own and building.producer.queue():
		_show_work("Training %s" % building.producer.queue()[0].display_name, building.producer.progress())
	elif own and game.training.pupil(building):
		_show_work(game.training.describe(building), game.training.progress(building))
	_info.visible = not _work.visible
	return building.producer.queue() if own else ([] as Array[UnitData])


func _garrison_lines(building: Building) -> String:
	if building.needs_lord():
		return "It stands empty. Send a unit here to become its lord, or raze it.\n"
	var lines := ""
	if building.garrison.lord:
		lines += "Ruled by %s, %s\n" % [building.garrison.lord.name, Squad.RANKS[building.garrison.lord.rank]]
		lines += _more(Describe.lord(building.garrison))
	if building.garrison.size() > 0:
		lines += "Garrison %d of %d: %s\n" % [building.garrison.size(), building.garrison.capacity(), building.garrison.describe()]
	elif building.garrison.capacity() > 0 and building.is_complete():
		lines += _more("Room for a garrison of %d\n" % building.garrison.capacity())
	if building.data.sallies:
		var out := game.watch.out_of(building).size()
		if out:
			lines += "%d out fighting\n" % out
		elif building.garrison.size() > 0:
			lines += _more("They come out to fight when something nearby is attacked, and go back in afterwards\n")
	return lines


func _show_placement(data: BuildingData) -> void:
	_portrait.texture = game.icon_for(data.icon, Match.LOCAL_PLAYER)
	_title.text = data.display_name
	_title.self_modulate = Color.WHITE
	_info.text = _more(data.description)
	if data.is_dig:
		var site := game.digs.site_near(game.placement.cells_to_world(controller.ghost.cells))
		_info.text = ("%s: a good place to dig\n" % site.title() if site and site.kind != DigSite.Kind.OPEN_GROUND
				else "Open ground: there won't be much here\n") + _more(data.description)
	elif data.is_line():
		var sections := controller.ghost.good_sections(game, Match.LOCAL_PLAYER)
		_info.text = ("%d sections, %s" % [sections, data.cost.describe(sections)]
				if controller.ghost.is_drawing() else "Hold and drag\n" + _more(data.description))
	elif data.earns():
		var area := game.placement.cells_to_world(controller.ghost.cells)
		_info.text = "+%.1f %s a second here%s%s\n%s" % [
			game.economy.income_at(data, area, Match.LOCAL_PLAYER), Account.NAMES[data.income_kind],
			" with %d workers" % GatherSpot.MAX_HELPERS if data.takes_helpers else "",
			_quality(game.economy.richness_at(data, area)) if data.source != BuildingData.Source.NOTHING else "",
			_crowding(data, area) + _more(data.description)]


## Says why a good spot brings in little.
func _crowding(data: BuildingData, area: Rect2) -> String:
	var count := game.economy.neighbours_at(data, area, Match.LOCAL_PLAYER) if data.income > 0.0 else 0
	if count == 0:
		return ""
	return "Shares the land with %s. Further away brings in more.\n" % (
			"another one" if count == 1 else "%d others" % count)


static func _quality(richness: float) -> String:
	return ": %s" % ("a rich spot" if richness > 0.75 else "a fair spot" if richness > 0.4 else "a poor spot")


func _show_group(items: Array[Selectable]) -> void:
	var counts: Dictionary[StringName, int] = {}
	var health: Dictionary[StringName, Vector2] = {}
	var pictures: Dictionary[StringName, Texture2D] = {}
	for item in items:
		counts[item.type_id] = counts.get(item.type_id, 0) + 1
		var state := game.entities.get_health(item.entity_id)
		if state:
			health[item.type_id] = health.get(item.type_id, Vector2.ZERO) + Vector2(state.current, state.maximum)
		pictures[item.type_id] = game.icon_for(item.entity.data.icon, item.owner_id)
	if counts.keys() != _kinds.keys():
		for tile: PictureTile in _kinds.values():
			tile.queue_free()
		_kinds.clear()
		for id in counts:
			var tile := PictureTile.create(pictures[id], TILE)
			tile.tooltip_text = "%s: click for only these" % items.filter(
					func(item: Selectable) -> bool: return item.type_id == id)[0].entity.data.display_name
			tile.pressed.connect(_keep_only.bind(id))
			_group.add_child(tile)
			_kinds[id] = tile
	for id in counts:
		var total: Vector2 = health.get(id, Vector2.ZERO)
		_kinds[id].update(counts[id], total.x / total.y if total.y > 0.0 else -1.0)
	_title.self_modulate = Color.WHITE
	_title.text = "%d selected" % items.size()


func _keep_only(id: StringName) -> void:
	controller.selection.replace(controller.selection.items().filter(
			func(item: Selectable) -> bool: return item.type_id == id))


func _show_health(health: Health) -> void:
	if health == null:
		return
	_health.show()
	_health.max_value = health.maximum
	_health.value = health.current
	_health.self_modulate = PictureTile.HURT.lerp(PictureTile.HEALTHY, smoothstep(0.25, 0.75, health.current / health.maximum))
	_health_text.text = "%d / %d" % [ceili(health.current - 0.01), ceili(health.maximum - 0.01)]


func _show_work(what: String, progress: float) -> void:
	_work.show()
	_work.value = progress
	_work_text.text = "%s: %d%%" % [what, progress * 100]


func _show_queue(queue: Array[UnitData]) -> void:
	_queue.visible = not queue.is_empty()
	if queue == _queue_shown:
		return
	_queue_shown = queue.duplicate()
	for old in _queue.get_children():
		old.queue_free()
	for unit in queue:
		var tile := PictureTile.create(unit.icon, QUEUE_TILE)
		tile.tooltip_text = "Click to cancel the last one (X)"
		tile.pressed.connect(controller.stop)
		_queue.add_child(tile)


## For buildings, beside the orders of units.
func _add_action(text: String, tooltip: String) -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tooltip
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_orders.add_sibling(button)
	return button


func _add_order(picture: Texture2D, tooltip: String) -> Button:
	var button := Button.new()
	button.icon = picture
	button.expand_icon = true
	button.custom_minimum_size = Vector2.ONE * 36
	button.theme_type_variation = &"Tile"
	button.focus_mode = Control.FOCUS_NONE
	button.tooltip_text = tooltip
	_orders.add_child(button)
	return button
