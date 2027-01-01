class_name Blight
extends Node
## Land that dies around the keeps of some peoples ([member Faction.blights_land]): the grass browns and dries up, further
## out the longer the keep stands, and nothing can be sown there. Once they are gone it slowly recovers.

const INTERVAL := 30
## How far it reaches as a share of what the keep reaches, and how much further it gets in a day.
const SHARE := 0.85
const A_DAY := 36.0
const RECOVERY := 24.0
const FIRST := 5.0
## Metres from where the last grass stands to where all is dead.
const EDGE := 9.0
## The picture is drawn anew once it has changed by this much.
const STEP := 0.6
## From here on nothing grows.
const BARREN := 0.5


class Patch:
	var at := Vector2.ZERO
	var radius := 0.0
	var drawn := 0.0
	## Dead for good; see [DarkLands].
	var is_doomed := false


var patches: Array[Patch] = []

var _game: Match
var _half := 0
var _image: Image
var _texture: ImageTexture


func setup(game: Match) -> void:
	_game = game
	_half = game.terrain.size / Terrain.SPACING / 2
	_image = Image.create_empty(_half * 2, _half * 2, false, Image.FORMAT_L8)
	_texture = ImageTexture.create_from_image(_image)
	game.terrain.show_blight(_texture)


## How dead the land is there, from 0 to 1.
func at(point: Vector2) -> float:
	var most := 0.0
	for patch in patches:
		most = maxf(most, 1.0 - smoothstep(patch.radius - EDGE, patch.radius, patch.at.distance_to(point)))
	return most


func is_barren(point: Vector2) -> bool:
	return at(point) > BARREN


## Nothing ever grows there again.
func doom(point: Vector2, radius: float) -> void:
	var patch := Patch.new()
	patch.at = point
	patch.radius = radius
	patch.is_doomed = true
	patches.append(patch)
	_draw_around(patch)


func save_state() -> Array:
	return patches.filter(func(p: Patch) -> bool: return not p.is_doomed).map(func(p: Patch) -> Array: return [p.at, p.radius])


func load_state(state: Array) -> void:
	for each: Array in state:
		var patch := Patch.new()
		patch.at = each[0]
		patch.radius = each[1]
		patches.append(patch)
		_draw_around(patch)


func _physics_process(delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL != 0:
		return
	var days := delta * INTERVAL / DayNight.DAY_LENGTH
	var goals: Dictionary[Patch, float] = {}
	for keep in _game.entities.all_buildings():
		if not keep.data.is_base or not keep.is_complete() or keep.owner_id == _game.neutral:
			continue
		var faction := _game.faction_of(keep.owner_id)
		if faction and faction.blights_land:
			goals[_patch_at(keep.footprint.get_center())] = keep.build_radius() * SHARE
	for patch: Patch in patches.duplicate():
		if patch.is_doomed:
			continue
		var goal: float = goals.get(patch, 0.0)
		patch.radius = move_toward(patch.radius, goal, (A_DAY if goal > patch.radius else RECOVERY) * days)
		if patch.radius <= 0.0:
			patches.erase(patch)
			_draw_around(patch)
		elif absf(patch.radius - patch.drawn) >= STEP:
			_draw_around(patch)


func _patch_at(point: Vector2) -> Patch:
	for patch in patches:
		if patch.at.distance_to(point) < 1.0:
			return patch
	var patch := Patch.new()
	patch.at = point
	patch.radius = FIRST
	patches.append(patch)
	return patch


func _draw_around(patch: Patch) -> void:
	var reach := maxf(patch.radius, patch.drawn) + Terrain.SPACING
	patch.drawn = patch.radius
	var from := Vector2i(((patch.at - Vector2.ONE * reach) / Terrain.SPACING).floor()).clampi(-_half, _half)
	var to := Vector2i(((patch.at + Vector2.ONE * reach) / Terrain.SPACING).ceil()).clampi(-_half, _half)
	for y in range(from.y, to.y):
		for x in range(from.x, to.x):
			var dead := at((Vector2(x, y) + Vector2.ONE * 0.5) * Terrain.SPACING)
			_image.set_pixel(x + _half, y + _half, Color(dead, dead, dead))
	_texture.update(_image)
