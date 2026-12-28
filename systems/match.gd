class_name Match
extends Node3D
## Composition root: owns the systems and hands them their dependencies.

const LOCAL_PLAYER := 0
## Players know the land this close to their first keep: two gold veins and a ley line each.
const HOME_RADIUS := 42.0
const PLAYER_COLORS: Array[Color] = [
	Color("4a7fd0"), Color("c2483f"), Color("d9a13b"), Color("8f5bc4"), Color("3fa796"), Color("d76fa3"),
]

@export var player_count := 2
@export var buildings: Array[BuildingData]
@export var worker: UnitData
@export var soldier: UnitData
@export var archer: UnitData
@export var rider: UnitData

## Set before [method _ready] to play on a generated map.
var plan: MapPlan

var _player_materials: Array[StandardMaterial3D] = []
var _cargo_materials: Dictionary[ResourceSite.Kind, StandardMaterial3D] = {}

@onready var terrain: Terrain = $Terrain
@onready var navigation: NavigationSystem = $NavigationSystem
@onready var placement: PlacementSystem = $PlacementSystem
@onready var entities: Entities = $Entities
@onready var combat: CombatSystem = $CombatSystem
@onready var economy: EconomySystem = $EconomySystem
@onready var forest: Forest = $Forest
@onready var research: ResearchSystem = $ResearchSystem
@onready var fog: FogSystem = $FogSystem
@onready var victory: VictorySystem = $VictorySystem
@onready var commands: CommandQueue = $CommandQueue


func _ready() -> void:
	for color in PLAYER_COLORS:
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		_player_materials.append(material)
	for kind in ResourceSite.COLORS:
		_cargo_materials[kind] = StandardMaterial3D.new()
		_cargo_materials[kind].albedo_color = ResourceSite.COLORS[kind]
	terrain.setup(plan)
	navigation.setup(terrain)
	placement.setup(self)
	entities.setup(self)
	combat.setup(self)
	economy.setup(self, player_count)
	research.setup(self, player_count)
	forest.setup(self)
	fog.setup(self, player_count)
	victory.setup(self)
	commands.setup(self)


func get_building_data(id: StringName) -> BuildingData:
	for data in buildings:
		if data.id == id:
			return data
	return null


## Shared per player so that same-coloured meshes can batch.
func get_player_material(player_id: int) -> StandardMaterial3D:
	return _player_materials[player_id]


## For the load a worker carries.
func get_cargo_material(kind: ResourceSite.Kind) -> StandardMaterial3D:
	return _cargo_materials[kind]


## A player's keep, first workers and guards.
func _start_base(owner_id: int, keep: Vector3, front: Vector3) -> void:
	fog.explore(owner_id, keep, HOME_RADIUS)
	_place_finished(&"keep", owner_id, keep)
	_spawn_row(worker, owner_id, keep + front * 6.0, 4)
	_spawn_row(soldier, owner_id, keep + front * 9.0, 3)
	_spawn_row(archer, owner_id, keep + front * 8.0 + Vector3(9, 0, 0), 2)


func _spawn_row(data: UnitData, owner_id: int, center: Vector3, count: int) -> PackedInt32Array:
	var ids := PackedInt32Array()
	for i in count:
		var at := center + Vector3((i - (count - 1) / 2.0) * 2.0, 0, 0)
		ids.append(entities.spawn_unit(data, owner_id, at).entity_id)
	return ids


func _place_finished(id: StringName, owner_id: int, at: Vector3) -> void:
	var data := get_building_data(id)
	var cells := placement.cells_at(data, at, 0)
	var building := entities.spawn_building(data, owner_id, cells.position, 0)
	building.add_work(data.build_time)
