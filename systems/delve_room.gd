class_name DelveRoom
extends Interior
## What is behind the door of a [Delve]: put together from pieces, and dark. See [DelveLayout] for what is where.

## The piece that is drawn on each side of a cell is turned by this about y.
const SIDES: Dictionary[Vector2i, float] = {Vector2i.UP: 0.0, Vector2i.LEFT: PI / 2.0, Vector2i.DOWN: PI, Vector2i.RIGHT: -PI / 2.0}
const SEEN_FROM := 36.0
const FIRE := [WARM, 2.6, 9.0]
## How high fires burn.
const FLAME := 1.0

var delve: Delve

var _fires: Dictionary[int, OmniLight3D] = {}
## What changes: by what it is and its index.
var _things: Dictionary[String, MeshInstance3D] = {}


func dig(game: Match, p_delve: Delve, id: int, in_slot: int) -> void:
	_game = game
	delve = p_delve
	kind = delve.room_kind()
	building_id = id
	slot = in_slot
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var layout := delve.layout()
	var random := RandomNumberGenerator.new()
	random.seed = delve.secret
	for cell in layout.open:
		var at := DelveLayout.place_of(cell)
		_piece("floor_%s" % ("a" if random.randf() < 0.6 else "b"), at, PI / 2.0 * (random.randi() % 4) if layout.chamber_at(at) >= 0 else _along(layout, cell))
		for side in SIDES:
			if not layout.open.has(cell + side):
				_piece("wall_%s" % ("a" if random.randf() < 0.65 else "b"), at, SIDES[side])
	for y in DelveLayout.SIZE.y + 1:
		for x in DelveLayout.SIZE.x + 1:
			if _is_corner(layout, Vector2i(x, y)):
				_piece("post", DelveLayout.place_of(Vector2i(x, y)) - Vector3(1, 0, 1) * DelveLayout.CELL / 2.0, 0.0)
	for pillar in layout.pillars:
		_piece("pillar", pillar, 0.0)
	_piece("door", layout.door, 0.0)
	show_things()


func is_there() -> bool:
	return true


func way_out() -> Vector3:
	return _game.navigation.closest_point(delve.position + Vector3.FORWARD.rotated(Vector3.UP, delve.facing) * 1.2)


func size() -> Vector2:
	return DelveLayout.extent()


func blocked() -> Array:
	return delve.layout().blocked()


func entrance(index: int) -> Vector3:
	return to_global(delve.layout().door + [Vector3(0, 0, -1.5), Vector3(-1.3, 0, -2.0), Vector3(1.3, 0, -2.0), Vector3(0, 0, -3.2)][index % 4])


func _spots(_player_id: int) -> Array[Array]:
	var layout := delve.layout()
	var spots: Array[Array] = [[layout.door + Vector3(0, 0, -0.6), "go outside", InteriorSystem.LEAVE]]
	for i in layout.chambers.size():
		if i > 0 and not i in delve.cleared:
			continue
		if not i in delve.lit:
			spots.append([layout.fires[i], "light a fire, and see to the wounded", DelveSystem.FIRE])
		if layout.chests.has(i) and not i in delve.opened:
			spots.append([layout.chests[i], "open the chest", DelveSystem.CHEST])
	if layout.last in delve.cleared:
		spots.append([layout.middle_of(layout.last), "take the hidden stair outside", InteriorSystem.LEAVE])
	return spots


## Chests, fires, eggs and webs as they are now.
func show_things() -> void:
	var layout := delve.layout()
	for i in layout.fires.size():
		_show("fire", i, "brazier_lit" if i in delve.lit else "brazier", layout.fires[i])
		if i in delve.lit and not _fires.has(i):
			var light := OmniLight3D.new()
			light.position = layout.fires[i] + Vector3.UP * FLAME
			light.light_color = FIRE[0]
			light.omni_range = FIRE[2]
			light.light_specular = 0.2
			add_child(light)
			_fires[i] = light
	for i in layout.chests:
		_show("chest", i, "chest_open" if i in delve.opened else "chest", layout.chests[i], _towards(layout.chests[i], layout.middle_of(i)))
	for i in layout.eggs.size():
		_show("eggs", i, "eggs_open" if i in delve.hatched else "eggs", layout.eggs[i] * Vector3(1, 0, 1), i * 1.3)
	for i in layout.webs.size():
		_show("web", i, "web_torn" if i in delve.torn else "web", layout.webs[i] * Vector3(1, 0, 1), PI / 2.0 if layout.webs[i].y else 0.0)


func _process(_delta: float) -> void:
	for i in _fires:
		var time := _game.time_played * (7.0 + i)
		_fires[i].light_energy = FIRE[1] * (1.0 + 0.08 * sin(time) + 0.06 * sin(time * 2.3 + i))


static func _towards(from: Vector3, to: Vector3) -> float:
	return atan2(from.x - to.x, from.z - to.z)


func _show(what: String, index: int, piece: String, at: Vector3, turn := 0.0) -> void:
	var key := "%s %d" % [what, index]
	if _things.has(key):
		_things[key].mesh = _model(piece)
	else:
		_things[key] = _piece(piece, at, turn)


func _piece(id: String, at: Vector3, turn: float) -> MeshInstance3D:
	var made := MeshInstance3D.new()
	made.mesh = _model(id)
	made.material_override = _game.get_player_material(_game.neutral)
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	made.visibility_range_end = SEEN_FROM
	made.position = at
	made.rotation.y = turn
	add_child(made)
	return made


## Pieces that only one kind has are named after it.
func _model(id: String) -> Mesh:
	var own := "res://art/models/interiors/%s_%s.res" % [kind, id]
	return load(own if ResourceLoader.exists(own) else "res://art/models/interiors/delve_%s.res" % id)


## Rails and beams follow the passage.
func _along(layout: DelveLayout, cell: Vector2i) -> float:
	return PI / 2.0 if layout.open.has(cell + Vector2i.LEFT) or layout.open.has(cell + Vector2i.RIGHT) else 0.0


## Where walls meet at an angle.
func _is_corner(layout: DelveLayout, at: Vector2i) -> bool:
	var around := [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(0, 0), Vector2i(-1, 0)].map(func(o: Vector2i) -> bool: return layout.open.has(at + o))
	var count := around.count(true)
	return count == 1 or count == 3 or (count == 2 and around[0] == around[2])
