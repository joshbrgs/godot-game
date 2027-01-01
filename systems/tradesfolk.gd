class_name Tradesfolk
extends Node3D
## The stable master, the smith, the merchant, innkeepers, farmers and fishers, each standing at the door of a finished building of theirs: people
## with bones like the workers when the camera is near ([RiggedSquad]), a plain figure further out. A captain
## led in person buys horses and gear from them face to face; from above the map, orders still reach them from anywhere.

const INTERVAL := 30
## How close a captain has to come to talk to one.
const TALK_REACH := 3.2
## Who keeps which kind of building.
const KEEPERS: Dictionary[StringName, String] = {
	&"stable": "stable master",
	&"smithy": "smith",
	&"market": "merchant",
	&"tavern": "innkeeper",
	&"wayside_tavern": "innkeeper",
	&"mill": "farmer",
	&"boathouse": "fisher",
	&"village": "elder",
}
## What each one wears over a worker's clothes, and in which colour; see [Outfits]. The smith's leather apron goes over a shirt.
const DRESS: Dictionary[StringName, Array] = {
	&"smithy": [&"apron", Color("b8a98c")],
	&"stable": [&"padded", Color("6b4a2e")],
	&"market": [&"padded", Color("7a2f3a")],
	&"tavern": [&"apron", Color("d9cdb4")],
	&"wayside_tavern": [&"apron", Color("d9cdb4")],
	&"mill": [&"padded", Color("a08a4e")],
	&"boathouse": [&"padded", Color("3d5a66")],
	&"village": [&"padded", Color("5a5148")],
}
## A little to the side of the door, out of the way.
const ASIDE := 1.4

## Frames between looks at how far the camera is.
const NEAR_CHECK := 10

## Drawn with bones whatever the distance; for tests.
var forced := false

var _game: Match
var _shown := ""
var _near_check := 0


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
	if building.data.open_front > 0.0: # In there, at work.
		return building.door(0.6) - front * building.data.open_front + front.cross(Vector3.UP) * ASIDE
	return building.door(0.9) + front.cross(Vector3.UP) * ASIDE


## The same, but where somebody can get to: a boathouse has its door on the water.
func place_of(building: Building) -> Vector3:
	return _game.navigation.closest_point(spot(building))


## The nearest open building of [param player_id] whose keeper is within talking reach of [param at], or null.
## Only those of [param kind] if one is given.
func keeper_near(player_id: int, at: Vector3, kind := &"") -> Building:
	var nearest: Building = null
	var closest := TALK_REACH
	for building in _game.placement.buildings_around(at, TALK_REACH + 12.0):
		if (building.owner_id == player_id and is_open(building) and keeper_name(building) != ""
				and (kind == &"" or building.data.id == kind)):
			var gap := Vector2(at.x, at.z).distance_to(Vector2(place_of(building).x, place_of(building).z))
			if gap < closest:
				nearest = building
				closest = gap
	return nearest


## Turns the one who keeps it to [param point], or for [constant Vector3.INF] back to whoever may come.
func look_at_point(building: Building, point := Vector3.INF) -> void:
	for stand: Node3D in get_children():
		if stand.get_meta(&"building", 0) != building.entity_id or stand.is_queued_for_deletion():
			continue
		var way := building.front() if point == Vector3.INF else (point - stand.global_position) * Vector3(1, 0, 1)
		if way.length() > 0.3:
			stand.create_tween().tween_property(stand, ^"rotation:y", stand.rotation.y + angle_difference(stand.rotation.y, atan2(way.x, way.z)), 0.4)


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
		var stand := Node3D.new()
		var at := place_of(building)
		at.y = _game.terrain.height_at(at.x, at.z)
		stand.position = at
		# Facing out of the door, towards whoever comes. People with bones look towards +z.
		stand.rotation.y = atan2(building.front().x, building.front().z)
		stand.name = "%s_%d" % [building.data.id, building.entity_id]
		stand.set_meta(&"building", building.entity_id)
		var figure := MeshInstance3D.new()
		figure.name = "Far"
		figure.mesh = preload("res://art/models/units/villager.res")
		figure.material_override = _game.get_player_material(building.owner_id)
		figure.scale = Vector3.ONE * VillageLife.SCALE
		stand.add_child(figure)
		add_child(stand)
	_near_check = 0


## Up close, each one is a person with bones, like the workers, idling at the door; further out, a plain figure.
func _process(_delta: float) -> void:
	_near_check -= 1
	if _near_check > 0:
		return
	_near_check = NEAR_CHECK
	var camera := get_viewport().get_camera_3d()
	for stand: Node3D in get_children():
		if stand.is_queued_for_deletion():
			continue
		var near := forced or (camera != null and camera.global_position.distance_to(stand.global_position)
				< (RiggedSquad.FAR if stand.has_node(^"Near") and stand.get_node(^"Near").visible else RiggedSquad.NEAR))
		if near and not stand.has_node(^"Near"):
			var building := _game.entities.get_building(stand.get_meta(&"building"))
			if building == null:
				continue
			stand.add_child(_person(building))
		if stand.has_node(^"Near"):
			var person := stand.get_node(^"Near") as Bystander
			if person.visible != near or person.is_processing() != near:
				person.visible = near
				person.set_awake(near)
		(stand.get_node(^"Far") as Node3D).visible = not near


## A worker in the clothes of their trade, with a face of their own that stays the same for the same building.
func _person(building: Building) -> Bystander:
	var dress: Array = DRESS.get(building.data.id, [&"", Color.WHITE])
	var person := Bystander.of(_game.get_unit_data(&"worker"), _game.get_player_material(building.owner_id), building.entity_id,
			KEEPERS.keys().find(building.data.id) + 101, dress[0], dress[1])
	person.name = "Near"
	return person
