class_name Tradesfolk
extends Node3D
## The stable master, the smith and the merchant, each standing at the door of a finished building of theirs. A captain
## led in person buys horses and gear from them face to face; from above the map, orders still reach them from anywhere.

const INTERVAL := 30
## How close a captain has to come to talk to one.
const TALK_REACH := 3.2
## Who keeps which kind of building.
const KEEPERS: Dictionary[StringName, String] = {
	&"stable": "stable master",
	&"smithy": "smith",
	&"market": "merchant",
}
## A little to the side of the door, out of the way.
const ASIDE := 1.4

var _game: Match
var _shown := ""


func setup(game: Match) -> void:
	_game = game


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % INTERVAL == 0:
		refresh()


## Who keeps it, or "" if nobody does.
static func keeper_name(building: Building) -> String:
	return KEEPERS.get(building.data.id, "")


## Where its keeper stands.
static func spot(building: Building) -> Vector3:
	var front := building.front()
	return building.door(0.9) + front.cross(Vector3.UP) * ASIDE


## The nearest open building of [param player_id] whose keeper is within talking reach of [param at], or null.
## Only those of [param kind] if one is given.
func keeper_near(player_id: int, at: Vector3, kind := &"") -> Building:
	var nearest: Building = null
	var closest := TALK_REACH
	for building in _game.placement.buildings_around(at, TALK_REACH + 12.0):
		if (building.owner_id == player_id and is_open(building) and keeper_name(building) != ""
				and (kind == &"" or building.data.id == kind)):
			var gap := Vector2(at.x, at.z).distance_to(Vector2(spot(building).x, spot(building).z))
			if gap < closest:
				nearest = building
				closest = gap
	return nearest


func is_open(building: Building) -> bool:
	return building.is_complete() and not building.breached


## Shows a keeper at each open building again if any came, went or moved.
func refresh() -> void:
	var open := _game.entities.all_buildings().filter(func(b: Building) -> bool:
		return keeper_name(b) != "" and is_open(b) and b.owner_id != _game.neutral)
	var seen := ",".join(open.map(func(b: Building) -> String: return "%d@%s/%d" % [b.entity_id, b.cells.position, b.turns]))
	if seen == _shown:
		return
	_shown = seen
	for child in get_children():
		child.queue_free()
	for building: Building in open:
		var figure := MeshInstance3D.new()
		figure.mesh = preload("res://art/models/units/villager.res")
		figure.material_override = _game.get_player_material(building.owner_id)
		figure.scale = Vector3.ONE * VillageLife.SCALE
		var at := spot(building)
		at.y = _game.terrain.height_at(at.x, at.z)
		figure.position = at
		# Facing out of the door, towards whoever comes.
		figure.rotation.y = atan2(building.front().x, building.front().z)
		figure.name = "%s_%d" % [building.data.id, building.entity_id]
		add_child(figure)
