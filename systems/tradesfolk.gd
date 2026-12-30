class_name Tradesfolk
extends Node3D
## The stable master, the smith and the merchant, each standing at the door of a finished building of theirs: people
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
}
## What each one wears over a worker's clothes, and in which colour; see [Outfits]. The smith's leather apron isn't dyed.
const DRESS: Dictionary[StringName, Array] = {
	&"smithy": [&"apron", Color.WHITE],
	&"stable": [&"padded", Color("6b4a2e")],
	&"market": [&"padded", Color("7a2f3a")],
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
		var stand := Node3D.new()
		var at := spot(building)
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
			var person := stand.get_node(^"Near") as Node3D
			person.visible = near
			RiggedSquad._player_of(person).active = near
		(stand.get_node(^"Far") as Node3D).visible = not near


## A worker's body and clothes, with a face of their own that stays the same for the same building.
func _person(building: Building) -> Node3D:
	var worker := _game.get_unit_data(&"worker")
	var maker := RiggedSquad.new()
	maker.setup(null, worker, _game.get_player_material(building.owner_id))
	maker._faces[0] = Features.roll(worker, building.entity_id, KEEPERS.keys().find(building.data.id) + 101)
	var body := maker._make_body(0)
	maker._equip(body)
	maker.free()
	if DRESS.has(building.data.id):
		var skeleton := body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		Outfits.dress(skeleton, DRESS[building.data.id][0], worker.rig_style, _game.get_player_material(building.owner_id), DRESS[building.data.id][1])
	body.name = "Near"
	var mesh := body.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var tallest := mesh.get_aabb().end.y
	var fit := minf(worker.body_mesh.get_aabb().end.y, Squad.TALLEST) / tallest if tallest > 0.0 else 1.0
	body.scale = worker.rig_build * worker.soldier_scale * fit
	var player := RiggedSquad._player_of(body)
	player.play(&"Idle")
	player.seek(fmod(building.entity_id * 0.37, maxf(player.current_animation_length, 0.01)), true)
	return body
