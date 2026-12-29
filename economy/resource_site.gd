class_name ResourceSite
extends Node3D
## A rich spot on the map. A matching income building whose footprint covers its
## centre earns much more; since only one building can, no claiming is needed.

## Wood comes from the [Forest] rather than from sites.
enum Kind { GOLD, ESSENCE, WOOD }

## Workers that can mine a vein by hand at the same time.
const MAX_MINERS := 4

const COLORS: Dictionary[Kind, Color] = {
	Kind.GOLD: Color("f2c230"),
	Kind.ESSENCE: Color("9a5cf5"),
	Kind.WOOD: Color("8a5a30"),
}
const NAMES: Dictionary[Kind, String] = {Kind.GOLD: "gold vein", Kind.ESSENCE: "ley line"}

const MODELS: Dictionary[Kind, Mesh] = {
	Kind.GOLD: preload("res://art/models/nature/gold_vein.res"),
	Kind.ESSENCE: preload("res://art/models/nature/ley_line.res"),
}

@export var kind := Kind.GOLD

## Unit ids by place around the vein; 0 is free.
var _miners: Array[int] = [0, 0, 0, 0]


## A ring just outside a 2x2 building, so that the site stays recognisable once built on.
func setup(terrain: Terrain) -> void:
	position.y = 0.0
	var clusters := MultiMesh.new()
	clusters.transform_format = MultiMesh.TRANSFORM_3D
	clusters.mesh = MODELS[kind]
	clusters.instance_count = 7
	for i in clusters.instance_count:
		var at := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / clusters.instance_count) * 3.4
		at.y = terrain.height_at(position.x + at.x, position.z + at.z)
		clusters.set_instance_transform(i, Transform3D(
				Basis(Vector3.UP, i * 2.4).scaled(Vector3.ONE * (0.8 + 0.15 * (i % 3))), at))
	var visual := MultiMeshInstance3D.new()
	visual.multimesh = clusters
	visual.material_override = preload("res://art/scenery.tres")
	add_child(visual)


## A market on top doesn't stop its owner's workers, only everyone else's.
func is_open_to_miners(player_id: int, game: Match) -> bool:
	var building := game.entities.get_building(game.placement.building_id_at(position))
	return kind == Kind.GOLD and (building == null
			or (building.owner_id == player_id and building.data.income_kind == kind))


func has_room_for(unit_id: int, player_id: int, game: Match) -> bool:
	return is_open_to_miners(player_id, game) and _find_place(unit_id, game) >= 0


## Takes a place and returns its number. Check [method has_room_for] first.
func join(unit_id: int, game: Match) -> int:
	var place := _find_place(unit_id, game)
	_miners[place] = unit_id
	return place


func leave(unit_id: int) -> void:
	var place := _miners.find(unit_id)
	if place >= 0:
		_miners[place] = 0


func _find_place(unit_id: int, game: Match) -> int:
	if unit_id in _miners:
		return _miners.find(unit_id)
	for i in MAX_MINERS:
		if _miners[i] == 0 or game.entities.get_unit(_miners[i]) == null:
			return i
	return -1
