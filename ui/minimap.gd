class_name Minimap
extends TextureRect
## The whole map in a corner. Click or drag to look somewhere, right-click to send units.

const RESOLUTION := 192
## Seconds between redraws of the dots.
const INTERVAL := 0.2
## Seconds that an alarm is shown.
const ALARM_TIME := 6.0

var game: Match
var controller: PlayerController

var _until_redraw := 0.0
var _image: Image

@onready var _dots: Control = $Dots


func setup(p_game: Match, p_controller: PlayerController) -> void:
	game = p_game
	controller = p_controller
	var pixels := mini(game.terrain.size / Terrain.SPACING, RESOLUTION)
	_image = Image.create_empty(pixels, pixels, false, Image.FORMAT_RGB8)
	for y in pixels:
		for x in pixels:
			_paint(Vector2i(x, y))
	texture = ImageTexture.create_from_image(_image)
	game.roads.shown.connect(func(cell: Vector2i) -> void:
		_paint(Vector2i(((Vector2(cell) + Vector2.ONE * 0.5) * Terrain.SPACING / game.terrain.size + Vector2.ONE * 0.5) * _image.get_width()))
		(texture as ImageTexture).update(_image))
	_dots.draw.connect(_draw_dots)


## For another of these that shows the same: one picture is enough.
func borrow(other: Minimap) -> void:
	game = other.game
	controller = other.controller
	_image = other._image
	texture = other.texture
	_dots.draw.connect(_draw_dots)


func _paint(pixel: Vector2i) -> void:
	var at := (Vector2(pixel) + Vector2.ONE * 0.5) / _image.get_width() * game.terrain.size - Vector2.ONE * game.terrain.size / 2.0
	_image.set_pixelv(pixel, game.terrain.color_at(at.x, at.y))


func _process(delta: float) -> void:
	_until_redraw -= delta
	if game == null or (_until_redraw > 0.0 and game.time_played - game.alarm.time > ALARM_TIME):
		return
	_until_redraw = INTERVAL
	var look := material as ShaderMaterial
	look.set_shader_parameter(&"fog_enabled", game.fog.enabled)
	look.set_shader_parameter(&"fog", game.fog.texture())
	_dots.queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var mouse := event as InputEventMouse
	if mouse == null or controller.menu_open:
		return
	var button := event as InputEventMouseButton
	if button and button.pressed and button.button_index == MOUSE_BUTTON_RIGHT:
		controller.move_selection_to(_world_at(mouse.position))
	elif (button and button.pressed and button.button_index == MOUSE_BUTTON_LEFT) \
			or (event is InputEventMouseMotion and mouse.button_mask & MOUSE_BUTTON_MASK_LEFT):
		controller.rig.look_at_point(_world_at(mouse.position))
	accept_event()


func _world_at(at: Vector2) -> Vector3:
	var flat := (at / size).clampf(0.0, 1.0) * game.terrain.size - Vector2.ONE * game.terrain.size / 2.0
	return Vector3(flat.x, game.terrain.height_at(flat.x, flat.y), flat.y)


func _map_at(point: Vector3) -> Vector2:
	return (Vector2(point.x, point.z) / game.terrain.size + Vector2.ONE * 0.5) * size


func _draw_dots() -> void:
	for building in game.entities.all_buildings():
		if building.visible:
			_dot(building.global_position, 5.0 if building.data.is_base else 3.0, game.get_player_color(building.owner_id))
	for site in game.digs.sites:
		if site.model and site.model.visible:
			_dot(site.position, 4.0, Color("c9b6ff") if site.phase != DigSite.Phase.DONE else Color("7d7690"))
	for delve in game.delves.delves:
		if delve.model.visible:
			_dot(delve.position, 4.0, Color("ff8a5c") if delve.emptied == INF else Color("8a6a5c"))
	for beast in game.beasts.all:
		if beast.model.visible:
			_dot(beast.lair, 4.0, Color("d8503c") if beast.unit_id else Color("6a5048"))
	for fallen in game.burials.lying:
		if fallen.is_seen():
			_cross(fallen.position, game.get_player_color(fallen.owner_id).lightened(0.5))
	for heap in game.spoils.known_to(Match.LOCAL_PLAYER):
		if not heap.is_body():
			_dot(heap.position, 3.0, Color("ffe9a0"))
	var fiend := game.digs.fiend
	if fiend.tracked_within() > 0.0:
		_dots.draw_arc(_map_at(fiend.tracked_to()), fiend.tracked_within() / game.terrain.size * size.x, 0.0, TAU, 32, Color(0.95, 0.2, 0.25), 1.5)
	for tome in game.tomes.all():
		if tome.model.visible:
			_dot(tome.position, 3.0, Color("ffd97a"))
	for unit in game.entities.awake_units():
		if unit.visible and not game.terrain.is_indoors(unit.global_position.x):
			_dot(unit.global_position, 2.0, game.get_player_color(unit.owner_id).lightened(0.3))
	for quest in game.quests.taken(Match.LOCAL_PLAYER):
		if quest.has_place():
			_dots.draw_arc(_map_at(quest.position), 6.5, 0.0, TAU, 20, Color.BLACK, 4.0)
			_dots.draw_arc(_map_at(quest.position), 6.5, 0.0, TAU, 20, Color("ffd97a"), 2.0)
	for at in game.landmarks.waypoints:
		Landmarks.draw(_dots, Landmarks.Kind.WAYPOINT, _map_at(at), 5.5, Landmarks.COLORS[Landmarks.Kind.WAYPOINT])
	_draw_own_squad()
	_draw_alarm()
	_draw_view()


## A gold diamond where one would be in person.
func _draw_own_squad() -> void:
	var own := controller.captain.own()
	if own == null or not own.visible:
		return
	var at := _map_at(own.global_position)
	for part: Array in [[6.5, Color.BLACK], [4.8, CaptainMark.COLOR]]:
		var r: float = part[0]
		_dots.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)]), part[1])


## A ring that closes in on the place, again and again for a few seconds.
func _draw_alarm() -> void:
	var since := game.time_played - game.alarm.time
	if since < ALARM_TIME:
		var at := _map_at(game.alarm.place)
		_dots.draw_arc(at, lerpf(22.0, 5.0, fmod(since, 1.0)), 0.0, TAU, 20, Color(1.0, 0.35, 0.25), 2.0)


func _cross(at: Vector3, color: Color) -> void:
	for part: Array in [[4.0, Color.BLACK], [1.8, color]]:
		_dots.draw_line(_map_at(at) + Vector2(0, -4), _map_at(at) + Vector2(0, 5), part[1], part[0])
		_dots.draw_line(_map_at(at) + Vector2(-3, -1.5), _map_at(at) + Vector2(3, -1.5), part[1], part[0])


func _dot(at: Vector3, width: float, color: Color) -> void:
	_dots.draw_rect(Rect2(_map_at(at), Vector2.ZERO).grow(width / 2 + 0.75), Color.BLACK)
	_dots.draw_rect(Rect2(_map_at(at), Vector2.ZERO).grow(width / 2), color)


## What the camera shows, measured on level ground.
func _draw_view() -> void:
	var screen := get_viewport().get_visible_rect().size
	var ground := Plane(Vector3.UP, controller.rig.position.y)
	var outline := PackedVector2Array()
	for corner: Vector2 in [Vector2.ZERO, Vector2(screen.x, 0), screen, Vector2(0, screen.y), Vector2.ZERO]:
		var hit: Variant = ground.intersects_ray(
				controller.rig.camera.project_ray_origin(corner), controller.rig.camera.project_ray_normal(corner))
		if hit == null:
			return
		outline.append(_map_at(hit).clamp(Vector2.ZERO, size))
	_dots.draw_polyline(outline, Color(1, 1, 1, 0.85), 1.5)
