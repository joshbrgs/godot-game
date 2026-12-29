class_name PictureTile
extends Button
## A small picture with a count and a bar below it: a kind of unit in the selection, or one in
## training.

const HEALTHY := Color("6fbf5b")
const HURT := Color("d9705c")
const BUSY := Color("d4a84d")

var picture: Texture2D
var count := 1
## From 0 to 1; hidden when negative.
var share := -1.0
var is_health := true
var _mark: Texture2D


static func create(p_picture: Texture2D, width: float) -> PictureTile:
	var tile := PictureTile.new()
	tile.picture = p_picture
	tile.custom_minimum_size = Vector2.ONE * width
	tile.theme_type_variation = &"Tile"
	tile.focus_mode = Control.FOCUS_NONE
	return tile


func update(p_count: int, p_share: float) -> void:
	if p_count != count or not is_equal_approx(p_share, share):
		count = p_count
		share = p_share
		queue_redraw()


## A small sign in the upper right corner, or null for none.
func mark(sign: Texture2D) -> void:
	if sign != _mark:
		_mark = sign
		queue_redraw()


func _draw() -> void:
	draw_texture_rect(picture, Rect2(3, 2, size.x - 6, size.y - 6), false)
	if count > 1:
		var font := get_theme_font(&"font")
		var at := Vector2(5, 17)
		draw_string_outline(font, at, str(count), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, Color.BLACK)
		draw_string(font, at, str(count), HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
	if _mark:
		draw_circle(Vector2(size.x - 13, 13), 11, Color(0.04, 0.05, 0.07, 0.85))
		draw_texture_rect(_mark, Rect2(size.x - 21, 5, 16, 16), false)
	if share >= 0.0:
		var bar := Rect2(4, size.y - 8, size.x - 8, 4)
		draw_rect(bar, Color(0, 0, 0, 0.8))
		bar.size.x *= clampf(share, 0.0, 1.0)
		draw_rect(bar, HURT.lerp(HEALTHY, smoothstep(0.25, 0.75, share)) if is_health else BUSY)
