class_name HeroPanel
extends Control
## What the hero has learned and wears, and what shops nearby sell.

const SKILL_SIZE := Vector2(196, 92)
const ITEM_SIZE := Vector2(330, 46)

var game: Match
var controller: PlayerController

var _skill_buttons: Dictionary[HeroSkill, Button] = {}
var _worn: Dictionary[HeroItem.Slot, Label] = {}
var _goods: Dictionary[HeroItem, Button] = {}
var _shop_id := 0

@onready var _heading: Label = %Heading
@onready var _status: Label = %Status
@onready var _branches: HBoxContainer = %Branches
@onready var _equipment: VBoxContainer = %Equipment
@onready var _shop_title: Label = %ShopTitle
@onready var _shop: VBoxContainer = %Shop


func setup(p_game: Match, p_controller: PlayerController) -> void:
	game = p_game
	controller = p_controller
	hide()
	var hero := game.heroes.of(Match.LOCAL_PLAYER)
	if hero == null:
		return
	for branch in hero.kind().branches:
		var column := VBoxContainer.new()
		column.add_theme_constant_override(&"separation", 14)
		_branches.add_child(column)
		var title := Label.new()
		title.text = branch.display_name
		title.theme_type_variation = &"Name"
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(title)
		for skill in branch.skills:
			var button := _add_button(column, SKILL_SIZE)
			button.pressed.connect(func() -> void:
				game.commands.submit(LearnSkillCommand.new(Match.LOCAL_PLAYER, skill.id)))
			_skill_buttons[skill] = button
	for slot: HeroItem.Slot in HeroItem.Slot.values():
		var label := Label.new()
		label.custom_minimum_size = Vector2(ITEM_SIZE.x, 40)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override(&"font_size", 14)
		_equipment.add_child(label)
		_worn[slot] = label


func toggle() -> void:
	if visible:
		_close()
		return
	var hero := game.heroes.of(Match.LOCAL_PLAYER)
	if controller.menu_open or hero == null or not hero.called:
		return
	_shop_id = -1
	show()
	controller.menu_open = true
	_refresh()
	if controller.using_gamepad:
		(_skill_buttons.values()[0] as Button).grab_focus()


func _close() -> void:
	hide()
	controller.menu_open = false


## Comes before the upgrade trees, which use the same key.
func _unhandled_input(event: InputEvent) -> void:
	if (visible and (event.is_action_pressed(&"cancel") or event.is_action_pressed(&"skills"))
			or (event.is_action_pressed(&"skills") and controller.is_hero_selected() and not controller.menu_open)):
		toggle()
		get_viewport().set_input_as_handled()


## A click beside the panel closes it.
func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button and button.pressed:
		toggle()
		accept_event()


func _process(_delta: float) -> void:
	if visible:
		_refresh()


func _refresh() -> void:
	var hero := game.heroes.of(Match.LOCAL_PLAYER)
	_heading.text = "%s, %s" % [hero.name, hero.kind().display_name]
	_status.text = "Level %d   %s   %s\n%s" % [hero.level,
		("%d of %d experience" % [hero.experience, Hero.experience_for(hero.level + 1)]) if hero.level < Hero.MAX_LEVEL else "nothing left to prove",
		"%d to learn" % hero.points() if hero.points() > 0 else "The next level brings a new skill" if hero.level < Hero.MAX_LEVEL else "",
		hero.kind().aura_text]
	for skill in _skill_buttons:
		_refresh_skill(_skill_buttons[skill], hero, skill)
	for slot in _worn:
		var item: HeroItem = hero.items.get(slot)
		_worn[slot].text = "%s: %s" % [HeroItem.SLOT_NAMES[slot], "%s\n%s" % [item.display_name, item.description] if item else "nothing special"]
	_refresh_shop(hero)


func _refresh_skill(button: Button, hero: Hero, skill: HeroSkill) -> void:
	var note := "Learn"
	var color := Color.WHITE
	var first := hero.kind().before(skill)
	if skill in hero.skills:
		note = "Learned"
		color = UpgradePanel.DONE_COLOR
	elif first and first not in hero.skills:
		note = "Needs %s" % first.display_name
		color = UpgradePanel.LOCKED_COLOR
	elif hero.points() == 0:
		note = "At the next level" if hero.level < Hero.MAX_LEVEL else "Too late for that"
		color = UpgradePanel.BUSY_COLOR
	button.text = "%s\n%s\n%s" % [skill.display_name, skill.description, note]
	button.tooltip_text = skill.ability.description if skill.ability else ""
	button.modulate = color


func _refresh_shop(hero: Hero) -> void:
	var shop := game.heroes.shop_near(Match.LOCAL_PLAYER)
	var stock: Array[HeroItem] = game.heroes.stock(shop) if shop else ([] as Array[HeroItem])
	# Nobody goes back to something simpler.
	stock = stock.filter(func(i: HeroItem) -> bool:
		return not hero.items.has(i.slot) or i.cost.total() >= hero.items[i.slot].cost.total())
	if (shop.entity_id if shop else 0) != _shop_id or stock != _goods.keys():
		_shop_id = shop.entity_id if shop else 0
		_goods.clear()
		for old in _shop.get_children():
			_shop.remove_child(old)
			old.queue_free()
		for item in stock:
			var button := _add_button(_shop, ITEM_SIZE)
			button.pressed.connect(func() -> void:
				game.commands.submit(BuyItemCommand.new(Match.LOCAL_PLAYER, _shop_id, item.id)))
			_goods[item] = button
		_shop_title.text = "For sale at the %s" % shop.title() if shop else "Bring the hero to a keep, market or tavern of yours to buy equipment."
	var account := game.economy.account(Match.LOCAL_PLAYER)
	for item in _goods:
		var worn: bool = hero.items.get(item.slot) == item
		_goods[item].text = "%s: %s\n%s" % [item.display_name, "wearing it" if worn else item.cost.describe(), item.description]
		_goods[item].modulate = (UpgradePanel.DONE_COLOR if worn else Color.WHITE if account.can_afford(item.cost)
				else UpgradePanel.LOCKED_COLOR)


func _add_button(parent: Container, at_least: Vector2) -> Button:
	var button := Button.new()
	button.custom_minimum_size = at_least
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.add_theme_font_size_override(&"font_size", 13)
	parent.add_child(button)
	return button
