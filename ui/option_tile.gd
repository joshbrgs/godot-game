class_name OptionTile
extends Button
## Something that can be built, trained or upgraded to: a picture with its price.

const SIZE := Vector2(80, 74)
const PICTURE := 50.0
const UPGRADE_MARK := preload("res://art/icons/symbols/upgrades.svg")
const GOLD_COLOR := Color("ffd75e")
const WOOD_COLOR := Color("cc8e5c")
const ORE_COLOR := Color("b4c6d6")
const FOOD_COLOR := Color("b9d977")
const HIGHLIGHT := Color("ffd97a")

## [BuildingData], [UnitData], [BuildingTier] or [Technology].
var option: Resource
var picture: Texture2D
## Null when free.
var cost: Cost
## How many of them it can take to found it.
var caravans := 0
## Picked with the keyboard or gamepad.
var highlighted := false:
	set(value):
		if highlighted != value:
			highlighted = value
			queue_redraw()


static func create(p_option: Resource, p_picture: Texture2D) -> OptionTile:
	var tile := OptionTile.new()
	tile.option = p_option
	tile.cost = p_option.cost
	tile.picture = p_picture
	tile.custom_minimum_size = SIZE
	tile.theme_type_variation = &"Tile"
	# Gamepad buttons drive the world, never GUI focus.
	tile.focus_mode = Control.FOCUS_NONE
	return tile


static func title_of(choice: Resource) -> String:
	return ("Upgrade to %s" if choice is BuildingTier else "%s") % choice.display_name


func _draw() -> void:
	var faded := Color(1, 1, 1, 0.35) if disabled else Color.WHITE
	var left := (size.x - PICTURE) / 2.0
	if picture:
		draw_texture_rect(picture, Rect2(left, 3, PICTURE, PICTURE), false, faded)
	if option is BuildingTier:
		draw_texture_rect(UPGRADE_MARK, Rect2(size.x - 24, 4, 20, 20), false, faded)
	_draw_price(faded)
	if highlighted:
		draw_rect(Rect2(Vector2.ONE, size - Vector2.ONE * 2.0), HIGHLIGHT, false, 2.0)


func price() -> String:
	var wagons := "%d caravan%s" % [caravans, "" if caravans == 1 else "s"]
	if cost == null:
		return wagons if caravans else "free"
	return "%s, or %s away from keeps" % [cost.describe(), wagons] if caravans else cost.describe()


func _draw_price(faded: Color) -> void:
	if cost == null and caravans == 0:
		return
	var font := get_theme_font(&"font")
	var font_size := get_theme_font_size(&"font_size")
	var amounts: Array[Array] = []
	for part: Array in [[cost.gold, GOLD_COLOR], [cost.wood, WOOD_COLOR], [cost.ore, ORE_COLOR], [cost.food, FOOD_COLOR]] if cost else [[caravans, Color.WHITE]]:
		if part[0] > 0:
			amounts.append([str(part[0]) if cost else price(), part[1]])
	const GAP := 6.0
	var width := -GAP
	for amount in amounts:
		width += font.get_string_size(amount[0], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + GAP
	var x := (size.x - width) / 2.0
	for amount in amounts:
		draw_string(font, Vector2(x, size.y - 7), amount[0], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, amount[1] * faded)
		x += font.get_string_size(amount[0], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + GAP
